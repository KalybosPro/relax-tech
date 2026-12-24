// ignore_for_file: avoid_print

import 'cli_colors.dart';
import 'core.dart';

/// Handles YAML file operations
///
/// Manages pubspec.yaml files for both the env package and root Flutter project,
/// ensuring proper dependency management and configuration updates.
class YamlManager {
  /// What the env package needs in `dependencies`.
  static const Map<String, Object> _dependencies = {'envied': '^1.3.8'};

  /// What the env package needs in `dev_dependencies`.
  static const Map<String, Object> _devDependencies = {
    'build_runner': '^2.15.1',
    'envied_generator': '^1.3.8',
    'flutter_test': {'sdk': 'flutter'},
    'flutter_lints': '^6.0.0',
  };

  /// Creates the env package's pubspec.yaml, or adds what the package needs
  /// to an existing one.
  ///
  /// An existing pubspec keeps its name, its other dependencies and any
  /// constraint the user already set for envied or its tools. [path] is
  /// the package directory; nothing is run there (`build` runs
  /// `pub get` and `build_runner` itself, in that order).
  static Future<void> updatePubspecYaml(File pubspecFile, String path) async {
    if (pubspecFile.existsSync()) {
      _updateExistingPubspec(pubspecFile);
    } else {
      _createNewPubspec(pubspecFile);
    }
  }

  static void _updateExistingPubspec(File pubspecFile) {
    final content = pubspecFile.readAsStringSync();
    final editor = YamlEditor(content);

    try {
      editor
        ..update(['description'], EnvConfig.defaultDescription)
        ..update(['version'], EnvConfig.defaultVersion)
        ..update(['publish_to'], 'none');
      _addMissing(editor, 'dependencies', _dependencies);
      _addMissing(editor, 'dev_dependencies', _devDependencies);
    } on Exception catch (e) {
      throw FileSystemException(
        TextTemplates.pubspecUpdateFailed.replaceAll('{error}', e.toString()),
        pubspecFile.path,
      );
    }

    pubspecFile.writeAsStringSync(editor.toString());
    CliLogger.success(TextTemplates.pubspecUpdated);
  }

  /// Adds each entry of [wanted] that the [section] map lacks.
  static void _addMissing(
    YamlEditor editor,
    String section,
    Map<String, Object> wanted,
  ) {
    final root = loadYaml(editor.toString());
    final existing = root is YamlMap ? root[section] : null;
    if (existing is! YamlMap) {
      editor.update([section], wanted);
      return;
    }
    for (final MapEntry(:key, :value) in wanted.entries) {
      if (!existing.containsKey(key)) {
        editor.update([section, key], value);
      }
    }
  }

  static void _createNewPubspec(File pubspecFile) {
    pubspecFile.writeAsStringSync('''
name: ${TextTemplates.packageName}
description: ${EnvConfig.defaultDescription}
version: ${EnvConfig.defaultVersion}
publish_to: none

environment:
  sdk: ${EnvConfig.defaultSdkVersion}
  flutter: "${EnvConfig.defaultFlutterVersion}"

dependencies:
  envied: ^1.3.8

dev_dependencies:
  build_runner: ^2.15.1
  envied_generator: ^1.3.8
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0

flutter:
  uses-material-design: true
''');
    CliLogger.success(TextTemplates.pubspecCreated);
  }

  /// Updates root pubspec.yaml with env package dependency
  ///
  /// The dependency points at [TextTemplates.packagePath]. Throws a
  /// [FileSystemException] when there is no pubspec at [rootPubspecPath].
  static void updateRootPubspecWithEnvPackage(String rootPubspecPath) {
    final file = File(rootPubspecPath);
    if (!file.existsSync()) {
      throw FileSystemException(
        TextTemplates.pubspecRootNotFound.replaceAll('{path}', rootPubspecPath),
        rootPubspecPath,
      );
    }

    final originalYaml = file.readAsStringSync();
    final doc = loadYaml(originalYaml);
    final editor = YamlEditor(originalYaml);
    final dependency = {'path': TextTemplates.packagePath};

    final dependencies = doc is YamlMap ? doc['dependencies'] : null;

    if (dependencies is! YamlMap) {
      editor.update(['dependencies'], {TextTemplates.packageName: dependency});
      file.writeAsStringSync(editor.toString());
      CliLogger.success(TextTemplates.pubspecDependencyAdded);
      return;
    }

    if (!dependencies.containsKey(TextTemplates.packageName)) {
      editor.update(['dependencies', TextTemplates.packageName], dependency);
      file.writeAsStringSync(editor.toString());
      CliLogger.success(TextTemplates.pubspecDependencyUpdated);
    } else {
      CliLogger.info(TextTemplates.pubspecDependencyExists);
    }
  }
}
