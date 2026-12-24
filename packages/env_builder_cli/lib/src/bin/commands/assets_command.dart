import 'package:args/command_runner.dart';
import 'package:path/path.dart' as p;

import '../../core/cli_colors.dart';
import '../../core/core.dart';

// ignore_for_file: avoid_print

/// Command for generating encrypted assets
///
/// Reads the images, SVGs and videos under `assets/` and writes the
/// `packages/app_assets` package: `assets.g.dart` holds the obfuscated
/// data, `assets.gen.dart` the typed API. The root pubspec gets the package
/// as a path dependency. The original files are not copied anywhere.
class AssetsCommand extends Command<int> {
  AssetsCommand() {
    argParser
      ..addOption(
        'encrypt',
        abbr: 'e',
        help:
            'Obfuscation method: xor (fast) or aes. Either way the key is in '
            'the app, so the assets are hidden from the bundle, not secret.',
        allowed: ['xor', 'aes'],
        defaultsTo: 'xor',
      )
      ..addFlag(
        'compress',
        help:
            'Re-encode PNGs losslessly when that makes them smaller, and '
            'minify SVGs (--no-compress embeds the files as they are)',
        defaultsTo: true,
      )
      ..addFlag(
        'verbose',
        abbr: 'v',
        help: 'Show detailed output during asset generation',
      );
  }

  static const String _packagePath = 'packages/app_assets';

  @override
  String get description => 'Generate encrypted assets from assets/ directory';

  @override
  String get name => 'assets';

  @override
  Future<int> run() async {
    final encryptMethod = argResults!['encrypt'] as String;
    final compress = argResults!['compress'] as bool;
    final verbose = argResults!['verbose'] as bool;
    CliLogger.setVerbose(verbose);

    CliLogger.debug('Encryption method: $encryptMethod');
    CliLogger.debug('Compression enabled: $compress');

    if (!_isFlutterProject()) {
      CliLogger.error('Not in a Flutter project directory');
      print(
        'Please run this command from the root of a Flutter project that '
        'contains an assets/ directory.',
      );
      return 1;
    }

    final assetsDir = p.join(Directory.current.path, 'assets');
    if (!Directory(assetsDir).existsSync()) {
      CliLogger.error('assets/ directory not found');
      print(
        'Please create an assets/ directory with your image, video, and SVG '
        'files.',
      );
      return 1;
    }

    final assets = AssetReader.scanAssetsDirectory(assetsDir);
    if (assets.isEmpty) {
      CliLogger.error(
        'No image, SVG or video file found under assets/ '
        '(png, jpg, jpeg, gif, webp, svg, mp4, webm, mov, avi, mkv).',
      );
      return 1;
    }

    final method = encryptMethod == 'aes'
        ? EncryptionMethod.aes
        : EncryptionMethod.xor;

    try {
      _writePackage(
        AssetsGenGenerator.dependencies(
          hasSvg: assets.any((asset) => asset.type == AssetType.svg),
          hasVideo: assets.any((asset) => asset.type == AssetType.video),
          encryptionMethod: method,
        ),
      );

      final assetsG = await AssetsGenerator(
        compress: compress,
        svgMinify: compress,
        encryptionMethod: method,
        chunkSize: 1024,
      ).generate();
      File(
        p.join(_packagePath, 'lib', 'assets.g.dart'),
      ).writeAsStringSync(assetsG);
      CliLogger.debug('Generated assets.g.dart');

      final assetsGen = await AssetsGenGenerator().generate();
      File(
        p.join(_packagePath, 'lib', 'assets.gen.dart'),
      ).writeAsStringSync(assetsGen);
      CliLogger.debug('Generated assets.gen.dart');

      _addAppAssetsDependency();
    } on FileSystemException catch (e) {
      CliLogger.error('File system error: ${e.message} (${e.path})');
      return 1;
    }

    // In the root project, and in the package too, so that an editor
    // opened on it sees the dependencies of this generation.
    for (final directory in [null, _packagePath]) {
      CliLogger.progress(
        'Running flutter pub get${directory == null ? '' : ' in $directory'}...',
      );
      final pubGet = await ProcessRunner.runFlutterCommand([
        'pub',
        'get',
      ], path: directory);
      if (pubGet.exitCode != 0) {
        stderr.write(pubGet.stderr);
        CliLogger.error('flutter pub get failed; run it again once fixed.');
        return 1;
      }
    }

    CliLogger.success(
      'Generated $_packagePath with ${assets.length} asset(s).',
    );
    print('');
    print('Usage in your app:');
    print("  import 'package:app_assets/app_assets.dart';");
    print('  Assets.<folder>.<file>.image() / .svg() / .controller()');
    return 0;
  }

  bool _isFlutterProject() {
    final pubspecFile = File('pubspec.yaml');
    if (!pubspecFile.existsSync()) {
      return false;
    }
    final yaml = loadYaml(pubspecFile.readAsStringSync());
    final dependencies = yaml is YamlMap ? yaml['dependencies'] : null;
    return dependencies is YamlMap && dependencies.containsKey('flutter');
  }

  /// Writes the package's pubspec and library file.
  void _writePackage(Map<String, String> dependencies) {
    Directory(p.join(_packagePath, 'lib')).createSync(recursive: true);

    final pubspec = StringBuffer('''
name: app_assets
description: Obfuscated assets package generated by env_builder_cli
version: 1.0.0
publish_to: none

environment:
  sdk: ^3.0.0
  flutter: ">=3.10.0"

dependencies:
  flutter:
    sdk: flutter
''');
    for (final MapEntry(:key, :value) in dependencies.entries) {
      pubspec.writeln('  $key: $value');
    }
    File(
      p.join(_packagePath, 'pubspec.yaml'),
    ).writeAsStringSync(pubspec.toString());

    File(p.join(_packagePath, 'lib', 'app_assets.dart')).writeAsStringSync('''
/// Assets package built with env_builder_cli
library;

export 'assets.gen.dart';
''');

    // Versions before 2.0.0 copied the original files here, in the clear.
    final copies = Directory(p.join(_packagePath, 'assets'));
    if (copies.existsSync()) {
      CliLogger.warning(
        '${copies.path} holds plain copies of your assets made by an older '
        'version; nothing uses them any more, you can delete it.',
      );
    }
  }

  /// Adds `app_assets` to the root pubspec's dependencies when missing.
  void _addAppAssetsDependency() {
    final pubspecFile = File('pubspec.yaml');
    final content = pubspecFile.readAsStringSync();
    final yaml = loadYaml(content);
    final dependencies = yaml is YamlMap ? yaml['dependencies'] : null;
    if (dependencies is YamlMap && dependencies.containsKey('app_assets')) {
      return;
    }

    final editor = YamlEditor(content);
    const dependency = {'path': _packagePath};
    if (dependencies is YamlMap) {
      editor.update(['dependencies', 'app_assets'], dependency);
    } else {
      editor.update(['dependencies'], {'app_assets': dependency});
    }
    pubspecFile.writeAsStringSync(editor.toString());
    CliLogger.success('Added app_assets to the root pubspec.yaml');
  }
}
