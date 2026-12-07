import 'dart:async';
import 'package:flutter/services.dart';

class DeviceLocationSnapshot {
  final bool permissionGranted;
  final double? latitude;
  final double? longitude;
  final double? accuracy;
  final bool isMockLocation;
  final String deviceInfo;

  const DeviceLocationSnapshot({
    this.permissionGranted = false,
    this.latitude,
    this.longitude,
    this.accuracy,
    this.isMockLocation = false,
    this.deviceInfo = 'WAHANA POS Mobile',
  });

  bool get hasCoordinates => latitude != null && longitude != null;
}

/// Service lokasi GPS native lewat MethodChannel (tanpa ketergantungan paket eksternal).
class LocationService {
  LocationService._();

  static const MethodChannel _channel = MethodChannel('wahana_pos/location');

  static Future<DeviceLocationSnapshot> captureCurrentLocation() async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMapMethod<dynamic, dynamic>('getCurrentLocation')
          .timeout(const Duration(seconds: 6));

      if (raw == null) {
        return const DeviceLocationSnapshot();
      }

      return DeviceLocationSnapshot(
        permissionGranted: raw['granted'] == true,
        latitude: _toDoubleOrNull(raw['latitude']),
        longitude: _toDoubleOrNull(raw['longitude']),
        accuracy: _toDoubleOrNull(raw['accuracy']),
        isMockLocation: raw['isMock'] == true,
        deviceInfo: (raw['deviceInfo'] ?? 'WAHANA POS Mobile').toString(),
      );
    } on MissingPluginException {
      return const DeviceLocationSnapshot();
    } on TimeoutException {
      return const DeviceLocationSnapshot();
    } catch (_) {
      return const DeviceLocationSnapshot();
    }
  }

  static double? _toDoubleOrNull(dynamic val) {
    if (val == null) return null;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString());
  }
}
