import 'order_flow_models.dart';

class ConsignmentItemLine {
  final int productId;
  final String sku;
  final String productName;
  final String uom;
  final int qtyConsigned;
  final int qtySold;
  final int qtyReturned;
  final int unitPrice;
  final int subtotalEstimated;

  const ConsignmentItemLine({
    required this.productId,
    required this.sku,
    required this.productName,
    required this.uom,
    required this.qtyConsigned,
    this.qtySold = 0,
    this.qtyReturned = 0,
    this.unitPrice = 0,
    this.subtotalEstimated = 0,
  });

  factory ConsignmentItemLine.fromJson(Map<String, dynamic> json) {
    return ConsignmentItemLine(
      productId: _toInt(json['product_id']),
      sku: (json['sku'] ?? '-').toString(),
      productName: (json['product_name'] ?? '-').toString(),
      uom: (json['uom'] ?? 'pcs').toString(),
      qtyConsigned: _toInt(json['qty_consigned']),
      qtySold: _toInt(json['qty_sold']),
      qtyReturned: _toInt(json['qty_returned']),
      unitPrice: _toInt(json['unit_price']),
      subtotalEstimated: _toInt(json['subtotal_estimated']),
    );
  }
}

class ConsignmentRecord {
  final int id;
  final String docNumber;
  final String consignmentDate;
  final String consignmentDateLabel;
  final String consignmentTime;
  final String expiredDate;
  final String expiredDateLabel;
  final bool isExpired;
  final int daysLeft;
  final String status; // OPEN | SOLD | PARTIAL_RETURNED | RETURNED
  final String statusLabel;
  final int customerId;
  final String customerCode;
  final String customerName;
  final String customerAddress;
  final String? customerNomorRs;
  final String? customerDigiposId;
  final int salesId;
  final String salesName;
  final String salesCode;
  final String tapName;
  final int totalQty;
  final int soldQty;
  final int returnedQty;
  final int estimatedTotal;
  final int? salesOrderId;
  final String? soNumber;
  final int? soGrandTotal;
  final String? returnDocNumber;
  final String? settledAtLabel;
  final String? notes;
  final String? photoUrl;
  final List<ConsignmentItemLine> items;

  const ConsignmentRecord({
    required this.id,
    required this.docNumber,
    required this.consignmentDate,
    required this.consignmentDateLabel,
    required this.consignmentTime,
    required this.expiredDate,
    required this.expiredDateLabel,
    this.isExpired = false,
    this.daysLeft = 0,
    required this.status,
    required this.statusLabel,
    required this.customerId,
    required this.customerCode,
    required this.customerName,
    this.customerAddress = '',
    this.customerNomorRs,
    this.customerDigiposId,
    required this.salesId,
    required this.salesName,
    required this.salesCode,
    this.tapName = '',
    this.totalQty = 0,
    this.soldQty = 0,
    this.returnedQty = 0,
    this.estimatedTotal = 0,
    this.salesOrderId,
    this.soNumber,
    this.soGrandTotal,
    this.returnDocNumber,
    this.settledAtLabel,
    this.notes,
    this.photoUrl,
    this.items = const [],
  });

  bool get isOpen => status == 'OPEN';

  factory ConsignmentRecord.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => ConsignmentItemLine.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <ConsignmentItemLine>[];

    return ConsignmentRecord(
      id: _toInt(json['id']),
      docNumber: (json['doc_number'] ?? '-').toString(),
      consignmentDate: (json['consignment_date'] ?? '').toString(),
      consignmentDateLabel: (json['consignment_date_label'] ?? '-').toString(),
      consignmentTime: (json['consignment_time'] ?? '').toString(),
      expiredDate: (json['expired_date'] ?? '').toString(),
      expiredDateLabel: (json['expired_date_label'] ?? '-').toString(),
      isExpired: json['is_expired'] == true,
      daysLeft: _toInt(json['days_left']),
      status: (json['status'] ?? 'OPEN').toString(),
      statusLabel: (json['status_label'] ?? '').toString(),
      customerId: _toInt(json['customer_id']),
      customerCode: (json['customer_code'] ?? '-').toString(),
      customerName: (json['customer_name'] ?? '-').toString(),
      customerAddress: (json['customer_address'] ?? '').toString(),
      customerNomorRs: _nullableString(json['customer_nomor_rs']),
      customerDigiposId: _nullableString(json['customer_digipos_id']),
      salesId: _toInt(json['sales_id']),
      salesName: (json['sales_name'] ?? '-').toString(),
      salesCode: (json['sales_code'] ?? '-').toString(),
      tapName: (json['tap_name'] ?? '').toString(),
      totalQty: _toInt(json['total_qty']),
      soldQty: _toInt(json['sold_qty']),
      returnedQty: _toInt(json['returned_qty']),
      estimatedTotal: _toInt(json['estimated_total']),
      salesOrderId: json['sales_order_id'] != null ? _toInt(json['sales_order_id']) : null,
      soNumber: _nullableString(json['so_number']),
      soGrandTotal: json['so_grand_total'] != null ? _toInt(json['so_grand_total']) : null,
      returnDocNumber: _nullableString(json['return_doc_number']),
      settledAtLabel: _nullableString(json['settled_at_label']),
      notes: _nullableString(json['notes']),
      photoUrl: _nullableString(json['photo_url']),
      items: items,
    );
  }
}

