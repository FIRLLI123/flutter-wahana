class StockBalanceWarehouseBreakdown {
  final int warehouseId;
  final String warehouseName;
  final String warehouseType; // MAIN | INVENTORY | SALES
  final String tapName;
  final int quantity;
  final int availableQty;

  const StockBalanceWarehouseBreakdown({
    required this.warehouseId,
    required this.warehouseName,
    this.warehouseType = 'SALES',
    this.tapName = '',
    this.quantity = 0,
    this.availableQty = 0,
  });

  factory StockBalanceWarehouseBreakdown.fromJson(Map<String, dynamic> json) {
    return StockBalanceWarehouseBreakdown(
      warehouseId: _toInt(json['warehouse_id']),
      warehouseName: (json['warehouse_name'] ?? '').toString(),
      warehouseType:
          (json['warehouse_type'] ?? 'SALES').toString().toUpperCase(),
      tapName: (json['tap_name'] ?? '').toString(),
      quantity: _toInt(json['quantity']),
      availableQty: _toInt(json['available_qty']),
    );
  }
}

class StockBalanceProductTypeTab {
  final String key;
  final String label;
  final int count;

  const StockBalanceProductTypeTab({
    required this.key,
    required this.label,
    this.count = 0,
  });

  factory StockBalanceProductTypeTab.fromJson(Map<String, dynamic> json) {
    return StockBalanceProductTypeTab(
      key: (json['key'] ?? '').toString().toUpperCase(),
      label: (json['label'] ?? '').toString(),
      count: _toInt(json['count']),
    );
  }
}

class StockBalanceItem {
  final int productId;
  final String sku;
  final String productName;
  final String typeKey;
  final String typeLabel;
  final String uom;
  final int minStock;
  final String? expiredDate;
  final bool isExpired;
  final bool isLowStock;
  final int totalQty;
  final int reservedQty;
  final int availableQty;
  final List<StockBalanceWarehouseBreakdown> warehouses;

  const StockBalanceItem({
    required this.productId,
    this.sku = '',
    required this.productName,
    this.typeKey = '',
    this.typeLabel = '',
    this.uom = 'pcs',
    this.minStock = 0,
    this.expiredDate,
    this.isExpired = false,
    this.isLowStock = false,
    this.totalQty = 0,
    this.reservedQty = 0,
    this.availableQty = 0,
    this.warehouses = const [],
  });

  factory StockBalanceItem.fromJson(Map<String, dynamic> json) {
    final rawWh = json['warehouses'];
    final whList = rawWh is List
        ? rawWh
            .whereType<Map>()
            .map((e) => StockBalanceWarehouseBreakdown.fromJson(
                  Map<String, dynamic>.from(e),
                ))
            .toList()
        : const <StockBalanceWarehouseBreakdown>[];

    return StockBalanceItem(
      productId: _toInt(json['product_id']),
      sku: (json['sku'] ?? '').toString(),
      productName: (json['product_name'] ?? '').toString(),
      typeKey: (json['type_key'] ?? '').toString(),
      typeLabel: (json['type_label'] ?? '').toString(),
      uom: (json['uom'] ?? 'pcs').toString(),
      minStock: _toInt(json['min_stock']),
      expiredDate: json['expired_date']?.toString(),
      isExpired: json['is_expired'] == true,
      isLowStock: json['is_low_stock'] == true,
      totalQty: _toInt(json['total_qty']),
      reservedQty: _toInt(json['reserved_qty']),
      availableQty: _toInt(json['available_qty']),
      warehouses: whList,
    );
  }
}

class StockBalanceSummary {
  final int totalQty;
  final int totalSku;
  final int lowStockCount;
  final int expiredCount;

  const StockBalanceSummary({
    this.totalQty = 0,
    this.totalSku = 0,
    this.lowStockCount = 0,
    this.expiredCount = 0,
  });

  factory StockBalanceSummary.fromJson(Map<String, dynamic> json) {
    return StockBalanceSummary(
      totalQty: _toInt(json['total_qty']),
      totalSku: _toInt(json['total_sku']),
      lowStockCount: _toInt(json['low_stock_count']),
      expiredCount: _toInt(json['expired_count']),
    );
  }
}

class StockBalanceListResponse {
  final String salesLevel;
  final String scopeLabel;
  final int warehouseCount;
  final StockBalanceSummary summary;
  final List<StockBalanceProductTypeTab> productTypes;
  final List<StockBalanceItem> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool hasMore;

  const StockBalanceListResponse({
    this.salesLevel = 'SALES',
    this.scopeLabel = '',
    this.warehouseCount = 0,
    this.summary = const StockBalanceSummary(),
    this.productTypes = const [],
    this.items = const [],
    this.currentPage = 1,
    this.lastPage = 1,
    this.total = 0,
    this.hasMore = false,
  });

  factory StockBalanceListResponse.fromJson(Map<String, dynamic> json) {
    final summaryMap =
        (json['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final pageMap =
        (json['pagination'] as Map?)?.cast<String, dynamic>() ?? const {};

    final rawTypes = json['product_types'];
    final types = rawTypes is List
        ? rawTypes
            .whereType<Map>()
            .map((e) =>
                StockBalanceProductTypeTab.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <StockBalanceProductTypeTab>[];

    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => StockBalanceItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <StockBalanceItem>[];

    return StockBalanceListResponse(
      salesLevel: (json['sales_level'] ?? 'SALES').toString().toUpperCase(),
      scopeLabel: (json['scope_label'] ?? '').toString(),
      warehouseCount: _toInt(json['warehouse_count']),
      summary: StockBalanceSummary.fromJson(summaryMap),
      productTypes: types,
      items: items,
      currentPage: _toInt(pageMap['current_page'], fallback: 1),
      lastPage: _toInt(pageMap['last_page'], fallback: 1),
      total: _toInt(pageMap['total']),
      hasMore: pageMap['has_more'] == true,
    );
  }
}

int _toInt(dynamic v, {int fallback = 0}) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? fallback;
}
