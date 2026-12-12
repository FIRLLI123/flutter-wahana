class VisitSummaryMetrics {
  final int targetPjp;
  final int visitedCount;
  final int notVisitedCount;
  final int ecCount;
  final int activeCheckinCount;
  final int visitPct;
  final int ecPct;

  const VisitSummaryMetrics({
    this.targetPjp = 0,
    this.visitedCount = 0,
    this.notVisitedCount = 0,
    this.ecCount = 0,
    this.activeCheckinCount = 0,
    this.visitPct = 0,
    this.ecPct = 0,
  });

  factory VisitSummaryMetrics.fromJson(Map<String, dynamic> json) {
    return VisitSummaryMetrics(
      targetPjp: _toInt(json['target_pjp']),
      visitedCount: _toInt(json['visited_count']),
      notVisitedCount: _toInt(json['not_visited_count']),
      ecCount: _toInt(json['ec_count']),
      activeCheckinCount: _toInt(json['active_checkin_count']),
      visitPct: _toInt(json['visit_pct']),
      ecPct: _toInt(json['ec_pct']),
    );
  }
}

class VisitOutletItem {
  final int id;
  final String code;
  final String name;
  final String idDigipos;
  final String noRs;
  final String phone;
  final String hariPjp;
  final String address;
  final String kecamatan;
  final String kelurahan;
  final String kabupaten;
  final bool isPjpToday;
  final bool isCheckedInHere;
  final String visitStatus; // EC | VISITED | CHECKED_IN | NOT_VISITED | SCHEDULED
  final String? checkinTime;
  final String? checkoutTime;
  final int orderCountToday;
  final int depositCountToday;
  final double totalSalesToday;

  const VisitOutletItem({
    required this.id,
    required this.code,
    required this.name,
    this.idDigipos = '',
    this.noRs = '',
    this.phone = '',
    this.hariPjp = '',
    this.address = '',
    this.kecamatan = '',
    this.kelurahan = '',
    this.kabupaten = '',
    this.isPjpToday = false,
    this.isCheckedInHere = false,
    this.visitStatus = 'NOT_VISITED',
    this.checkinTime,
    this.checkoutTime,
    this.orderCountToday = 0,
    this.depositCountToday = 0,
    this.totalSalesToday = 0.0,
  });

