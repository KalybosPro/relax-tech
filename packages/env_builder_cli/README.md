# env_builder_cli

[![pub package](https://img.shields.io/pub/v/env_builder_cli.svg)](https://pub.dev/packages/env_builder_cli)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Dart SDK Version](https://img.shields.io/badge/Dart-3.8.1+-blue.svg)](https://dart.dev/)

A powerful Dart CLI tool that automates the creation and maintenance of environment packages for Flutter applications. Generate type-safe environment variable access from `.env` files with built-in encryption support, and encrypt/embed assets directly in your Dart code.

## Features

- 🚀 **Automated Environment Package Generation**: Automatically creates Flutter packages from `.env` files
- 🔐 **Built-in Encryption**: password-based encryption of `.env` files (PBKDF2-HMAC-SHA256 + AES-256-GCM)
- 📝 **Type-Safe Access**: Generates Dart classes using [Envied](https://pub.dev/packages/envied) for compile-time safety
- 🏗️ **Flutter Integration**: Seamlessly integrates with Flutter projects and handles pubspec dependencies
- 🔄 **Multi-Environment Support**: Handle development, staging, production, and custom environments
- 📂 **Git Integration**: Automatic `.gitignore` updates with appropriate environment file rules
- 🧪 **Testing Support**: Generates test files for environment variable validation
- 🎨 **Embedded Assets**: Embed images, videos, and SVGs in Dart code instead of the app bundle
- 🔒 **Obfuscated Assets**: XOR or AES with a generated key (the key ships with the app: this hides the files, it does not make them secret)

## Installation

### Global Installation

Install the CLI globally using pub:

```bash
dart pub global activate env_builder_cli
```

### Local Installation

Add to your `pubspec.yaml`:

```yaml
dev_dependencies:
  env_builder_cli: ^2.1.0
```

> **Note:** versions `1.2.0` → `1.3.1` cannot be installed this way — they required
> `analyzer ^12` (and therefore `meta ^1.18`), which conflicts with the `meta` the
> Flutter SDK pins. Use `1.4.0` or later, or install globally.
>
> **Upgrading from 1.x?** See the 2.0.0 entry of the
> [changelog](CHANGELOG.md): custom file names now get their own flavor, and
> `encrypt` writes a new file format (1.x files still decrypt).

## Usage

### Basic Usage

Navigate to your Flutter project root and run:

```bash
# Build with all .env* files found in current directory (.env.ci, .env.custom, .env.app, etc.)
env_builder build

# Build with specific environment files
env_builder build --env-file=.env.development,.env.production,.env.staging
```

This will:
1. Check the files: two files of the same flavor, or two keys that give the
   same Dart name, stop the build before anything is written
2. Create a `packages/env` directory
3. Copy your `.env` files to the env package
4. Generate Dart classes for type-safe access
5. Update dependencies in `pubspec.yaml` files
6. Run `flutter pub get` and `build_runner` automatically

Without `--env-file`, the files picked are `.env` and every `.env.<name>`;
`.envrc`, `.env.example`, `.env.sample`, `.env.template` and the
`*.encrypted` / `*.decrypted` files written by `encrypt` and `decrypt` are
left out.

### Flavors

Each file becomes one flavor, named after the words of its file name:

| File | Flavor (`AppFlavor.…()`) | Generated class | Generated file |
|------|--------------------------|-----------------|----------------|
| `.env.development`, `.env.dev` | `development` | `EnvDev` | `env.dev.dart` |
| `.env.production`, `.env.prod` | `production` | `EnvProd` | `env.prod.dart` |
| `.env.staging`, `.env.stg`, `.env.stage` | `staging` | `EnvStg` | `env.stg.dart` |
| `.env` | `production` | `EnvProd` | `env.prod.dart` |
| `.env.ci` | `ci` | `EnvCi` | `env.ci.dart` |
| `.env.qa-eu` | `qaEu` | `EnvQaEu` | `env.qa_eu.dart` |

Known words match whole words only: `.env.preproduction` is its own
`preproduction` flavor. `.env` and `.env.production` are the same flavor, so
pass only one of them.

`Env` has one value per key found in **any** file. When a flavor's file lacks
a key, the build warns, and reading that key in that flavor throws an
`UnsupportedError` naming the file.

Keys become camelCase Dart names (`API_KEY` → `apiKey`); a name Dart reserves
or `Env` already uses gets a `Value` suffix (`CLASS` → `classValue`,
`NAME` → `nameValue`).

Files are read with the same rules as envied, which reads the values the app
gets: `export KEY=value` is allowed, an unquoted `#` starts a comment, quotes
are removed, `\n` and `\"` are unescaped inside double quotes, `$OTHER_KEY`
is replaced by an earlier value, the first of two identical keys wins, and a
value cannot span several lines.

### Commands

#### Build Command

Generates environment packages from `.env` files:

```bash

# Build with specific environment files
env_builder build --env-file=.env.development,.env.production,.env.staging

# Build with custom output directory (default: env)
env_builder build --output-dir=custom_env --env-file=.env

# Skip encryption of sensitive variables
env_builder build --no-encrypt --env-file=.env

# Show detailed output during build process
env_builder build --verbose --env-file=.env

```

**Planned Features:**
- **Complex Data Types Support**: Handle JSON-like strings (e.g., `APP_CONFIG={"theme":"dark","features":["chat","notifications"]}`)
- `--config-env-file`: Specify a default configuration file for environment-specific settings

#### Encrypt Command

Encrypt sensitive environment files:

```bash
env_builder encrypt .env                       # asks for the key twice, writes .env.encrypted
env_builder encrypt .env.production prod.enc   # custom output
env_builder encrypt --password=yourSecretKey .env  # non-interactive (CI)
```

Leave `--password` out where you can: the key is then asked for without being
shown and stays out of your shell history. Keys need at least 8 characters.

The key is derived with PBKDF2-HMAC-SHA256 (600 000 rounds, random salt) and
the file is encrypted with AES-256-GCM, so a wrong key or a modified file is
reported instead of producing garbage. Deriving the key takes a few seconds
on purpose.

#### Decrypt Command

Decrypt previously encrypted environment files:

```bash
env_builder decrypt .env.encrypted             # asks for the key, writes .env.decrypted
env_builder decrypt .env.production.encrypted .env.production
```

Files encrypted by 1.x still decrypt. Both commands exit with `1` when they
fail.

#### APK Build Command

Build Flutter APK with release obfuscation:

```bash
env_builder apk

# Build with custom target
env_builder apk --target=lib/main_development.dart
```

#### AAB Build Command

Build Flutter AAB (Android App Bundle) with release obfuscation:

```bash
env_builder aab

# Build with custom target
env_builder aab --target=lib/main_production.dart
```

#### Assets Command

Embed the files under `assets/` in Dart code, obfuscated, instead of shipping
them as plain files in the app bundle:

```bash
# XOR obfuscation (default, fast)
env_builder assets

# AES instead
env_builder assets --encrypt=aes

# Embed the files exactly as they are
env_builder assets --no-compress

# Show detailed output during generation
env_builder assets --verbose
```

This writes the `packages/app_assets` package, adds it to your pubspec and
runs `flutter pub get`:
- `lib/assets.g.dart`: the obfuscated data, one value per file, decrypted
  the first time it is used and kept afterwards;
- `lib/assets.gen.dart`: the typed API (`Assets.<folder>.<file>`);
- `pubspec.yaml`: only the packages your assets need (`flutter_svg` for SVGs,
  `video_player` and `path_provider` for videos, `encrypt` for AES).

Your original files are not copied anywhere. Older versions copied them,
in the clear, to `packages/app_assets/assets/`; the command warns when that
folder is still there, and it can be deleted.

**Compression** (on by default) is lossless: a PNG is re-encoded and kept
only when that makes it smaller (animated PNGs are left alone), and SVGs lose
their comments and the whitespace between tags (not inside `<text>`). JPEG,
GIF and WebP files are embedded as they are, since re-encoding would lower
their quality.

**Security**: the key is in the generated code, next to the data. Anyone with
the app binary can recover the assets; the command only keeps them from being
copied straight out of the app bundle. Large files make the build slower and
stay in memory once read; the command warns above 5 MB.

**Supported Asset Types:**
- **Images**: PNG, JPG, JPEG, GIF, WebP
- **Videos**: MP4, WebM, MOV, AVI, MKV
- **SVGs**: SVG files (UTF-8, UTF-16 or Latin-1)

#### Version Command

Displays version information:

```bash
env_builder version
# or
env_builder --version
```

**Aliases:**
- `--version`, `-v`

**Displays:**
- CLI version (from pubspec.yaml)
- Dart SDK version
- Tool description
- Homepage URL

### Environment File Format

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

### Generated Code

The tool generates type-safe Dart classes:

```dart
// packages/env/lib/src/env.dev.dart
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

Every value is an obfuscated `String`. `enums.dart` declares `Env` (one value
per key) and `config/app_flavor.dart` declares `Flavor` and `AppFlavor`, which
picks the right class for the flavor:

```dart
final flavor = AppFlavor.development();
final baseUrl = flavor.getEnv(Env.baseUrl);
```

### Flutter Integration

In your Flutter app, use the generated environments:

```dart
import 'package:env/env.dart';

// Access environment variables
final appFlavor = AppFlavor.production();

class ApiService {
    final appBaseUrl = appFlavor.getEnv(Env.baseUrl);
    final apikey = appFlavor.getEnv(Env.apiKey);
}
```

### Asset Integration

After running `env_builder assets`:

```dart
import 'package:app_assets/app_assets.dart';
import 'package:video_player/video_player.dart';

class MyWidget extends StatelessWidget {
  const MyWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // assets/images/logo.png
        Assets.images.logo.image(width: 120),

        // assets/images/icon.svg
        Assets.images.icon.svg(width: 24),

        // An SVG as an ImageProvider
        Container(
          decoration: BoxDecoration(
            image: DecorationImage(image: Assets.images.icon.provider),
          ),
        ),
      ],
    );
  }
}

