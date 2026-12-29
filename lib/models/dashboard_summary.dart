import 'dart:convert';

class SalesDayPoint {
  final String date;
  final String label;
  final int amount;

  const SalesDayPoint({
    required this.date,
    required this.label,
    required this.amount,
  });

  Map<String, dynamic> toMap() => {
        'date': date,
        'label': label,
        'amount': amount,
      };

  factory SalesDayPoint.fromMap(Map<dynamic, dynamic> map) {
    return SalesDayPoint(
      date: (map['date'] ?? '').toString(),
      label: (map['label'] ?? '').toString(),
      amount: _toInt(map['amount']),
    );
  }
}

class ActiveProgramBannerItem {
  final int id;
  final String code;
  final String name;
  final String description;
  final String? endDate;
  final int itemsCount;
  final String itemNamesPreview;

  const ActiveProgramBannerItem({
    required this.id,
    this.code = '',
    required this.name,
    this.description = '',
    this.endDate,
    this.itemsCount = 0,
    this.itemNamesPreview = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'code': code,
        'name': name,
        'description': description,
        'end_date': endDate,
        'items_count': itemsCount,
        'item_names_preview': itemNamesPreview,
      };

  factory ActiveProgramBannerItem.fromMap(Map<dynamic, dynamic> map) {
    return ActiveProgramBannerItem(
      id: _toInt(map['id']),
      code: (map['code'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      endDate: map['end_date']?.toString(),
      itemsCount: _toInt(map['items_count']),
      itemNamesPreview: (map['item_names_preview'] ?? '').toString(),
    );
  }
}

class LowStockItem {
  final String type;
  final int qty;
  final int min;

  const LowStockItem({
    required this.type,
    required this.qty,
    required this.min,
  });

  Map<String, dynamic> toMap() => {
        'type': type,
        'qty': qty,
        'min': min,
      };

  factory LowStockItem.fromMap(Map<dynamic, dynamic> map) {
    return LowStockItem(
      type: (map['type'] ?? 'Produk').toString().trim(),
      qty: _toInt(map['qty']),
      min: _toInt(map['min'], fallback: 5),
    );
  }
}

class RecentTransactionItem {
  final int id;
  final String docNumber;
  final String firstItem;
  final int extraCount;
  final int qty;
  final String paymentMethod;
  final String time;
  final int amount;
  final String salesName;
  final String customerName;

  const RecentTransactionItem({
    required this.id,
    this.docNumber = '',
    required this.firstItem,
    required this.extraCount,
    required this.qty,
    required this.paymentMethod,
    required this.time,
    required this.amount,
    this.salesName = '',
    this.customerName = '',
  });

  String get formattedSummary {
    final String base = '$firstItem × $qty';
    if (extraCount > 0) {
      return '$base +$extraCount lainnya';
    }
    return base;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'doc_number': docNumber,
        'first_item': firstItem,
        'extra_count': extraCount,
        'qty': qty,
        'payment_method': paymentMethod,
        'time': time,
        'amount': amount,
        'sales_name': salesName,
        'customer_name': customerName,
      };

  factory RecentTransactionItem.fromMap(Map<dynamic, dynamic> map) {
    return RecentTransactionItem(
      id: _toInt(map['id']),
      docNumber: (map['doc_number'] ?? '').toString(),
      firstItem: (map['first_item'] ?? 'Transaksi').toString(),
      extraCount: _toInt(map['extra_count']),
      qty: _toInt(map['qty'], fallback: 1),
      paymentMethod: (map['payment_method'] ?? 'Tunai').toString(),
      time: (map['time'] ?? '-').toString(),
      amount: _toInt(map['amount']),
      salesName: (map['sales_name'] ?? '').toString(),
      customerName: (map['customer_name'] ?? '').toString(),
    );
  }
}

class DashboardSummary {
  final String companyName;
  final String salesName;
  final String salesCode;
  final String clusterName;
  final int salesTodayAmount;
  final int salesTodayQty;
  final List<SalesDayPoint> sales7d;
  final int dailyTargetAmount;
  final int visitTargetPjp;
  final int visitVisitedCount;
  final int visitEcCount;
  final int visitRemainingCount;
  final int visitPercent;
  final String visitDayLabel;
  final bool visitIsTeam;
  final int todayFisikAmount;
  final int todayFisikCount;
  final int todayFisikOutletCount;
  final int todayDepositLaAmount;
  final int todayDepositLaCount;
  final int todayDepositFinpayAmount;
  final int todayDepositFinpayCount;
  final int yesterdayTotalAmount;
  final List<ActiveProgramBannerItem> activePrograms;
  final List<LowStockItem> lowStock;
  final List<RecentTransactionItem> recentTransactions;
  final int unreadNotifCount;

  const DashboardSummary({
    this.companyName = 'PT Wahana Putra Yudha',
    this.salesName = '-',
    this.salesCode = '-',
    this.clusterName = '-',
    this.salesTodayAmount = 0,
    this.salesTodayQty = 0,
    this.sales7d = const [],
    this.dailyTargetAmount = 1500000,
    this.visitTargetPjp = 0,
    this.visitVisitedCount = 0,
    this.visitEcCount = 0,
    this.visitRemainingCount = 0,
    this.visitPercent = 0,
    this.visitDayLabel = '',
    this.visitIsTeam = false,
    this.todayFisikAmount = 0,
    this.todayFisikCount = 0,
    this.todayFisikOutletCount = 0,
    this.todayDepositLaAmount = 0,
    this.todayDepositLaCount = 0,
    this.todayDepositFinpayAmount = 0,
    this.todayDepositFinpayCount = 0,
    this.yesterdayTotalAmount = 0,
    this.activePrograms = const [],
    this.lowStock = const [],
    this.recentTransactions = const [],
    this.unreadNotifCount = 0,
  });

  int get targetPercent {
    if (dailyTargetAmount <= 0) return 0;
    return ((salesTodayAmount / dailyTargetAmount) * 100.0).round();
  }

  int get remainingTarget {
    if (dailyTargetAmount <= 0) return 0;
    final int diff = dailyTargetAmount - salesTodayAmount;
    return diff > 0 ? diff : 0;
  }

  int get exceededTarget {
    if (dailyTargetAmount <= 0) return 0;
    final int diff = salesTodayAmount - dailyTargetAmount;
    return diff > 0 ? diff : 0;
  }

  bool get isTargetReached =>
      dailyTargetAmount > 0 && salesTodayAmount >= dailyTargetAmount;

  List<double> get chartValues {
    if (sales7d.length == 7) {
      return sales7d.map((e) => e.amount.toDouble()).toList(growable: false);
    }
    return List<double>.filled(7, 0.0);
  }

  List<String> get chartDayLabels {
    if (sales7d.length == 7 && sales7d.every((e) => e.label.trim().isNotEmpty)) {
      return sales7d.map((e) => e.label.trim()).toList(growable: false);
    }
    return DashboardMapper.defaultLast7DayLabels();
  }

  Map<String, dynamic> toMap() => {
        'company_name': companyName,
        'sales_name': salesName,
        'sales_code': salesCode,
        'cluster_name': clusterName,
        'sales_today_amount': salesTodayAmount,
        'sales_today_qty': salesTodayQty,
        'sales_7d': sales7d.map((e) => e.toMap()).toList(),
        'daily_target_amount': dailyTargetAmount,
        'visit_target_pjp': visitTargetPjp,
        'visit_visited_count': visitVisitedCount,
        'visit_ec_count': visitEcCount,
        'visit_remaining_count': visitRemainingCount,
        'visit_percent': visitPercent,
        'visit_day_label': visitDayLabel,
        'visit_is_team': visitIsTeam,
        'today_fisik_amount': todayFisikAmount,
        'today_fisik_count': todayFisikCount,
        'today_fisik_outlet_count': todayFisikOutletCount,
        'today_deposit_la_amount': todayDepositLaAmount,
        'today_deposit_la_count': todayDepositLaCount,
        'today_deposit_finpay_amount': todayDepositFinpayAmount,
        'today_deposit_finpay_count': todayDepositFinpayCount,
        'yesterday_total_amount': yesterdayTotalAmount,
        'active_programs': activePrograms.map((e) => e.toMap()).toList(),
        'low_stock': lowStock.map((e) => e.toMap()).toList(),
        'recent_transactions': recentTransactions.map((e) => e.toMap()).toList(),
        'unread_notif_count': unreadNotifCount,
      };

  String toJsonString() => jsonEncode(toMap());

  static DashboardSummary? fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map) {
        return DashboardMapper.fromMap(decoded);
      }
    } catch (_) {}
    return null;
  }
}

