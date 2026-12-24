## 2.0.0

Version majeure : le code généré change pour les fichiers aux noms personnalisés, et `encrypt` écrit un nouveau format. La commande `assets` n'est pas modifiée.

### ⚠️ Changements cassants
- **Saveurs personnalisées** : un fichier dont le nom ne contient ni `development`, ni `production`, ni `staging` n'est plus rangé d'office en `production`. `.env.ci` donne désormais `Flavor.ci`, `AppFlavor.ci()`, `EnvCi` et `env.ci.dart` ; `.env.qa-eu` donne `qaEu` / `EnvQaEu` / `env.qa_eu.dart`. Jusqu'ici, deux fichiers personnalisés (`.env.ci` et `.env.app`, ceux que la documentation citait) produisaient tous les deux `env.prod.dart`, et le second écrasait le premier sans prévenir.
- **Alias reconnus** : `.env.dev`, `.env.prod`, `.env.stg` et `.env.stage` sont maintenant reconnus comme `development`, `production` et `staging`. Avant, `.env.dev` et `.env.prod` tombaient tous deux en `production` et s'écrasaient, alors que la documentation montrait justement `--env-file=.env.dev,.env.prod`. Les mots sont comparés en entier : `.env.preproduction` n'est plus pris pour `production`.
- **Format de chiffrement v2** : `encrypt` et le chiffrement proposé par `build` dérivent la clé avec PBKDF2-HMAC-SHA256 (600 000 itérations, sel aléatoire) et chiffrent en AES-256-GCM, qui authentifie le contenu : une mauvaise clé ou un fichier modifié est signalé au lieu de produire n'importe quoi. Les fichiers écrits par la 1.x (un seul SHA-256, AES-CTR non authentifié) se déchiffrent toujours ; la 1.x ne lit pas les fichiers v2.
- **`EnvBuilder.updatePubspecYaml`** renvoie `Future<void>` au lieu de `void`, pour pouvoir être attendu. Ne concerne que le code qui implémente cette interface.

### 🐛 Corrections
- **Clés de toutes les saveurs** : `enum Env` et `app_flavor.dart` ne lisaient que le premier fichier ; une clé absente d'une autre saveur rendait le paquet impossible à compiler. `Env` réunit maintenant les clés de tous les fichiers ; lire une clé dans une saveur qui ne la définit pas lève une `UnsupportedError` qui nomme le fichier, et `build` le signale par un avertissement.
- **Vérifications avant de toucher au projet** : deux fichiers de la même saveur (`.env` et `.env.production`) ou deux clés donnant le même nom Dart (`API_KEY` et `api-key`) arrêtent `build` avec un message qui dit quoi renommer.
- **Plus de perte des `.env` chiffrés** : si le chiffrement échouait (mot de passe de moins de 8 caractères, par exemple), `build` supprimait quand même les copies en clair du paquet `env`. Elles ne sont maintenant supprimées qu'une fois toutes chiffrées, et le mot de passe est demandé deux fois.
- **Codes de sortie** : `encrypt` et `decrypt` renvoyaient 0 même en cas d'échec ; ils renvoient maintenant 1.
- **pubspec du paquet `env`** : sa mise à jour n'était pas attendue, écrasait tout le fichier (dépendances ajoutées à la main comprises) et lançait un `build_runner` concurrent avant `pub get`. Le fichier existant est maintenant complété (les autres dépendances et les contraintes déjà fixées sont gardées), et `build_runner` ne tourne qu'une fois, après `pub get`.
- **`--output-dir`** : la dépendance ajoutée au pubspec racine pointe vers le bon dossier, et le message de fin affiche le bon `import`.
- **Scan sans `--env-file`** : `.env.example`, `.env.sample`, `.env.template`, `.envrc` et les fichiers `*.encrypted` / `*.decrypted` ne sont plus pris comme saveurs.
- **Lecture des `.env` alignée sur envied** : le CLI suit les règles qu'envied applique aux valeurs (`export`, `#` hors guillemets = commentaire, `\n` et `\"` entre guillemets doubles, `$AUTRE_CLE`, la première de deux clés identiques gagne). Avant, une ligne `KEY=a#b` donnait au CLI une valeur que l'app ne recevait pas, et une clé en double gardait la dernière valeur au lieu de la première.
- **Noms Dart invalides** : une clé comme `CLASS`, `NAME` ou `VALUES` produisait du code qui ne compilait pas ; elle devient `classValue`, `nameValue`, `valuesValue`.
- **Plus de `exit(1)` caché** : un pubspec racine introuvable ou un fichier de test impossible à écrire lèvent une erreur que `build` affiche, au lieu de quitter le processus.
- **`version`** affichait 1.3.1 et une ancienne adresse GitHub.

