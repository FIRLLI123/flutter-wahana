import 'dart:convert';

import 'package:flutter/services.dart';

class CameraCaptureResult {
  final bool success;
  final bool cancelled;
  final String? base64;
  final Uint8List? bytes;
  final String message;

  const CameraCaptureResult({
    required this.success,
    this.cancelled = false,
    this.base64,
    this.bytes,
    this.message = '',
  });
}

/// Service kamera native Android (MediaStore.ACTION_IMAGE_CAPTURE, tanpa galeri).
class CameraService {
  CameraService._();

  static const MethodChannel _channel = MethodChannel('wahana_pos/camera');

  static Future<CameraCaptureResult> capturePhoto() async {
    try {
      final res = await _channel
          .invokeMapMethod<dynamic, dynamic>('capturePhoto');
      if (res == null) {
        return const CameraCaptureResult(
          success: false,
          message: 'Tidak ada respons dari kamera.',
        );
      }

      final ok = res['success'] == true;
      final cancelled = res['cancelled'] == true;
      final b64 = res['base64']?.toString();
      if (ok && b64 != null && b64.isNotEmpty) {
        final decoded = base64Decode(b64);
        return CameraCaptureResult(
          success: true,
          base64: b64,
          bytes: decoded,
        );
      }

      return CameraCaptureResult(
        success: false,
        cancelled: cancelled,
        message: (res['message'] ?? 'Gagal mengambil foto.').toString(),
      );
    } on MissingPluginException {
      return const CameraCaptureResult(
        success: false,
        message: 'Fitur kamera native hanya tersedia di perangkat Android.',
      );
    } catch (e) {
      return CameraCaptureResult(
        success: false,
        message: 'Gangguan kamera: $e',
      );
    }
  }
}
