import 'dart:convert';
import 'package:flutter/services.dart';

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
  }) async {
    final map = <String, dynamic>{
      ...profile.toMap(),
    };
    if (menus != null) {
      map['menus_json'] =
          jsonEncode(menus.map((m) => m.toJson()).toList());
    }
    await _writeAll(map);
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

  static Future<void> clearSession() async {
    _memoryFallback.clear();
    try {
      await _channel.invokeMethod<void>('clear');
    } on MissingPluginException {
      // Fallback memori
    } catch (_) {}
  }
}
