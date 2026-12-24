/// A problem with the user's `.env` files that stops the build.
///
/// The message says what is wrong and how to fix it; the CLI prints it as is.
class EnvBuildException implements Exception {
  /// Creates an exception carrying [message].
  const EnvBuildException(this.message);

  /// What is wrong, and how to fix it.
  final String message;

  @override
  String toString() => message;
}