### ✨ Améliorations
- `encrypt` et `decrypt` demandent le mot de passe sans l'afficher quand `--password` est omis, ce qui le garde hors de l'historique du shell.
- Textes d'aide et d'usage remis à jour ; la classe interne `ArgumentParser`, qui n'était plus utilisée, est supprimée.
- README et DOCUMENTATION : table des saveurs, règles de lecture, exemples de code généré conformes à ce que l'outil produit.

## 1.4.0

### 🔗 Compatibilité Flutter (correctif majeur)
- **Utilisable en `dev_dependency` avec le dernier Flutter** : suppression de la contrainte `analyzer: ^12.1.0`, qui exigeait `meta ^1.18.0` alors que le SDK Flutter épingle `meta 1.17.0`. Depuis la 1.2.0, `flutter pub get` échouait avec `version solving failed` dès que le paquet était ajouté à un projet Flutter (installation via `dart pub global activate` non affectée).

### 🧹 Nettoyage des dépendances
- Retrait de 6 dépendances déclarées mais jamais importées par le code : `analyzer`, `build`, `build_runner`, `source_gen`, `cli_util`, `xml`. `build_runner` reste invoqué en sous-processus (`dart run build_runner build`) dans le paquet `env` généré, qui déclare sa propre dépendance — aucun changement de comportement.
- Aucune modification d'API ni du code généré.

### ⬆️ Mise à jour des dépendances
- Dépendances du CLI : `image` ^4.8.0 → ^4.9.1, `test` ^1.31.0 → ^1.31.2 (les autres étaient déjà à jour).
- Paquet `env` généré ([`yaml_manager.dart`]) : `envied` / `envied_generator` ^1.3.1 → ^1.3.8, `build_runner` ^2.10.3 → ^2.15.1, `flutter_lints` ^5.0.0 → ^6.0.0.
- Paquet `app_assets` généré (commande `assets`) : `flutter_svg` ^2.2.3 → ^2.3.0, `image` ^4.5.4 → ^4.9.1, `vector_graphics` ^1.1.19 → ^1.2.3.
- Projet d'exemple : `build_runner` ^2.4.8 → ^2.15.1, `flutter_lints` ^5.0.0 → ^6.0.0.
- Toutes les versions ont été validées contre Flutter 3.41.9 / Dart 3.11.5.

### 🧰 Exemple & qualité de code
- **Exemple réparé** : `flutter analyze` passe désormais sans erreur (16 problèmes pré-existants corrigés) — `main.dart` appelait `AppFlavor.production()` alors que le paquet `env` généré n'expose que `.development()`, `custom_env_package` n'était pas déclaré en dépendance de l'app, et `widget_test.dart` était le test compteur par défaut important `package:example/main.dart` (nom de paquet inexistant). Il est remplacé par un vrai smoke test — 2 tests passent.
- **Doc comment de bibliothèque** : le fichier `app_assets.dart` généré déclare maintenant `library;`, ce qui supprime l'avertissement `dangling_library_doc_comments` dans les projets utilisateurs.
- **Formatage** : l'ensemble des sources est repassé au `dart format` du style « tall » (Dart 3.7+). Aucun changement fonctionnel.

## 1.3.1

### 🐛 Bug Fixes
- **Code Generator Fix**: Fixed malformed template string in `code_generator.dart` that caused invalid Dart syntax in generated envied classes, preventing `build_runner` from succeeding
- **Dart Identifier Sanitization**: Enhanced `toCamelCase` function to sanitize environment variable keys, ensuring generated field names are valid Dart identifiers (handles hyphens, dots, and numeric prefixes)

### 🔧 Technical Improvements
- **Template Correction**: Corrected the static field assignment template from invalid `_\${''}Env$className` to proper `_Env$className` reference
- **Identifier Validation**: Added logic to replace invalid characters and prefix numeric-starting identifiers with underscore

## 1.3.0

### 🎨 Interactive CLI with Colors & Real-time Feedback
- **Colored Output System**: Complete CLI colorization with ANSI escape codes for better UX
- **Real-time Progress**: Live feedback during build processes with progress indicators
- **Enhanced Error Handling**: Contextual error messages with visual cues (✗ errors, ⚠ warnings, ✓ success)
- **Color Control**: New `--no-color` flag to disable colored output for CI/CD environments
- **Unicode Icons**: Added visual indicators (→ steps, ⏳ progress, ℹ info, 🔍 debug)

