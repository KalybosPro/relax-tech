import 'package:args/command_runner.dart';

import '../../core/cli_colors.dart';
import '../../core/env_crypto.dart';

// ignore_for_file: avoid_print

/// Command for decrypting .env files
///
/// `env_builder decrypt [input] [output]`: input defaults to
/// `.env.encrypted`, output to `.env.decrypted`. Without `--password` the
/// password is asked for without being shown.
class DecryptCommand extends Command<int> {
  DecryptCommand() {
    argParser.addOption(
      'password',
      abbr: 'p',
      help:
          'Secret key for decryption (asked for when omitted, which keeps '
          'it out of your shell history)',
    );
  }
  @override
  String get description => 'Decrypt .env.encrypted files';

  @override
  String get name => 'decrypt';

  @override
  String get invocation =>
      'env_builder decrypt [--password=<key>] [input] [output]';

  @override
  Future<int> run() async {
    final input = argResults!.rest.isNotEmpty
        ? argResults!.rest[0]
        : '.env.encrypted';
    final output = argResults!.rest.length > 1
        ? argResults!.rest[1]
        : '.env.decrypted';
    final password =
        argResults!['password'] as String? ??
        EnvCrypto.askPassword('Enter the secret key: ');

    if (!await EnvCrypto.decryptFile(input, output, password)) {
      CliLogger.error('Decryption failed');
      return 1;
    }
    CliLogger.success('Decryption completed successfully');
    return 0;
  }
}
