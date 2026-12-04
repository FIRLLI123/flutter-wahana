class MobileMenuDetail {
  final int id;
  final int headerId;
  final String code;
  final String title;
  final String? subtitle;
  final String iconType; // PRESET | SVG_PATH | IMAGE_URL
  final String iconValue;
  final String? resolvedSvgPath;
  final String actionType; // SCREEN | COMING_SOON | URL
  final String? targetKey;
  final String? badgeText;
  final int sortOrder;
  final bool isEnabled;
  final String? disabledMessage;

  const MobileMenuDetail({
    required this.id,
    required this.headerId,
    required this.code,
    required this.title,
    this.subtitle,
    required this.iconType,
    required this.iconValue,
    this.resolvedSvgPath,
    this.actionType = 'COMING_SOON',
    this.targetKey,
    this.badgeText,
    this.sortOrder = 1,
    this.isEnabled = true,
    this.disabledMessage,
  });

  factory MobileMenuDetail.fromJson(Map<String, dynamic> json) {
    int toInt(dynamic v, [int def = 0]) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? def;
    }

    String? optStr(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    return MobileMenuDetail(
      id: toInt(json['id']),
      headerId: toInt(json['header_id']),
      code: (json['code'] ?? '').toString(),
      title: (json['title'] ?? '-').toString(),
      subtitle: optStr(json['subtitle']),
      iconType: (json['icon_type'] ?? 'PRESET').toString().toUpperCase(),
      iconValue: (json['icon_value'] ?? 'package').toString(),
      resolvedSvgPath: optStr(json['resolved_svg_path']),
      actionType: (json['action_type'] ?? 'COMING_SOON').toString().toUpperCase(),
      targetKey: optStr(json['target_key']),
      badgeText: optStr(json['badge_text']),
      sortOrder: toInt(json['sort_order'], 1),
      isEnabled: json['is_enabled'] != false && json['is_enabled'] != 0,
      disabledMessage: optStr(json['disabled_message']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'header_id': headerId,
        'code': code,
        'title': title,
        'subtitle': subtitle,
        'icon_type': iconType,
        'icon_value': iconValue,
        'resolved_svg_path': resolvedSvgPath,
        'action_type': actionType,
        'target_key': targetKey,
        'badge_text': badgeText,
        'sort_order': sortOrder,
        'is_enabled': isEnabled,
        'disabled_message': disabledMessage,
      };
}

class MobileMenuHeader {
  final int id;
  final String code;
  final String title;
  final String? subtitle;
  final String iconType; // PRESET | SVG_PATH | IMAGE_URL
  final String iconValue;
  final String? resolvedSvgPath;
  final String actionType; // SCREEN | COMING_SOON | URL
  final String? targetKey;
  final String? badgeText;
  final int sortOrder;
  final bool isEnabled;
  final String? disabledMessage;
  final List<MobileMenuDetail> details;

  const MobileMenuHeader({
    required this.id,
    required this.code,
    required this.title,
    this.subtitle,
    required this.iconType,
    required this.iconValue,
    this.resolvedSvgPath,
    this.actionType = 'COMING_SOON',
    this.targetKey,
    this.badgeText,
    this.sortOrder = 1,
    this.isEnabled = true,
    this.disabledMessage,
    this.details = const [],
  });

  bool get hasDetails => details.isNotEmpty;

  factory MobileMenuHeader.fromJson(Map<String, dynamic> json) {
    int toInt(dynamic v, [int def = 0]) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? def;
    }

    String? optStr(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    final rawDetails = json['details'];
    final List<MobileMenuDetail> parsedDetails = <MobileMenuDetail>[];
    if (rawDetails is List) {
      for (final item in rawDetails) {
        if (item is Map) {
          parsedDetails.add(
            MobileMenuDetail.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return MobileMenuHeader(
      id: toInt(json['id']),
      code: (json['code'] ?? '').toString(),
      title: (json['title'] ?? '-').toString(),
      subtitle: optStr(json['subtitle']),
      iconType: (json['icon_type'] ?? 'PRESET').toString().toUpperCase(),
      iconValue: (json['icon_value'] ?? 'package').toString(),
      resolvedSvgPath: optStr(json['resolved_svg_path']),
      actionType: (json['action_type'] ?? 'COMING_SOON').toString().toUpperCase(),
      targetKey: optStr(json['target_key']),
      badgeText: optStr(json['badge_text']),
      sortOrder: toInt(json['sort_order'], 1),
      isEnabled: json['is_enabled'] != false && json['is_enabled'] != 0,
      disabledMessage: optStr(json['disabled_message']),
      details: parsedDetails,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'title': title,
        'subtitle': subtitle,
        'icon_type': iconType,
        'icon_value': iconValue,
        'resolved_svg_path': resolvedSvgPath,
        'action_type': actionType,
        'target_key': targetKey,
        'badge_text': badgeText,
        'sort_order': sortOrder,
        'is_enabled': isEnabled,
        'disabled_message': disabledMessage,
        'details': details.map((d) => d.toJson()).toList(),
      };

  /// Fallback default apabila server belum menjalankan migrasi tabel menu baru.
  static List<MobileMenuHeader> defaultFallbackMenus() => const [
        MobileMenuHeader(
          id: 1,
          code: 'HDR_ORDER',
          title: 'Order',
          iconType: 'PRESET',
          iconValue: 'cart',
          targetKey: 'order',
          sortOrder: 1,
        ),
        MobileMenuHeader(
          id: 2,
          code: 'HDR_STOK_SALES',
          title: 'Stok Sales',
          iconType: 'PRESET',
          iconValue: 'package',
          targetKey: 'stok_sales',
          sortOrder: 2,
        ),
        MobileMenuHeader(
          id: 3,
          code: 'HDR_PNL',
          title: 'PNL',
          iconType: 'PRESET',
          iconValue: 'pnl',
          targetKey: 'pnl',
          sortOrder: 3,
        ),
        MobileMenuHeader(
          id: 4,
          code: 'HDR_HISTORY',
          title: 'History',
          iconType: 'PRESET',
          iconValue: 'history',
          targetKey: 'history',
          sortOrder: 4,
        ),
        MobileMenuHeader(
          id: 5,
          code: 'HDR_OUTLET',
          title: 'Outlet',
          iconType: 'PRESET',
          iconValue: 'outlet',
          targetKey: 'outlet',
          sortOrder: 5,
        ),
      ];
}
