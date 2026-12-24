import 'package:args/command_runner.dart';

import '../../core/cli_colors.dart';
import '../../core/env_crypto.dart';

// ignore_for_file: avoid_print

/// Command for encrypting .env files
///
/// `env_builder encrypt [input] [output]`: input defaults to `.env`, output
/// to `<input>.encrypted`. Without `--password` the password is asked for,
/// twice, without being shown.
class EncryptCommand extends Command<int> {
  EncryptCommand() {
    argParser.addOption(
      'password',
      abbr: 'p',
      help:
          'Secret key for encryption (asked for when omitted, which keeps '
          'it out of your shell history)',
    );
  }
  @override
  String get description => 'Encrypt .env files';

  @override
  String get name => 'encrypt';

  @override
  String get invocation =>
      'env_builder encrypt [--password=<key>] [input] [output]';

  @override
  Future<int> run() async {
    final input = argResults!.rest.isNotEmpty ? argResults!.rest[0] : '.env';
    final output = argResults!.rest.length > 1
        ? argResults!.rest[1]
        : '$input.encrypted';

    var password = argResults!['password'] as String?;
    if (password == null) {
      password = EnvCrypto.askPassword('Enter the secret key: ');
      if (!EnvCrypto.isValidPassword(password)) {
        return 1;
      }
      if (EnvCrypto.askPassword('Enter it again: ') != password) {
        CliLogger.error('The two keys differ; nothing was encrypted.');
        return 1;
      }
    }

    if (!await EnvCrypto.encryptFile(input, output, password)) {
      CliLogger.error('Encryption failed');
      return 1;
    }
    CliLogger.success('Encryption completed successfully');
    return 0;
  }
}