// assets/videos/intro.mp4: an initialized controller, to dispose of when done
final controller = await Assets.videos.intro.controller();
final player = VideoPlayer(controller);
```

Each folder directly under `assets/` is a group (`Assets.images`,
`Assets.videos`); files directly in `assets/` are in `Assets.misc`. A file is
named after its file name (`home_screen.png` → `homeScreen`); when two files
of a group would share a name, the sub-folder and then the extension are added
(`logo.png` and `logo.svg` → `logoPng` and `logoSvg`).

Every asset also exposes `bytes` (images, videos) or `svgString` (SVGs) and
its original `path`.

### Security Best Practices

1. **Never commit .env files** - Add them to `.gitignore`
2. **Use encryption** for sensitive production variables
3. **Store secrets securely** in your CI/CD platform
4. **Use different keys** for different environments
5. **Rotate secrets** regularly
6. **Obfuscated is not secret**: the values built into your app are obfuscated,
   not encrypted; anyone holding the app binary can recover them. Keep real
   secrets (private API keys, database passwords) on a server, not in `.env`
   files the app is built with.

## Examples

Check the [`example/`](https://github.com/KalybosPro/env_builder_cli/tree/main/example) directory for a complete working example.

To run the example:

```bash
cd example
flutter pub get
# The .env file already exists
env_builder build
flutter run
```

## Future Optimizations and Recommendations

The following improvements are prioritized by potential performance impact and user benefit:

### 🚀 High Impact (Recommended for Next Release)

1. **Memory Optimization for Large Files**
   - Implement streaming I/O for large asset files (>100MB)
   - Add memory usage monitoring and limits
   - Potential: 50-70% memory reduction for large projects

2. **Advanced Compression Algorithms**
   - Add Brotli/LZ4 compression options for assets
   - Implement adaptive compression based on file type
   - Potential: 20-40% smaller encrypted assets

3. **Parallel Asset Processing Optimization**
   - Implement worker pools for CPU-intensive operations
   - Add progress indicators for long-running operations
   - Potential: 30-50% faster builds on multi-core systems

### 🔧 Medium Impact (Future Releases)

4. **Enhanced Caching System**
   - Add persistent cross-session caching
   - Implement smart invalidation based on file content hashes
   - Potential: 40-60% faster incremental builds

5. **Plugin Architecture**
   - Allow custom encryption/compression plugins
   - Support for third-party asset processors
   - Potential: Extensibility for enterprise use cases

6. **Performance Profiling**
   - Add built-in benchmarking and profiling tools
   - Generate performance reports for optimization insights
   - Potential: Data-driven optimization decisions

### 🎯 Low Impact (Nice-to-Have)

7. **UI/UX Improvements**
   - Interactive CLI with progress bars and colors
   - Better error messages and suggestions
   - Potential: Improved developer experience

8. **Integration Enhancements**
   - Native VS Code extension
   - GitHub Actions integration
   - Potential: Streamlined CI/CD workflows

## Contributing

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

Made with ❤️ for the Flutter community
