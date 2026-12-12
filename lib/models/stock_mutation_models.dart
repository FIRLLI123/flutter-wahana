class MutationTapOption {
  final int id;
  final String name;

  const MutationTapOption({required this.id, required this.name});

  factory MutationTapOption.fromJson(Map<String, dynamic> json) {
    return MutationTapOption(
      id: _asInt(json['id']),
      name: (json['name'] ?? '').toString(),
    );
  }
}

class MutationSupervisorOption {
  final int id;
  final String code;
  final String name;
  final int? tapId;
  final String tapName;

  const MutationSupervisorOption({
    required this.id,
    required this.code,
    required this.name,
    this.tapId,
    this.tapName = '',
  });

  factory MutationSupervisorOption.fromJson(Map<String, dynamic> json) {
    return MutationSupervisorOption(
      id: _asInt(json['id']),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      tapId: json['tap_id'] != null ? _asInt(json['tap_id']) : null,
      tapName: (json['tap_name'] ?? '').toString(),
    );
  }
}

class MutationSalesOption {
  final int id;
  final String code;
  final String name;
  final int? tapId;
  final String tapName;
  final int? supervisorId;

  const MutationSalesOption({
    required this.id,
    required this.code,
    required this.name,
    this.tapId,
    this.tapName = '',
    this.supervisorId,
  });

  factory MutationSalesOption.fromJson(Map<String, dynamic> json) {
    return MutationSalesOption(
      id: _asInt(json['id']),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      tapId: json['tap_id'] != null ? _asInt(json['tap_id']) : null,
      tapName: (json['tap_name'] ?? '').toString(),
      supervisorId:
          json['supervisor_id'] != null ? _asInt(json['supervisor_id']) : null,
    );
  }
}

class MutationWarehouseOption {
  final int id;
  final String code;
  final String name;
  final String type; // MAIN | INVENTORY
  final int? tapId;
  final String tapName;

  const MutationWarehouseOption({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    this.tapId,
    this.tapName = '',
  });

  factory MutationWarehouseOption.fromJson(Map<String, dynamic> json) {
    return MutationWarehouseOption(
      id: _asInt(json['id']),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? '').toString().toUpperCase(),
      tapId: json['tap_id'] != null ? _asInt(json['tap_id']) : null,
      tapName: (json['tap_name'] ?? '').toString(),
    );
  }
}

class StockMutationFiltersResponse {
  final String salesLevel;
  final String scopeLabel;
  final String ownWarehouseName;
  final List<MutationTapOption> taps;
  final List<MutationSupervisorOption> supervisors;
  final List<MutationSalesOption> salesList;
  final List<MutationWarehouseOption> nonSalesWarehouses;

  const StockMutationFiltersResponse({
    this.salesLevel = 'SALES',
    this.scopeLabel = '',
    this.ownWarehouseName = '',
    this.taps = const [],
    this.supervisors = const [],
    this.salesList = const [],
    this.nonSalesWarehouses = const [],
  });

  factory StockMutationFiltersResponse.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(dynamic raw, T Function(Map<String, dynamic>) fn) {
      if (raw is! List) return <T>[];
      return raw
          .whereType<Map>()
          .map((e) => fn(Map<String, dynamic>.from(e)))
          .toList();
    }

    return StockMutationFiltersResponse(
      salesLevel: (json['sales_level'] ?? 'SALES').toString().toUpperCase(),
      scopeLabel: (json['scope_label'] ?? '').toString(),
      ownWarehouseName: (json['own_warehouse_name'] ?? '').toString(),
      taps: parseList(json['taps'], MutationTapOption.fromJson),
      supervisors:
          parseList(json['supervisors'], MutationSupervisorOption.fromJson),
      salesList: parseList(json['sales_list'], MutationSalesOption.fromJson),
      nonSalesWarehouses: parseList(
        json['non_sales_warehouses'],
        MutationWarehouseOption.fromJson,
      ),
    );
  }
}

class StockMutationItem {
  final int id;
  final String date;
  final String time;
  final String docType;
  final String docNumber;
  final String mutationType; // IN | OUT
  final int quantity;
  final int balanceAfter;
  final String notes;
  final int productId;
  final String productSku;
  final String productName;
  final String uom;
  final int warehouseId;
  final String warehouseCode;
  final String warehouseName;
  final String warehouseType; // MAIN | INVENTORY | SALES
  final String tapName;
  final String salesName;

