import 'dart:io';

import 'package:flutter/services.dart';

class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.deviceName,
  });

  final String deviceId;
  final String deviceName;
}

class DeviceInfoService {
  static const MethodChannel _channel = MethodChannel('wahana_pos/device');

  static Future<DeviceIdentity> getIdentity() async {
    if (Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMethod<dynamic>('getDeviceInfo');
        if (raw is Map) {
          final id = (raw['device_id'] ?? '').toString().trim();
          final name = (raw['device_name'] ?? '').toString().trim();
          if (name.isNotEmpty || id.isNotEmpty) {
            return DeviceIdentity(
              deviceId: id,
              deviceName: name.isNotEmpty ? name : 'Velo Force Android',
            );
          }
        }
      } catch (_) {
        // Fallback aman bila channel belum tersedia
      }
    }

    return DeviceIdentity(
      deviceId: '',
      deviceName: 'Velo Force (${Platform.operatingSystem})',
    );
  }
}