/// Pemetaan terpusat antara payload API `/api/mobile/dashboard` dan model `DashboardSummary`.
class DashboardMapper {
  DashboardMapper._();

  static const List<String> _dayNames = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static List<String> defaultLast7DayLabels() {
    final DateTime now = DateTime.now();
    return List<String>.generate(7, (idx) {
      final DateTime d = now.subtract(Duration(days: 6 - idx));
      return _dayNames[(d.weekday - 1).clamp(0, 6)];
    });
  }

  static DashboardSummary fromMap(Map<dynamic, dynamic> map) {
    final List<SalesDayPoint> days = <SalesDayPoint>[];
    final dynamic raw7d = map['sales_7d'];
    if (raw7d is List) {
      for (final dynamic item in raw7d) {
        if (item is Map) {
          days.add(SalesDayPoint.fromMap(item));
        }
      }
    }
    if (days.length != 7) {
      final List<String> labels = defaultLast7DayLabels();
      final DateTime now = DateTime.now();
      days
        ..clear()
        ..addAll(List<SalesDayPoint>.generate(7, (idx) {
          final DateTime d = now.subtract(Duration(days: 6 - idx));
          final String iso =
              '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
          return SalesDayPoint(date: iso, label: labels[idx], amount: 0);
        }));
    }

    final List<ActiveProgramBannerItem> activePrograms =
        <ActiveProgramBannerItem>[];
    final dynamic rawProgs = map['active_programs'];
    if (rawProgs is List) {
      for (final dynamic item in rawProgs) {
        if (item is Map) {
          activePrograms.add(ActiveProgramBannerItem.fromMap(item));
        }
      }
    }

    final List<LowStockItem> lowStock = <LowStockItem>[];
    final dynamic rawLow = map['low_stock'];
    if (rawLow is List) {
      for (final dynamic item in rawLow) {
        if (item is Map) {
          lowStock.add(LowStockItem.fromMap(item));
        }
      }
    }
    lowStock.sort((a, b) => a.qty.compareTo(b.qty));

    final List<RecentTransactionItem> recents = <RecentTransactionItem>[];
    final dynamic rawRecent = map['recent_transactions'];
    if (rawRecent is List) {
      for (final dynamic item in rawRecent) {
        if (item is Map) {
          recents.add(RecentTransactionItem.fromMap(item));
        }
      }
    }

    final String company = (map['company_name'] ?? '').toString().trim();
    return DashboardSummary(
      companyName: company.isEmpty ? 'PT Wahana Putra Yudha' : company,
      salesName: (map['sales_name'] ?? '-').toString(),
      salesCode: (map['sales_code'] ?? '-').toString(),
      clusterName: (map['cluster_name'] ?? '-').toString(),
      salesTodayAmount: _toInt(map['sales_today_amount']),
      salesTodayQty: _toInt(map['sales_today_qty']),
      sales7d: days,
      dailyTargetAmount: _toInt(map['daily_target_amount'], fallback: 1500000),
      visitTargetPjp: _toInt(map['visit_target_pjp']),
      visitVisitedCount: _toInt(map['visit_visited_count']),
      visitEcCount: _toInt(map['visit_ec_count']),
      visitRemainingCount: _toInt(map['visit_remaining_count']),
      visitPercent: _toInt(map['visit_percent']),
      visitDayLabel: (map['visit_day_label'] ?? '').toString(),
      visitIsTeam: map['visit_is_team'] == true,
      todayFisikAmount: _toInt(map['today_fisik_amount']),
      todayFisikCount: _toInt(map['today_fisik_count']),
      todayFisikOutletCount: _toInt(map['today_fisik_outlet_count']),
      todayDepositLaAmount: _toInt(map['today_deposit_la_amount']),
      todayDepositLaCount: _toInt(map['today_deposit_la_count']),
      todayDepositFinpayAmount: _toInt(map['today_deposit_finpay_amount']),
      todayDepositFinpayCount: _toInt(map['today_deposit_finpay_count']),
      yesterdayTotalAmount: _toInt(map['yesterday_total_amount']),
      activePrograms: activePrograms,
      lowStock: lowStock,
      recentTransactions: recents.take(3).toList(growable: false),
      unreadNotifCount: _toInt(map['unread_notif_count']),
    );
  }
}

int _toInt(dynamic v, {int fallback = 0}) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.round();
  return int.tryParse(v.toString().trim()) ?? fallback;
}
