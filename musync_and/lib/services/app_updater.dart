import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:musync_and/dtos/app_release_dto.dart';
import 'package:musync_and/dtos/exception/install_permission_required.dart';
import 'package:path_provider/path_provider.dart';

class AppUpdater {
  static const _owner = 'Ntzzn-Dev';
  static const _repository = 'Musync';
  static const _channel = MethodChannel('br.com.nathandv.musync_and/updater');
  static const _timeout = Duration(seconds: 30);

  static Future<({String version, int buildNumber, DateTime installedAt})>
  getInstalledVersion() async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'getInstalledVersion',
    );

    if (result == null || result['version'] is! String) {
      throw StateError('Não foi possível identificar a versão instalada.');
    }
    if (result['installedAt'] is! int) {
      throw StateError('Não foi possível identificar a data de instalação.');
    }

    return (
      version: result['version'] as String,
      buildNumber: result['buildNumber'] as int? ?? 0,
      installedAt: DateTime.fromMillisecondsSinceEpoch(
        result['installedAt'],
        isUtc: true,
      ).toLocal(),
    );
  }

  static Future<AppReleaseDto?> checkForUpdate() async {
    final installed = await getInstalledVersion();
    final latestVersion = await _getLatestVersionFromReleasePage();

    if (latestVersion == null
        || _compareVersions(latestVersion, installed.version) <= 0) {
      return null;
    }

    final response = await http
        .get(
          Uri.https(
            'api.github.com',
            '/repos/$_owner/$_repository/releases/latest',
          ),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'Musync-Android',
            'X-GitHub-Api-Version': '2022-11-28',
          },
        )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      if (response.statusCode == 403 &&
          response.headers['x-ratelimit-remaining'] == '0') {
        throw const HttpException(
          'Limite de consultas do GitHub atingido. Tente novamente mais tarde.',
        );
      }

      throw HttpException(
        'O GitHub respondeu com status ${response.statusCode}.',
      );
    }

    final release = jsonDecode(response.body) as Map<String, dynamic>;
    final version = _normalizeVersion(release['tag_name'] as String? ?? '');
    if (version.isEmpty) return null;

    // The release can change between the page request and the API request.
    if (_compareVersions(version, installed.version) <= 0) return null;

    final assets = release['assets'] as List<dynamic>? ?? const [];
    final apkAssets =
        assets
            .whereType<Map<String, dynamic>>()
            .where(
              (asset) => (asset['name'] as String? ?? '')
                  .toLowerCase()
                  .endsWith('.apk'),
            )
            .toList();
    if (apkAssets.isEmpty) {
      throw const FormatException('A release mais recente não contém um APK.');
    }

    return AppReleaseDto(
      version: version,
      notes: release['body'] as String? ?? '',
      downloadUrl: apkAssets.first['browser_download_url'] as String,
    );
  }

  static Future<String?> _getLatestVersionFromReleasePage() async {
    final client = http.Client();

    try {
      final request = http.Request(
        'GET',
        Uri.https('github.com', '/$_owner/$_repository/releases/latest'),
      )..followRedirects = false;
      request.headers['User-Agent'] = 'Musync-Android';

      final response = await client.send(request).timeout(_timeout);

      if (response.statusCode < 300 || response.statusCode >= 400) {
        await response.stream.drain<void>();
        throw HttpException(
          'Não foi possível consultar a página de releases do GitHub '
          '(status ${response.statusCode}).',
        );
      }

      final location = response.headers['location'];
      if (location == null) {
        throw const FormatException(
          'O GitHub não informou a release mais recente.',
        );
      }

      await response.stream.drain<void>();
      final segments = Uri.parse(location).pathSegments;
      final tagIndex = segments.lastIndexOf('tag');

      if (tagIndex < 0 || tagIndex + 1 >= segments.length) {
        return null;
      }

      return _normalizeVersion(segments[tagIndex + 1]);
    } finally {
      client.close();
    }
  }

  static Future<void> downloadAndInstall(AppReleaseDto release) async {
    final directory = await getTemporaryDirectory();
    final apkFile = File('${directory.path}/musync-update.apk');
    final partialFile = File('${apkFile.path}.part');
    final client = http.Client();
    try {
      if (await partialFile.exists()) {
        await partialFile.delete();
      }

      final response = await client
          .send(http.Request('GET', Uri.parse(release.downloadUrl)))
          .timeout(_timeout);
      if (response.statusCode != 200) {
        await response.stream.drain<void>();
        throw HttpException('Falha ao baixar o APK (${response.statusCode}).');
      }

      await response.stream.timeout(_timeout).pipe(partialFile.openWrite());

      final apkHandle = await partialFile.open();
      await apkHandle.close();

      if (await apkFile.exists()) {
        await apkFile.delete();
      }
      await partialFile.rename(apkFile.path);
    } catch (_) {
      if (await partialFile.exists()) {
        await partialFile.delete();
      }
      rethrow;
    } finally {
      client.close();
    }

    final status = await _channel.invokeMethod<String>(
      'installApk',
      {'path': apkFile.path},
    );
    if (status == 'permission_required') {
      throw const InstallPermissionRequired();
    }
  }
}

String _normalizeVersion(String value) {
  var version = value.trim();
  if (version.startsWith('v') || version.startsWith('V')) {
    version = version.substring(1);
  }
  return version.split('+').first;
}

int _compareVersions(String a, String b) {
  final partsA = a.split('.');
  final partsB = b.split('.');
  final length = partsA.length > partsB.length ? partsA.length : partsB.length;
  for (var i = 0; i < length; i++) {
    final numberA = i < partsA.length ? (int.tryParse(partsA[i]) ?? 0) : 0;
    final numberB = i < partsB.length ? (int.tryParse(partsB[i]) ?? 0) : 0;
    final comparison = numberA.compareTo(numberB);
    if (comparison != 0) return comparison;
  }
  return 0;
}
