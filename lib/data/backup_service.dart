import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';

import '../models/house.dart';
import 'house_repository.dart';
import 'perch_settings.dart';

enum RestoreMode { merge, replace }

class BackupSummary {
  const BackupSummary({
    required this.houseCount,
    required this.photoCount,
    required this.sizeBytes,
    this.exportedAt,
  });

  final int houseCount;
  final int photoCount;
  final int sizeBytes;
  final DateTime? exportedAt;
}

class ParsedBackup {
  const ParsedBackup({
    required this.houses,
    required this.photoBytes,
    this.settings,
    this.exportedAt,
  });

  final List<House> houses;

  /// Keyed by safe portable archive entry path (e.g. `photos/abc.jpg`).
  final Map<String, Uint8List> photoBytes;
  final PerchSettings? settings;
  final DateTime? exportedAt;

  int get photoCount => photoBytes.length;
}

class ExportedBackup {
  const ExportedBackup({
    required this.filePath,
    required this.summary,
  });

  final String filePath;
  final BackupSummary summary;
}

class RestoreResult {
  const RestoreResult({
    required this.addedCount,
    required this.skippedCount,
    required this.totalCount,
    required this.photosRestored,
  });

  final int addedCount;
  final int skippedCount;
  final int totalCount;
  final int photosRestored;
}

/// Pure backup/restore engine for Perch. Packs `manifest.json`, `homes.json`,
/// `settings.json`, and all non-asset photo files into one portable ZIP archive.
abstract final class BackupService {
  static const String formatName = 'perch-backup';
  static const int formatVersion = 1;

  static String _safeExtension(String path) {
    final dot = path.lastIndexOf('.');
    if (dot == -1) return 'jpg';
    final ext = path.substring(dot + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext) ? ext : 'jpg';
  }

  static bool isSafePhotoEntry(String entryName) {
    final normalized = entryName.replaceAll('\\', '/');
    if (!normalized.startsWith('photos/')) return false;
    if (normalized.contains('..')) return false;
    final rest = normalized.substring('photos/'.length);
    return rest.isNotEmpty && !rest.contains('/');
  }

  /// Counts unique non-asset photo files referenced by [houses].
  static int countLocalPhotos(List<House> houses) {
    final unique = <String>{};
    for (final house in houses) {
      for (final path in house.photos) {
        if (path.trim().isNotEmpty && !path.startsWith('asset:')) {
          unique.add(path);
        }
      }
    }
    return unique.length;
  }

  /// Builds a portable ZIP archive containing homes, settings, and photo bytes.
  static Future<({Uint8List bytes, BackupSummary summary})> buildArchive({
    required List<House> houses,
    required PerchSettings settings,
    DateTime? now,
  }) async {
    final exportedAt = now ?? DateTime.now();
    final archive = Archive();
    final portableHouses = <Map<String, dynamic>>[];
    final packedMap = <String, String>{};
    var photoIndex = 0;

    for (final house in houses) {
      final portablePhotos = <String>[];
      for (final rawPath in house.photos) {
        final path = rawPath.trim();
        if (path.isEmpty) continue;
        if (path.startsWith('asset:')) {
          portablePhotos.add(path);
          continue;
        }
        final existing = packedMap[path];
        if (existing != null) {
          portablePhotos.add(existing);
          continue;
        }
        final file = File(path);
        if (!await file.exists()) continue;
        try {
          final bytes = await file.readAsBytes();
          photoIndex++;
          final ext = _safeExtension(path);
          final entryName =
              'photos/${photoIndex.toString().padLeft(4, '0')}.$ext';
          archive.addFile(ArchiveFile.bytes(entryName, bytes));
          packedMap[path] = entryName;
          portablePhotos.add(entryName);
        } catch (_) {
          // Skip unreadable files rather than failing the whole backup.
        }
      }
      portableHouses.add(
        house.copyWith(photos: portablePhotos).toJson(),
      );
    }

    final manifestBytes = utf8.encode(
      jsonEncode(<String, dynamic>{
        'format': formatName,
        'version': formatVersion,
        'appVersion': kPerchVersion,
        'exportedAt': exportedAt.toIso8601String(),
        'houseCount': portableHouses.length,
        'photoCount': packedMap.length,
      }),
    );
    archive.addFile(ArchiveFile.bytes('manifest.json', manifestBytes));

    final homesBytes = utf8.encode(
      jsonEncode(<String, dynamic>{
        'version': 1,
        'houses': portableHouses,
      }),
    );
    archive.addFile(ArchiveFile.bytes('homes.json', homesBytes));

    final settingsBytes = utf8.encode(jsonEncode(settings.toJson()));
    archive.addFile(ArchiveFile.bytes('settings.json', settingsBytes));

    final encoded = ZipEncoder().encode(archive);
    final zipBytes = Uint8List.fromList(encoded);
    return (
      bytes: zipBytes,
      summary: BackupSummary(
        houseCount: portableHouses.length,
        photoCount: packedMap.length,
        sizeBytes: zipBytes.length,
        exportedAt: exportedAt,
      ),
    );
  }

  /// Writes a timestamped `.zip` backup file into the temporary directory
  /// ready to be shared or saved by the user.
  static Future<ExportedBackup> exportToTempFile({
    required List<House> houses,
    required PerchSettings settings,
  }) async {
    final result = await buildArchive(houses: houses, settings: settings);
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final file = File(
      '${dir.path}${Platform.pathSeparator}perch-backup-$stamp.zip',
    );
    await file.writeAsBytes(result.bytes, flush: true);
    return ExportedBackup(filePath: file.path, summary: result.summary);
  }

