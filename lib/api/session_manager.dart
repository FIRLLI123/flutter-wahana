import 'package:flutter/services.dart';

class SalesProfile {
  final int userId;
  final String userName;
  final String userEmail;
  final int salesId;
  final String salesCode;
  final String salesName;
  final String tapName;
  final String clusterName;

  const SalesProfile({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.salesId,
    required this.salesCode,
    required this.salesName,
    required this.tapName,
    required this.clusterName,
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

  Map<String, dynamic> toMap() => {
        'user_id': userId,
        'user_name': userName,
        'user_email': userEmail,
        'sales_id': salesId,
        'sales_code': salesCode,
        'sales_name': salesName,
        'tap_name': tapName,
        'cluster_name': clusterName,
      };

  factory SalesProfile.fromMap(Map<dynamic, dynamic> map) {
    int toInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? 0;
    }

    return SalesProfile(
      userId: toInt(map['user_id']),
      userName: (map['user_name'] ?? '').toString(),
      userEmail: (map['user_email'] ?? '').toString(),
      salesId: toInt(map['sales_id']),
      salesCode: (map['sales_code'] ?? '-').toString(),
      salesName: (map['sales_name'] ?? '-').toString(),
      tapName: (map['tap_name'] ?? '-').toString(),
      clusterName: (map['cluster_name'] ?? '-').toString(),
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

  static Future<void> saveLoginSession(String token, SalesProfile profile) async {
    final map = <String, dynamic>{
      'auth_token': token.trim(),
      ...profile.toMap(),
    };
    await _writeAll(map);
  }

  static Future<void> updateProfile(SalesProfile profile) async {
    await _writeAll(profile.toMap());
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
