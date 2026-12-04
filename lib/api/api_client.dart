import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/mobile_menu.dart';
import 'session_manager.dart';

class LoginSuccessResult {
  final String token;
  final SalesProfile profile;
  final List<MobileMenuHeader>? menus;

  const LoginSuccessResult({
    required this.token,
    required this.profile,
    this.menus,
  });
}

class MeSyncResult {
  final SalesProfile profile;
  final List<MobileMenuHeader>? menus;

  const MeSyncResult({
    required this.profile,
    this.menus,
  });
}

class ApiFailure implements Exception {
  final String message;
  final String field;
  final bool unauthorized;

  const ApiFailure({
    required this.message,
    this.field = 'password',
    this.unauthorized = false,
  });

  @override
  String toString() => message;
}

/// HTTP Client murni dart:io (tanpa perlu package tambahan) untuk komunikasi ke VPS WAHANA POS.
class ApiClient {
  ApiClient._();

  static const String baseUrl = 'http://103.163.139.69';
  static const Duration _timeout = Duration(seconds: 12);

  static Uri _uri(String path) {
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$cleanBase$path');
  }

  static String _maskSensitiveJson(String raw) {
    return raw.replaceAllMapped(
      RegExp(
        r'"(password|current_password|new_password|new_password_confirmation|token)"\s*:\s*"([^"]*)"',
      ),
      (m) => '"${m.group(1)}":"***"',
    );
  }

  static void _logDebug(String message) {
    if (kDebugMode) {
      debugPrint(message);
    }
  }

  static Future<({int statusCode, String body})> _sendRequest({
    required String method,
    required String path,
    String? token,
    String? jsonBody,
    Duration timeout = _timeout,
  }) async {
    final Uri url = _uri(path);
    final Stopwatch sw = Stopwatch()..start();

    _logDebug(
      '┌── [API REQ] $method $url${token != null ? ' (Bearer Auth)' : ''}',
    );
    if (jsonBody != null && jsonBody.isNotEmpty) {
      _logDebug('│ Body: ${_maskSensitiveJson(jsonBody)}');
    }

    final HttpClient client = HttpClient()..connectionTimeout = timeout;
    try {
      final HttpClientRequest req =
          await client.openUrl(method, url).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=UTF-8',
      );
      if (token != null && token.trim().isNotEmpty) {
        req.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${token.trim()}',
        );
        req.headers.set('X-Mobile-Token', token.trim());
      }
      if (jsonBody != null) {
        final List<int> bytes = utf8.encode(jsonBody);
        req.contentLength = bytes.length;
        req.add(bytes);
      }

      final HttpClientResponse res = await req.close().timeout(timeout);
      final String responseBody =
          await res.transform(utf8.decoder).join().timeout(timeout);
      sw.stop();

      final String tag =
          (res.statusCode >= 200 && res.statusCode < 300) ? 'OK' : 'ERROR';
      _logDebug(
        '├── [API RES $tag] ${res.statusCode} (${sw.elapsedMilliseconds} ms) $method $path',
      );
      _logDebug('└── Body: ${_maskSensitiveJson(responseBody)}');