  const StockMutationItem({
    required this.id,
    required this.date,
    this.time = '',
    this.docType = '',
    this.docNumber = '',
    required this.mutationType,
    required this.quantity,
    required this.balanceAfter,
    this.notes = '',
    required this.productId,
    this.productSku = '',
    required this.productName,
    this.uom = 'pcs',
    required this.warehouseId,
    this.warehouseCode = '',
    required this.warehouseName,
    this.warehouseType = 'SALES',
    this.tapName = '',
    this.salesName = '',
  });

  bool get isIn => mutationType == 'IN';

  factory StockMutationItem.fromJson(Map<String, dynamic> json) {
    return StockMutationItem(
      id: _asInt(json['id']),
      date: (json['date'] ?? '').toString(),
      time: (json['time'] ?? '').toString(),
      docType: (json['doc_type'] ?? '').toString(),
      docNumber: (json['doc_number'] ?? '').toString(),
      mutationType: (json['mutation_type'] ?? 'IN').toString().toUpperCase(),
      quantity: _asInt(json['quantity']),
      balanceAfter: _asInt(json['balance_after']),
      notes: (json['notes'] ?? '').toString(),
      productId: _asInt(json['product_id']),
      productSku: (json['product_sku'] ?? '').toString(),
      productName: (json['product_name'] ?? '').toString(),
      uom: (json['uom'] ?? 'pcs').toString(),
      warehouseId: _asInt(json['warehouse_id']),
      warehouseCode: (json['warehouse_code'] ?? '').toString(),
      warehouseName: (json['warehouse_name'] ?? '').toString(),
      warehouseType:
          (json['warehouse_type'] ?? 'SALES').toString().toUpperCase(),
      tapName: (json['tap_name'] ?? '').toString(),
      salesName: (json['sales_name'] ?? '').toString(),
    );
  }
}

class StockMutationSummary {
  final int totalIn;
  final int totalOut;
  final int totalRows;

  const StockMutationSummary({
    this.totalIn = 0,
    this.totalOut = 0,
    this.totalRows = 0,
  });

  factory StockMutationSummary.fromJson(Map<String, dynamic> json) {
    return StockMutationSummary(
      totalIn: _asInt(json['total_in']),
      totalOut: _asInt(json['total_out']),
      totalRows: _asInt(json['total_rows']),
    );
  }
}

class StockMutationListResponse {
  final String salesLevel;
  final String scopeLabel;
  final String range;
  final String dateFrom;
  final String dateTo;
  final StockMutationSummary summary;
  final List<StockMutationItem> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool hasMore;

  const StockMutationListResponse({
    this.salesLevel = 'SALES',
    this.scopeLabel = '',
    this.range = '7D',
    this.dateFrom = '',
    this.dateTo = '',
    this.summary = const StockMutationSummary(),
    this.items = const [],
    this.currentPage = 1,
    this.lastPage = 1,
    this.total = 0,
    this.hasMore = false,
  });

  factory StockMutationListResponse.fromJson(Map<String, dynamic> json) {
    final summaryMap =
        (json['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final pageMap =
        (json['pagination'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => StockMutationItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <StockMutationItem>[];

    return StockMutationListResponse(
      salesLevel: (json['sales_level'] ?? 'SALES').toString().toUpperCase(),
      scopeLabel: (json['scope_label'] ?? '').toString(),
      range: (json['range'] ?? '7D').toString(),
      dateFrom: (json['date_from'] ?? '').toString(),
      dateTo: (json['date_to'] ?? '').toString(),
      summary: StockMutationSummary.fromJson(summaryMap),
      items: items,
      currentPage: _asInt(pageMap['current_page'], fallback: 1),
      lastPage: _asInt(pageMap['last_page'], fallback: 1),
      total: _asInt(pageMap['total']),
      hasMore: pageMap['has_more'] == true,
    );
  }
}

int _asInt(dynamic v, {int fallback = 0}) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? fallback;
}
