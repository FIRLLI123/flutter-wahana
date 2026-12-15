class StatsBarPoint {
  final String label;
  final String sub;
  final int amount;
  final int percent;
  final bool isPeak;

  const StatsBarPoint({
    required this.label,
    this.sub = '',
    this.amount = 0,
    this.percent = 0,
    this.isPeak = false,
  });

  factory StatsBarPoint.fromJson(Map<String, dynamic> json) {
    return StatsBarPoint(
      label: (json['label'] ?? '').toString(),
      sub: (json['sub'] ?? '').toString(),
      amount: _toInt(json['amount']),
      percent: _toInt(json['percent']),
      isPeak: json['is_peak'] == true,
    );
  }
}

class StatsTopProduct {
  final int productId;
  final String sku;
  final String name;
  final String uom;
  final int qty;
  final int amount;

  const StatsTopProduct({
    required this.productId,
    this.sku = '',
    required this.name,
    this.uom = 'pcs',
    this.qty = 0,
    this.amount = 0,
  });

  factory StatsTopProduct.fromJson(Map<String, dynamic> json) {
    return StatsTopProduct(
      productId: _toInt(json['product_id']),
      sku: (json['sku'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      uom: (json['uom'] ?? 'pcs').toString(),
      qty: _toInt(json['qty']),
      amount: _toInt(json['amount']),
    );
  }
}

class StatsTopOutlet {
  final int customerId;
  final String code;
  final String name;
  final int trxCount;
  final int amount;

  const StatsTopOutlet({
    required this.customerId,
    this.code = '',
    required this.name,
    this.trxCount = 0,
    this.amount = 0,
  });

  factory StatsTopOutlet.fromJson(Map<String, dynamic> json) {
    return StatsTopOutlet(
      customerId: _toInt(json['customer_id']),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      trxCount: _toInt(json['trx_count']),
      amount: _toInt(json['amount']),
    );
  }
}

class StatsTypeComposition {
  final String key;
  final String label;
  final int amount;
  final int qty;
  final int pct;

  const StatsTypeComposition({
    required this.key,
    required this.label,
    this.amount = 0,
    this.qty = 0,
    this.pct = 0,
  });

  factory StatsTypeComposition.fromJson(Map<String, dynamic> json) {
    return StatsTypeComposition(
      key: (json['key'] ?? '').toString(),
      label: (json['label'] ?? 'Lainnya').toString(),
      amount: _toInt(json['amount']),
      qty: _toInt(json['qty']),
      pct: _toInt(json['pct']),
    );
  }
}

class MobileStatsResponse {
  final String salesLevel;
  final String scopeLabel;
  final String period;
  final String periodLabel;
  final String dateFrom;
  final String dateTo;
  final int totalOmzet;
  final int fisikAmount;
  final int fisikQty;
  final int fisikSoCount;
  final int outletCount;
  final int depositTotal;
  final int depositLaAmount;
  final int depositFinpayAmount;
  final int depositCount;
  final int visitCount;
  final int ecCount;
  final String chartTitle;
  final List<StatsBarPoint> bars;
  final List<StatsTypeComposition> compositionByType;
  final int fisikPct;
  final int laPct;
  final int finpayPct;
  final List<StatsTopProduct> topProducts;
  final List<StatsTopOutlet> topOutlets;

  const MobileStatsResponse({
    this.salesLevel = 'SALES',
    this.scopeLabel = '',
    this.period = '7D',
    this.periodLabel = '7 Hari Terakhir',
    this.dateFrom = '',
    this.dateTo = '',
    this.totalOmzet = 0,
    this.fisikAmount = 0,
    this.fisikQty = 0,
    this.fisikSoCount = 0,
    this.outletCount = 0,
    this.depositTotal = 0,
    this.depositLaAmount = 0,
    this.depositFinpayAmount = 0,
    this.depositCount = 0,
    this.visitCount = 0,
    this.ecCount = 0,
    this.chartTitle = 'Omzet Harian (7 Hari)',
    this.bars = const [],
    this.compositionByType = const [],
    this.fisikPct = 0,
    this.laPct = 0,
    this.finpayPct = 0,
    this.topProducts = const [],
    this.topOutlets = const [],
  });

  factory MobileStatsResponse.fromJson(Map<String, dynamic> json) {
    final kpi = (json['kpi'] as Map?)?.cast<String, dynamic>() ?? const {};
    final comp =
        (json['composition'] as Map?)?.cast<String, dynamic>() ?? const {};

    List<T> parseList<T>(dynamic raw, T Function(Map<String, dynamic>) fn) {
      if (raw is! List) return <T>[];
      return raw
          .whereType<Map>()
          .map((e) => fn(Map<String, dynamic>.from(e)))
          .toList();
    }

    return MobileStatsResponse(
      salesLevel: (json['sales_level'] ?? 'SALES').toString().toUpperCase(),
      scopeLabel: (json['scope_label'] ?? '').toString(),
      period: (json['period'] ?? '7D').toString(),
      periodLabel: (json['period_label'] ?? '7 Hari Terakhir').toString(),
      dateFrom: (json['date_from'] ?? '').toString(),
      dateTo: (json['date_to'] ?? '').toString(),
      totalOmzet: _toInt(kpi['total_omzet']),
      fisikAmount: _toInt(kpi['fisik_amount']),
      fisikQty: _toInt(kpi['fisik_qty']),
      fisikSoCount: _toInt(kpi['fisik_so_count']),
      outletCount: _toInt(kpi['outlet_count']),
      depositTotal: _toInt(kpi['deposit_total']),
      depositLaAmount: _toInt(kpi['deposit_la_amount']),
      depositFinpayAmount: _toInt(kpi['deposit_finpay_amount']),
      depositCount: _toInt(kpi['deposit_count']),
      visitCount: _toInt(kpi['visit_count']),
      ecCount: _toInt(kpi['ec_count']),
      chartTitle: (json['chart_title'] ?? 'Omzet Harian').toString(),
      bars: parseList(json['bars'], StatsBarPoint.fromJson),
      compositionByType: parseList(
        json['composition_by_type'],
        StatsTypeComposition.fromJson,
      ),
      fisikPct: _toInt(comp['fisik_pct']),
      laPct: _toInt(comp['la_pct']),
      finpayPct: _toInt(comp['finpay_pct']),
      topProducts: parseList(json['top_products'], StatsTopProduct.fromJson),
      topOutlets: parseList(json['top_outlets'], StatsTopOutlet.fromJson),
    );
  }
}

int _toInt(dynamic v, {int fallback = 0}) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.round();
  return int.tryParse(v.toString()) ?? fallback;
}
