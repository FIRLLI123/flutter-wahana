import 'dart:io';

import 'package:flutter/services.dart';

class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.deviceBrand,
    required this.deviceModel,
    required this.deviceName,
    required this.osName,
    required this.osVersion,
    required this.appVersion,
    required this.appBuild,
  });

  final String deviceId;
  final String deviceBrand;
  final String deviceModel;
  final String deviceName;
  final String osName;
  final String osVersion;
  final String appVersion;
  final String appBuild;

  String get signature =>
      '$deviceId|$deviceBrand|$deviceModel|$osVersion|$appVersion|$appBuild';

  Map<String, dynamic> toLoginPayload() {
    return {
      if (deviceId.isNotEmpty) 'device_id': deviceId,
      if (deviceBrand.isNotEmpty) 'device_brand': deviceBrand,
      if (deviceModel.isNotEmpty) 'device_model': deviceModel,
      if (deviceName.isNotEmpty) 'device_name': deviceName,
      if (osName.isNotEmpty) 'os_name': osName,
      if (osVersion.isNotEmpty) 'os_version': osVersion,
      if (appVersion.isNotEmpty) 'app_version': appVersion,
      if (appBuild.isNotEmpty) 'app_build': appBuild,
    };
  }

  Map<String, String> toSyncHeaders() {
    return {
      if (deviceId.isNotEmpty) 'X-Device-Id': deviceId,
      if (deviceBrand.isNotEmpty) 'X-Device-Brand': deviceBrand,
      if (deviceModel.isNotEmpty) 'X-Device-Model': deviceModel,
      if (deviceName.isNotEmpty) 'X-Device-Name': deviceName,
      if (osName.isNotEmpty) 'X-Os-Name': osName,
      if (osVersion.isNotEmpty) 'X-Os-Version': osVersion,
      if (appVersion.isNotEmpty) 'X-App-Version': appVersion,
      if (appBuild.isNotEmpty) 'X-App-Build': appBuild,
    };
  }
}

class DeviceInfoService {
  static const MethodChannel _channel = MethodChannel('wahana_pos/device');
  static String? _lastSyncedSignature;

  static bool needsAutoSync(DeviceIdentity id) {
    return _lastSyncedSignature != id.signature;
  }

  static void markSynced(DeviceIdentity id) {
    _lastSyncedSignature = id.signature;
  }

  static Future<DeviceIdentity> getIdentity() async {
    if (Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMethod<dynamic>('getDeviceInfo');
        if (raw is Map) {
          final id = (raw['device_id'] ?? '').toString().trim();
          final brand = (raw['device_brand'] ?? '').toString().trim();
          final model = (raw['device_model'] ?? '').toString().trim();
          final name = (raw['device_name'] ?? '').toString().trim();
          final osName = (raw['os_name'] ?? 'Android').toString().trim();
          final osVersion = (raw['os_version'] ?? '').toString().trim();
          final appVersion = (raw['app_version'] ?? '').toString().trim();
          final appBuild = (raw['app_build'] ?? '').toString().trim();
          return DeviceIdentity(
            deviceId: id,
            deviceBrand: brand,
            deviceModel: model,
            deviceName: name.isNotEmpty ? name : 'Velo Force Android',
            osName: osName.isNotEmpty ? osName : 'Android',
            osVersion: osVersion,
            appVersion: appVersion,
            appBuild: appBuild,
          );
        }
      } catch (_) {
        // Fallback aman bila channel belum tersedia
      }
    }

    return DeviceIdentity(
      deviceId: '',
      deviceBrand: Platform.operatingSystem,
      deviceModel: '',
      deviceName: 'Velo Force (${Platform.operatingSystem})',
      osName: Platform.operatingSystem,
      osVersion: Platform.operatingSystemVersion,
      appVersion: '',
      appBuild: '',
    );
  }
}
