import 'package:path/path.dart' as p;

import '../env_flavor.dart' show NamesInGeneratedCode;
import 'models/models.dart';

/// The names one asset gets in the generated code.
class NamedAsset {
  /// Creates the names of [file].
  const NamedAsset({
    required this.file,
    required this.path,
    required this.group,
    required this.groupField,
    required this.getter,
    required this.constant,
  });

  /// The scanned file.
  final AssetFile file;

  /// Its path from the project root, with `/` on every platform, e.g.
  /// `assets/images/logo.png`.
  final String path;

  /// The class of its group, e.g. `$AssetsImagesGen` for `assets/images/`.
  final String group;

  /// The `Assets` field of its group, e.g. `images`.
  final String groupField;

  /// Its getter in the group class, e.g. `logo`, or `logoPng` when a
  /// `logo.svg` sits next to it.
  final String getter;

  /// Its top-level value in `assets.g.dart`, e.g. `assetImagesLogoPng`;
  /// unique across all assets.
  final String constant;
}

/// Gives every asset of a scan its names, the same way for `assets.g.dart`
/// and `assets.gen.dart`.
///
/// Assets are sorted by path, so the generated files only change when the
/// assets do. The group is the first folder under `assets/` (`misc` for
/// files directly in it); the getter comes from the path inside the group,
/// and gets the extension added when two files would otherwise share it.
abstract final class AssetNaming {
  /// Names [assets], found under [assetsDir].
  static List<NamedAsset> name(List<AssetFile> assets, String assetsDir) {
    final entries = [
      for (final asset in assets)
        (
          asset: asset,
          relative: p.split(p.relative(asset.path, from: assetsDir)),
        ),
    ]..sort((a, b) => a.relative.join('/').compareTo(b.relative.join('/')));

    // Getters: unique within each group. A getter is named after the file
    // alone, as before 2.1.0; only names that would clash get the
    // sub-folders, then the extension, added.
    final byGroup = <String, List<String>>{};
    final relativeOf = <String, List<String>>{};
    for (final entry in entries) {
      final key = entry.relative.join('/');
      final group = entry.relative.length > 1 ? entry.relative.first : 'misc';
      byGroup.putIfAbsent(group, () => []).add(key);
      relativeOf[key] = entry.relative.length > 1
          ? entry.relative.sublist(1)
          : entry.relative;
    }

    String level(String key, int level) {
      final inGroup = relativeOf[key]!;
      final base = p.basenameWithoutExtension(inGroup.last);
      final folders = inGroup.sublist(0, inGroup.length - 1);
      return switch (level) {
        0 => _legacy(base) ?? _camel([base]),
        1 => _camel([...folders, base]),
        _ => _camel([...folders, base, p.extension(key).replaceFirst('.', '')]),
      };
    }

    final getters = <String, String>{};
    for (final keys in byGroup.values) {
      final levels = {for (final key in keys) key: 0};
      for (var round = 0; round < 2; round++) {
        final counts = <String, int>{};
        for (final key in keys) {
          final name = level(key, levels[key]!);
          counts[name] = (counts[name] ?? 0) + 1;
        }
        for (final key in keys) {
          if (counts[level(key, levels[key]!)]! > 1) {
            levels[key] = levels[key]! + 1;
          }
        }
      }
      final taken = <String>{};
      for (final key in keys) {
        getters[key] = _unique(
          _usable(level(key, levels[key]!), const {'values'}),
          taken,
        );
      }
    }

    // Groups: `$AssetsAppIconsGen`, reached as `Assets.appicons` (the
    // lowercase field name of versions before 2.1.0).
    final groupClasses = <String, String>{};
    final groupFields = <String, String>{};
    final takenFields = <String>{};
    for (final group in byGroup.keys) {
      final legacy = _legacy(group);
      final pascal = _upperFirst(legacy ?? _camel([group]));
      final field = _unique(
        _usable(pascal.toLowerCase(), const {}),
        takenFields,
      );
      groupFields[group] = field;
      groupClasses[group] = field == pascal.toLowerCase()
          ? '\$Assets${pascal}Gen'
          : '\$Assets${_upperFirst(field)}Gen';
    }

    // Top-level constants: unique across everything.
    final takenConstants = <String>{};
    return [
      for (final entry in entries)
        () {
          final key = entry.relative.join('/');
          final group = entry.relative.length > 1
              ? entry.relative.first
              : 'misc';
          final field = groupFields[group]!;
          return NamedAsset(
            file: entry.asset,
            path: 'assets/$key',
            group: groupClasses[group]!,
            groupField: field,
            getter: getters[key]!,
            constant: _unique(
              'asset${_upperFirst(_camel([key.replaceAll('.', '_')]))}',
              takenConstants,
            ),
          );
        }(),
    ];
  }

  /// The name versions before 2.1.0 gave [name] (`home_Screen` →
  /// `homeScreen`, `homeScreen` → `homescreen`), or `null` when that is
  /// not a valid Dart identifier.
  static String? _legacy(String name) {
    final camel = name
        .split(RegExp(r'[\s_-]+'))
        .map(
          (part) => part.isEmpty
              ? ''
              : part[0].toUpperCase() + part.substring(1).toLowerCase(),
        )
        .join();
    if (camel.isEmpty) {
      return null;
    }
    final result = camel[0].toLowerCase() + camel.substring(1);
    return RegExp(r'^[a-z][A-Za-z0-9]*$').hasMatch(result) ? result : null;
  }

  /// `['my icons', 'home-2']` → `myIconsHome2`; starts with a letter.
  static String _camel(List<String> parts) {
    final words = parts
        .expand((part) => part.split(RegExp('[^A-Za-z0-9]+')))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) {
      return 'asset';
    }
    final camel =
        words.first[0].toLowerCase() +
        words.first.substring(1) +
        words.skip(1).map(_upperFirst).join();
    return RegExp(r'^\d').hasMatch(camel) ? 'a$camel' : camel;
  }

  static String _usable(String name, Set<String> alsoTaken) =>
      NamesInGeneratedCode.reservedWords.contains(name) ||
          alsoTaken.contains(name) ||
          _objectMembers.contains(name)
      ? '${name}Asset'
      : name;

  static const Set<String> _objectMembers = {
    'hashCode',
    'runtimeType',
    'noSuchMethod',
    'toString',
  };

  static String _unique(String name, Set<String> taken) {
    var candidate = name;
    for (var i = 2; !taken.add(candidate); i++) {
      candidate = '$name$i';
    }
    return candidate;
  }

  static String _upperFirst(String word) =>
      word.isEmpty ? word : word[0].toUpperCase() + word.substring(1);
}
