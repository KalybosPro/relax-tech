// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:env_builder_cli/src/bin/commands/build_command.dart';
import 'package:env_builder_cli/src/core/core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('env_build_fixes_');
    EnvFileParser.clearCache();
  });

  tearDown(() {
    EnvFileParser.clearCache();
    tempDir.deleteSync(recursive: true);
  });

  String envFile(String name, String content) {
    final file = File(p.join(tempDir.path, name))..writeAsStringSync(content);
    return file.path;
  }

  group('EnvFlavor', () {
    test('known flavors keep their historical names', () {
      for (final (file, name, suffix, className) in [
        ('.env.development', 'development', 'dev', 'EnvDev'),
        ('.env.dev', 'development', 'dev', 'EnvDev'),
        ('.env.production', 'production', 'prod', 'EnvProd'),
        ('.env.prod', 'production', 'prod', 'EnvProd'),
        ('.env.staging', 'staging', 'stg', 'EnvStg'),
        ('.env.stg', 'staging', 'stg', 'EnvStg'),
        ('.env', 'production', 'prod', 'EnvProd'),
        ('/some/dir/.env.app.development', 'development', 'dev', 'EnvDev'),
      ]) {
        final flavor = EnvFlavor.fromFileName(file);
        expect(flavor.name, name, reason: file);
        expect(flavor.suffix, suffix, reason: file);
        expect(flavor.className, className, reason: file);
        expect(flavor.dartFileName, 'env.$suffix.dart', reason: file);
      }
    });

    test('custom names get their own flavor instead of production', () {
      final ci = EnvFlavor.fromFileName('.env.ci');
      expect(ci.name, 'ci');
      expect(ci.className, 'EnvCi');
      expect(ci.dartFileName, 'env.ci.dart');
      expect(ci.partFileName, 'env.ci.g.dart');

      final app = EnvFlavor.fromFileName('.env.app');
      expect(app.name, 'app');
      expect(app.name, isNot(ci.name));

      final qaEu = EnvFlavor.fromFileName('.env.qa-eu');
      expect(qaEu.name, 'qaEu');
      expect(qaEu.suffix, 'qa_eu');
      expect(qaEu.className, 'EnvQaEu');
    });

    test('known words match whole words only', () {
      expect(
        EnvFlavor.fromFileName('.env.preproduction').name,
        'preproduction',
      );
      expect(EnvFlavor.fromFileName('.env.devops').name, 'devops');
    });

    test('names Dart cannot use are made usable', () {
      expect(EnvFlavor.fromFileName('.env.default').name, 'defaultEnv');
      expect(EnvFlavor.fromFileName('.env.values').name, 'valuesEnv');
      expect(EnvFlavor.fromFileName('.env.2024').name, 'env2024');
    });

    test('NamingUtils answers from EnvFlavor', () {
      expect(NamingUtils.getFlavor('.env.ci'), 'ci');
      expect(NamingUtils.getEnvironmentClassName('.env.ci'), 'EnvCi');
      expect(NamingUtils.getEnvironmentSuffix('.env.dev'), 'dev');
      expect(NamingUtils.getEnvironmentDartFileName('.env.ci'), 'env.ci.dart');
    });
  });

  group('scan without --env-file', () {
    test('picks .env and .env.<flavor> only', () {
      for (final name in [
        '.env',
        '.env.development',
        '.env.ci',
        '.env.qa-eu',
      ]) {
        expect(BuildCommand.isFlavorEnvFile(name), isTrue, reason: name);
      }
      for (final name in [
        '.envrc',
        '.env.example',
        '.env.sample',
        '.env.template',
        '.env.encrypted',
        '.env.production.encrypted',
        '.env.decrypted',
        'env.dart',
      ]) {
        expect(BuildCommand.isFlavorEnvFile(name), isFalse, reason: name);
      }
    });
  });

  group('field names', () {
    test('reserved words and Env members get a Value suffix', () {
      expect(NamingUtils.toFieldName('API_KEY'), 'apiKey');
      expect(NamingUtils.toFieldName('CLASS'), 'classValue');
      expect(NamingUtils.toFieldName('NAME'), 'nameValue');
      expect(NamingUtils.toFieldName('VALUES'), 'valuesValue');
    });
  });

  group('parser agrees with envied', () {
    test('export, comments, quotes, escapes and interpolation', () {
      final path = envFile('.env.development', r'''
export API_KEY=abc
  # an indented comment
HOST=example.com # trailing comment
QUOTED="a # not a comment"
SINGLE='no $HOST here'
ESCAPED="line1\nsay \"hi\""
URL=https://$HOST/api
BRACED="${HOST}:80"
LITERAL=\$HOST
API_KEY=second
''');

      final env = EnvFileParser.parseEnvFile(File(path));

      expect(env['API_KEY'], 'abc', reason: 'the first value wins');
      expect(env.containsKey('# an indented comment'), isFalse);
      expect(env['HOST'], 'example.com');
      expect(env['QUOTED'], 'a # not a comment');
      expect(env['SINGLE'], r'no $HOST here');
      expect(env['ESCAPED'], 'line1\nsay "hi"');
      expect(env['URL'], 'https://example.com/api');
      expect(env['BRACED'], 'example.com:80');
      expect(env['LITERAL'], r'$HOST');
      expect(env.keys, [
        'API_KEY',
        'HOST',
        'QUOTED',
        'SINGLE',
        'ESCAPED',
        'URL',
        'BRACED',
        'LITERAL',
      ]);
    });
  });

  group('generated code', () {
    setUp(() => TextTemplates.packageName = 'env');

    test('Env holds the keys of every file, not just the first', () {
      final dev = envFile('.env.development', 'API_KEY=a\nDEBUG_TOKEN=t\n');
      final prod = envFile('.env.production', 'API_KEY=b\nSENTRY_DSN=s\n');

      final enums = CodeGenerator.generateEnumClassContentFromFiles([
        dev,
        prod,
      ]);

      expect(enums, contains("apiKey('API_KEY')"));
      expect(enums, contains("debugToken('DEBUG_TOKEN')"));
      expect(enums, contains("sentryDsn('SENTRY_DSN')"));
    });

    test(
      'a key missing from a flavor throws there instead of not compiling',
      () {
        final dev = envFile('.env.development', 'API_KEY=a\nDEBUG_TOKEN=t\n');
        final prod = envFile('.env.production', 'API_KEY=b\n');

        final appFlavor = CodeGenerator.generateAppFlavorContent([dev, prod]);

        expect(appFlavor, contains('Flavor.development => EnvDev.debugToken,'));
        expect(appFlavor, isNot(contains('EnvProd.debugToken')));
        expect(
          appFlavor,
          contains("'DEBUG_TOKEN is not set in .env.production'"),
        );
        expect(appFlavor, contains('Flavor.production => EnvProd.apiKey,'));
        expect(CodeGenerator.missingKeys([dev, prod]), [
          'DEBUG_TOKEN is not set in .env.production',
        ]);
      },
    );

    test('custom flavors get their own class, file and factory', () {
      final ci = envFile('.env.ci', 'API_KEY=c\n');
      final app = envFile('.env.app', 'API_KEY=d\n');

      final appFlavor = CodeGenerator.generateAppFlavorContent([ci, app]);
      final ciClass = CodeGenerator.generateEnvClassContent(
        '.env.ci',
        NamingUtils.getEnvironmentClassName('.env.ci'),
        File(ci),
      );

      expect(appFlavor, contains('enum Flavor { ci, app }'));
      expect(appFlavor, contains('factory AppFlavor.ci()'));
      expect(appFlavor, contains('Flavor.app => EnvApp.apiKey,'));
      expect(ciClass, contains("part 'env.ci.g.dart';"));
      expect(ciClass, contains('abstract class EnvCi {'));
      expect(ciClass, contains('= _EnvCi.apiKey;'));
    });

    test('checkEnvFiles refuses two files of the same flavor', () {
      final plain = envFile('.env', 'A=1\n');
      final prod = envFile('.env.production', 'A=2\n');

      expect(
        () => CodeGenerator.checkEnvFiles([plain, prod]),
        throwsA(
          isA<EnvBuildException>().having(
            (e) => e.message,
            'message',
            contains('are both the "production" flavor'),
          ),
        ),
      );
      final dev = envFile('.env.dev', 'A=3\n');
      final development = envFile('.env.development', 'A=4\n');
      expect(
        () => CodeGenerator.checkEnvFiles([dev, development]),
        throwsA(isA<EnvBuildException>()),
      );
    });

    test('checkEnvFiles refuses keys that give the same Dart name', () {
      final path = envFile('.env.development', 'API_KEY=1\napi-key=2\n');

      expect(
        () => CodeGenerator.checkEnvFiles([path]),
        throwsA(
          isA<EnvBuildException>().having(
            (e) => e.message,
            'message',
            contains('API_KEY and api-key both become the Dart name "apiKey"'),
          ),
        ),
      );
    });

    test('checkEnvFiles refuses files without any variable', () {
      final path = envFile('.env.development', '# nothing yet\n');

      expect(
        () => CodeGenerator.checkEnvFiles([path]),
        throwsA(isA<EnvBuildException>()),
      );
    });

    test('checkEnvFiles accepts a valid set', () {
      final dev = envFile('.env.dev', 'A=1\n');
      final prod = envFile('.env.prod', 'A=2\n');
      final ci = envFile('.env.ci', 'A=3\n');

      expect(
        () => CodeGenerator.checkEnvFiles([dev, prod, ci]),
        returnsNormally,
      );
    });
  });

  group('EnvCrypto format 2', () {
    late int defaultIterations;

    setUp(() {
      defaultIterations = EnvCrypto.iterations;
      EnvCrypto.iterations = 1000;
    });

    tearDown(() => EnvCrypto.iterations = defaultIterations);

    test('ships with the OWASP PBKDF2-HMAC-SHA256 round count', () {
      expect(defaultIterations, greaterThanOrEqualTo(600000));
    });

    test('writes PBKDF2 + AES-256-GCM and the round count', () async {
      final input = envFile('.env', 'API_KEY=secret');
      final output = p.join(tempDir.path, '.env.encrypted');

      expect(await EnvCrypto.encryptFile(input, output, 'password123'), isTrue);

      final data = json.decode(File(output).readAsStringSync()) as Map;
      expect(data['version'], '2');
      expect(data['kdf'], 'pbkdf2-hmac-sha256');
      expect(data['cipher'], 'aes-256-gcm');
      expect(data['iterations'], 1000);
      expect(base64.decode(data['iv'] as String), hasLength(12));
      expect(base64.decode(data['salt'] as String), hasLength(16));
    });

    test('a modified file is rejected', () async {
      final input = envFile('.env', 'API_KEY=secret');
      final output = p.join(tempDir.path, '.env.encrypted');
      await EnvCrypto.encryptFile(input, output, 'password123');

      final data = json.decode(File(output).readAsStringSync()) as Map;
      final bytes = base64.decode(data['data'] as String);
      bytes[0] ^= 1;
      data['data'] = base64.encode(bytes);
      File(output).writeAsStringSync(json.encode(data));

      final decrypted = p.join(tempDir.path, '.env.decrypted');
      expect(
        await EnvCrypto.decryptFile(output, decrypted, 'password123'),
        isFalse,
      );
      expect(File(decrypted).existsSync(), isFalse);
    });

    test('a crafted round count is refused', () async {
      final input = envFile('.env', 'API_KEY=secret');
      final output = p.join(tempDir.path, '.env.encrypted');
      await EnvCrypto.encryptFile(input, output, 'password123');

      final data = json.decode(File(output).readAsStringSync()) as Map;
      data['iterations'] = 1 << 40;
      File(output).writeAsStringSync(json.encode(data));

      expect(
        await EnvCrypto.decryptFile(
          output,
          p.join(tempDir.path, '.env.decrypted'),
          'password123',
        ),
        isFalse,
      );
    });

    test(
      'encryptFiles shares one key and gives each file its own nonce',
      () async {
        final a = envFile('.env.development', 'A=1');
        final b = envFile('.env.production', 'B=2');

        final ok = await EnvCrypto.encryptFiles({
          a: '$a.encrypted',
          b: '$b.encrypted',
        }, 'password123');

        expect(ok, isTrue);
        final dataA =
            json.decode(File('$a.encrypted').readAsStringSync()) as Map;
        final dataB =
            json.decode(File('$b.encrypted').readAsStringSync()) as Map;
        expect(dataA['salt'], dataB['salt']);
        expect(dataA['iv'], isNot(dataB['iv']));
        for (final (path, content) in [(a, 'A=1'), (b, 'B=2')]) {
          final out = '$path.out';
          expect(
            await EnvCrypto.decryptFile('$path.encrypted', out, 'password123'),
            isTrue,
          );
          expect(File(out).readAsStringSync(), content);
        }
      },
    );

    test('encryptFiles writes nothing when one input is missing', () async {
      final a = envFile('.env.development', 'A=1');
      final missing = p.join(tempDir.path, '.env.production');

      final ok = await EnvCrypto.encryptFiles({
        a: '$a.encrypted',
        missing: '$missing.encrypted',
      }, 'password123');

      expect(ok, isFalse);
      expect(File('$a.encrypted').existsSync(), isFalse);
    });

    test('files written before 2.0.0 still decrypt', () async {
      const password = 'password123';
      const content = 'API_KEY=secret\nURL=https://example.com';
      // Exactly what EnvCrypto.encryptFile wrote in 1.x.
      final salt = base64.encode(List<int>.generate(16, (i) => i * 7));
      final key = encrypt.Key(
        Uint8List.fromList(sha256.convert(utf8.encode(password + salt)).bytes),
      );
      final iv = encrypt.IV.fromLength(16);
      final encrypted = encrypt.Encrypter(
        encrypt.AES(key),
      ).encrypt(content, iv: iv);
      final legacy = p.join(tempDir.path, '.env.encrypted');
      File(legacy).writeAsStringSync(
        json.encode({
          'salt': salt,
          'iv': iv.base64,
          'data': encrypted.base64,
          'version': '1.0',
        }),
      );

      final out = p.join(tempDir.path, '.env.decrypted');
      expect(await EnvCrypto.decryptFile(legacy, out, password), isTrue);
      expect(File(out).readAsStringSync(), content);
    });
  });

  group('YamlManager', () {
    setUp(() {
      TextTemplates.packageName = 'env';
      TextTemplates.packagePath = 'packages/env';
    });

    test('keeps an existing pubspec and adds only what is missing', () async {
      final pubspec = File(p.join(tempDir.path, 'pubspec.yaml'))
        ..writeAsStringSync('''
name: env
description: "A new Flutter package project."
version: 0.0.1

environment:
  sdk: ^3.8.1
  flutter: ">=1.17.0"

dependencies:
  flutter:
    sdk: flutter
  http: ^1.2.0
  envied: ^1.4.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0

flutter:
''');

      await YamlManager.updatePubspecYaml(pubspec, tempDir.path);

      final yaml = loadYaml(pubspec.readAsStringSync()) as YamlMap;
      expect(yaml['name'], 'env');
      expect(yaml['version'], EnvConfig.defaultVersion);
      expect(yaml['publish_to'], 'none');
      final deps = yaml['dependencies'] as YamlMap;
      expect(deps['http'], '^1.2.0');
      expect(deps['envied'], '^1.4.0', reason: 'the user pin is kept');
      expect((deps['flutter'] as YamlMap)['sdk'], 'flutter');
      final devDeps = yaml['dev_dependencies'] as YamlMap;
      expect(devDeps['build_runner'], isNotNull);
      expect(devDeps['envied_generator'], isNotNull);
      expect(devDeps['flutter_lints'], '^5.0.0');
    });

    test('creates a pubspec when there is none', () async {
      final pubspec = File(p.join(tempDir.path, 'pubspec.yaml'));

      await YamlManager.updatePubspecYaml(pubspec, tempDir.path);

      final yaml = loadYaml(pubspec.readAsStringSync()) as YamlMap;
      expect((yaml['dependencies'] as YamlMap)['envied'], isNotNull);
    });

    test('the root dependency points at the output directory', () {
      TextTemplates.packageName = 'secrets';
      TextTemplates.packagePath = 'packages/config/secrets';
      final root = File(p.join(tempDir.path, 'pubspec.yaml'))
        ..writeAsStringSync('name: app\n\ndependencies:\n  http: ^1.2.0\n');

      YamlManager.updateRootPubspecWithEnvPackage(root.path);

      final yaml = loadYaml(root.readAsStringSync()) as YamlMap;
      final dependency =
          (yaml['dependencies'] as YamlMap)['secrets'] as YamlMap;
      expect(dependency['path'], 'packages/config/secrets');
    });

    test('a missing root pubspec throws instead of exiting', () {
      expect(
        () => YamlManager.updateRootPubspecWithEnvPackage(
          p.join(tempDir.path, 'pubspec.yaml'),
        ),
        throwsA(isA<FileSystemException>()),
      );
    });
  });

  test('the version the CLI prints is the published one', () {
    final pubspec =
        loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
    expect(TextTemplates.cliVersion, pubspec['version']);
  });
}
