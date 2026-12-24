// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:pointycastle/export.dart' as pc;
import 'package:universal_io/io.dart';

import 'cli_colors.dart';

/// Handles encryption and decryption of environment files
///
/// Files are written in format version 2:
/// - the key is derived from the password with PBKDF2-HMAC-SHA256, a random
///   16-byte salt and [iterations] rounds (stored in the file);
/// - the content is encrypted with AES-256-GCM and a random 12-byte nonce,
///   so a wrong password or a modified file is detected instead of
///   producing garbage.
///
/// Files written by versions before 2.0.0 (format `1.0`: one SHA-256 of
/// password and salt, AES-CTR without authentication) can still be
/// decrypted.
///
/// Every operation returns `true` when it wrote its output, and `false`
/// after printing why it did not; nothing is thrown at the caller.
class EnvCrypto {
  /// Minimum password length for security
  static const int minPasswordLength = 8;

  /// PBKDF2 rounds used for new files: the OWASP recommendation for
  /// PBKDF2-HMAC-SHA256. Tests lower it to stay fast; a file keeps the count
  /// it was written with, so raising this never breaks older files.
  static int iterations = 600000;

  /// Highest round count accepted from a file, so a crafted file cannot
  /// keep the CLI busy for hours.
  static const int _maxIterations = 10000000;

  static const String _formatVersion = '2';
  static const String _legacyFormatVersion = '1.0';

  static final Random _random = Random.secure();

  /// Whether [password] is long enough; prints why not when it is not.
  static bool isValidPassword(String password) {
    if (password.length < minPasswordLength) {
      CliLogger.error(
        'Password must be at least $minPasswordLength characters long.',
      );
      return false;
    }
    return true;
  }

  /// Encrypts the file at [inputPath] into [outputPath].
  static Future<bool> encryptFile(
    String inputPath,
    String outputPath,
    String password,
  ) => encryptFiles({inputPath: outputPath}, password);

  /// Encrypts each key of [outputsByInput] into its value.
  ///
  /// The key is derived once for all files (PBKDF2 is slow on purpose);
  /// every file still gets its own nonce. Nothing is written unless every
  /// input can be read.
  static Future<bool> encryptFiles(
    Map<String, String> outputsByInput,
    String password,
  ) async {
    if (!isValidPassword(password)) {
      return false;
    }

    try {
      final plainTexts = <String, List<int>>{};
      for (final inputPath in outputsByInput.keys) {
        final inputFile = File(inputPath);
        if (!inputFile.existsSync()) {
          CliLogger.error('File "$inputPath" does not exist.');
          return false;
        }
        plainTexts[inputPath] = await inputFile.readAsBytes();
      }

      final salt = _randomBytes(16);
      final key = _deriveKey(password, salt, iterations);

      for (final MapEntry(key: inputPath, value: outputPath)
          in outputsByInput.entries) {
        final nonce = _randomBytes(12);
        final cipherText = _gcm(
          forEncryption: true,
          key: key,
          nonce: nonce,
          input: Uint8List.fromList(plainTexts[inputPath]!),
        );

        final data = {
          'version': _formatVersion,
          'kdf': 'pbkdf2-hmac-sha256',
          'iterations': iterations,
          'cipher': 'aes-256-gcm',
          'salt': base64.encode(salt),
          'iv': base64.encode(nonce),
          'data': base64.encode(cipherText),
        };
        await File(outputPath).writeAsString(json.encode(data));
        CliLogger.success('File successfully encrypted to: $outputPath');
      }
      return true;
    } on FileSystemException catch (e) {
      CliLogger.error('File system error: ${e.message} (path: ${e.path})');
      return false;
    }
  }

