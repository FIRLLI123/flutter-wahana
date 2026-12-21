class PeerSalesOption {
  final int salesId;
  final String salesCode;
  final String salesName;
  final int warehouseId;
  final String warehouseName;

  const PeerSalesOption({
    required this.salesId,
    this.salesCode = '',
    required this.salesName,
    required this.warehouseId,
    this.warehouseName = '',
  });

  factory PeerSalesOption.fromJson(Map<String, dynamic> json) {
    return PeerSalesOption(
      salesId: _toInt(json['sales_id']),
      salesCode: (json['sales_code'] ?? '').toString(),
      salesName: (json['sales_name'] ?? '').toString(),
      warehouseId: _toInt(json['warehouse_id']),
      warehouseName: (json['warehouse_name'] ?? '').toString(),
    );
  }
}

class MovableProductOption {
  final int productId;
  final String sku;
  final String name;
  final String uom;
  final String typeLabel;
  final int availableQty;

  const MovableProductOption({
    required this.productId,
    this.sku = '',
    required this.name,
    this.uom = 'pcs',
    this.typeLabel = 'Produk',
    this.availableQty = 0,
  });

  factory MovableProductOption.fromJson(Map<String, dynamic> json) {
    return MovableProductOption(
      productId: _toInt(json['product_id']),
      sku: (json['sku'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      uom: (json['uom'] ?? 'pcs').toString(),
      typeLabel: (json['type_label'] ?? 'Produk').toString(),
      availableQty: _toInt(json['available_qty']),
    );
  }
}

class StockMovementInitResponse {
  final String ownWarehouseName;
  final String tapName;
  final List<PeerSalesOption> peerSales;
  final List<MovableProductOption> products;

  const StockMovementInitResponse({
    this.ownWarehouseName = '',
    this.tapName = '',
    this.peerSales = const [],
    this.products = const [],
  });

  factory StockMovementInitResponse.fromJson(Map<String, dynamic> json) {
    final wh =
        (json['own_warehouse'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawPeers = json['peer_sales'];
    final peers = rawPeers is List
        ? rawPeers
            .whereType<Map>()
            .map((e) => PeerSalesOption.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <PeerSalesOption>[];

    final rawProds = json['products'];
    final prods = rawProds is List
        ? rawProds
            .whereType<Map>()
            .map((e) =>
                MovableProductOption.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <MovableProductOption>[];

    return StockMovementInitResponse(
      ownWarehouseName: (wh['name'] ?? '').toString(),
      tapName: (wh['tap_name'] ?? '').toString(),
      peerSales: peers,
      products: prods,
    );
  }
}

class StockMovementLineItem {
  final int productId;
  final String sku;
  final String productName;
  final String uom;
  final int quantity;

  const StockMovementLineItem({
    required this.productId,
    this.sku = '',
    required this.productName,
    this.uom = 'pcs',
    this.quantity = 0,
  });

  factory StockMovementLineItem.fromJson(Map<String, dynamic> json) {
    return StockMovementLineItem(
      productId: _toInt(json['product_id']),
      sku: (json['sku'] ?? '').toString(),
      productName: (json['product_name'] ?? '').toString(),
      uom: (json['uom'] ?? 'pcs').toString(),
      quantity: _toInt(json['quantity']),
    );
  }
}

class StockMovementRecord {
  final int id;
  final String docNumber;
  final String movementDate;
  final String time;
  final String status; // PENDING | COMPLETED | REJECTED | CANCELLED
  final String direction; // INCOMING | OUTGOING
  final String senderLabel;
  final String receiverLabel;
  final bool isFromAdmin;
  final bool requiresAdminApproval;
  final bool canApprove;
  final String notes;
  final int totalQty;
  final int itemsCount;
  final List<StockMovementLineItem> items;

  const StockMovementRecord({
    required this.id,
    this.docNumber = '',
    this.movementDate = '',
    this.time = '',
    this.status = 'PENDING',
    this.direction = 'INCOMING',
    this.senderLabel = '',
    this.receiverLabel = '',
    this.isFromAdmin = false,
    this.requiresAdminApproval = false,
    this.canApprove = false,
    this.notes = '',
    this.totalQty = 0,
    this.itemsCount = 0,
    this.items = const [],
  });

  bool get isPending => status == 'PENDING';

  factory StockMovementRecord.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) =>
                StockMovementLineItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <StockMovementLineItem>[];

    final status = (json['status'] ?? 'PENDING').toString().toUpperCase();
    final direction = (json['direction'] ?? 'INCOMING').toString().toUpperCase();
    final isFromAdmin = json['is_from_admin'] == true;
    final requiresAdmin = json.containsKey('requires_admin_approval')
        ? json['requires_admin_approval'] == true
        : (!isFromAdmin && direction == 'INCOMING');
    final canApprove = json.containsKey('can_approve')
        ? json['can_approve'] == true
        : (status == 'PENDING' && direction == 'INCOMING' && !requiresAdmin);

    return StockMovementRecord(
      id: _toInt(json['id']),
      docNumber: (json['doc_number'] ?? '').toString(),
      movementDate: (json['movement_date'] ?? '').toString(),
      time: (json['time'] ?? '').toString(),
      status: status,
      direction: direction,
      senderLabel: (json['sender_label'] ?? '').toString(),
      receiverLabel: (json['receiver_label'] ?? '').toString(),
      isFromAdmin: isFromAdmin,
      requiresAdminApproval: requiresAdmin,
      canApprove: canApprove,
      notes: (json['notes'] ?? '').toString(),
      totalQty: _toInt(json['total_qty']),
      itemsCount: _toInt(json['items_count']),
      items: items,
    );
  }
}

class StockMovementListResponse {
  final int pendingIncomingCount;
  final List<StockMovementRecord> incoming;
  final List<StockMovementRecord> outgoing;

  const StockMovementListResponse({
    this.pendingIncomingCount = 0,
    this.incoming = const [],
    this.outgoing = const [],
  });

  factory StockMovementListResponse.fromJson(Map<String, dynamic> json) {
    List<StockMovementRecord> parseList(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => StockMovementRecord.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    return StockMovementListResponse(
      pendingIncomingCount: _toInt(json['pending_incoming_count']),
      incoming: parseList(json['incoming']),
      outgoing: parseList(json['outgoing']),
    );
  }
}

int _toInt(dynamic v, {int fallback = 0}) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? fallback;
}
