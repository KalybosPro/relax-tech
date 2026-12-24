import 'package:path/path.dart' as p;

/// What one `.env` file becomes in the generated package.
///
/// Every generated name for a file comes from here, so the `Flavor` enum
/// value, the `env.<suffix>.dart` file, its `part` file and the `Env<Name>`
/// class always agree with one another.
///
/// The name is read from the file name's words (split on `.`, `-`, `_`):
///
/// | File                                 | [name]        | [suffix] | [className] |
/// |--------------------------------------|---------------|----------|-------------|
/// | `.env.development`, `.env.dev`       | `development` | `dev`    | `EnvDev`    |
/// | `.env.production`, `.env.prod`       | `production`  | `prod`   | `EnvProd`   |
/// | `.env.staging`, `.env.stg`, `.stage` | `staging`     | `stg`    | `EnvStg`    |
/// | `.env` (no flavor word)              | `production`  | `prod`   | `EnvProd`   |
/// | `.env.ci`                            | `ci`          | `ci`     | `EnvCi`     |
/// | `.env.qa-eu`                         | `qaEu`        | `qa_eu`  | `EnvQaEu`   |
///
/// A known word is matched as a whole word, so `.env.preproduction` is the
/// custom flavor `preproduction`, not `production`.
class EnvFlavor {
  const EnvFlavor._({
    required this.name,
    required this.suffix,
    required this.className,
  });

  /// Reads the flavor of the `.env` file at [fileName] (a name or a path).
  factory EnvFlavor.fromFileName(String fileName) {
    final words = p
        .basename(fileName)
        .toLowerCase()
        .split(RegExp(r'[._\-\s]+'))
        .where((word) => word.isNotEmpty && word != 'env')
        .toList();

    for (final word in words) {
      final known = _knownFlavors[word];
      if (known != null) {
        return known;
      }
    }

    if (words.isEmpty) {
      return _production;
    }

    final cleaned = words
        .map((word) => word.replaceAll(RegExp('[^a-z0-9]'), ''))
        .where((word) => word.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) {
      return _production;
    }

    var name =
        cleaned.first +
        cleaned
            .skip(1)
            .map((word) => word[0].toUpperCase() + word.substring(1))
            .join();
    if (RegExp(r'^\d').hasMatch(name)) {
      name = 'env$name';
    }
    if (_unusableNames.contains(name)) {
      name = '${name}Env';
    }

    return EnvFlavor._(
      name: name,
      suffix: cleaned.join('_'),
      className: 'Env${name[0].toUpperCase()}${name.substring(1)}',
    );
  }

  static const EnvFlavor _development = EnvFlavor._(
    name: 'development',
    suffix: 'dev',
    className: 'EnvDev',
  );
  static const EnvFlavor _production = EnvFlavor._(
    name: 'production',
    suffix: 'prod',
    className: 'EnvProd',
  );
  static const EnvFlavor _staging = EnvFlavor._(
    name: 'staging',
    suffix: 'stg',
    className: 'EnvStg',
  );

  static const Map<String, EnvFlavor> _knownFlavors = {
    'development': _development,
    'develop': _development,
    'dev': _development,
    'production': _production,
    'prod': _production,
    'staging': _staging,
    'stage': _staging,
    'stg': _staging,
  };

  /// Names that cannot be a `Flavor` enum value or an `AppFlavor` factory.
  static const Set<String> _unusableNames = {
    ...NamesInGeneratedCode.reservedWords,
    'values',
    'index',
    'hashCode',
    'runtimeType',
    'noSuchMethod',
    'toString',
  };

  /// The `Flavor` enum value and `AppFlavor` factory, e.g. `development`.
  final String name;

  /// The part of the generated file names, e.g. `dev` in `env.dev.dart`.
  final String suffix;

  /// The generated class holding this file's values, e.g. `EnvDev`.
  final String className;

  /// The generated Dart file, e.g. `env.dev.dart`.
  String get dartFileName => 'env.$suffix.dart';

  /// The file `build_runner` generates next to [dartFileName].
  String get partFileName => 'env.$suffix.g.dart';

  @override
  bool operator ==(Object other) =>
      other is EnvFlavor && other.name == name && other.suffix == suffix;

  @override
  int get hashCode => Object.hash(name, suffix);

  @override
  String toString() => 'EnvFlavor($name)';
}

/// Identifiers generated code must avoid.
abstract final class NamesInGeneratedCode {
  /// Dart reserved words and built-in identifiers that cannot name a field,
  /// an enum value or a constructor.
  static const Set<String> reservedWords = {
    'abstract',
    'as',
    'assert',
    'async',
    'await',
    'base',
    'break',
    'case',
    'catch',
    'class',
    'const',
    'continue',
    'covariant',
    'default',
    'deferred',
    'do',
    'dynamic',
    'else',
    'enum',
    'export',
    'extends',
    'extension',
    'external',
    'factory',
    'false',
    'final',
    'finally',
    'for',
    'Function',
    'get',
    'hide',
    'if',
    'implements',
    'import',
    'in',
    'interface',
    'is',
    'late',
    'library',
    'mixin',
    'new',
    'null',
    'of',
    'on',
    'operator',
    'part',
    'required',
    'rethrow',
    'return',
    'sealed',
    'set',
    'show',
    'static',
    'super',
    'switch',
    'sync',
    'this',
    'throw',
    'true',
    'try',
    'typedef',
    'var',
    'void',
    'when',
    'while',
    'with',
    'yield',
  };
}
