import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../config/app_version.dart';
import 'device_info_service.dart';

class AppReleaseInfo {
  final int id;
  final String versionName;
  final int versionCode;
  final bool isForceUpdate;
  final String releaseNotes;
  final String fileName;
  final int fileSize;
  final String downloadUrl;

  const AppReleaseInfo({
    required this.id,
    required this.versionName,
    required this.versionCode,
    required this.isForceUpdate,
    required this.releaseNotes,
    required this.fileName,
    required this.fileSize,
    required this.downloadUrl,
  });

  factory AppReleaseInfo.fromJson(Map<String, dynamic> json) {
    return AppReleaseInfo(
      id: int.tryParse((json['id'] ?? '0').toString()) ?? 0,
      versionName: (json['version_name'] ?? '').toString().trim(),
      versionCode: int.tryParse((json['version_code'] ?? '0').toString()) ?? 0,
      isForceUpdate: json['is_force_update'] == true ||
          json['is_force_update'] == 1 ||
          json['is_force_update'] == '1',
      releaseNotes: (json['release_notes'] ?? '').toString().trim(),
      fileName: (json['file_name'] ?? 'velo-force-update.apk').toString().trim(),
      fileSize: int.tryParse((json['file_size'] ?? '0').toString()) ?? 0,
      downloadUrl: (json['download_url'] ?? '').toString().trim(),
    );
  }
}

class AppUpdateService {
  AppUpdateService._();

  static const MethodChannel _deviceChannel = MethodChannel('wahana_pos/device');
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static bool _dialogShowing = false;
  static bool _optionalDismissedThisSession = false;

  static bool get isDialogShowing => _dialogShowing;
  static void setDialogShowing(bool value) => _dialogShowing = value;
  static void markOptionalDismissed() => _optionalDismissedThisSession = true;

  /// Cek apakah ada rilis APK terbaru yang lebih tinggi dari buildNumber saat ini.
  /// Mengembalikan null jika sudah terbaru, belum ada rilis, atau sedang offline.
  static Future<AppReleaseInfo?> checkForUpdate({
    bool respectOptionalDismiss = false,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return null;

    try {
      final device = await DeviceInfoService.getIdentity();
      final int currentBuild =
          int.tryParse(device.appBuild.trim()) ?? AppVersion.buildNumber;

      final String cleanBase = ApiClient.baseUrl.endsWith('/')
          ? ApiClient.baseUrl.substring(0, ApiClient.baseUrl.length - 1)
          : ApiClient.baseUrl;
      final Uri uri = Uri.parse('$cleanBase/api/mobile/app-version');

      final HttpClient client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 7);
      try {
        final req =
            await client.getUrl(uri).timeout(const Duration(seconds: 7));
        req.headers.set(HttpHeaders.acceptHeader, 'application/json');
        final res = await req.close().timeout(const Duration(seconds: 7));
        if (res.statusCode < 200 || res.statusCode >= 300) return null;

        final String raw =
            await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 7));
        final Map<String, dynamic> body =
            jsonDecode(raw) as Map<String, dynamic>;
        final dynamic data = body['data'];
        if (data is! Map<String, dynamic>) return null;

        final release = AppReleaseInfo.fromJson(data);
        if (release.versionCode <= currentBuild || release.downloadUrl.isEmpty) {
          return null;
        }
        if (!release.isForceUpdate &&
            respectOptionalDismiss &&
            _optionalDismissedThisSession) {
          return null;
        }
        return release;
      } finally {
        client.close(force: false);
      }
    } catch (_) {
      return null;
    }
  }

  /// Download file APK ke cache/apk_updates dengan progress 0.0..1.0.
  static Future<String> downloadApk(
    AppReleaseInfo release, {
    required void Function(double progress, int received, int total) onProgress,
  }) async {
    final String? cacheDir =
        await _deviceChannel.invokeMethod<String>('getApkCacheDir');
    if (cacheDir == null || cacheDir.isEmpty) {
      throw Exception('Folder penyimpanan APK tidak tersedia.');
    }

    final String safeName = release.fileName.isNotEmpty
        ? release.fileName
        : 'velo-force-v${release.versionName}.apk';
    final File targetFile = File('$cacheDir${Platform.pathSeparator}$safeName');
    final File tmpFile = File('${targetFile.path}.part');

    if (await tmpFile.exists()) {
      await tmpFile.delete();
    }

    // Pastikan URL download tetap memakai host ApiClient.baseUrl jika server mengembalikan localhost/http lain
    Uri downloadUri = Uri.parse(release.downloadUrl);
    if (downloadUri.host == 'localhost' || downloadUri.host == '127.0.0.1') {
      final base = Uri.parse(ApiClient.baseUrl);
      downloadUri = downloadUri.replace(
        scheme: base.scheme,
        host: base.host,
        port: base.hasPort ? base.port : null,
      );
    }

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    IOSink? sink;
    try {
      final req = await client.getUrl(downloadUri);
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('Gagal mengunduh APK (HTTP ${res.statusCode}).');
      }

      final int totalBytes =
          res.contentLength > 0 ? res.contentLength : release.fileSize;
      int received = 0;

      sink = tmpFile.openWrite();
      await for (final List<int> chunk in res) {
        sink.add(chunk);
        received += chunk.length;
        final double pct =
            totalBytes > 0 ? (received / totalBytes).clamp(0.0, 1.0) : 0.0;
        onProgress(pct, received, totalBytes);
      }
      await sink.flush();
      await sink.close();
      sink = null;

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetFile.path);
      return targetFile.path;
    } catch (e) {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close(force: false);
    }
  }

  static Future<bool> canInstallPackages() async {
    try {
      final bool? ok =
          await _deviceChannel.invokeMethod<bool>('canRequestPackageInstalls');
      return ok ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openInstallPermissionSettings() async {
    await _deviceChannel.invokeMethod<void>('openInstallUnknownAppsSettings');
  }

  static Future<void> triggerApkInstall(String filePath) async {
    await _deviceChannel.invokeMethod<void>('installApk', {'path': filePath});
  }
}