  factory VisitOutletItem.fromJson(Map<String, dynamic> json) {
    return VisitOutletItem(
      id: _toInt(json['id']),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      idDigipos: (json['id_digipos'] ?? '').toString(),
      noRs: (json['no_rs'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      hariPjp: (json['hari_pjp'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      kecamatan: (json['kecamatan'] ?? '').toString(),
      kelurahan: (json['kelurahan'] ?? '').toString(),
      kabupaten: (json['kabupaten'] ?? '').toString(),
      isPjpToday: json['is_pjp_today'] == true,
      isCheckedInHere: json['is_checked_in_here'] == true,
      visitStatus: (json['visit_status'] ?? 'NOT_VISITED').toString(),
      checkinTime: json['checkin_time']?.toString(),
      checkoutTime: json['checkout_time']?.toString(),
      orderCountToday: _toInt(json['order_count_today']),
      depositCountToday: _toInt(json['deposit_count_today']),
      totalSalesToday: _toDouble(json['total_sales_today']),
    );
  }
}

class VisitTeamSummary {
  final int totalSales;
  final int totalTargetPjp;
  final int totalVisited;
  final int totalNotVisited;
  final int totalEc;
  final int visitPct;
  final int ecPct;

  const VisitTeamSummary({
    this.totalSales = 0,
    this.totalTargetPjp = 0,
    this.totalVisited = 0,
    this.totalNotVisited = 0,
    this.totalEc = 0,
    this.visitPct = 0,
    this.ecPct = 0,
  });

  factory VisitTeamSummary.fromJson(Map<String, dynamic> json) {
    return VisitTeamSummary(
      totalSales: _toInt(json['total_sales']),
      totalTargetPjp: _toInt(json['total_target_pjp']),
      totalVisited: _toInt(json['total_visited']),
      totalNotVisited: _toInt(json['total_not_visited']),
      totalEc: _toInt(json['total_ec']),
      visitPct: _toInt(json['visit_pct']),
      ecPct: _toInt(json['ec_pct']),
    );
  }
}

class VisitTeamSalesRow {
  final int salesId;
  final String salesCode;
  final String salesName;
  final String tapName;
  final int targetPjp;
  final int visitedCount;
  final int notVisitedCount;
  final int ecCount;
  final int visitPct;
  final int ecPct;
  final String? activeOutletName;
  final double totalSalesToday;

  const VisitTeamSalesRow({
    required this.salesId,
    required this.salesCode,
    required this.salesName,
    this.tapName = '',
    this.targetPjp = 0,
    this.visitedCount = 0,
    this.notVisitedCount = 0,
    this.ecCount = 0,
    this.visitPct = 0,
    this.ecPct = 0,
    this.activeOutletName,
    this.totalSalesToday = 0.0,
  });

  factory VisitTeamSalesRow.fromJson(Map<String, dynamic> json) {
    return VisitTeamSalesRow(
      salesId: _toInt(json['sales_id']),
      salesCode: (json['sales_code'] ?? '').toString(),
      salesName: (json['sales_name'] ?? '').toString(),
      tapName: (json['tap_name'] ?? '').toString(),
      targetPjp: _toInt(json['target_pjp']),
      visitedCount: _toInt(json['visited_count']),
      notVisitedCount: _toInt(json['not_visited_count']),
      ecCount: _toInt(json['ec_count']),
      visitPct: _toInt(json['visit_pct']),
      ecPct: _toInt(json['ec_pct']),
      activeOutletName: json['active_outlet_name']?.toString(),
      totalSalesToday: _toDouble(json['total_sales_today']),
    );
  }
}

class VisitPagination {
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;
  final bool hasMore;

  const VisitPagination({
    this.currentPage = 1,
    this.lastPage = 1,
    this.perPage = 20,
    this.total = 0,
    this.hasMore = false,
  });

  factory VisitPagination.fromJson(Map<String, dynamic> json) {
    return VisitPagination(
      currentPage: _toInt(json['current_page'], fallback: 1),
      lastPage: _toInt(json['last_page'], fallback: 1),
      perPage: _toInt(json['per_page'], fallback: 20),
      total: _toInt(json['total']),
      hasMore: json['has_more'] == true,
    );
  }
}

class VisitCallPlanResponse {
  final String mode; // SALES | MONITOR_DETAIL | TEAM
  final bool isReadOnly;
  final String salesLevel;
  final String scopeLabel;
  final String todayDay;
  final String todayDate;
  final String selectedDay;
  final bool isToday;
  final String salesName;
  final String salesCode;
  final String salesTapName;
  final VisitSummaryMetrics summary;
  final Map<String, int> dayCounts;
  final List<VisitOutletItem> outlets;
  final VisitPagination pagination;
  final VisitTeamSummary teamSummary;
  final List<VisitTeamSalesRow> salesRows;

  const VisitCallPlanResponse({
    required this.mode,
    this.isReadOnly = false,
    this.salesLevel = 'SALES',
    this.scopeLabel = '',
    this.todayDay = '',
    this.todayDate = '',
    this.selectedDay = '',
    this.isToday = true,
    this.salesName = '',
    this.salesCode = '',
    this.salesTapName = '',
    this.summary = const VisitSummaryMetrics(),
    this.dayCounts = const {},
    this.outlets = const [],
    this.pagination = const VisitPagination(),
    this.teamSummary = const VisitTeamSummary(),
    this.salesRows = const [],
  });

  bool get isTeamMode => mode == 'TEAM';

  factory VisitCallPlanResponse.fromJson(Map<String, dynamic> json) {
    final salesInfo =
        (json['sales_info'] as Map?)?.cast<String, dynamic>() ?? const {};
    final summaryMap =
        (json['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final teamSummaryMap =
        (json['team_summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final paginationMap =
        (json['pagination'] as Map?)?.cast<String, dynamic>() ?? const {};

    final Map<String, int> parsedDayCounts = {};
    final rawDayCounts = json['day_counts'];
    if (rawDayCounts is Map) {
      rawDayCounts.forEach((k, v) {
        parsedDayCounts[k.toString().toUpperCase()] = _toInt(v);
      });
    }

    final rawOutlets = json['outlets'];
    final List<VisitOutletItem> parsedOutlets = rawOutlets is List
        ? rawOutlets
            .whereType<Map>()
            .map((e) => VisitOutletItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const [];

    final rawRows = json['sales_rows'];
    final List<VisitTeamSalesRow> parsedRows = rawRows is List
        ? rawRows
            .whereType<Map>()
            .map((e) => VisitTeamSalesRow.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const [];

    return VisitCallPlanResponse(
      mode: (json['mode'] ?? 'SALES').toString(),
      isReadOnly: json['is_read_only'] == true,
      salesLevel: (json['sales_level'] ?? 'SALES').toString(),
      scopeLabel: (json['scope_label'] ?? '').toString(),
      todayDay: (json['today_day'] ?? '').toString(),
      todayDate: (json['today_date'] ?? '').toString(),
      selectedDay: (json['selected_day'] ?? '').toString(),
      isToday: json['is_today'] != false,
      salesName: (salesInfo['name'] ?? '').toString(),
      salesCode: (salesInfo['code'] ?? '').toString(),
      salesTapName: (salesInfo['tap_name'] ?? '').toString(),
      summary: VisitSummaryMetrics.fromJson(summaryMap),
      dayCounts: parsedDayCounts,
      outlets: parsedOutlets,
      pagination: VisitPagination.fromJson(paginationMap),
      teamSummary: VisitTeamSummary.fromJson(teamSummaryMap),
      salesRows: parsedRows,
    );
  }
}

int _toInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

double _toDouble(dynamic value, {double fallback = 0.0}) {
  if (value == null) return fallback;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}
