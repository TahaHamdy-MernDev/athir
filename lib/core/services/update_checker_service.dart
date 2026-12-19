import 'dart:convert';
import 'dart:io';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.currentVersion,
    required this.downloadUrl,
    required this.releaseNotes,
    required this.hasUpdate,
  });

  final String latestVersion;
  final String currentVersion;
  final String downloadUrl;
  final String releaseNotes;
  final bool hasUpdate;
}

/// Lightweight, zero-dependency GitHub Releases checker (user-triggered only).
class UpdateCheckerService {
  static const String currentVersion = '1.1.3';
  static const String _apiUrl =
      'https://api.github.com/repos/TahaHamdy-MernDev/athir/releases/latest';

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
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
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
