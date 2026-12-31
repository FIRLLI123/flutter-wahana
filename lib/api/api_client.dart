import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../config/app_version.dart';
import '../models/consignment_models.dart';
import '../models/dashboard_summary.dart';
import '../models/mobile_menu.dart';
import '../models/mobile_stats_models.dart';
import '../models/order_flow_models.dart';
import '../models/receivable_models.dart';
import '../models/stock_balance_models.dart';
import '../models/stock_movement_models.dart';
import '../models/stock_mutation_models.dart';
import '../services/app_update_service.dart';
import '../services/device_info_service.dart';
import '../widgets/force_update_dialog.dart';
import '../widgets/mobile_scope_filter.dart';
import '../models/visit_models.dart';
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
  final DashboardSummary? dashboard;

  const MeSyncResult({
    required this.profile,
    this.menus,
    this.dashboard,
  });
}

class ApiFailure implements Exception {
  final String message;
  final String field;
  final bool unauthorized;
  final bool canForceLogin;
  final String activeDevice;
  final String activeSince;

  const ApiFailure({
    required this.message,
    this.field = 'password',
    this.unauthorized = false,
    this.canForceLogin = false,
    this.activeDevice = '',
    this.activeSince = '',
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

  static bool _isRetryableConnectionError(Object e) {
    if (e is HttpException || e is SocketException) {
      final msg = e.toString().toLowerCase();
      return msg.contains('connection reset by peer') ||
          msg.contains('connection closed before full header') ||
          msg.contains('connection closed while receiving data') ||
          msg.contains('broken pipe') ||
          msg.contains('software caused connection abort');
    }
    return false;
  }

  static Future<({int statusCode, String body})> _sendRequest({
    required String method,
    required String path,
    String? token,
    String? jsonBody,
    Map<String, String>? extraHeaders,
    Duration timeout = _timeout,
  }) async {
    final Uri url = _uri(path);
    final bool isSafeGet = method.toUpperCase() == 'GET';
    final int maxAttempts = isSafeGet ? 2 : 1;

    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      final Stopwatch sw = Stopwatch()..start();

      _logDebug(
        '┌── [API REQ${attempt > 1 ? ' RETRY#$attempt' : ''}] $method $url${token != null ? ' (Bearer Auth)' : ''}',
      );
      if (jsonBody != null && jsonBody.isNotEmpty) {
        _logDebug('│ Body: ${_maskSensitiveJson(jsonBody)}');
      }

      final HttpClient client = HttpClient()..connectionTimeout = timeout;
      try {
        final HttpClientRequest req =
            await client.openUrl(method, url).timeout(timeout);
        req.persistentConnection = false;
        req.headers.set(HttpHeaders.connectionHeader, 'close');
        req.headers.set(HttpHeaders.acceptHeader, 'application/json');
        req.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/json; charset=UTF-8',
        );
        req.headers.set('X-App-Build', AppVersion.buildNumber.toString());
        if (token != null && token.trim().isNotEmpty) {
          req.headers.set(
            HttpHeaders.authorizationHeader,
            'Bearer ${token.trim()}',
          );
          req.headers.set('X-Mobile-Token', token.trim());
        }
        if (extraHeaders != null) {
          extraHeaders.forEach((k, v) {
            if (v.trim().isNotEmpty) {
              req.headers.set(k, v.trim());
            }
          });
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

        if (res.statusCode == 426) {
          try {
            final parsed = jsonDecode(responseBody) as Map<String, dynamic>;
            final data = parsed['data'];
            if (data is Map<String, dynamic>) {
              final release = AppReleaseInfo.fromJson(data);
              if (release.versionCode > 0 && release.downloadUrl.isNotEmpty) {
                ForceUpdateDialog.showFromGlobalInterceptor(release);
              }
            }
          } catch (_) {}
        }

        return (statusCode: res.statusCode, body: responseBody);
      } catch (e) {
        sw.stop();
        _logDebug(
          '└── [API EXCEPTION] (${sw.elapsedMilliseconds} ms) $method $url -> $e',
        );
        final bool isResetErr = _isRetryableConnectionError(e);
        if (isSafeGet && attempt < maxAttempts && isResetErr) {
          await Future<void>.delayed(const Duration(milliseconds: 350));
          continue;
        }
        if (isResetErr || e is HttpException) {
          throw const ApiFailure(
            message: 'Koneksi ke server terputus, silakan coba lagi.',
          );
        }
        rethrow;
      } finally {
        client.close(force: true);
      }
    }

    throw const ApiFailure(
      message: 'Koneksi ke server terputus, silakan coba lagi.',
    );
  }

  static Future<LoginSuccessResult> login({
    required String email,
    required String password,
    bool forceLogin = false,
  }) async {
    try {
      final device = await DeviceInfoService.getIdentity();
      final res = await _sendRequest(
        method: 'POST',
        path: '/api/mobile/login',
        jsonBody: jsonEncode({
          'email': email,
          'password': password,
          'force_login': forceLogin,
          'device_name': device.deviceName.isNotEmpty
              ? device.deviceName
              : _deviceLabel(),
          ...device.toLoginPayload(),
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
        canForceLogin:
            res.statusCode == 423 && jsonMap['can_force_login'] == true,
        activeDevice: (jsonMap['active_device'] ?? '').toString(),
        activeSince: (jsonMap['active_since'] ?? '').toString(),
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

  static Future<MeSyncResult> fetchMeWithMenus(
    String token, {
    int? clusterId,
    int? tapId,
    int? salesId,
  }) async {
    try {
      final device = await DeviceInfoService.getIdentity();
      final bool sendSync = DeviceInfoService.needsAutoSync(device);
      final Map<String, String> qp = {};
      if (clusterId != null) qp['cluster_id'] = '$clusterId';
      if (tapId != null) qp['tap_id'] = '$tapId';
      if (salesId != null) qp['sales_id'] = '$salesId';
      final String path = qp.isEmpty
          ? '/api/mobile/me'
          : '/api/mobile/me?${Uri(queryParameters: qp).query}';
      final res = await _sendRequest(
        method: 'GET',
        path: path,
        token: token,
        extraHeaders: sendSync ? device.toSyncHeaders() : null,
      );
      if (sendSync && res.statusCode >= 200 && res.statusCode < 300) {
        DeviceInfoService.markSynced(device);
      }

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
        final dynamic rawDashboard = data['dashboard'];
        return MeSyncResult(
          profile: _parseProfile(data),
          menus: _parseMenusIfPresent(data),
          dashboard: rawDashboard is Map
              ? DashboardMapper.fromMap(rawDashboard)
              : null,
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

  static Future<OrderFlowInitResult> fetchOrderFlowInit(String token) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/order/init',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return OrderFlowInitResult.fromJson(data);
  }

  static Future<CustomerSearchResponse> searchCustomers({
    required String token,
    required String query,
    bool pjpToday = false,
  }) async {
    final encoded = Uri.encodeQueryComponent(query.trim());
    final pjpParam = pjpToday ? '&pjp_today=1' : '';
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/customers/search?q=$encoded$pjpParam',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return CustomerSearchResponse.fromJson(data);
  }

  static Future<CustomerDashboardData> fetchCustomerDashboard({
    required String token,
    required int customerId,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/customers/$customerId/dashboard',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return CustomerDashboardData.fromJson(data);
  }

  static Future<CheckinOutcome> checkInCustomer({
    required String token,
    required int customerId,
    String orderChannel = 'FISIK',
    double? latitude,
    double? longitude,
    double? accuracy,
    bool isMockLocation = false,
    String? deviceInfo,
    String? notes,
  }) async {
    try {
      final res = await _sendRequest(
        method: 'POST',
        path: '/api/mobile/checkins/check-in',
        token: token,
        jsonBody: jsonEncode({
          'customer_id': customerId,
          'order_channel': orderChannel,
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'is_mock_location': isMockLocation,
          'device_info': deviceInfo ?? _deviceLabel(),
          'notes': notes,
        }),
      );

      if (res.statusCode == 401) {
        _throwUnauthorized(res.body);
      }

      final Map<String, dynamic> jsonMap = _decodeJsonOrThrow(res.body, res.statusCode);
      final Map<String, dynamic> data =
          (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};

      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        final rawCheckin = data['checkin'];
        return CheckinOutcome(
          success: true,
          alreadyCheckedIn: jsonMap['already_checked_in'] == true,
          message: (jsonMap['message'] ?? 'Check-in berhasil.').toString(),
          checkin: rawCheckin is Map
              ? ActiveCheckinInfo.fromJson(Map<String, dynamic>.from(rawCheckin))
              : null,
        );
      }

      if (res.statusCode == 409 && jsonMap['code'] == 'ACTIVE_CHECKIN_EXISTS') {
        final rawConflict = data['active_checkin'];
        return CheckinOutcome(
          success: false,
          message: (jsonMap['message'] ??
                  'Kamu harus checkout dulu di outlet sebelumnya.')
              .toString(),
          conflictActiveCheckin: rawConflict is Map
              ? ActiveCheckinInfo.fromJson(Map<String, dynamic>.from(rawConflict))
              : null,
        );
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? 'Gagal melakukan check-in.').toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(message: 'Waktu koneksi ke server habis.');
    } on SocketException {
      throw const ApiFailure(
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (e) {
      throw ApiFailure(message: 'Gangguan jaringan: $e');
    }
  }

  static Future<({String message, ActiveCheckinInfo? activeCheckin})>
      checkOutCustomer({
    required String token,
    int? checkinId,
    double? latitude,
    double? longitude,
    double? accuracy,
  }) async {
    try {
      final res = await _sendRequest(
        method: 'POST',
        path: '/api/mobile/checkins/checkout',
        token: token,
        jsonBody: jsonEncode({
          'checkin_id': checkinId,
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
        }),
      );

      if (res.statusCode == 401) {
        _throwUnauthorized(res.body);
      }

      final Map<String, dynamic> jsonMap = _decodeJsonOrThrow(res.body, res.statusCode);
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        final data =
            (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
        final rawActive = data['active_checkin'];
        return (
          message: (jsonMap['message'] ?? 'Checkout berhasil.').toString(),
          activeCheckin: rawActive is Map
              ? ActiveCheckinInfo.fromJson(Map<String, dynamic>.from(rawActive))
              : null,
        );
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? 'Gagal melakukan checkout.').toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(message: 'Waktu koneksi ke server habis.');
    } on SocketException {
      throw const ApiFailure(
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (e) {
      throw ApiFailure(message: 'Gangguan jaringan: $e');
    }
  }

  static Future<SalesActivitiesResponse> fetchActivities({
    required String token,
    String filter = 'today',
  }) async {
    final encoded = Uri.encodeQueryComponent(filter);
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/activities?filter=$encoded',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return SalesActivitiesResponse.fromJson(data);
  }

  static Future<SoCatalogResponse> fetchOrderCatalog({
    required String token,
    required int customerId,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/orders/catalog?customer_id=$customerId',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return SoCatalogResponse.fromJson(data);
  }

  static Future<SoSubmitResult> submitSalesOrder({
    required String token,
    required int customerId,
    required int checkinId,
    int? programId,
    int? soDescriptionId,
    String? notes,
    required List<({int productId, int quantity})> items,
  }) async {
    try {
      final res = await _sendRequest(
        method: 'POST',
        path: '/api/mobile/orders/submit',
        token: token,
        jsonBody: jsonEncode({
          'customer_id': customerId,
          'checkin_id': checkinId,
          'program_id': programId,
          'so_description_id': soDescriptionId,
          'notes': notes,
          'items': items
              .map((it) => {
                    'product_id': it.productId,
                    'quantity': it.quantity,
                  })
              .toList(),
        }),
      );

      if (res.statusCode == 401) {
        _throwUnauthorized(res.body);
      }

      final Map<String, dynamic> jsonMap =
          _decodeJsonOrThrow(res.body, res.statusCode);
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        final data =
            (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
        return SoSubmitResult.fromJson(data);
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? 'Gagal menerbitkan Sales Order.')
            .toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(message: 'Waktu koneksi ke server habis.');
    } on SocketException {
      throw const ApiFailure(
        message:
            'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (e) {
      throw ApiFailure(message: 'Gangguan jaringan: $e');
    }
  }

  static Future<DepositInitData> fetchDepositInit({
    required String token,
    required int customerId,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/deposits/init?customer_id=$customerId',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return DepositInitData.fromJson(data);
  }

  static Future<DepositSubmitResult> submitDeposit({
    required String token,
    required int customerId,
    String? depositType,
    String? finpaySubtype,
    int? amount,
    int? laAmount,
    int? finpayAmount,
    int? finpayRegAmount,
    int? finpayStAmount,
    int? checkinId,
    String? notes,
    String? externalRef,
  }) async {
    try {
      final bool isCombined = laAmount != null ||
          finpayAmount != null ||
          finpayRegAmount != null ||
          finpayStAmount != null;
      final res = await _sendRequest(
        method: 'POST',
        path: '/api/mobile/deposits/submit',
        token: token,
        jsonBody: jsonEncode({
          'customer_id': customerId,
          if (isCombined) ...{
            'la_amount': laAmount ?? 0,
            if (finpayRegAmount != null) 'finpay_reg_amount': finpayRegAmount,
            if (finpayStAmount != null) 'finpay_st_amount': finpayStAmount,
            if (finpayAmount != null && finpayRegAmount == null && finpayStAmount == null)
              'finpay_amount': finpayAmount,
          } else ...{
            'deposit_type': depositType ?? 'LA',
            if (finpaySubtype != null && finpaySubtype.isNotEmpty)
              'finpay_subtype': finpaySubtype,
            'amount': amount ?? 0,
          },
          if (checkinId != null) 'checkin_id': checkinId,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          if (externalRef != null && externalRef.trim().isNotEmpty)
            'external_ref': externalRef.trim(),
        }),
      );

      if (res.statusCode == 401) {
        _throwUnauthorized(res.body);
      }

      final Map<String, dynamic> jsonMap =
          _decodeJsonOrThrow(res.body, res.statusCode);
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        final data =
            (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
        return DepositSubmitResult.fromJson(data);
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? 'Gagal memproses Order Deposit.')
            .toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(message: 'Waktu koneksi ke server habis.');
    } on SocketException {
      throw const ApiFailure(
        message:
            'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (e) {
      throw ApiFailure(message: 'Gangguan jaringan: $e');
    }
  }

  static Future<DepositHistoryResponse> fetchDepositHistory({
    required String token,
    String preset = 'today',
    String? startDate,
    String? endDate,
    String depositType = 'ALL',
  }) async {
    final params = <String, String>{
      'preset': preset,
      'deposit_type': depositType,
    };
    if (startDate != null && startDate.isNotEmpty) {
      params['start_date'] = startDate;
    }
    if (endDate != null && endDate.isNotEmpty) {
      params['end_date'] = endDate;
    }
    final qs = params.entries
        .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/deposits/history?$qs',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return DepositHistoryResponse.fromJson(data);
  }

  // ===========================================================================
  // STOCK REQUEST API (Sales Request Stok & SPV Approval Stok)
  // ===========================================================================

  static Future<StockRequestCatalogData> fetchStockRequestProducts({
    required String token,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/stock-requests/products',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return StockRequestCatalogData.fromJson(data);
  }

  static Future<MyStockRequestsData> fetchMyStockRequests({
    required String token,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/stock-requests/my',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return MyStockRequestsData.fromJson(data);
  }

  static Future<({String message, StockRequestRecord? record})>
      submitStockRequest({
    required String token,
    required List<({int productId, int quantity})> items,
    String? notes,
  }) async {
    return _postStockRequestAction(
      token: token,
      path: '/api/mobile/stock-requests/submit',
      body: {
        'items': items
            .map((e) => {'product_id': e.productId, 'quantity': e.quantity})
            .toList(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      fallbackErr: 'Gagal mengajukan Request Stok.',
    );
  }

  static Future<({String message, StockRequestRecord? record})>
      resubmitStockRequest({
    required String token,
    required int requestId,
    required List<({int productId, int quantity})> items,
    String? notes,
  }) async {
    return _postStockRequestAction(
      token: token,
      path: '/api/mobile/stock-requests/$requestId/resubmit',
      body: {
        'items': items
            .map((e) => {'product_id': e.productId, 'quantity': e.quantity})
            .toList(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      fallbackErr: 'Gagal mengajukan ulang Request Stok.',
    );
  }

  static Future<String> cancelStockRequest({
    required String token,
    required int requestId,
  }) async {
    final res = await _postStockRequestAction(
      token: token,
      path: '/api/mobile/stock-requests/$requestId/cancel',
      body: const {},
      fallbackErr: 'Gagal membatalkan Request Stok.',
    );
    return res.message;
  }

  static Future<SpvStockRequestsData> fetchSpvStockRequests({
    required String token,
    String tab = 'pending',
  }) async {
    final encoded = Uri.encodeQueryComponent(tab);
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/stock-requests/spv-list?tab=$encoded',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return SpvStockRequestsData.fromJson(data);
  }

  static Future<({String message, StockRequestRecord? record})>
      spvActionStockRequest({
    required String token,
    required int requestId,
    required String action, // APPROVE | REJECT
    String? notes,
  }) async {
    return _postStockRequestAction(
      token: token,
      path: '/api/mobile/stock-requests/$requestId/spv-action',
      body: {
        'action': action,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      fallbackErr: 'Gagal memproses approval Request Stok.',
    );
  }

  static Future<({String message, StockRequestRecord? record})>
      _postStockRequestAction({
    required String token,
    required String path,
    required Map<String, dynamic> body,
    required String fallbackErr,
  }) async {
    try {
      final res = await _sendRequest(
        method: 'POST',
        path: path,
        token: token,
        jsonBody: jsonEncode(body),
      );

      if (res.statusCode == 401) {
        _throwUnauthorized(res.body);
      }

      final Map<String, dynamic> jsonMap =
          _decodeJsonOrThrow(res.body, res.statusCode);
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        final rawData = jsonMap['data'];
        return (
          message: (jsonMap['message'] ?? 'Berhasil.').toString(),
          record: rawData is Map
              ? StockRequestRecord.fromJson(Map<String, dynamic>.from(rawData))
              : null,
        );
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? fallbackErr).toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(message: 'Waktu koneksi ke server habis.');
    } on SocketException {
      throw const ApiFailure(
        message:
            'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (e) {
      throw ApiFailure(message: 'Gangguan jaringan: $e');
    }
  }

  static Future<Map<String, dynamic>> _authorizedGetJson({
    required String path,
    required String token,
  }) async {
    try {
      final res = await _sendRequest(
        method: 'GET',
        path: path,
        token: token,
      );

      if (res.statusCode == 401) {
        _throwUnauthorized(res.body);
      }

      final Map<String, dynamic> jsonMap = _decodeJsonOrThrow(res.body, res.statusCode);
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        return jsonMap;
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? 'Gagal memuat data (HTTP ${res.statusCode}).')
            .toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(message: 'Waktu koneksi ke server habis.');
    } on SocketException {
      throw const ApiFailure(
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (e) {
      throw ApiFailure(message: 'Gangguan jaringan: $e');
    }
  }

  static Future<Map<String, dynamic>> _authorizedPostJson({
    required String path,
    required String token,
    required Map<String, dynamic> body,
  }) async {
    try {
      final res = await _sendRequest(
        method: 'POST',
        path: path,
        token: token,
        jsonBody: jsonEncode(body),
      );

      if (res.statusCode == 401) {
        _throwUnauthorized(res.body);
      }

      final Map<String, dynamic> jsonMap =
          _decodeJsonOrThrow(res.body, res.statusCode);
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        return jsonMap;
      }

      throw ApiFailure(
        message: (jsonMap['message'] ??
                'Gagal memproses permintaan (HTTP ${res.statusCode}).')
            .toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(message: 'Waktu koneksi ke server habis.');
    } on SocketException {
      throw const ApiFailure(
        message:
            'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (e) {
      throw ApiFailure(message: 'Gangguan jaringan: $e');
    }
  }

  static Never _throwUnauthorized(String body) {
    String msg = 'Sesi login berakhir. Silakan masuk kembali.';
    try {
      final err = jsonDecode(body) as Map<String, dynamic>;
      msg = (err['message'] ?? msg).toString();
    } catch (_) {}
    throw ApiFailure(message: msg, unauthorized: true);
  }

  static Map<String, dynamic> _decodeJsonOrThrow(String body, int statusCode) {
    try {
      return jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiFailure(
        message: statusCode == 404
            ? 'Endpoint API belum ditemukan di server (404). Pastikan VPS sudah git pull & migrate.'
            : 'Respons server tidak dikenali (HTTP $statusCode).',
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

  static Future<MobileScopeFiltersData> fetchScopeFilters(String token) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/scope-filters',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return MobileScopeFiltersData.fromJson(data);
  }

  static Future<SalesHistoryResponse> fetchOrderHistory({
    required String token,
    required String preset,
    String? startDate,
    String? endDate,
    int? clusterId,
    int? tapId,
    int? salesId,
  }) async {
    final Map<String, String> qp = {'preset': preset};
    if (startDate != null && startDate.isNotEmpty) {
      qp['start_date'] = startDate;
    }
    if (endDate != null && endDate.isNotEmpty) {
      qp['end_date'] = endDate;
    }
    if (clusterId != null) {
      qp['cluster_id'] = '$clusterId';
    }
    if (tapId != null) {
      qp['tap_id'] = '$tapId';
    }
    if (salesId != null) {
      qp['sales_id'] = '$salesId';
    }
    final String query = Uri(queryParameters: qp).query;
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/orders/history?$query',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return SalesHistoryResponse.fromJson(data);
  }

  static Future<StockMovementInitResponse> fetchStockMovementInit({
    required String token,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/stock-movements/init',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return StockMovementInitResponse.fromJson(data);
  }

  static Future<StockMovementListResponse> fetchStockMovements({
    required String token,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/stock-movements',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return StockMovementListResponse.fromJson(data);
  }

  static Future<String> sendStockMovement({
    required String token,
    required int targetSalesId,
    required List<Map<String, dynamic>> items,
    String notes = '',
  }) async {
    final jsonMap = await _authorizedPostJson(
      path: '/api/mobile/stock-movements/send',
      token: token,
      body: {
        'target_sales_id': targetSalesId,
        'items': items,
        'notes': notes,
      },
    );
    return (jsonMap['message'] ?? 'Stok berhasil dikirim.').toString();
  }

  static Future<String> approveStockMovement({
    required String token,
    required int movementId,
  }) async {
    final jsonMap = await _authorizedPostJson(
      path: '/api/mobile/stock-movements/$movementId/approve',
      token: token,
      body: const {},
    );
    return (jsonMap['message'] ?? 'Stok masuk berhasil diterima.').toString();
  }

  static Future<String> rejectStockMovement({
    required String token,
    required int movementId,
    required String reason,
  }) async {
    final jsonMap = await _authorizedPostJson(
      path: '/api/mobile/stock-movements/$movementId/reject',
      token: token,
      body: {'reason': reason},
    );
    return (jsonMap['message'] ?? 'Stok masuk berhasil ditolak.').toString();
  }

  static Future<String> cancelStockMovement({
    required String token,
    required int movementId,
  }) async {
    final jsonMap = await _authorizedPostJson(
      path: '/api/mobile/stock-movements/$movementId/cancel',
      token: token,
      body: const {},
    );
    return (jsonMap['message'] ?? 'Kiriman stok dibatalkan.').toString();
  }

  static Future<MobileStatsResponse> fetchStats({
    required String token,
    String period = '7D',
  }) async {
    final String qs = Uri(queryParameters: {'period': period}).query;
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/stats?$qs',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return MobileStatsResponse.fromJson(data);
  }

  static Future<ReceivableListResponse> fetchReceivables({
    required String token,
    String category = 'ALL',
    bool overdueOnly = false,
    int? tapId,
    int? spvId,
    int? salesId,
    String query = '',
    int page = 1,
    int perPage = 20,
  }) async {
    final Map<String, String> qp = {
      'category': category,
      'overdue_only': overdueOnly ? '1' : '0',
      'page': page.toString(),
      'per_page': perPage.toString(),
    };
    if (tapId != null && tapId > 0) qp['tap_id'] = tapId.toString();
    if (spvId != null && spvId > 0) qp['spv_id'] = spvId.toString();
    if (salesId != null && salesId > 0) qp['sales_id'] = salesId.toString();
    if (query.trim().isNotEmpty) qp['q'] = query.trim();

    final String qs = Uri(queryParameters: qp).query;
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/receivables?$qs',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ReceivableListResponse.fromJson(data);
  }

  static Future<StockBalanceListResponse> fetchStockBalances({
    required String token,
    bool includeZero = false,
    String type = 'ALL',
    int? tapId,
    String warehouseType = 'ALL',
    int? spvId,
    int? salesId,
    int? warehouseId,
    String query = '',
    int page = 1,
    int perPage = 25,
  }) async {
    final Map<String, String> qp = {
      'include_zero': includeZero ? '1' : '0',
      'type': type,
      'warehouse_type': warehouseType,
      'page': page.toString(),
      'per_page': perPage.toString(),
    };
    if (tapId != null && tapId > 0) qp['tap_id'] = tapId.toString();
    if (spvId != null && spvId > 0) qp['spv_id'] = spvId.toString();
    if (salesId != null && salesId > 0) qp['sales_id'] = salesId.toString();
    if (warehouseId != null && warehouseId > 0) {
      qp['warehouse_id'] = warehouseId.toString();
    }
    if (query.trim().isNotEmpty) qp['q'] = query.trim();

    final String qs = Uri(queryParameters: qp).query;
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/stock-balances?$qs',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return StockBalanceListResponse.fromJson(data);
  }

  static Future<StockMutationFiltersResponse> fetchStockMutationFilters({
    required String token,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/stock-mutations/filters',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return StockMutationFiltersResponse.fromJson(data);
  }

  static Future<StockMutationListResponse> fetchStockMutations({
    required String token,
    String range = '7D',
    String? startDate,
    String? endDate,
    String mutationType = 'ALL',
    int? tapId,
    String warehouseType = 'ALL',
    int? spvId,
    int? salesId,
    int? warehouseId,
    String query = '',
    int page = 1,
    int perPage = 25,
  }) async {
    final Map<String, String> qp = {
      'range': range,
      'mutation_type': mutationType,
      'warehouse_type': warehouseType,
      'page': page.toString(),
      'per_page': perPage.toString(),
    };
    if (startDate != null && startDate.isNotEmpty) qp['start_date'] = startDate;
    if (endDate != null && endDate.isNotEmpty) qp['end_date'] = endDate;
    if (tapId != null && tapId > 0) qp['tap_id'] = tapId.toString();
    if (spvId != null && spvId > 0) qp['spv_id'] = spvId.toString();
    if (salesId != null && salesId > 0) qp['sales_id'] = salesId.toString();
    if (warehouseId != null && warehouseId > 0) {
      qp['warehouse_id'] = warehouseId.toString();
    }
    if (query.trim().isNotEmpty) qp['q'] = query.trim();

    final String qs = Uri(queryParameters: qp).query;
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/stock-mutations?$qs',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return StockMutationListResponse.fromJson(data);
  }

  static Future<VisitCallPlanResponse> fetchVisitCallPlan({
    required String token,
    int? salesId,
    String day = 'TODAY',
    String status = 'ALL',
    String query = '',
    int page = 1,
    int perPage = 20,
  }) async {
    final Map<String, String> qp = {
      'day': day,
      'status': status,
      'page': page.toString(),
      'per_page': perPage.toString(),
    };
    if (salesId != null && salesId > 0) {
      qp['sales_id'] = salesId.toString();
    }
    if (query.trim().isNotEmpty) {
      qp['q'] = query.trim();
    }
    final String qs = Uri(queryParameters: qp).query;
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/visits/call-plan?$qs',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return VisitCallPlanResponse.fromJson(data);
  }

  static Future<OutletListResponse> fetchOutletList({
    required String token,
    int page = 1,
    int perPage = 20,
    String search = '',
    String pjpFilter = 'ALL',
  }) async {
    final Map<String, String> qp = {
      'page': page.toString(),
      'per_page': perPage.toString(),
      'pjp_filter': pjpFilter,
    };
    if (search.trim().isNotEmpty) {
      qp['search'] = search.trim();
    }
    final String query = Uri(queryParameters: qp).query;
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/outlets?$query',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return OutletListResponse.fromJson(data);
  }

  static Future<({String tapName, String salesName, List<RegionOption> provinces})>
      fetchOutletProvinces({required String token}) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/outlet-requests/provinces',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final raw = data['provinces'];
    final list = raw is List
        ? raw
            .whereType<Map>()
            .map((e) => RegionOption.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <RegionOption>[];
    return (
      tapName: (data['tap_name'] ?? '-').toString(),
      salesName: (data['sales_name'] ?? '-').toString(),
      provinces: list,
    );
  }

  static Future<List<RegionOption>> fetchOutletCities({
    required String token,
    required int provinsiId,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/outlet-requests/cities?provinsi_id=$provinsiId',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final raw = data['cities'];
    return raw is List
        ? raw
            .whereType<Map>()
            .map((e) => RegionOption.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <RegionOption>[];
  }

  static Future<List<RegionOption>> fetchOutletDistricts({
    required String token,
    required int kotaKabId,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/outlet-requests/districts?kota_kab_id=$kotaKabId',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final raw = data['districts'];
    return raw is List
        ? raw
            .whereType<Map>()
            .map((e) => RegionOption.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <RegionOption>[];
  }

  static Future<MyOutletRequestsData> fetchMyOutletRequests({
    required String token,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/outlet-requests/my',
      token: token,
    );
    final data =
        (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return MyOutletRequestsData.fromJson(data);
  }

  static Future<({String message, String requestCode})> submitOutletRequest({
    required String token,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final res = await _sendRequest(
        method: 'POST',
        path: '/api/mobile/outlet-requests/submit',
        token: token,
        jsonBody: jsonEncode(payload),
      );

      if (res.statusCode == 401) {
        _throwUnauthorized(res.body);
      }

      final Map<String, dynamic> jsonMap =
          _decodeJsonOrThrow(res.body, res.statusCode);
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          jsonMap['success'] == true) {
        final data =
            (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
        return (
          message: (jsonMap['message'] ?? 'Pengajuan outlet berhasil dikirim.')
              .toString(),
          requestCode: (data['request_code'] ?? '-').toString(),
        );
      }

      throw ApiFailure(
        message: (jsonMap['message'] ?? 'Gagal mengirim pengajuan outlet.')
            .toString(),
      );
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(message: 'Waktu koneksi ke server habis.');
    } on SocketException {
      throw const ApiFailure(
        message:
            'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (e) {
      throw ApiFailure(message: 'Gangguan jaringan: $e');
    }
  }

  // =========================================================================
  // MODUL KONSINYASI (KN / SO KONSINYASI / AUTO-RETUR RK)
  // =========================================================================

  static Future<ConsignmentListResponse> fetchConsignments({
    required String token,
    String tab = 'open',
    String query = '',
    int? salesId,
  }) async {
    final params = <String, String>{'tab': tab};
    if (query.trim().isNotEmpty) params['q'] = query.trim();
    if (salesId != null && salesId > 0) params['sales_id'] = salesId.toString();

    final qs = Uri(queryParameters: params).query;
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/consignments?$qs',
      token: token,
    );
    final data = (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ConsignmentListResponse.fromJson(data);
  }

  static Future<ConsignmentCreateInitResponse> fetchConsignmentCreateInit({
    required String token,
    String query = '',
  }) async {
    final qs = query.trim().isNotEmpty
        ? '?${Uri(queryParameters: {'q': query.trim()}).query}'
        : '';
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/consignments/create-init$qs',
      token: token,
    );
    final data = (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ConsignmentCreateInitResponse.fromJson(data);
  }

  static Future<({String message, ConsignmentRecord? consignment})>
      submitConsignment({
    required String token,
    required int customerId,
    required String expiredDate,
    required List<Map<String, dynamic>> items,
    required String photoBase64,
    String? notes,
  }) async {
    final jsonMap = await _authorizedPostJson(
      path: '/api/mobile/consignments/submit',
      token: token,
      body: {
        'customer_id': customerId,
        'expired_date': expiredDate,
        'items': items,
        'photo_base64': photoBase64,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    final data = (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final cRaw = data['consignment'];
    return (
      message: (jsonMap['message'] ?? 'Konsinyasi berhasil dibuat.').toString(),
      consignment: cRaw is Map
          ? ConsignmentRecord.fromJson(Map<String, dynamic>.from(cRaw))
          : null,
    );
  }

  static Future<ConsignmentSettleInitResponse> fetchConsignmentSettleInit({
    required String token,
    required int consignmentId,
  }) async {
    final jsonMap = await _authorizedGetJson(
      path: '/api/mobile/consignments/$consignmentId/settle-init',
      token: token,
    );
    final data = (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ConsignmentSettleInitResponse.fromJson(data);
  }

  static Future<ConsignmentSettleResult> settleConsignment({
    required String token,
    required int consignmentId,
    required List<Map<String, dynamic>> soldItems,
    int? programId,
    String? notes,
  }) async {
    final jsonMap = await _authorizedPostJson(
      path: '/api/mobile/consignments/$consignmentId/settle',
      token: token,
      body: {
        'sold_items': soldItems,
        if (programId != null && programId > 0) 'program_id': programId,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    final data = (jsonMap['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rRaw = data['so_receipt'];
    return ConsignmentSettleResult(
      message: (jsonMap['message'] ?? 'Konsinyasi berhasil diproses.').toString(),
      docNumber: (data['doc_number'] ?? '-').toString(),
      status: (data['status'] ?? '').toString(),
      soldQty: _toInt(data['sold_qty']),
      returnedQty: _toInt(data['returned_qty']),
      soNumber: data['so_number']?.toString(),
      returnDocNumber: data['return_doc_number']?.toString(),
      soReceipt: rRaw is Map
          ? SoSubmitResult.fromJson(Map<String, dynamic>.from(rRaw))
          : null,
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _deviceLabel() {
    if (kIsWeb) return 'Velo Force Web';
    return 'Velo Force (${Platform.operatingSystem})';
  }
}