  /// Decrypts the file at [inputPath] into [outputPath].
  static Future<bool> decryptFile(
    String inputPath,
    String outputPath,
    String password,
  ) async {
    if (!isValidPassword(password)) {
      return false;
    }

    try {
      final inputFile = File(inputPath);
      if (!inputFile.existsSync()) {
        CliLogger.error('File "$inputPath" does not exist.');
        return false;
      }

      final encryptedText = await inputFile.readAsString();
      if (encryptedText.trim().isEmpty) {
        CliLogger.error('File "$inputPath" is empty, nothing to decrypt.');
        return false;
      }

      final decoded = json.decode(encryptedText);
      if (decoded is! Map<String, dynamic>) {
        CliLogger.error('Invalid encrypted file format.');
        return false;
      }

      final plainBytes = decoded['version'] == _formatVersion
          ? _decryptVersion2(decoded, password)
          : _decryptLegacy(decoded, password);
      if (plainBytes == null) {
        return false;
      }

      await File(outputPath).writeAsBytes(plainBytes);
      CliLogger.success('File successfully decrypted to: $outputPath');
      return true;
    } on FileSystemException catch (e) {
      CliLogger.error('File system error: ${e.message} (path: ${e.path})');
      return false;
    } on FormatException catch (e) {
      CliLogger.error('Invalid encrypted file format: ${e.message}');
      return false;
    }
  }

  static List<int>? _decryptVersion2(
    Map<String, dynamic> decoded,
    String password,
  ) {
    final salt = decoded['salt'];
    final nonce = decoded['iv'];
    final data = decoded['data'];
    final rounds = decoded['iterations'];
    if (salt is! String ||
        nonce is! String ||
        data is! String ||
        rounds is! int ||
        decoded['kdf'] != 'pbkdf2-hmac-sha256' ||
        decoded['cipher'] != 'aes-256-gcm') {
      CliLogger.error('Invalid encrypted file format.');
      return null;
    }
    if (rounds < 1 || rounds > _maxIterations) {
      CliLogger.error('Invalid encrypted file: $rounds PBKDF2 iterations.');
      return null;
    }

    final key = _deriveKey(password, base64.decode(salt), rounds);
    try {
      return _gcm(
        forEncryption: false,
        key: key,
        nonce: base64.decode(nonce),
        input: base64.decode(data),
      );
    } on pc.InvalidCipherTextException {
      CliLogger.error('Invalid password or corrupted file.');
      return null;
    }
  }

  /// Reads files written before 2.0.0 (format `1.0`).
  static List<int>? _decryptLegacy(
    Map<String, dynamic> decoded,
    String password,
  ) {
    final salt = decoded['salt'];
    final encoded = decoded['data'];
    final ivBase64 = decoded['iv'];
    if (salt is! String ||
        encoded is! String ||
        ivBase64 is! String ||
        (decoded['version'] != null &&
            decoded['version'] != _legacyFormatVersion)) {
      CliLogger.error('Invalid encrypted file format.');
      return null;
    }

    final keyHash = sha256.convert(utf8.encode(password + salt)).bytes;
    final encrypter = encrypt.Encrypter(
      encrypt.AES(encrypt.Key(Uint8List.fromList(keyHash))),
    );
    try {
      return utf8.encode(
        encrypter.decrypt64(encoded, iv: encrypt.IV.fromBase64(ivBase64)),
      );
    } on ArgumentError {
      CliLogger.error('Invalid password or corrupted file.');
      return null;
    } on FormatException {
      CliLogger.error('Invalid password or corrupted file.');
      return null;
    }
  }

  static Uint8List _deriveKey(String password, List<int> salt, int rounds) {
    final derivator = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA256Digest(), 64))
      ..init(pc.Pbkdf2Parameters(Uint8List.fromList(salt), rounds, 32));
    return derivator.process(Uint8List.fromList(utf8.encode(password)));
  }

  static Uint8List _gcm({
    required bool forEncryption,
    required Uint8List key,
    required List<int> nonce,
    required List<int> input,
  }) {
    final cipher = pc.GCMBlockCipher(pc.AESEngine())
      ..init(
        forEncryption,
        pc.AEADParameters(
          pc.KeyParameter(key),
          128,
          Uint8List.fromList(nonce),
          Uint8List(0),
        ),
      );
    return cipher.process(Uint8List.fromList(input));
  }

  static Uint8List _randomBytes(int length) => Uint8List.fromList(
    List<int>.generate(length, (_) => _random.nextInt(256)),
  );

  /// Reads a password from the terminal without showing it.
  ///
  /// Without a terminal (CI, piped input) the line is read as is.
  static String askPassword(String prompt) {
    stdout.write(prompt);
    final hide = stdin.hasTerminal;
    if (hide) {
      stdin.echoMode = false;
    }
    try {
      return stdin.readLineSync() ?? '';
    } finally {
      if (hide) {
        stdin.echoMode = true;
        stdout.writeln();
      }
    }
  }
}
