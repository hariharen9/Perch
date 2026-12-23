import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import '../models/house.dart';

/// Storage boundary, kept deliberately small so tests can swap in memory.
abstract class HouseRepository {
  Future<List<House>> loadHouses();
  Future<void> saveHouses(List<House> houses);

  /// Copies a picked image into permanent app storage and returns its path.
  Future<String> importPhoto(String sourcePath, String houseId);

  /// Removes a previously imported photo. Asset-backed sample photos are
  /// ignored, and this never deletes anything outside Perch's photo folder.
  Future<void> deletePhoto(String path);
}

class FileHouseRepository implements HouseRepository {
  FileHouseRepository({Future<Directory> Function()? directoryProvider})
    : _directoryProvider =
          directoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _directoryProvider;
  static final Random _random = Random();
  static const String _fileName = 'perch_homes.json';

  Future<Directory> _perchDir() async {
    final base = await _directoryProvider();
    final dir = Directory('${base.path}${Platform.pathSeparator}perch');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _dataFile() async {
    final dir = await _perchDir();
    return File('${dir.path}${Platform.pathSeparator}$_fileName');
  }

  Future<Directory> _photoDir() async {
    final dir = await _perchDir();
    final photos = Directory('${dir.path}${Platform.pathSeparator}photos');
    if (!await photos.exists()) {
      await photos.create(recursive: true);
    }
    return photos;
  }

  @override
  Future<List<House>> loadHouses() async {
    final file = await _dataFile();
    if (!await file.exists()) return [];

    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return [];

    final decoded = jsonDecode(raw);
    final List<dynamic> entries;
    if (decoded is Map<String, dynamic> && decoded['houses'] is List) {
      entries = decoded['houses'] as List<dynamic>;
    } else if (decoded is List) {
      // Tolerate a bare list in case data was ever exported by hand.
      entries = decoded;
    } else {
      throw const FormatException('Unexpected house data format');
    }

    final houses = <House>[];
    for (final entry in entries) {
      if (entry is! Map) continue;
      try {
        final map = Map<String, dynamic>.from(entry);
        final house = House.fromJson(map);
        if (house.id.trim().isEmpty) continue;
        houses.add(house);
      } catch (_) {
        // One broken record should never hide the rest of the collection.
      }
    }
    return houses;
  }

  @override
  Future<void> saveHouses(List<House> houses) async {
    final file = await _dataFile();
    final payload = jsonEncode(<String, dynamic>{
      'version': 1,
      'houses': houses.map((h) => h.toJson()).toList(growable: false),
    });
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(payload, flush: true);
    try {
      await temp.rename(file.path);
    } on FileSystemException {
      // On some platforms rename cannot replace an existing file.
      if (await file.exists()) {
        await file.delete();
      }
      await temp.rename(file.path);
    }
  }

  @override
  Future<String> importPhoto(String sourcePath, String houseId) async {
    final dir = await _photoDir();
    final dot = sourcePath.lastIndexOf('.');
    var extension = dot == -1
        ? ''
        : sourcePath.substring(dot + 1).toLowerCase();
    if (!RegExp(r'^[a-z0-9]{2,5}$').hasMatch(extension)) {
      extension = 'jpg';
    }
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final noise = _random.nextInt(0xffffff).toRadixString(36);
    final safeId = houseId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final target = File(
      '${dir.path}${Platform.pathSeparator}${safeId}_${stamp}_$noise.$extension',
    );
    await File(sourcePath).copy(target.path);
    return target.path;
  }

  @override
  Future<void> deletePhoto(String path) async {
    if (path.isEmpty || path.startsWith('asset:')) return;
    final dir = await _photoDir();
    final normalizedDir = dir.path.toLowerCase().replaceAll('\\', '/');
    final normalizedPath = File(path).absolute.path
        .toLowerCase()
        .replaceAll('\\', '/');
    // Only ever remove files that live in Perch's own photo directory.
    if (!normalizedPath.startsWith('$normalizedDir/')) return;
    final file = File(path);
    if (await file.exists()) {
      try {
        await file.delete();
      } on FileSystemException {
        // A lingering thumbnail is harmless; don't fail the user's action.
      }
    }
  }
}
