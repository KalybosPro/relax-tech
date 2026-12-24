import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import 'models.dart';

/// Asset reader for scanning and processing assets
class AssetReader {
  static const List<String> _imageExtensions = [
    'png',
    'jpg',
    'jpeg',
    'gif',
    'webp',
  ];
  static const List<String> _videoExtensions = [
    'mp4',
    'webm',
    'mov',
    'avi',
    'mkv',
  ];
  static const List<String> _svgExtensions = ['svg'];

  /// Scan assets directory and return all valid asset files
  static List<AssetFile> scanAssetsDirectory(String assetsDir) {
    final assets = <AssetFile>[];
    final directory = Directory(assetsDir);

    if (!directory.existsSync()) {
      return assets;
    }

    final entities = directory.listSync(recursive: true);

    for (final entity in entities) {
      if (entity is File) {
        final assetFile = _createAssetFile(entity);
        if (assetFile != null) {
          assets.add(assetFile);
        }
      }
    }

    return assets;
  }

  /// Create AssetFile from File entity
  static AssetFile? _createAssetFile(File file) {
    final path = file.path;
    final extension = p.extension(path).toLowerCase().replaceFirst('.', '');
    final name = p.basename(path);

    // Skip hidden files and files without extensions
    if (name.startsWith('.') || extension.isEmpty) {
      return null;
    }

    final type = _determineAssetType(extension);
    if (type == AssetType.unknown) {
      return null;
    }

    final stat = file.statSync();

    return AssetFile(
      path: path,
      name: name,
      extension: extension,
      type: type,
      size: stat.size,
      lastModified: stat.modified,
    );
  }

  /// Determine asset type from file extension
  static AssetType _determineAssetType(String extension) {
    if (_imageExtensions.contains(extension)) {
      return AssetType.image;
    } else if (_videoExtensions.contains(extension)) {
      return AssetType.video;
    } else if (_svgExtensions.contains(extension)) {
      return AssetType.svg;
    }
    return AssetType.unknown;
  }

  /// Read asset file in chunks to avoid memory issues
  static Stream<List<int>> readAssetInChunks(
    String path, {
    int chunkSize = 64 * 1024,
  }) async* {
    final file = File(path);
    final raf = await file.open();

    try {
      final fileSize = await raf.length();
      var bytesRead = 0;

      while (bytesRead < fileSize) {
        final remaining = fileSize - bytesRead;
        final readSize = remaining < chunkSize ? remaining : chunkSize;

        final buffer = List<int>.filled(readSize, 0);
        final readResult = await raf.readInto(buffer);

        if (readResult == 0) {
          break;
        }

        yield buffer.sublist(0, readResult);
        bytesRead += readResult;
      }
    } finally {
      await raf.close();
    }
  }

  /// Process SVG content for minification
  ///
  /// Removes comments and the whitespace between tags. A file with `<text>`
  /// is only stripped of its comments, since spaces between its tags can be
  /// visible text.
  static String minifySvg(String svgContent) {
    final withoutComments = svgContent.replaceAll(
      RegExp(r'<!--[\s\S]*?-->'),
      '',
    );
    if (withoutComments.contains('<text')) {
      return withoutComments.trim();
    }
    return withoutComments
        .replaceAll(RegExp(r'>\s+<'), '><')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .join('\n')
        .trim();
  }

  /// Compresses image data without losing anything.
  ///
  /// A PNG is re-encoded at the highest compression level and kept only
  /// when that is smaller; an animated PNG is left alone, since only its
  /// first frame would survive. Other formats are returned as they are:
  /// re-encoding a JPEG or WebP would lower its quality.
  static List<int> compressImage(List<int> bytes, String extension) {
    if (extension.toLowerCase() != 'png') {
      return bytes;
    }
    try {
      final image = img.decodePng(Uint8List.fromList(bytes));
      if (image == null || image.numFrames > 1) {
        return bytes;
      }
      final encoded = img.encodePng(image, level: 9);
      return encoded.length < bytes.length ? encoded : bytes;
    } on Object {
      // A malformed PNG can throw errors as well as exceptions; embed it
      // untouched rather than fail the whole generation.
      return bytes;
    }
  }
}