### 🚀 Performance Optimizations (EnvFileParser)
- **Cache Hit Optimization**: O(1) cache access with UnmodifiableMapView (-44% performance improvement)
- **LRU Cache Management**: Automatic memory-bounded cache with 100MB limit and eviction
- **Memory Safety**: Prevents memory leaks with intelligent cache size management
- **Statistics API**: New `getCacheStats()` method for monitoring cache performance
- **Optimized Quote Handling**: Improved parsing performance for quoted values

### 🧪 Testing & Quality
- **Optimization Tests**: 15 new tests for EnvFileParser performance and cache functionality
- **Total Test Coverage**: 88 tests (up from 73) covering all new features
- **Cache Performance Tests**: Benchmark tests ensuring cache hit speed improvements
- **Memory Management Tests**: Tests for LRU eviction and memory limits

### 🔧 Technical Improvements
- **CliColors Utility**: Centralized color management system with automatic ANSI detection
- **CliLogger Class**: Enhanced logging with multiple log levels and visual feedback
- **Error Context**: Improved error messages with file paths and operation context
- **Backward Compatibility**: All changes maintain compatibility with existing projects
- **Code Quality**: Better separation of concerns with dedicated CLI utilities

### 📚 Documentation Updates
- **Color Support**: Updated README.md with color output examples
- **Performance Metrics**: Added benchmark results and optimization details
- **CLI Usage**: Enhanced command documentation with new flags and options

## 1.2.0

### 🚀 Performance Optimizations
- **Code Generation**: Replaced 150+ sequential string operations with bulk templates (-98% overhead)
- **File Caching**: Added intelligent file-level caching with timestamp invalidation (-65-75% on multi-builds)
- **Asset Parallelization**: Converted sequential asset processing to parallel execution (+30% on asset-heavy projects)
- **Memory Efficiency**: Optimized string buffer usage and reduced memory allocations

### 🔒 Security Enhancements
- **Random Salt Generation**: Each encrypted file now uses unique 128-bit random salt (vs fixed salt)
- **Password Validation**: Added minimum 8-character password requirement
- **Enhanced Encryption**: Improved AES-256 implementation with better key derivation
- **Security Documentation**: Comprehensive security practices added to SECURITY.md

### 🧪 Testing & Quality
- **Comprehensive Test Suite**: Added 73 tests covering all functionality (up from ~20)
- **Crypto Tests**: 17 tests for encryption/decryption with various scenarios
- **Asset Tests**: 26 tests for asset generation and parallelization
- **Cache Tests**: 10 tests for caching functionality
- **Error Handling Tests**: 20 tests for edge cases and error conditions

### 📚 Documentation & Future Planning
- **Future Roadmap**: Added prioritized optimization recommendations in README.md
- **Security Best Practices**: Detailed encryption and key management guidelines
- **Performance Guidelines**: Recommendations for optimal usage patterns

### 🔧 Technical Improvements
- **Error Handling**: Enhanced error messages and graceful failure handling
- **Code Quality**: Improved maintainability with better separation of concerns
- **Backward Compatibility**: All changes maintain compatibility with existing projects
- **Cross-Platform**: Verified compatibility across Windows, macOS, and Linux

## 1.1.6+1

- Some changes in README.md file

## 1.1.6

- Added assets command (`env_builder assets`) for encrypting and embedding assets directly in Dart code
- Support for images (PNG, JPG, GIF, WebP), videos (MP4, WebM, MOV, AVI, MKV), and SVGs
- Asset compression and SVG minification
- Encryption options: XOR (fast, lightweight) or AES (secure)
- Generated widget helpers for images, SVGs, and video controllers
- Flutter_gen compatible API

## 1.1.5

- Refactored command structure: made `apk` and `aab` commands top-level instead of subcommands of `build`

## 1.1.4

- Added APK build command (`env_builder apk`) for building Flutter APKs with release obfuscation
- Added AAB build command (`env_builder aab`) for building Flutter AABs with release obfuscation

## 1.1.3

- `--output-dir`: Custom output directory (default: `env`)
- `--no-encrypt`: Skip encryption of sensitive variables
- `--verbose`: Detailed output during build process

## 1.1.2

- Refactored code structure for improved maintainability
- Updated example package structure
- Modified the env package generation's command

## 1.1.1

- Ask a user if he want to encrypt .env files in his env package
- Bug fixed

## 1.1.0

- Added environment file encryption/decryption with AES
- Improved error handling for invalid/corrupted files
- Updated README with usage examples

## 1.0.0+1

- README modified.
- LICENSE changed.

## 1.0.0

- Initial version.
