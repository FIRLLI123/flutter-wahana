import 'dart:convert';
import 'package:flutter/services.dart';

import '../models/dashboard_summary.dart';
import '../models/mobile_menu.dart';

class SalesProfile {
  final int userId;
  final String userName;
  final String userEmail;
  final int salesId;
  final String salesCode;
  final String salesName;
  final String phone;
  final String bakulkuPhone;
  final String ngrsType;
  final String salesType;
  final String salesLevel;
  final int salesLimit;
  final int sisaLimit;
  final String status;
  final String tapCode;
  final String tapName;
  final String clusterCode;
  final String clusterName;
  final String warehouseCode;
  final String warehouseName;

  const SalesProfile({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.salesId,
    required this.salesCode,
    required this.salesName,
    this.phone = '-',
    this.bakulkuPhone = '-',
    this.ngrsType = '-',
    this.salesType = '-',
    this.salesLevel = '-',
    this.salesLimit = 0,
    this.sisaLimit = 0,
    this.status = 'ACTIVE',
    this.tapCode = '',
    required this.tapName,
    this.clusterCode = '',
    required this.clusterName,
    this.warehouseCode = '',
    this.warehouseName = '-',
  });

  String get formattedClusterLabel {
    final String trimmed = clusterName.trim();
    if (trimmed.isEmpty || trimmed == '-') {
      return 'Cluster -';
    }
    if (trimmed.toLowerCase().startsWith('cluster ')) {
      return trimmed;
    }
    return 'Cluster $trimmed';
  }

  String get initials {
    final String source = salesName.trim().isNotEmpty && salesName.trim() != '-'
        ? salesName.trim()
        : userName.trim();
    if (source.isEmpty) return '';
    final List<String> parts =
        source.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) {
      final String w = parts[0];
      return (w.length >= 2 ? w.substring(0, 2) : w).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  String get formattedRoleBadge {
    final String t = salesType.trim();
    final String l = salesLevel.trim();
    final bool hasT = t.isNotEmpty && t != '-';
    final bool hasL = l.isNotEmpty && l != '-' && l.toUpperCase() != t.toUpperCase();
    if (hasT && hasL) return '$t • $l';
    if (hasT) return t;
    if (hasL) return l;
    return 'SALES';
  }

  String get formattedDigipos {
    final String bp = bakulkuPhone.trim();
    final String nt = ngrsType.trim();
    if (bp.isEmpty || bp == '-') return '-';
    if (nt.isNotEmpty && nt != '-') return '$bp ($nt)';
    return bp;
  }

  Map<String, dynamic> toMap() => {
        'user_id': userId,
        'user_name': userName,
        'user_email': userEmail,
        'sales_id': salesId,
        'sales_code': salesCode,
        'sales_name': salesName,
        'phone': phone,
        'bakulku_phone': bakulkuPhone,
        'ngrs_type': ngrsType,
        'sales_type': salesType,
        'sales_level': salesLevel,
        'sales_limit': salesLimit,
        'sisa_limit': sisaLimit,
        'status': status,
        'tap_code': tapCode,
        'tap_name': tapName,
        'cluster_code': clusterCode,
        'cluster_name': clusterName,
        'warehouse_code': warehouseCode,
        'warehouse_name': warehouseName,
      };

  factory SalesProfile.fromMap(Map<dynamic, dynamic> map) {
    int toInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? 0;
    }

    String nonEmpty(dynamic v, [String fallback = '-']) {
      final String s = (v ?? '').toString().trim();
      return s.isEmpty ? fallback : s;
    }

    return SalesProfile(
      userId: toInt(map['user_id']),
      userName: (map['user_name'] ?? '').toString(),
      userEmail: nonEmpty(map['user_email']),
      salesId: toInt(map['sales_id']),
      salesCode: nonEmpty(map['sales_code']),
      salesName: nonEmpty(map['sales_name']),
      phone: nonEmpty(map['phone']),
      bakulkuPhone: nonEmpty(map['bakulku_phone']),
      ngrsType: nonEmpty(map['ngrs_type']),
      salesType: nonEmpty(map['sales_type']),
      salesLevel: nonEmpty(map['sales_level']),
      salesLimit: toInt(map['sales_limit']),
      sisaLimit: toInt(map['sisa_limit']),
      status: nonEmpty(map['status'], 'ACTIVE'),
      tapCode: (map['tap_code'] ?? '').toString(),
      tapName: nonEmpty(map['tap_name']),
      clusterCode: (map['cluster_code'] ?? '').toString(),
      clusterName: nonEmpty(map['cluster_name']),
      warehouseCode: (map['warehouse_code'] ?? '').toString(),
      warehouseName: nonEmpty(map['warehouse_name']),
    );
  }
}

