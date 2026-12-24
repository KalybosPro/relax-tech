// ignore_for_file: avoid_print

import 'core.dart';

/// Utility class for string manipulation and naming conventions
///
/// Provides static methods for converting between different naming
/// conventions commonly used in development (snake_case, camelCase, etc.)
/// and generating environment-specific identifiers.
class NamingUtils {
  /// Capitalizes the first letter of a string and lowercases the rest.
  ///
  /// Example: "HELLO" -> "Hello"
  static String capitalizeFirst(String input) {
    if (input.isEmpty) {
      return input;
    }
    return input[0].toUpperCase() + input.substring(1).toLowerCase();
  }

  /// Converts a string to a valid Dart camelCase identifier.
  ///
  /// Replaces invalid characters with underscores, ensures it starts with a letter or underscore,
  /// and converts to camelCase.
  ///
  /// Example: "some_key-name" -> "someKeyName", "1key" -> "_1key"
  static String toCamelCase(String input) {
    // Replace invalid characters with underscores
    final sanitized = input.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');

    // Convert to camelCase
    final parts = sanitized
        .toLowerCase()
        .split('_')
        .where((part) => part.isNotEmpty);
    final camel = parts.isEmpty
        ? '_'
        : parts.first +
              parts
                  .skip(1)
                  .map(
                    (word) => word.isNotEmpty
                        ? word[0].toUpperCase() + word.substring(1)
                        : '',
                  )
                  .join();

    // If it starts with a digit, prefix with underscore
    return RegExp(r'^\d').hasMatch(camel) ? '_$camel' : camel;
  }

  /// Generates a readable comment from a key by converting it to title case.
  ///
  /// Example: "api_key" -> "The value for Api Key."
  static String generateCommentFromKey(String key) {
    final readable = key
        .toLowerCase()
        .replaceAll('_', ' ')
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1))
        .join(' ');
    return 'The value for $readable.';
  }

  /// Members of the generated `Env` enum that a key must not shadow.
  static const Set<String> _enumMembers = {
    'name',
    'index',
    'values',
    'hashCode',
    'runtimeType',
    'noSuchMethod',
    'toString',
  };

  /// The generated field and enum value for an environment [key].
  ///
  /// Same as [toCamelCase], except that a name Dart reserves, or one the
  /// generated `Env` enum already uses, gets a `Value` suffix: `CLASS`
  /// becomes `classValue` and `NAME` becomes `nameValue`.
  static String toFieldName(String key) {
    final camel = toCamelCase(key);
    if (NamesInGeneratedCode.reservedWords.contains(camel) ||
        _enumMembers.contains(camel)) {
      return '${camel}Value';
    }
    return camel;
  }

  /// Gets the environment suffix for a given filename.
  ///
  /// Example: ".env.production" -> "prod", ".env.ci" -> "ci"
  static String getEnvironmentSuffix(String fileName) =>
      EnvFlavor.fromFileName(fileName).suffix;

  /// Gets the environment class name for a given filename.
  ///
  /// Example: ".env.development" -> "EnvDev", ".env.ci" -> "EnvCi"
  static String getEnvironmentClassName(String fileName) =>
      EnvFlavor.fromFileName(fileName).className;

  /// Gets the Dart file name for a given environment filename.
  ///
  /// Example: ".env.staging" -> "env.stg.dart"
  static String getEnvironmentDartFileName(String fileName) =>
      EnvFlavor.fromFileName(fileName).dartFileName;

  /// Gets the flavor name from a filename.
  ///
  /// Example: ".env.dev" -> "development", ".env.ci" -> "ci"
  static String getFlavor(String fileName) =>
      EnvFlavor.fromFileName(fileName).name;
}