class ConsignmentSalesOption {
  final int id;
  final String code;
  final String name;

  const ConsignmentSalesOption({
    required this.id,
    required this.code,
    required this.name,
  });

  factory ConsignmentSalesOption.fromJson(Map<String, dynamic> json) {
    return ConsignmentSalesOption(
      id: _toInt(json['id']),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '-').toString(),
    );
  }
}

class ConsignmentSummary {
  final int openCount;
  final int expiredCount;
  final int openQty;
  final int openEstimatedTotal;

  const ConsignmentSummary({
    this.openCount = 0,
    this.expiredCount = 0,
    this.openQty = 0,
    this.openEstimatedTotal = 0,
  });

  factory ConsignmentSummary.fromJson(Map<String, dynamic> json) {
    return ConsignmentSummary(
      openCount: _toInt(json['open_count']),
      expiredCount: _toInt(json['expired_count']),
      openQty: _toInt(json['open_qty']),
      openEstimatedTotal: _toInt(json['open_estimated_total']),
    );
  }
}

class ConsignmentListResponse {
  final String salesLevel;
  final String scopeLabel;
  final bool canCreate;
  final List<ConsignmentSalesOption> salesOptions;
  final ConsignmentSummary summary;
  final List<ConsignmentRecord> items;

  const ConsignmentListResponse({
    this.salesLevel = 'SALES',
    this.scopeLabel = '',
    this.canCreate = false,
    this.salesOptions = const [],
    this.summary = const ConsignmentSummary(),
    this.items = const [],
  });

