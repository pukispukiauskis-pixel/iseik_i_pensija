import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// Metadata describing an available newer GitHub Release.
class UpdateInfo {
  const UpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseUrl,
    this.releaseNotes = '',
  });

  /// Current installed semantic version without leading "v" (e.g., "2.2.0").
  final String currentVersion;

  /// Latest available GitHub Release version without leading "v" (e.g., "2.3.0").
  final String latestVersion;

  /// Direct browser URL (`html_url`) to the GitHub Release download page.
  final String releaseUrl;

  /// Optional changelog / release notes from GitHub Release `body`.
  final String releaseNotes;
}

/// Strips optional leading "v"/"V" and build/prerelease metadata (e.g., "v2.3.0+1" -> "2.3.0").
String normalizeVersion(String raw) {
  var cleaned = raw.trim();
  if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
    cleaned = cleaned.substring(1);
  }
  final plusIndex = cleaned.indexOf('+');
  if (plusIndex != -1) {
    cleaned = cleaned.substring(0, plusIndex);
  }
  final dashIndex = cleaned.indexOf('-');
  if (dashIndex != -1) {
    cleaned = cleaned.substring(0, dashIndex);
  }
  return cleaned.trim();
}

/// Returns true strictly when semantic version [latest] is greater than [current].
///
/// Supports optional leading "v" prefixes and multi-digit segments (e.g. `2.10.0 > 2.2.0`).
bool isNewerVersion(String current, String latest) {
  final currentParts = _parseVersionSegments(current);
  final latestParts = _parseVersionSegments(latest);
  if (currentParts == null || latestParts == null) return false;

  final maxLen = max(currentParts.length, latestParts.length);
  for (var i = 0; i < maxLen; i++) {
    final c = i < currentParts.length ? currentParts[i] : 0;
    final l = i < latestParts.length ? latestParts[i] : 0;
    if (l > c) return true;
    if (l < c) return false;
  }
  return false;
}

List<int>? _parseVersionSegments(String raw) {
  final normalized = normalizeVersion(raw);
  if (normalized.isEmpty) return null;

  final parts = normalized.split('.');
  final parsed = <int>[];
  for (final part in parts) {
    final numValue = int.tryParse(part);
    if (numValue == null || numValue < 0) return null;
    parsed.add(numValue);
  }
  return parsed;
}

/// Checks GitHub Releases API for newer versions of Kripto Banga silently on startup.
class UpdateService {
  const UpdateService({
    this.client,
    this.currentVersionProvider,
    this.timeout = const Duration(seconds: 5),
  });

  /// Exact GitHub repository owner & name read from `git remote get-url origin`.
  static const String repoOwner = 'pukispukiauskis-pixel';
  static const String repoName = 'iseik_i_pensija';

  static Uri get latestReleaseUri => Uri.https(
        'api.github.com',
        '/repos/$repoOwner/$repoName/releases/latest',
      );

  final http.Client? client;
  final Future<String> Function()? currentVersionProvider;
  final Duration timeout;

  /// Queries GitHub Releases latest endpoint and returns [UpdateInfo] if a newer
  /// version is available. Silently returns `null` on offline, timeout, or API error.
  Future<UpdateInfo?> checkForUpdate() async {
    final ownClient = client == null;
    final httpClient = client ?? http.Client();

    try {
      final currentRaw = currentVersionProvider != null
          ? await currentVersionProvider!()
          : (await PackageInfo.fromPlatform()).version;

      final response = await httpClient.get(
        latestReleaseUri,
        headers: const <String, String>{
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'KriptoBanga-App',
        },
      ).timeout(timeout);

      if (response.statusCode != 200) {
        return null;
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final tagName = (decoded['tag_name'] as String?)?.trim() ?? '';
      final htmlUrl = (decoded['html_url'] as String?)?.trim() ?? '';
      final body = (decoded['body'] as String?)?.trim() ?? '';

      if (tagName.isEmpty || htmlUrl.isEmpty) {
        return null;
      }

      if (!isNewerVersion(currentRaw, tagName)) {
        return null;
      }

      return UpdateInfo(
        currentVersion: normalizeVersion(currentRaw),
        latestVersion: normalizeVersion(tagName),
        releaseUrl: htmlUrl,
        releaseNotes: body,
      );
    } catch (_) {
      // Silent error handling: never interrupt gameplay when offline or API fails.
      return null;
    } finally {
      if (ownClient) {
        httpClient.close();
      }
    }
  }
}
