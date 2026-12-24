# Env Builder CLI - Comprehensive Documentation

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Installation](#installation)
4. [Quick Start](#quick-start)
5. [Commands](#commands)
    5.1. [Build Command](#build-command)
    5.2. [Encrypt Command](#encrypt-command)
    5.3. [Decrypt Command](#decrypt-command)
    5.4. [APK Build Command](#apk-build-command)
    5.5. [AAB Build Command](#aab-build-command)
    5.6. [Assets Command](#assets-command)
    5.7. [Version Command](#version-command)
6. [Configuration](#configuration)
7. [Generated Code Structure](#generated-code-structure)
8. [API Reference](#api-reference)
9. [Examples](#examples)
10. [Security](#security)
11. [Troubleshooting](#troubleshooting)
12. [Contributing](#contributing)
13. [License](#license)

## Overview

**Env Builder CLI** is a powerful Dart command-line tool that automates the creation and maintenance of environment packages for Flutter applications. It generates type-safe environment variable access from `.env` files with built-in encryption support, eliminating the need for manual environment configuration management.

### Key Features

- 🚀 **Automated Environment Package Generation**: Automatically creates Flutter packages from `.env` files
- 🔐 **Built-in Encryption**: AES encryption support for sensitive environment variables
- 📝 **Type-Safe Access**: Generates Dart classes using [Envied](https://pub.dev/packages/envied) for compile-time safety
- 🏗️ **Flutter Integration**: Seamlessly integrates with Flutter projects and handles pubspec dependencies
- 🔄 **Multi-Environment Support**: Handle development, staging, production, and custom environments
- 📂 **Git Integration**: Automatic `.gitignore` updates with appropriate environment file rules
- 🧪 **Testing Support**: Generates test files for environment variable validation
- ⚡ **Build Runner Integration**: Automatic code generation with build_runner

### What It Solves

Traditional Flutter environment management often involves:
- Manual creation of environment classes
- Error-prone string-based variable access
- Inconsistent environment handling across flavors
- Security risks with plaintext sensitive data

Env Builder CLI addresses these issues by:
- Generating compile-time safe environment access
- Providing consistent APIs across all environments
- Supporting encryption for sensitive variables
- Automating the entire setup process

## Architecture

### Core Components

The CLI is built around several key architectural components:

```
env_builder_cli/
├── bin/
│   └── env_builder_cli.dart          # CLI entry point
├── lib/
│   ├── src/
│   │   ├── env_builder.dart          # Main interface
│   │   ├── env_builder_cli.dart      # Concrete implementation
│   │   ├── bin/
│   │   │   ├── commands/             # CLI commands
│   │   │   │   ├── build_command.dart
│   │   │   │   ├── encrypt_command.dart
│   │   │   │   ├── decrypt_command.dart
│   │   │   │   └── version_command.dart
│   │   │   └── [supporting classes]
│   │   └── core/                     # Core functionality
│   │       ├── code_generator.dart   # Dart code generation
│   │       ├── env_file_parser.dart  # .env file parsing
│   │       ├── env_crypto.dart       # Encryption/decryption
│   │       ├── file_system_manager.dart # File operations
│   │       ├── naming_utils.dart     # Naming conventions
│   │       ├── process_runner.dart   # External process execution
│   │       ├── yaml_manager.dart     # YAML file management
│   │       └── text_templates.dart   # UI text templates
```

### Data Flow

1. **Input Processing**: CLI arguments are parsed and validated
2. **File Discovery**: Environment files are located and validated
3. **Code Generation**: Dart classes are generated from .env content
4. **Package Creation**: Flutter package structure is created
5. **Dependency Management**: pubspec.yaml files are updated
6. **Build Execution**: build_runner generates final code

### Dependencies

- **args**: Command-line argument parsing
- **cli_util**: CLI utilities
- **crypto**: Cryptographic functions
- **encrypt**: AES encryption/decryption
- **path**: Cross-platform path handling
- **universal_io**: Platform-agnostic I/O operations
- **yaml/yaml_edit**: YAML parsing and manipulation

## Installation

### Global Installation

Install the CLI globally using pub:

```bash
dart pub global activate env_builder_cli
```

Or using the executable name:

```bash
dart pub global activate env_builder
```

### Local Installation

Add to your `pubspec.yaml`:

```yaml
dev_dependencies:
  env_builder_cli: ^2.1.0
```

### Verification

Verify installation:

```bash
env_builder --version
# or
env_builder version
```

## Quick Start

### 1. Create Environment Files

Create `.env` files in your project root:

```bash
# .env.development
BASE_URL=https://dev-api.example.com
API_KEY=dev_key_123
DEBUG=true

# .env.production
BASE_URL=https://api.example.com
API_KEY=prod_key_456
DEBUG=false
```

### 2. Run Build Command

```bash
env_builder build --env-file=.env.development,.env.production,.env.staging
```

This creates:
- `packages/env/` directory with generated Flutter package
- Type-safe Dart classes for environment access
- Updated `pubspec.yaml` with env package dependency
- Automatic `flutter pub get` execution

### 3. Use in Your Flutter App

```dart
import 'package:env/env.dart';

void main() {
  final appFlavor = AppFlavor.production();
  final baseUrl = appFlavor.getEnv(Env.baseUrl);
  final apiKey = appFlavor.getEnv(Env.apiKey);
}
```

## Commands

### Build Command

Generates environment packages from `.env` files.

**Usage:**
```bash
env_builder build [options]
```

**Options:**
- `--env-file, -e`: Specify environment files (comma-separated)
- `--output-dir`: Custom output directory (default: `packages/env`)
- `--no-encrypt`: Skip encryption prompts
- `--verbose`: Detailed output

**Examples:**
```bash

# Build specific files
env_builder build --env-file=.env.dev,.env.prod

# Build with custom output
env_builder build --output-dir=custom_env
```

**What it does:**
1. Picks `.env` and every `.env.<name>` (not `.envrc`, `.env.example`,
   `.env.sample`, `.env.template` or `*.encrypted` / `*.decrypted`), or uses
   the specified files
2. Stops with a clear message when two files are the same flavor or two keys
   of a file give the same Dart name, before anything is written
3. Creates `packages/env/` directory structure
4. Copies environment files to the package
5. Generates Dart classes with Envied annotations
6. Updates pubspec.yaml files (an existing env package pubspec keeps its
   other dependencies)
7. Runs `flutter pub get`
8. Executes `build_runner build` for code generation
9. Prompts for encryption of the copies in the env package; they are removed
   only once every one of them is encrypted

### Encrypt Command

Encrypts environment files: PBKDF2-HMAC-SHA256 (600 000 rounds, random
salt) derives the key, AES-256-GCM encrypts and authenticates the content.

**Usage:**
```bash
env_builder encrypt [--password=<key>] [input] [output]
```

`input` defaults to `.env`, `output` to `<input>.encrypted`. Without
`--password` the key is asked for twice without being shown, which keeps it
out of your shell history. Keys need at least 8 characters.

**Example:**
```bash
env_builder encrypt .env.production
```

Creates `.env.production.encrypted` file. Exits with `1` when nothing was
written.

### Decrypt Command

Decrypts previously encrypted environment files.

**Usage:**
```bash
env_builder decrypt [--password=<key>] [input] [output]
```

`input` defaults to `.env.encrypted`, `output` to `.env.decrypted`. A wrong
key or a modified file is reported (exit code `1`) and nothing is written.
Files encrypted by 1.x still decrypt.

**Example:**
```bash
env_builder decrypt .env.production.encrypted .env.production
```

### APK Build Command

Build Flutter APK with release obfuscation and debug symbol generation.

**Usage:**
```bash
env_builder apk [options]
```

**Options:**
- `--target, -t`: Target main Dart file path (default: `lib/main.dart`)

**Examples:**
```bash
# Build APK with default settings
env_builder apk

# Build APK with custom target
env_builder apk --target=lib/main_production.dart
```

**What it does:**
1. Executes `flutter build apk` with release configuration
2. Applies obfuscation to protect code
3. Generates debug symbols for crash analysis
4. Stores symbols in `build/app/outputs/symbols/`

### AAB Build Command

Build Flutter AAB (Android App Bundle) with release obfuscation and debug symbol generation.

**Usage:**
```bash
env_builder aab [options]
```

**Options:**
- `--target, -t`: Target main Dart file path (default: `lib/main.dart`)

**Examples:**
```bash
# Build AAB with default settings
env_builder aab

# Build AAB with custom target
env_builder aab --target=lib/main_production.dart
```

**What it does:**
1. Executes `flutter build appbundle` with release configuration
2. Applies obfuscation to protect code
3. Generates debug symbols for crash analysis
4. Stores symbols in `build/app/outputs/symbols/`
5. Creates optimized AAB for Google Play distribution

### Assets Command

Embeds the files under `assets/` in Dart code, obfuscated, instead of shipping
them as plain files in the app bundle.

**Usage:**
```bash
env_builder assets [options]
```

**Options:**
- `--encrypt, -e`: Obfuscation method (`xor` or `aes`, default: `xor`)
- `--[no-]compress`: Lossless PNG re-encoding and SVG minification (default: on)
- `--verbose`: Detailed output during generation

**Examples:**
```bash
env_builder assets                  # XOR (default)
env_builder assets --encrypt=aes    # AES
env_builder assets --no-compress --verbose
```

**What it does:**
1. Scans the `assets/` directory for supported files (sorted by path, so the
   output only changes when the assets do)
2. Compresses losslessly (unless `--no-compress`): a PNG is re-encoded and
   kept only when smaller, animated PNGs are left alone; SVGs lose comments
   and the whitespace between tags (not inside `<text>`). JPEG, GIF and WebP
   files are embedded as they are
3. Obfuscates the data with one random key shared by all assets
4. Writes the `packages/app_assets` package:
   - `lib/assets.g.dart`: one value per file (base64 data, decrypted the first
     time it is used, then kept)
   - `lib/assets.gen.dart`: the typed API (`Assets.<folder>.<file>`)
   - `pubspec.yaml`: only the dependencies the assets need
5. Adds `app_assets` to the root `pubspec.yaml` and runs `flutter pub get`
   (in the project and in the package)

The original files are not copied. Versions before 2.1.0 copied them, in the
clear, to `packages/app_assets/assets/`; the command warns when that folder is
still there.

**Supported Asset Types:**
- **Images**: PNG, JPG, JPEG, GIF, WebP
- **Videos**: MP4, WebM, MOV, AVI, MKV
- **SVGs**: SVG files (UTF-8, UTF-16 or Latin-1)

**Obfuscation, not encryption:** XOR and AES both keep the key in the
generated code. They stop the files from being copied straight out of the app
bundle; anyone with the app binary can still recover them. XOR is faster; AES
adds the `encrypt` package.

**Generated API:**

```dart
Assets.images.logo                 // AssetGenImage: .image(), .provider(), .bytes
Assets.images.icon                 // SvgGenImage: .svg(), .provider, .svgString
Assets.videos.intro                // VideoGenImage: .controller(), .bytes
await Assets.videos.intro.controller()  // initialized VideoPlayerController
Assets.images.values               // every asset of the folder
```

Files directly in `assets/` are in `Assets.misc`. When two files of a folder
would share a getter (`logo.png` and `logo.svg`), the sub-folder and then the
extension are added (`logoPng`, `logoSvg`).

### Version Command

Displays version information.

**Usage:**
```bash
env_builder version
# or
env_builder --version
```

**Output:**
- CLI version
- Dart SDK version
- Tool description
- Repository URL

## Configuration

### Environment File Format

Environment files follow standard `.env` format:

```bash
# Comments start with #
KEY_NAME=value
QUOTED_VALUE="quoted value"
MULTILINE_VALUE="line one\nline two"
```

**Supported formats:**
- `KEY=value`
- `KEY="quoted value"`
- `KEY='single quoted'`
- `export KEY=value`
- Comments with `#` (an unquoted `#` ends the value)
- `\n` and `\"` inside double quotes, `$OTHER_KEY` / `${OTHER_KEY}` references
- Empty lines (ignored)

These are the rules envied applies when it reads the values, so the CLI and
the generated code always agree on the keys. A value cannot span several
lines, and the first of two identical keys wins.

### Naming Conventions

The tool uses specific naming conventions:

- **Environment files**: `.env.<flavor>` (e.g., `.env.development`)
- **Flavors**: `development` (`.env.development`, `.env.dev`), `production`
  (`.env.production`, `.env.prod`, `.env`), `staging` (`.env.staging`,
  `.env.stg`, `.env.stage`); any other name is its own flavor
  (`.env.ci` → `ci`, `.env.qa-eu` → `qaEu`)
- **Generated classes**: `EnvDev`, `EnvProd`, `EnvStg`, or `Env<Name>` for
  other flavors (e.g., `EnvCi`)
- **Dart files**: `env.<suffix>.dart` (e.g., `env.dev.dart`, `env.ci.dart`)
- **Variables**: `SCREAMING_SNAKE_CASE` → `camelCase`; reserved names get a
  `Value` suffix (`CLASS` → `classValue`)

### Project Structure

After running `env_builder build`:

```
your-flutter-project/
├── packages/
│   └── env/
│       ├── .env.development
│       ├── .env.production
│       ├── lib/
│       │   ├── env.dart (barrel export)
│       │   └── src/
│       │       ├── env.dev.dart
│       │       ├── env.prod.dart
│       │       ├── enums.dart (Env enum)
│       │       └── config/
│       │           └── app_flavor.dart
│       ├── pubspec.yaml
│       └── test/
│           └── env_test.dart
├── .env.development
├── .env.production
├── assets/
│   ├── images/
│   │   ├── logo.png
│   │   └── icon.svg
│   └── videos/
│       └── intro.mp4
├── packages/app_assets/ (after `env_builder assets`)
│   ├── lib/
│   │   ├── app_assets.dart (exports assets.gen.dart)
│   │   ├── assets.g.dart (obfuscated asset data)
│   │   └── assets.gen.dart (typed API)
│   └── pubspec.yaml
├── pubspec.yaml (updated with env and app_assets dependencies)
└── .gitignore (updated with env rules)
```

## Generated Code Structure

### Environment Classes

Generated classes use the [Envied](https://pub.dev/packages/envied) package for compile-time code generation:

```dart
// lib/src/env.dev.dart
import 'package:envied/envied.dart';

part 'env.dev.g.dart';

@Envied(path: '.env.development', obfuscate: true)
abstract class EnvDev {
  /// The value for Base Url.
  @EnviedField(varName: 'BASE_URL', obfuscate: true)
  static final String baseUrl = _EnvDev.baseUrl;

  /// The value for Api Key.
  @EnviedField(varName: 'API_KEY', obfuscate: true)
  static final String apiKey = _EnvDev.apiKey;
}
```

### Enum Definitions

`Env` has one value for every key found in any of the files:

```dart
// lib/src/enums.dart
enum Env {
  baseUrl('BASE_URL'),
  apiKey('API_KEY');

  const Env(this.name);
  final String name;
}

typedef EnvValue = String Function(Env env);
```

### App Flavor Classes

```dart
// lib/src/config/app_flavor.dart
enum Flavor { development, production }

class AppFlavor extends AppEnv {
  factory AppFlavor.development() => const AppFlavor._(flavor: Flavor.development);
  factory AppFlavor.production() => const AppFlavor._(flavor: Flavor.production);

  const AppFlavor._({required this.flavor});
  final Flavor flavor;

  @override
  String getEnv(Env env) => switch(env){
    Env.baseUrl => switch (flavor) {
      Flavor.development => EnvDev.baseUrl,
      Flavor.production => EnvProd.baseUrl,
    },
    // A key that .env.production lacks:
    Env.debugToken => switch (flavor) {
      Flavor.development => EnvDev.debugToken,
      Flavor.production => throw UnsupportedError(
        'DEBUG_TOKEN is not set in .env.production',
      ),
    },
  };
}
```

## API Reference

### EnvBuilder Interface

Abstract interface defining the contract for environment building:

```dart
abstract class EnvBuilder {
  // Naming utilities
  String generateEnvClassName(String envFileName);
  String generateEnvDartFileName(String envFileName);
  String envDartFileSuffix(String fileName);
  String toCamelCase(String input);
  String capitalizeFirst(String input);
  String getFlavor(String fileName);

  // Code generation
  String generateEnvClassContent(String envFileName, String envClassName, File envFile);
  String generateEnumClassContent(File file);
  String generateAppFlavorContent(List<String> paths);
  String fileExporter(String suffix);

  // File operations
  Map<String, String> parseEnvFile(File file);
  Future<void> createGitignoreWithEnvEntries({String path, bool includeFlutterDefaults, bool keepExample});
  void writeEnvTestFile(String path);

  // Package management
  Future<void> updatePubspecYaml(File pubspecFile, String path);
  void updateRootPubspecWithEnvPackage(String rootPubspecPath);

  // Process execution
  Future<ProcessResult> flutterCommand(List<String> arguments, {String? path, String engine});

  // UI
  void printUsage();
}
```

### EnvBuilderCli Implementation

Concrete implementation of `EnvBuilder` with full functionality.

### Core Classes

#### CodeGenerator
Handles all Dart code generation:
- Environment classes with Envied annotations
- Enum definitions
- App flavor classes
- Test file templates

#### EnvFileParser
Parses `.env` files according to standard format:
- Ignores comments and empty lines
- Handles quoted values
- Supports various quote types

#### EnvCrypto
Manages encryption/decryption operations:
- PBKDF2-HMAC-SHA256 key derivation (600 000 rounds, random salt)
- AES-256-GCM encryption, which detects a wrong key or a modified file
- Reading of the 1.x format
- `Future<bool>` results: `true` once the output is written

#### FileSystemManager
Handles file system operations:
- Directory creation
- File copying
- Gitignore management

#### NamingUtils
Provides naming convention utilities:
- CamelCase conversion
- Class name generation
- File suffix extraction

#### ProcessRunner
Executes external processes:
- Flutter commands
- Dart commands
- Build runner execution

#### YamlManager
Manages YAML file operations:
- pubspec.yaml updates
- Dependency management
- Package configuration

## Examples

### Basic Usage

```dart
import 'package:env/env.dart';

class ApiService {
  final appFlavor = AppFlavor.production();

  Future<void> login(String username, String password) async {
    final baseUrl = appFlavor.getEnv(Env.baseUrl);
    final apiKey = appFlavor.getEnv(Env.apiKey);

    final response = await http.post(
      Uri.parse('$baseUrl${appFlavor.getEnv(Env.loginUrl)}'),
      headers: {'Authorization': 'Bearer $apiKey'},
      body: {'username': username, 'password': password},
    );
  }
}
```

### Flavor-Specific Configuration

```dart
void main() {
  // Determine flavor at runtime
  const flavor = String.fromEnvironment('FLAVOR');

  late final AppFlavor appFlavor;
  switch (flavor) {
    case 'development':
      appFlavor = AppFlavor.development();
      break;
    case 'production':
      appFlavor = AppFlavor.production();
      break;
    default:
      appFlavor = AppFlavor.development();
  }

  runApp(MyApp(appFlavor: appFlavor));
}
```

### Using EnvValue Type

```dart
class UserService {
  UserService(this.env);

  final EnvValue env;

  Future<User> createUser(String name, String email) async {
    final url = '${env(Env.baseUrl)}${env(Env.createUserUrl)}';
    final apiKey = env(Env.apiKey);

    // Make API call...
  }
}

// Usage
final userService = UserService(AppFlavor.production().getEnv);
```

### Testing

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:env/env.dart';

void main() {
  group('Environment Configuration', () {
    test('should load production environment', () {
      final appFlavor = AppFlavor.production();
      final baseUrl = appFlavor.getEnv(Env.baseUrl);

      expect(baseUrl, isNotEmpty);
      expect(baseUrl, startsWith('https://'));
    });

    test('should have different values for different flavors', () {
      final devFlavor = AppFlavor.development();
      final prodFlavor = AppFlavor.production();

      expect(
        devFlavor.getEnv(Env.baseUrl),
        isNot(equals(prodFlavor.getEnv(Env.baseUrl))),
      );
    });
  });
}
```

### Using Encrypted Assets

After running `env_builder assets`:

```dart
import 'package:app_assets/app_assets.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  VideoPlayerController? _video;

  @override
  void initState() {
    super.initState();
    Assets.videos.intro.controller().then((c) => setState(() => _video = c));
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Assets.images.logo.image(width: 120),
          Assets.images.icon.svg(width: 24),
          if (_video != null)
            AspectRatio(
              aspectRatio: _video!.value.aspectRatio,
              child: VideoPlayer(_video!),
            ),
          // The raw bytes, for anything else
          Text('${Assets.images.logo.bytes.length} bytes'),
        ],
      ),
    );
  }
}
```

On mobile and desktop a video is written once to the temporary directory and
played from there; on the web it is played from a `data:` URI.

## Security

### Best Practices

1. **Never commit .env files**
   ```bash
   # .gitignore
   .env*
   !.env.example
   ```

2. **Use encryption for production secrets**
   ```bash
   env_builder build  # Follow encryption prompts
   ```

3. **Store encryption keys securely**
   - Use environment variables for keys
   - Store keys in secure credential managers
   - Rotate keys regularly

4. **Use different keys per environment**
   ```bash
   # Different keys for dev/staging/prod
   DEV_ENCRYPTION_KEY=dev_key_123
   PROD_ENCRYPTION_KEY=prod_key_456
   ```

### Encryption Flow

1. `build` asks whether to encrypt the `.env` copies in the env package
2. If yes, it asks for the key twice (at least 8 characters)
3. Every copy is encrypted to `<file>.encrypted` (PBKDF2-HMAC-SHA256 +
   AES-256-GCM); the plain copies are deleted only once all of them are
   encrypted
4. The generated code does not change: envied already read the values when
   `build_runner` ran

### Security Features

- **Obfuscation**: Envied obfuscates the values compiled into the app; they
  are not encrypted, and anyone with the binary can recover them, so keep
  real secrets on a server
- **Encryption**: authenticated AES-256-GCM for `.env` files at rest
- **Access Control**: Compile-time safe access prevents typos
- **Git Integration**: Automatic .gitignore updates

## Troubleshooting

### Common Issues

#### "No .env* files found"
**Problem**: No environment files in current directory
**Solution**:
```bash
# Check current directory
ls -la | grep .env

# Specify files explicitly
env_builder build --env-file=.env.development,.env.production
```

#### "build_runner build failed"
**Problem**: Code generation failed
**Solution**:
```bash
# Clean and rebuild
cd packages/env
flutter clean
flutter pub get
dart run build_runner clean
dart run build_runner build
```

#### "Target of URI doesn't exist: 'package:env/env.dart'"
**Problem**: Package not properly imported
**Solution**:
```bash
# Ensure pubspec.yaml includes env dependency
flutter pub get

# Check packages/env exists and is properly structured
ls -la packages/env
```

#### "Encryption password mismatch"
**Problem**: Wrong password used for decryption
**Solution**:
- Verify password is correct
- Check for typos in password entry
- Ensure same password used for encrypt/decrypt operations

### Debug Mode

Enable verbose output for troubleshooting:

```bash
env_builder build --verbose
```

### Manual Cleanup

If build fails, clean up manually:

```bash
# Remove generated package
rm -rf packages/env

# Reset pubspec.yaml
git checkout pubspec.yaml

# Clean build artifacts
flutter clean
flutter pub get
```

### Version Compatibility

Ensure compatible versions:
- Dart SDK: ^3.8.1
- Flutter: Compatible with your project
- Envied: Latest version (managed by tool)

## Contributing

### Development Setup

1. **Clone the repository**
   ```bash
   git clone https://github.com/KalybosPro/env_builder_cli.git
   cd env_builder_cli
   ```

2. **Install dependencies**
   ```bash
   dart pub get
   ```

3. **Run tests**
   ```bash
   dart test
   ```

4. **Run example**
   ```bash
   cd example
   flutter pub get
   dart run ../bin/env_builder_cli.dart build --env-file=.env.ci
   flutter run
   ```

### Code Structure

- **bin/**: CLI entry points
- **lib/src/bin/**: Command implementations and supporting logic
- **lib/src/core/**: Core business logic
- **test/**: Unit tests
- **example/**: Usage examples

### Testing

Run the full test suite:

```bash
dart test
```

Run tests with coverage:

```bash
dart test --coverage=coverage
dart run coverage:format_coverage --lcov --in=coverage --out=coverage/lcov.info
```

### Code Style

Follow Dart style guidelines:

```bash
# Format code
dart format .

# Analyze code
dart analyze

# Run lints
dart run custom_lint
```

### Pull Request Process

1. Create a feature branch
2. Write tests for new functionality
3. Ensure all tests pass
4. Update documentation if needed
5. Submit PR with clear description

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

**Made with ❤️ for the Flutter community**

For more information, visit the [GitHub repository](https://github.com/KalybosPro/env_builder_cli).