/// Manajemen sesi login menggunakan native SharedPreferences (Android) / UserDefaults (iOS)
/// melalui MethodChannel ringan + fallback memori untuk unit/widget test.
class SavedPrinterConfig {
  final String name;
  final String macAddress;
  final int paperWidthMm; // 58 atau 80

  const SavedPrinterConfig({
    required this.name,
    required this.macAddress,
    this.paperWidthMm = 58,
  });

  bool get isConfigured => macAddress.trim().isNotEmpty;
}

class SavedLoginCredentials {
  final String email;
  final String password;
  final bool rememberMe;

  const SavedLoginCredentials({
    required this.email,
    required this.password,
    required this.rememberMe,
  });

  bool get hasCredentials => email.trim().isNotEmpty;
}

class SessionManager {
  SessionManager._();

  static const MethodChannel _channel = MethodChannel('wahana_pos/prefs');
  static final Map<String, dynamic> _memoryFallback = <String, dynamic>{};

  static Future<Map<dynamic, dynamic>> _readAll() async {
    try {
      final result = await _channel.invokeMapMethod<dynamic, dynamic>('getAll');
      if (result != null) {
        _memoryFallback
          ..clear()
          ..addAll(result.map((k, v) => MapEntry(k.toString(), v)));
        return result;
      }
    } on MissingPluginException {
      // Fallback memori saat dijalankan pada flutter test atau desktop
    } catch (_) {}
    return Map<dynamic, dynamic>.from(_memoryFallback);
  }

  static Future<void> _writeAll(Map<String, dynamic> values) async {
    _memoryFallback.addAll(values);
    try {
      await _channel.invokeMethod<void>('saveAll', values);
    } on MissingPluginException {
      // Fallback memori
    } catch (_) {}
  }

  static Future<String?> getToken() async {
    final all = await _readAll();
    final token = all['auth_token']?.toString();
    if (token == null || token.trim().isEmpty) return null;
    return token.trim();
  }

  static Future<bool> isLoggedIn() async {
    return (await getToken()) != null;
  }

  static Future<void> saveLoginSession(
    String token,
    SalesProfile profile, {
    List<MobileMenuHeader>? menus,
  }) async {
    final map = <String, dynamic>{
      'auth_token': token.trim(),
      ...profile.toMap(),
    };
    if (menus != null) {
      map['menus_json'] =
          jsonEncode(menus.map((m) => m.toJson()).toList());
    }
    await _writeAll(map);
  }

  static Future<void> updateProfile(
    SalesProfile profile, {
    List<MobileMenuHeader>? menus,
    DashboardSummary? dashboard,
  }) async {
    final map = <String, dynamic>{
      ...profile.toMap(),
    };
    if (menus != null) {
      map['menus_json'] =
          jsonEncode(menus.map((m) => m.toJson()).toList());
    }
    if (dashboard != null) {
      map['dashboard_summary_json'] = dashboard.toJsonString();
    }
    await _writeAll(map);
  }

  static Future<DashboardSummary?> getCachedDashboardSummary() async {
    final all = await _readAll();
    final raw = all['dashboard_summary_json']?.toString();
    return DashboardSummary.fromJsonString(raw);
  }

