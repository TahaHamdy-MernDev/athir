import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.currentVersion,
    required this.downloadUrl,
    required this.releaseNotes,
    required this.hasUpdate,
    this.isDirectApk = false,
  });

  final String latestVersion;
  final String currentVersion;
  final String downloadUrl;
  final String releaseNotes;
  final bool hasUpdate;
  final bool isDirectApk;
}

/// Lightweight, zero-dependency GitHub Releases checker, downloader & installer.
class UpdateCheckerService {
  static const String currentVersion = '1.1.4';
  static const String _apiUrl =
      'https://api.github.com/repos/TahaHamdy-MernDev/athir/releases/latest';
  static const MethodChannel _channel =
      MethodChannel('com.taha.hamdy.athir/intent');

  Future<AppUpdateInfo?> checkLatest() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(Uri.parse(_apiUrl));
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      req.headers.set(HttpHeaders.userAgentHeader, 'AthirApp/$currentVersion');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;

      final body = await utf8.decoder.bind(res).join();
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) return null;

      final rawTag = (json['tag_name'] as String? ?? '').trim();
      final latest = rawTag.replaceFirst(RegExp(r'^[vV]'), '');
      if (latest.isEmpty) return null;

      final htmlUrl = (json['html_url'] as String? ??
              'https://github.com/TahaHamdy-MernDev/athir/releases/latest')
          .trim();

      // Prefer direct APK asset URL when attached to the release.
      var downloadUrl = htmlUrl;
      var isDirectApk = false;
      final assets = json['assets'];
      if (assets is List) {
        for (final item in assets) {
          if (item is Map<String, dynamic>) {
            final name = (item['name'] as String? ?? '').toLowerCase();
            final browserUrl = item['browser_download_url'] as String?;
            if (name.endsWith('.apk') &&
                browserUrl != null &&
                browserUrl.isNotEmpty) {
              downloadUrl = browserUrl;
              isDirectApk = true;
              break;
            }
          }
        }
      }

      final notes = (json['body'] as String? ?? '').trim();
      return AppUpdateInfo(
        latestVersion: latest,
        currentVersion: currentVersion,
        downloadUrl: downloadUrl,
        releaseNotes: notes,
        hasUpdate: _isNewerVersion(latest, currentVersion),
        isDirectApk: isDirectApk,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads the APK into `<cacheDir>/updates/athir-update.apk`.
  /// Reports progress from `0.0` to `1.0` (or `-1` if Content-Length is unknown).
  Future<String> downloadApk(
    String url, {
    required void Function(double progress, int receivedBytes, int totalBytes)
        onProgress,
  }) async {
    final cacheDir = await _channel.invokeMethod<String>('getCacheDir');
    if (cacheDir == null || cacheDir.isEmpty) {
      throw const FileSystemException('Could not resolve Android cache directory');
    }

    final updatesDir = Directory('$cacheDir/updates');
    if (!updatesDir.existsSync()) {
      updatesDir.createSync(recursive: true);
    }
    final targetFile = File('${updatesDir.path}/athir-update.apk');
    final tempFile = File('${updatesDir.path}/athir-update.apk.part');
    if (tempFile.existsSync()) {
      tempFile.deleteSync();
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    IOSink? sink;
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.followRedirects = true;
      req.maxRedirects = 6;
      req.headers.set(HttpHeaders.userAgentHeader, 'AthirApp/$currentVersion');
      final res = await req.close().timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        throw HttpException('Download failed with HTTP ${res.statusCode}');
      }

      final totalBytes = res.contentLength;
      var receivedBytes = 0;
      sink = tempFile.openWrite();

      await for (final chunk in res.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        final progress = totalBytes > 0
            ? (receivedBytes / totalBytes).clamp(0.0, 1.0)
            : -1.0;
        onProgress(progress, receivedBytes, totalBytes);
      }
      await sink.flush();
      await sink.close();
      sink = null;

      if (totalBytes > 0 && receivedBytes != totalBytes) {
        throw const HttpException('Incomplete APK download');
      }
      if (receivedBytes < 1024 * 1024) {
        throw const HttpException('Downloaded file is unexpectedly small');
      }

      if (targetFile.existsSync()) {
        targetFile.deleteSync();
      }
      await tempFile.rename(targetFile.path);
      return targetFile.path;
    } catch (_) {
      await sink?.close();
      if (tempFile.existsSync()) {
        tempFile.deleteSync();
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> canInstallPackages() async {
    try {
      return await _channel.invokeMethod<bool>('canInstallPackages') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openInstallSettings() async {
    try {
      await _channel.invokeMethod<bool>('openInstallSettings');
    } catch (_) {
      // Ignore on unsupported platforms.
    }
  }

  Future<bool> installApk(String filePath) async {
    try {
      return await _channel.invokeMethod<bool>('installApk', {'path': filePath}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Compares semantic versions like `1.2.0` vs `1.1.0`.
  static bool _isNewerVersion(String latest, String current) {
    List<int> parseParts(String v) {
      final clean = v.split('+').first.split('-').first;
      return clean
          .split('.')
          .map((p) => int.tryParse(p.trim()) ?? 0)
          .toList();
    }

    final a = parseParts(latest);
    final b = parseParts(current);
    final maxLen = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < maxLen; i++) {
      final ai = i < a.length ? a[i] : 0;
      final bi = i < b.length ? b[i] : 0;
      if (ai != bi) return ai > bi;
    }
    return false;
  }
}
