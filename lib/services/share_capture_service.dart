import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../utils/share_listing_parser.dart';

class IncomingShare {
  const IncomingShare({
    required this.text,
    required this.subject,
    required this.imagePaths,
  });

  final String text;
  final String subject;
  final List<String> imagePaths;

  bool get isEmpty =>
      text.trim().isEmpty && subject.trim().isEmpty && imagePaths.isEmpty;

  factory IncomingShare.fromMap(Map<Object?, Object?> map) {
    final rawPaths = map['imagePaths'];
    return IncomingShare(
      text: map['text'] is String ? map['text'] as String : '',
      subject: map['subject'] is String ? map['subject'] as String : '',
      imagePaths: rawPaths is List
          ? rawPaths.whereType<String>().where((p) => p.isNotEmpty).toList()
          : const <String>[],
    );
  }
}

/// Bridges Android share intents into Flutter and provides optional,
/// best-effort public metadata enrichment for shared listing URLs.
class ShareCaptureService {
  ShareCaptureService();

  static const MethodChannel _method = MethodChannel('app.perch.perch/share');
  static const EventChannel _events = EventChannel(
    'app.perch.perch/share_events',
  );

  Stream<IncomingShare>? _stream;

  Future<IncomingShare?> getInitialShare() async {
    try {
      final raw = await _method.invokeMethod<Map<Object?, Object?>>(
        'getInitialShare',
      );
      if (raw == null) return null;
      final share = IncomingShare.fromMap(raw);
      return share.isEmpty ? null : share;
    } catch (_) {
      return null;
    }
  }

  Stream<IncomingShare> get onShare {
    return _stream ??= _events
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => IncomingShare.fromMap(event as Map<Object?, Object?>))
        .where((share) => !share.isEmpty);
  }

  /// Gently fetches public OpenGraph / JSON-LD metadata for a shared listing
  /// URL and downloads up to 3 public preview images. Never retries or tries
  /// to bypass anti-bot challenges, HTTP errors, or timeouts.
  static Future<HousePrefill> enrichFromUrl(HousePrefill base) async {
    final url = base.listingUrl.trim();
    if (url.isEmpty) return base;
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return base;
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 5));
      req.followRedirects = true;
      req.maxRedirects = 4;
      req.headers.set(
        HttpHeaders.acceptHeader,
        'text/html,application/xhtml+xml;q=0.9,*/*;q=0.8',
      );
      req.headers.set(
        HttpHeaders.acceptLanguageHeader,
        'en-IN,en;q=0.9',
      );
      final res = await req.close().timeout(const Duration(seconds: 5));
      if (res.statusCode < 200 || res.statusCode >= 300) return base;
      final contentType = res.headers.contentType?.mimeType ?? '';
      if (contentType.isNotEmpty && !contentType.contains('html')) return base;

      // Cap read at 512 KB to keep capture instant and memory-safe.
      final chunks = <int>[];
      await for (final chunk in res.timeout(const Duration(seconds: 5))) {
        chunks.addAll(chunk);
        if (chunks.length >= 512 * 1024) break;
      }
      final html = utf8.decode(chunks, allowMalformed: true);
      if (html.trim().isEmpty) return base;

      final fromHtml = ShareListingParser.parseHtml(html, pageUrl: url);
      final merged = base.mergeWith(fromHtml);

      final downloaded = <String>[];
      final maxPhotos = (12 - merged.photoPaths.length).clamp(0, 3);
      if (maxPhotos > 0 && merged.imageUrls.isNotEmpty) {
        final cacheDir = await getTemporaryDirectory();
        final importDir = Directory(
          '${cacheDir.path}${Platform.pathSeparator}shared_imports',
        );
        if (!await importDir.exists()) {
          await importDir.create(recursive: true);
        }
        for (final imgUrl in merged.imageUrls.take(maxPhotos)) {
          final saved = await _downloadImage(client, imgUrl, importDir);
          if (saved != null) downloaded.add(saved);
        }
      }

      if (downloaded.isEmpty) return merged;
      return merged.mergeWith(HousePrefill(photoPaths: downloaded));
    } catch (_) {
      return base;
    } finally {
      client.close(force: true);
    }
  }

  static Future<String?> _downloadImage(
    HttpClient client,
    String imgUrl,
    Directory dir,
  ) async {
    final uri = Uri.tryParse(imgUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }
    try {
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 5));
      final res = await req.close().timeout(const Duration(seconds: 5));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final mime = res.headers.contentType?.mimeType.toLowerCase() ?? '';
      if (!mime.startsWith('image/')) return null;

      final bytes = <int>[];
      await for (final chunk in res.timeout(const Duration(seconds: 5))) {
        bytes.addAll(chunk);
        if (bytes.length > 8 * 1024 * 1024) return null;
      }
      if (bytes.length < 1024) return null;

      final ext = switch (mime) {
        'image/png' => 'png',
        'image/webp' => 'webp',
        _ => 'jpg',
      };
      final file = File(
        '${dir.path}${Platform.pathSeparator}og_${DateTime.now().microsecondsSinceEpoch}.$ext',
      );
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }
}