  /// Parses either a Perch backup `.zip` archive or a legacy `.json` homes file.
  static ParsedBackup parseBytes(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('This backup file is empty.');
    }

    // Try JSON first if the file starts with `{` or `[`.
    final first = bytes.first;
    if (first == 0x7B || first == 0x5B) {
      final decoded = jsonDecode(utf8.decode(bytes));
      final houses = _decodeHouses(decoded);
      return ParsedBackup(houses: houses, photoBytes: const <String, Uint8List>{});
    }

    final archive = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? homesFile;
    ArchiveFile? manifestFile;
    ArchiveFile? settingsFile;
    final photoBytes = <String, Uint8List>{};

    for (final file in archive.files) {
      if (!file.isFile) continue;
      final name = file.name.replaceAll('\\', '/');
      if (name == 'homes.json') {
        homesFile = file;
      } else if (name == 'manifest.json') {
        manifestFile = file;
      } else if (name == 'settings.json') {
        settingsFile = file;
      } else if (isSafePhotoEntry(name)) {
        photoBytes[name] = Uint8List.fromList(file.content);
      }
    }

    if (homesFile == null) {
      throw const FormatException('Missing homes.json in backup archive.');
    }

    DateTime? exportedAt;
    if (manifestFile != null) {
      try {
        final manifest = jsonDecode(utf8.decode(manifestFile.content));
        if (manifest is Map && manifest['exportedAt'] is String) {
          exportedAt = DateTime.tryParse(manifest['exportedAt'] as String);
        }
      } catch (_) {}
    }

    PerchSettings? settings;
    if (settingsFile != null) {
      try {
        final decoded = jsonDecode(utf8.decode(settingsFile.content));
        if (decoded is Map) {
          settings = PerchSettings.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }

    final homesDecoded = jsonDecode(utf8.decode(homesFile.content));
    final houses = _decodeHouses(homesDecoded);
    return ParsedBackup(
      houses: houses,
      photoBytes: photoBytes,
      settings: settings,
      exportedAt: exportedAt,
    );
  }

  static List<House> _decodeHouses(Object? decoded) {
    final List<dynamic> entries;
    if (decoded is Map && decoded['houses'] is List) {
      entries = decoded['houses'] as List<dynamic>;
    } else if (decoded is List) {
      entries = decoded;
    } else {
      throw const FormatException('Unexpected backup format.');
    }

    final houses = <House>[];
    for (final entry in entries) {
      if (entry is! Map) continue;
      try {
        final house = House.fromJson(Map<String, dynamic>.from(entry));
        if (house.id.trim().isEmpty) continue;
        houses.add(house);
      } catch (_) {}
    }
    return houses;
  }

  /// Imports backed-up photos into [repository] and returns the updated house
  /// list ready for `HouseStore.replaceAll(...)`.
  static Future<({List<House> houses, RestoreResult result})> prepareRestore({
    required ParsedBackup backup,
    required List<House> existingHouses,
    required RestoreMode mode,
    required HouseRepository repository,
    Directory? scratchDir,
  }) async {
    final tempRoot =
        scratchDir ??
        await Directory.systemTemp.createTemp('perch_restore_');
    final ownsTemp = scratchDir == null;
    final importedMap = <String, String>{};
    final createdPaths = <String>[];

    try {
      final existingById = <String, House>{
        for (final h in existingHouses) h.id: h,
      };
      final nextHouses = mode == RestoreMode.merge
          ? List<House>.of(existingHouses)
          : <House>[];
      var addedCount = 0;
      var skippedCount = 0;

      for (final incoming in backup.houses) {
        if (mode == RestoreMode.merge && existingById.containsKey(incoming.id)) {
          skippedCount++;
          continue;
        }
        final restoredPhotos = <String>[];
        for (final raw in incoming.photos) {
          if (raw.startsWith('asset:')) {
            restoredPhotos.add(raw);
            continue;
          }
          final already = importedMap[raw];
          if (already != null) {
            restoredPhotos.add(already);
            continue;
          }
          final bytes = backup.photoBytes[raw];
          if (bytes == null) continue;
          final fileName = raw.split('/').last;
          final staged = File(
            '${tempRoot.path}${Platform.pathSeparator}$fileName',
          );
          await staged.writeAsBytes(bytes, flush: true);
          final stored = await repository.importPhoto(staged.path, incoming.id);
          importedMap[raw] = stored;
          createdPaths.add(stored);
          restoredPhotos.add(stored);
        }
        nextHouses.add(incoming.copyWith(photos: restoredPhotos));
        addedCount++;
      }

      return (
        houses: nextHouses,
        result: RestoreResult(
          addedCount: addedCount,
          skippedCount: skippedCount,
          totalCount: nextHouses.length,
          photosRestored: importedMap.length,
        ),
      );
    } catch (_) {
      for (final path in createdPaths) {
        try {
          await repository.deletePhoto(path);
        } catch (_) {}
      }
      rethrow;
    } finally {
      if (ownsTemp) {
        try {
          await tempRoot.delete(recursive: true);
        } catch (_) {}
      }
    }
  }
}