  factory ConsignmentListResponse.fromJson(Map<String, dynamic> json) {
    final rawSales = json['sales_options'];
    final rawItems = json['items'];
    final rawSummary = (json['summary'] as Map?)?.cast<String, dynamic>() ?? const {};

    return ConsignmentListResponse(
      salesLevel: (json['sales_level'] ?? 'SALES').toString().toUpperCase(),
      scopeLabel: (json['scope_label'] ?? '').toString(),
      canCreate: json['can_create'] == true,
      salesOptions: rawSales is List
          ? rawSales
              .whereType<Map>()
              .map((e) => ConsignmentSalesOption.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      summary: ConsignmentSummary.fromJson(rawSummary),
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map((e) => ConsignmentRecord.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class ConsignmentOutletOption {
  final int id;
  final String code;
  final String name;
  final String address;
  final String? nomorRs;
  final String? digiposId;
  final bool hasOpenConsignment;
  final String? openConsignmentNumber;

  const ConsignmentOutletOption({
    required this.id,
    required this.code,
    required this.name,
    this.address = '',
    this.nomorRs,
    this.digiposId,
    this.hasOpenConsignment = false,
    this.openConsignmentNumber,
  });

  factory ConsignmentOutletOption.fromJson(Map<String, dynamic> json) {
    return ConsignmentOutletOption(
      id: _toInt(json['id']),
      code: (json['code'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      address: (json['address'] ?? '').toString(),
      nomorRs: _nullableString(json['nomor_rs']),
      digiposId: _nullableString(json['digipos_id']),
      hasOpenConsignment: json['has_open_consignment'] == true,
      openConsignmentNumber: _nullableString(json['open_consignment_number']),
    );
  }
}

class ConsignmentProductOption {
  final int id;
  final String sku;
  final String name;
  final String uom;
  final String typeKey;
  final String typeLabel;
  final int stock;
  final int unitPrice;

  const ConsignmentProductOption({
    required this.id,
    required this.sku,
    required this.name,
    required this.uom,
    required this.typeKey,
    required this.typeLabel,
    required this.stock,
    required this.unitPrice,
  });

  factory ConsignmentProductOption.fromJson(Map<String, dynamic> json) {
    return ConsignmentProductOption(
      id: _toInt(json['id']),
      sku: (json['sku'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      uom: (json['uom'] ?? 'pcs').toString(),
      typeKey: (json['type_key'] ?? 'OTHER').toString(),
      typeLabel: (json['type_label'] ?? 'Lainnya').toString(),
      stock: _toInt(json['stock']),
      unitPrice: _toInt(json['unit_price']),
    );
  }
}

class ConsignmentProductType {
  final String key;
  final String label;

  const ConsignmentProductType({required this.key, required this.label});

  factory ConsignmentProductType.fromJson(Map<String, dynamic> json) {
    return ConsignmentProductType(
      key: (json['key'] ?? 'OTHER').toString(),
      label: (json['label'] ?? 'Lainnya').toString(),
    );
  }
}

class ConsignmentCreateInitResponse {
  final String? warehouseName;
  final String defaultExpiredDate;
  final String minExpiredDate;
  final List<ConsignmentOutletOption> outlets;
  final List<ConsignmentProductType> productTypes;
  final List<ConsignmentProductOption> products;

  const ConsignmentCreateInitResponse({
    this.warehouseName,
    required this.defaultExpiredDate,
    required this.minExpiredDate,
    this.outlets = const [],
    this.productTypes = const [],
    this.products = const [],
  });

  factory ConsignmentCreateInitResponse.fromJson(Map<String, dynamic> json) {
    final rawOutlets = json['outlets'];
    final rawTypes = json['product_types'];
    final rawProds = json['products'];

    return ConsignmentCreateInitResponse(
      warehouseName: _nullableString(json['warehouse_name']),
      defaultExpiredDate: (json['default_expired_date'] ?? '').toString(),
      minExpiredDate: (json['min_expired_date'] ?? '').toString(),
      outlets: rawOutlets is List
          ? rawOutlets
              .whereType<Map>()
              .map((e) => ConsignmentOutletOption.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      productTypes: rawTypes is List
          ? rawTypes
              .whereType<Map>()
              .map((e) => ConsignmentProductType.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      products: rawProds is List
          ? rawProds
              .whereType<Map>()
              .map((e) => ConsignmentProductOption.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class ConsignmentProgramOption {
  final int id;
  final String code;
  final String name;
  final String description;
  final String? endDateLabel;
  final Map<int, int> itemPrices;

  const ConsignmentProgramOption({
    required this.id,
    required this.code,
    required this.name,
    this.description = '',
    this.endDateLabel,
    this.itemPrices = const {},
  });

  factory ConsignmentProgramOption.fromJson(Map<String, dynamic> json) {
    final rawMap = json['item_prices'];
    final Map<int, int> prices = {};
    if (rawMap is Map) {
      rawMap.forEach((k, v) {
        final pid = int.tryParse(k.toString()) ?? 0;
        if (pid > 0) prices[pid] = _toInt(v);
      });
    }
    return ConsignmentProgramOption(
      id: _toInt(json['id']),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '-').toString(),
      description: (json['description'] ?? '').toString(),
      endDateLabel: _nullableString(json['end_date_label']),
      itemPrices: prices,
    );
  }
}

class ConsignmentSettleInitResponse {
  final ConsignmentRecord consignment;
  final List<ConsignmentProgramOption> programs;

  const ConsignmentSettleInitResponse({
    required this.consignment,
    this.programs = const [],
  });

  factory ConsignmentSettleInitResponse.fromJson(Map<String, dynamic> json) {
    final cMap = (json['consignment'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawProgs = json['programs'];
    return ConsignmentSettleInitResponse(
      consignment: ConsignmentRecord.fromJson(cMap),
      programs: rawProgs is List
          ? rawProgs
              .whereType<Map>()
              .map((e) => ConsignmentProgramOption.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class ConsignmentSettleResult {
  final String message;
  final String docNumber;
  final String status;
  final int soldQty;
  final int returnedQty;
  final String? soNumber;
  final String? returnDocNumber;
  final SoSubmitResult? soReceipt;

  const ConsignmentSettleResult({
    required this.message,
    required this.docNumber,
    required this.status,
    required this.soldQty,
    required this.returnedQty,
    this.soNumber,
    this.returnDocNumber,
    this.soReceipt,
  });
}

int _toInt(dynamic v, {int fallback = 0}) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.round();
  return int.tryParse(v.toString()) ?? fallback;
}

String? _nullableString(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}