      return (statusCode: res.statusCode, body: responseBody);
    } catch (e) {
      sw.stop();
      _logDebug(
        '└── [API EXCEPTION] (${sw.elapsedMilliseconds} ms) $method $url -> $e',
      );
      rethrow;
    } finally {
      client.close(force: false);
    }
  }

  static Future<LoginSuccessResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _sendRequest(
        method: 'POST',
        path: '/api/mobile/login',
        jsonBody: jsonEncode({
          'email': email,
          'password': password,
          'device_name': _deviceLabel(),
        }),
      );

      Map<String, dynamic> jsonMap;
      try {
        jsonMap = jsonDecode(res.body) as Map<String, dynamic>;
      } catch (_) {
        throw ApiFailure(
          message: res.statusCode == 404
              ? 'Endpoint API belum ditemukan di server (404). Pastikan VPS sudah git pull & migrate.'
              : 'Respons server tidak dikenali (HTTP ${res.statusCode}).',
          field: 'email',
        );
      }

      final bool success = jsonMap['success'] == true;
      if (res.statusCode >= 200 && res.statusCode < 300 && success) {
        final data = jsonMap['data'] as Map<String, dynamic>;
        final token = (data['token'] ?? '').toString();
        final profile = _parseProfile(data);
        final menus = _parseMenusIfPresent(data);
        return LoginSuccessResult(token: token, profile: profile, menus: menus);
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? 'Login gagal (HTTP ${res.statusCode}).')
            .toString(),
        field: (jsonMap['field'] ?? 'password').toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(
        message: 'Waktu koneksi ke server habis. Coba lagi.',
        field: 'email',
      );
    } on SocketException {
      throw const ApiFailure(
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
        field: 'email',
      );
    } catch (e) {
      throw ApiFailure(
        message: 'Gangguan jaringan: $e',
        field: 'email',
      );
    }
  }

  static Future<SalesProfile> fetchMe(String token) async {
    final sync = await fetchMeWithMenus(token);
    return sync.profile;
  }

  static Future<MeSyncResult> fetchMeWithMenus(String token) async {
    try {
      final res = await _sendRequest(
        method: 'GET',
        path: '/api/mobile/me',
        token: token,
      );

      if (res.statusCode == 401) {
        String msg = 'Sesi login berakhir. Silakan masuk kembali.';
        try {
          final err = jsonDecode(res.body) as Map<String, dynamic>;
          msg = (err['message'] ?? msg).toString();
        } catch (_) {}
        throw ApiFailure(message: msg, unauthorized: true);
      }

      final jsonMap = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        final data = jsonMap['data'] as Map<String, dynamic>;
        return MeSyncResult(
          profile: _parseProfile(data),
          menus: _parseMenusIfPresent(data),
        );
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? 'Gagal memuat profil sales.').toString(),
      );
    } on ApiFailure {
      rethrow;
    } catch (e) {
      throw ApiFailure(message: e.toString());
    }
  }

  static List<MobileMenuHeader>? _parseMenusIfPresent(
    Map<String, dynamic> data,
  ) {
    if (!data.containsKey('menus')) return null;
    final raw = data['menus'];
    if (raw is! List) return null;
    return raw
        .whereType<Map>()
        .map((e) => MobileMenuHeader.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<String> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    try {
      final res = await _sendRequest(
        method: 'POST',
        path: '/api/mobile/change-password',
        token: token,
        jsonBody: jsonEncode({
          'current_password': currentPassword,
          'new_password': newPassword,
          'new_password_confirmation': confirmPassword,
        }),
      );

      if (res.statusCode == 401) {
        String msg = 'Sesi login berakhir. Silakan masuk kembali.';
        try {
          final err = jsonDecode(res.body) as Map<String, dynamic>;
          msg = (err['message'] ?? msg).toString();
        } catch (_) {}
        throw ApiFailure(message: msg, unauthorized: true);
      }

      Map<String, dynamic> jsonMap;
      try {
        jsonMap = jsonDecode(res.body) as Map<String, dynamic>;
      } catch (_) {
        throw ApiFailure(
          message: res.statusCode == 404
              ? 'Endpoint ubah password belum tersedia di server (404). Pastikan VPS sudah git pull.'
              : 'Respons server tidak dikenali (HTTP ${res.statusCode}).',
          field: 'current_password',
        );
      }

      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        return (jsonMap['message'] ?? 'Password berhasil diperbarui.')
            .toString();
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? 'Gagal memperbarui password.')
            .toString(),
        field: (jsonMap['field'] ?? 'current_password').toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(
        message: 'Waktu koneksi ke server habis. Coba lagi.',
        field: 'current_password',
      );
    } on SocketException {
      throw const ApiFailure(
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
        field: 'current_password',
      );
    } catch (e) {
      throw ApiFailure(
        message: 'Gangguan jaringan: $e',
        field: 'current_password',
      );
    }
  }

  static Future<void> logout(String? token) async {
    if (token == null || token.trim().isEmpty) return;
    try {
      await _sendRequest(
        method: 'POST',
        path: '/api/mobile/logout',
        token: token,
        jsonBody: '{}',
        timeout: const Duration(seconds: 6),
      );
    } catch (_) {
      // Abaikan bila offline saat keluar agar sesi lokal langsung bersih
    }
  }

  static SalesProfile _parseProfile(Map<String, dynamic> data) {
    final userObj = (data['user'] as Map<String, dynamic>?) ?? const {};
    final salesObj = (data['sales'] as Map<String, dynamic>?) ?? const {};

    String strOrDash(dynamic v, [String fallback = '-']) {
      final String s = (v ?? '').toString().trim();
      return s.isEmpty ? fallback : s;
    }

    final int userId = _toInt(userObj['id']);
    final String userName = (userObj['name'] ?? '').toString().trim();
    final String userEmail = strOrDash(userObj['email'], strOrDash(salesObj['email']));
    final String userPhone = (userObj['phone'] ?? '').toString().trim();

    final int salesId = _toInt(salesObj['id']);
    final String salesCode = strOrDash(salesObj['code']);
    final String salesName = strOrDash(salesObj['name'], userName.isEmpty ? '-' : userName);
    final String phone = strOrDash(
      salesObj['phone'],
      userPhone.isEmpty ? '-' : userPhone,
    );

    return SalesProfile(
      userId: userId,
      userName: userName,
      userEmail: userEmail,
      salesId: salesId,
      salesCode: salesCode,
      salesName: salesName,
      phone: phone,
      bakulkuPhone: strOrDash(salesObj['bakulku_phone']),
      ngrsType: strOrDash(salesObj['ngrs_type']),
      salesType: strOrDash(salesObj['sales_type']),
      salesLevel: strOrDash(salesObj['sales_level']),
      salesLimit: _toInt(salesObj['sales_limit']),
      sisaLimit: _toInt(salesObj['sisa_limit']),
      status: strOrDash(salesObj['status'], 'ACTIVE'),
      tapCode: (salesObj['tap_code'] ?? '').toString().trim(),
      tapName: strOrDash(salesObj['tap_name']),
      clusterCode: (salesObj['cluster_code'] ?? '').toString().trim(),
      clusterName: strOrDash(salesObj['cluster_name']),
      warehouseCode: (salesObj['warehouse_code'] ?? '').toString().trim(),
      warehouseName: strOrDash(salesObj['warehouse_name']),
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _deviceLabel() {
    if (kIsWeb) return 'WAHANA POS Flutter Web';
    return 'WAHANA POS Flutter (${Platform.operatingSystem})';
  }
}
