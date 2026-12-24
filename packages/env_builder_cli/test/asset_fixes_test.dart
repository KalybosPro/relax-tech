import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:env_builder_cli/src/core/asset/asset.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tempDir;
  late Directory assetsDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('asset_fixes_');
    assetsDir = Directory(p.join(tempDir.path, 'assets'))..createSync();
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  void asset(String relative, List<int> bytes) {
    File(p.join(assetsDir.path, relative))
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
  }

  List<NamedAsset> named() => AssetNaming.name(
    AssetReader.scanAssetsDirectory(assetsDir.path),
    assetsDir.path,
  );

  group('AssetNaming', () {
    test('files sharing a name get the extension added', () {
      asset('images/logo.png', [1]);
      asset('images/logo.svg', utf8.encode('<svg/>'));
      asset('images/banner.png', [2]);

      final getters = {for (final a in named()) a.path: a.getter};

      expect(getters['assets/images/logo.png'], 'logoPng');
      expect(getters['assets/images/logo.svg'], 'logoSvg');
      expect(getters['assets/images/banner.png'], 'banner');
    });

    test('nested folders, root files and awkward names', () {
      asset('images/icons/home.png', [1]);
      asset('images/home.png', [2]);
      asset('note.png', [3]);
      asset('images/class.png', [4]);
      asset('images/values.png', [5]);
      asset('images/2x.png', [6]);
      asset('app icons/my-icon.png', [7]);

      final byPath = {for (final a in named()) a.path: a};

      expect(byPath['assets/images/icons/home.png']!.getter, 'iconsHome');
      expect(byPath['assets/images/home.png']!.getter, 'home');
      expect(byPath['assets/note.png']!.groupField, 'misc');
      expect(byPath['assets/images/class.png']!.getter, 'classAsset');
      expect(byPath['assets/images/values.png']!.getter, 'valuesAsset');
      expect(byPath['assets/images/2x.png']!.getter, 'a2x');
      // Same field as before 2.1.0
      expect(byPath['assets/app icons/my-icon.png']!.groupField, 'appicons');
      expect(
        byPath['assets/app icons/my-icon.png']!.group,
        r'$AssetsAppIconsGen',
      );
    });

    test('names that worked before 2.1.0 do not change', () {
      asset('images/homeScreen.png', [1]);
      asset('images/my_logo.png', [2]);
      asset('images/icons/back-arrow.svg', utf8.encode('<svg/>'));

      final getters = named().map((a) => a.getter).toSet();

      expect(getters, {'homescreen', 'myLogo', 'backArrow'});
    });

    test('constants are unique and paths use / everywhere', () {
      asset('images/a-b.png', [1]);
      asset('images/a_b.png', [2]);

      final assets = named();
      final constants = assets.map((a) => a.constant).toSet();

      expect(constants, hasLength(2));
      for (final a in assets) {
        expect(a.path, isNot(contains(r'\')));
      }
    });

    test('order follows the paths, not the sizes', () {
      asset('images/b.png', List.filled(10, 1));
      asset('images/a.png', List.filled(1000, 1));

      expect(named().map((a) => a.getter), ['a', 'b']);
    });
  });

  group('AssetCrypto with a shared key', () {
    final data = List<int>.generate(5000, (i) => i * 31 % 256);

    test('XOR keeps the size and comes back', () {
      final key = AssetCrypto.generateKey(EncryptionMethod.xor);
      final encrypted = AssetCrypto.encryptWithKey(
        data,
        key,
        EncryptionMethod.xor,
      );

      expect(encrypted, hasLength(data.length));
      expect(encrypted, isNot(data));
      expect(AssetCrypto.decryptXor(key, encrypted), data);
    });

    test('AES prepends a fresh IV and comes back', () {
      final key = AssetCrypto.generateKey(EncryptionMethod.aes);
      final first = AssetCrypto.encryptWithKey(data, key, EncryptionMethod.aes);
      final second = AssetCrypto.encryptWithKey(
        data,
        key,
        EncryptionMethod.aes,
      );

      expect(first.sublist(0, 16), isNot(second.sublist(0, 16)));
      expect(AssetCrypto.decryptAes(key, first), data);
    });

    test('the generated file holds one key whatever the asset count', () async {
      for (var i = 0; i < 4; i++) {
        asset('images/i$i.png', List.filled(300, i));
      }

      final generated = await AssetsGenerator(
        compress: false,
        svgMinify: false,
        encryptionMethod: EncryptionMethod.xor,
        chunkSize: 1024,
        projectDir: tempDir.path,
      ).generate();

      expect("const String _key = '".allMatches(generated), hasLength(1));
      expect(generated, isNot(contains('List<int>')));
      expect(generated, contains('/// assets/images/i0.png'));
    });
  });

  group('AssetReader', () {
    test('PNG compression is lossless and never grows the file', () {
      final image = img.Image(width: 64, height: 64);
      for (final pixel in image) {
        pixel
          ..r = pixel.x * 4
          ..g = pixel.y * 4
          ..b = 128;
      }
      final original = img.encodePng(image, level: 0);

      final compressed = AssetReader.compressImage(original, 'png');

      expect(compressed.length, lessThan(original.length));
      final decoded = img.decodePng(Uint8List.fromList(compressed))!;
      expect(decoded.getPixel(10, 20).r, 40);
      expect(decoded.getPixel(10, 20).g, 80);

      final tight = img.encodePng(image, level: 9);
      expect(AssetReader.compressImage(tight, 'png').length, tight.length);
    });

    test('JPEG and other formats are left as they are', () {
      final bytes = img.encodeJpg(img.Image(width: 8, height: 8));
      expect(AssetReader.compressImage(bytes, 'jpg'), same(bytes));
      expect(AssetReader.compressImage([1, 2, 3], 'webp'), [1, 2, 3]);
    });

    test('SVG minify keeps the spaces of text', () {
      const svg =
          '<svg> <!-- c --> <text><tspan>a</tspan> <tspan>b</tspan></text></svg>';
      expect(AssetReader.minifySvg(svg), contains('</tspan> <tspan>'));
      expect(AssetReader.minifySvg(svg), isNot(contains('<!--')));
      expect(
        AssetReader.minifySvg('<svg>\n  <rect/>\n</svg>'),
        '<svg><rect/></svg>',
      );
    });
  });

  group('AssetsGenGenerator', () {
    test('only imports what the assets need', () async {
      asset('images/logo.png', [1]);

      final generated = await AssetsGenGenerator(
        projectDir: tempDir.path,
      ).generate();

      expect(generated, contains('class AssetGenImage'));
      expect(generated, isNot(contains('flutter_svg')));
      expect(generated, isNot(contains('video_player')));
      expect(
        generated,
        contains("AssetGenImage(assetImagesLogoPng, 'assets/images/logo.png')"),
      );
    });

    test('SVG and video assets bring their API', () async {
      asset('images/icon.svg', utf8.encode('<svg/>'));
      asset('videos/intro.mp4', [0, 0, 0, 24]);

      final generated = await AssetsGenGenerator(
        projectDir: tempDir.path,
      ).generate();

      expect(generated, contains('_svg.SvgPicture.string('));
      expect(generated, contains('_video.VideoPlayerController.file('));
      expect(generated, isNot(contains('VideoPlayerController.memory')));
      expect(generated, contains(r'static const $AssetsVideosGen videos'));
    });

    test('dependencies follow the asset types', () {
      expect(
        AssetsGenGenerator.dependencies(
          hasSvg: false,
          hasVideo: false,
          encryptionMethod: EncryptionMethod.xor,
        ),
        isEmpty,
      );
      expect(
        AssetsGenGenerator.dependencies(
          hasSvg: true,
          hasVideo: true,
          encryptionMethod: EncryptionMethod.aes,
        ).keys,
        containsAll([
          'encrypt',
          'flutter_svg',
          'flutter_svg_provider',
          'vector_graphics',
          'video_player',
          'path_provider',
        ]),
      );
    });
  });
}