  static String _todayIsoKey() {
    final DateTime now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  /// Mengambil jumlah notifikasi hari ini yang sudah dibaca user.
  static Future<int> getNotifSeenCountToday() async {
    final all = await _readAll();
    final String savedDate = (all['notif_seen_date'] ?? '').toString().trim();
    if (savedDate != _todayIsoKey()) return 0;
    return int.tryParse((all['notif_seen_count'] ?? '0').toString()) ?? 0;
  }

  /// Menandai seluruh notifikasi hari ini (hingga [totalCount]) sebagai sudah dibaca.
  static Future<void> markNotifSeenToday(int totalCount) async {
    final int safeCount = totalCount < 0 ? 0 : totalCount;
    await _writeAll({
      'notif_seen_date': _todayIsoKey(),
      'notif_seen_count': safeCount,
    });
  }

  static Future<List<MobileMenuHeader>> getCachedMenus() async {
    final all = await _readAll();
    final raw = all['menus_json']?.toString();
    if (raw == null || raw.trim().isEmpty) {
      return MobileMenuHeader.defaultFallbackMenus();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => MobileMenuHeader.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    return MobileMenuHeader.defaultFallbackMenus();
  }

  static Future<SalesProfile> getCachedProfile() async {
    final all = await _readAll();
    return SalesProfile.fromMap(all);
  }

  static Future<SavedPrinterConfig> getSavedPrinter() async {
    final all = await _readAll();
    final name = (all['printer_name'] ?? '').toString().trim();
    final mac = (all['printer_mac'] ?? '').toString().trim();
    final rawWidth = int.tryParse((all['printer_paper_mm'] ?? '58').toString()) ?? 58;
    return SavedPrinterConfig(
      name: name,
      macAddress: mac,
      paperWidthMm: rawWidth == 80 ? 80 : 58,
    );
  }

  static Future<void> savePrinter(SavedPrinterConfig config) async {
    await _writeAll({
      'printer_name': config.name.trim(),
      'printer_mac': config.macAddress.trim(),
      'printer_paper_mm': config.paperWidthMm == 80 ? 80 : 58,
    });
  }

  static Future<void> clearSavedPrinter() async {
    final current = await getSavedPrinter();
    await _writeAll({
      'printer_name': '',
      'printer_mac': '',
      'printer_paper_mm': current.paperWidthMm,
    });
  }

  static Future<SavedLoginCredentials> getSavedCredentials() async {
    final all = await _readAll();
    final dynamic rawFlag = all['remember_me'];
    final bool remember = rawFlag == null
        ? true
        : (rawFlag == true || rawFlag.toString() == 'true' || rawFlag == 1);
    final String email = (all['remember_email'] ?? '').toString().trim();
    String password = '';
    final String encPass = (all['remember_pass_b64'] ?? '').toString().trim();
    if (encPass.isNotEmpty) {
      try {
        password = utf8.decode(base64Decode(encPass));
      } catch (_) {
        password = '';
      }
    }
    return SavedLoginCredentials(
      email: email,
      password: password,
      rememberMe: remember,
    );
  }

  static Future<void> saveCredentials({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    if (!rememberMe) {
      await _writeAll({
        'remember_me': false,
        'remember_email': '',
        'remember_pass_b64': '',
      });
      return;
    }
    await _writeAll({
      'remember_me': true,
      'remember_email': email.trim(),
      'remember_pass_b64': base64Encode(utf8.encode(password)),
    });
  }

  static Future<void> updateSavedPasswordIfRemembered(
    String newPassword,
  ) async {
    final saved = await getSavedCredentials();
    if (saved.rememberMe && saved.email.isNotEmpty) {
      await saveCredentials(
        email: saved.email,
        password: newPassword,
        rememberMe: true,
      );
    }
  }

  static Future<void> clearSession() async {
    // Pertahankan konfigurasi printer Bluetooth & kredensial "Ingat saya" meskipun user logout / sesi habis
    final savedPrinter = await getSavedPrinter();
    final savedCreds = await getSavedCredentials();
    _memoryFallback.clear();
    try {
      await _channel.invokeMethod<void>('clear');
    } on MissingPluginException {
      // Fallback memori
    } catch (_) {}

    if (savedPrinter.isConfigured || savedPrinter.paperWidthMm != 58) {
      await savePrinter(savedPrinter);
    }
    if (savedCreds.rememberMe && savedCreds.hasCredentials) {
      await saveCredentials(
        email: savedCreds.email,
        password: savedCreds.password,
        rememberMe: true,
      );
    } else if (!savedCreds.rememberMe) {
      await saveCredentials(
        email: '',
        password: '',
        rememberMe: false,
      );
    }
  }
}
