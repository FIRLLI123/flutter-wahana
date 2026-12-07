class ActiveCheckinInfo {
  final int id;
  final int customerId;
  final String customerCode;
  final String customerName;
  final String nomorRs;
  final String digiposId;
  final String customerAddress;
  final String orderChannel;
  final String checkinAt;
  final String checkinTimeLabel;
  final double? checkinLat;
  final double? checkinLng;
  final double? distanceMeters;

  const ActiveCheckinInfo({
    required this.id,
    required this.customerId,
    required this.customerCode,
    required this.customerName,
    this.nomorRs = '',
    this.digiposId = '',
    this.customerAddress = '',
    this.orderChannel = 'FISIK',
    this.checkinAt = '',
    this.checkinTimeLabel = '',
    this.checkinLat,
    this.checkinLng,
    this.distanceMeters,
  });

  factory ActiveCheckinInfo.fromJson(Map<String, dynamic> json) {
    return ActiveCheckinInfo(
      id: _asInt(json['id']),
      customerId: _asInt(json['customer_id']),
      customerCode: (json['customer_code'] ?? '-').toString(),
      customerName: (json['customer_name'] ?? '-').toString(),
      nomorRs: (json['nomor_rs'] ?? '').toString(),
      digiposId: (json['digipos_id'] ?? '').toString(),
      customerAddress: (json['customer_address'] ?? '').toString(),
      orderChannel: (json['order_channel'] ?? 'FISIK').toString(),
      checkinAt: (json['checkin_at'] ?? '').toString(),
      checkinTimeLabel: (json['checkin_time_label'] ?? '').toString(),
      checkinLat: _asDoubleOrNull(json['checkin_lat']),
      checkinLng: _asDoubleOrNull(json['checkin_lng']),
      distanceMeters: _asDoubleOrNull(json['distance_meters']),
    );
  }
}

class OrderFlowInitResult {
  final int minSearchChars;
  final String todayPjpDay;
  final ActiveCheckinInfo? activeCheckin;

  const OrderFlowInitResult({
    this.minSearchChars = 4,
    this.todayPjpDay = '',
    this.activeCheckin,
  });

  factory OrderFlowInitResult.fromJson(Map<String, dynamic> data) {
    final cfg = (data['config'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawCheckin = data['active_checkin'];
    return OrderFlowInitResult(
      minSearchChars: _asInt(cfg['min_search_chars'], fallback: 4),
      todayPjpDay: (cfg['today_pjp_day'] ?? '').toString(),
      activeCheckin: rawCheckin is Map
          ? ActiveCheckinInfo.fromJson(Map<String, dynamic>.from(rawCheckin))
          : null,
    );
  }
}

class CustomerSearchItem {
  final int id;
  final String code;
  final String name;
  final String ownerName;
  final String phone;
  final String nomorRs;
  final String digiposId;
  final String address;
  final int creditLimit;
  final bool isPjpToday;
  final bool isCheckedInHere;
  final double? latitude;
  final double? longitude;

  const CustomerSearchItem({
    required this.id,
    required this.code,
    required this.name,
    this.ownerName = '',
    this.phone = '',
    this.nomorRs = '',
    this.digiposId = '',
    this.address = '',
    this.creditLimit = 0,
    this.isPjpToday = false,
    this.isCheckedInHere = false,
    this.latitude,
    this.longitude,
  });

  factory CustomerSearchItem.fromJson(Map<String, dynamic> json) {
    return CustomerSearchItem(
      id: _asInt(json['id']),
      code: (json['code'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      ownerName: (json['owner_name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      nomorRs: (json['nomor_rs'] ?? '').toString(),
      digiposId: (json['digipos_id'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      creditLimit: _asInt(json['credit_limit']),
      isPjpToday: json['is_pjp_today'] == true,
      isCheckedInHere: json['is_checked_in_here'] == true,
      latitude: _asDoubleOrNull(json['latitude']),
      longitude: _asDoubleOrNull(json['longitude']),
    );
  }
}

class CustomerSearchResponse {
  final int minSearchChars;
  final List<CustomerSearchItem> customers;
  final ActiveCheckinInfo? activeCheckin;

  const CustomerSearchResponse({
    required this.minSearchChars,
    required this.customers,
    this.activeCheckin,
  });

  factory CustomerSearchResponse.fromJson(Map<String, dynamic> data) {
    final rawList = data['customers'];
    final items = rawList is List
        ? rawList
            .whereType<Map>()
            .map((e) => CustomerSearchItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <CustomerSearchItem>[];
    final rawCheckin = data['active_checkin'];
    return CustomerSearchResponse(
      minSearchChars: _asInt(data['min_search_chars'], fallback: 4),
      customers: items,
      activeCheckin: rawCheckin is Map
          ? ActiveCheckinInfo.fromJson(Map<String, dynamic>.from(rawCheckin))
          : null,
    );
  }
}

class CustomerDetailInfo {
  final int id;
  final String code;
  final String name;
  final String ownerName;
  final String phone;
  final String nomorRs;
  final String digiposId;
  final String hariPjp;
  final bool isPjpToday;
  final String tapName;
  final String address;
  final double? latitude;
  final double? longitude;
  final int creditLimit;
  final int remainingCreditLimit;
  final int visitCount;

  const CustomerDetailInfo({
    required this.id,
    required this.code,
    required this.name,
    this.ownerName = '-',
    this.phone = '-',
    this.nomorRs = '-',
    this.digiposId = '-',
    this.hariPjp = '-',
    this.isPjpToday = false,
    this.tapName = '-',
    this.address = '-',
    this.latitude,
    this.longitude,
    this.creditLimit = 0,
    this.remainingCreditLimit = 0,
    this.visitCount = 0,
  });

  factory CustomerDetailInfo.fromJson(Map<String, dynamic> json) {
    return CustomerDetailInfo(
      id: _asInt(json['id']),
      code: (json['code'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      ownerName: (json['owner_name'] ?? '-').toString(),
      phone: (json['phone'] ?? '-').toString(),
      nomorRs: (json['nomor_rs'] ?? '-').toString(),
      digiposId: (json['digipos_id'] ?? '-').toString(),
      hariPjp: (json['hari_pjp'] ?? '-').toString(),
      isPjpToday: json['is_pjp_today'] == true,
      tapName: (json['tap_name'] ?? '-').toString(),
      address: (json['address'] ?? '-').toString(),
      latitude: _asDoubleOrNull(json['latitude']),
      longitude: _asDoubleOrNull(json['longitude']),
      creditLimit: _asInt(json['credit_limit']),
      remainingCreditLimit: _asInt(json['remaining_credit_limit']),
      visitCount: _asInt(json['visit_count']),
    );
  }
}

class CustomerSalesSummary {
  final int totalSoCount;
  final int totalOmzet;
  final int thisMonthOmzet;
  final int totalPcs;
  final String lastOrderDate;
  final List<String> chartLabels;
  final List<int> chartValues;
  final List<int> chartCounts;

  const CustomerSalesSummary({
    this.totalSoCount = 0,
    this.totalOmzet = 0,
    this.thisMonthOmzet = 0,
    this.totalPcs = 0,
    this.lastOrderDate = '-',
    this.chartLabels = const [],
    this.chartValues = const [],
    this.chartCounts = const [],
  });

  factory CustomerSalesSummary.fromJson(Map<String, dynamic> json) {
    final labels = (json['chart_labels'] is List)
        ? (json['chart_labels'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    final values = (json['chart_values'] is List)
        ? (json['chart_values'] as List).map((e) => _asInt(e)).toList()
        : const <int>[];
    final counts = (json['chart_counts'] is List)
        ? (json['chart_counts'] as List).map((e) => _asInt(e)).toList()
        : const <int>[];

    return CustomerSalesSummary(
      totalSoCount: _asInt(json['total_so_count']),
      totalOmzet: _asInt(json['total_omzet']),
      thisMonthOmzet: _asInt(json['this_month_omzet']),
      totalPcs: _asInt(json['total_pcs']),
      lastOrderDate: (json['last_order_date'] ?? '-').toString(),
      chartLabels: labels,
      chartValues: values,
      chartCounts: counts,
    );
  }
}

class CustomerOpenInvoice {
  final int id;
  final String docNumber;
  final String invoiceDate;
  final String dueDate;
  final int totalAmount;
  final int paidAmount;
  final int balanceAmount;
  final String status;
  final bool isOverdue;

  const CustomerOpenInvoice({
    required this.id,
    required this.docNumber,
    required this.invoiceDate,
    required this.dueDate,
    required this.totalAmount,
    required this.paidAmount,
    required this.balanceAmount,
    required this.status,
    required this.isOverdue,
  });

  factory CustomerOpenInvoice.fromJson(Map<String, dynamic> json) {
    return CustomerOpenInvoice(
      id: _asInt(json['id']),
      docNumber: (json['doc_number'] ?? '-').toString(),
      invoiceDate: (json['invoice_date'] ?? '-').toString(),
      dueDate: (json['due_date'] ?? '-').toString(),
      totalAmount: _asInt(json['total_amount']),
      paidAmount: _asInt(json['paid_amount']),
      balanceAmount: _asInt(json['balance_amount']),
      status: (json['status'] ?? 'UNPAID').toString(),
      isOverdue: json['is_overdue'] == true,
    );
  }
}

class CustomerArSummary {
  final int unpaidTotal;
  final int unpaidCount;
  final int overdueCount;
  final int overdueTotal;
  final List<CustomerOpenInvoice> openInvoices;

  const CustomerArSummary({
    this.unpaidTotal = 0,
    this.unpaidCount = 0,
    this.overdueCount = 0,
    this.overdueTotal = 0,
    this.openInvoices = const [],
  });

  factory CustomerArSummary.fromJson(Map<String, dynamic> json) {
    final rawInvoices = json['open_invoices'];
    final list = rawInvoices is List
        ? rawInvoices
            .whereType<Map>()
            .map((e) => CustomerOpenInvoice.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <CustomerOpenInvoice>[];

    return CustomerArSummary(
      unpaidTotal: _asInt(json['unpaid_total']),
      unpaidCount: _asInt(json['unpaid_count']),
      overdueCount: _asInt(json['overdue_count']),
      overdueTotal: _asInt(json['overdue_total']),
      openInvoices: list,
    );
  }
}

class CustomerRecentOrder {
  final int id;
  final String docNumber;
  final String orderDate;
  final int grandTotal;
  final int totalQty;
  final String status;

  const CustomerRecentOrder({
    required this.id,
    required this.docNumber,
    required this.orderDate,
    required this.grandTotal,
    required this.totalQty,
    required this.status,
  });

  factory CustomerRecentOrder.fromJson(Map<String, dynamic> json) {
    return CustomerRecentOrder(
      id: _asInt(json['id']),
      docNumber: (json['doc_number'] ?? '-').toString(),
      orderDate: (json['order_date'] ?? '-').toString(),
      grandTotal: _asInt(json['grand_total']),
      totalQty: _asInt(json['total_qty']),
      status: (json['status'] ?? '-').toString(),
    );
  }
}

class CustomerDashboardData {
  final CustomerDetailInfo customer;
  final CustomerSalesSummary salesSummary;
  final CustomerArSummary arSummary;
  final List<CustomerRecentOrder> recentOrders;
  final ActiveCheckinInfo? activeCheckin;

  const CustomerDashboardData({
    required this.customer,
    required this.salesSummary,
    required this.arSummary,
    required this.recentOrders,
    this.activeCheckin,
  });

  factory CustomerDashboardData.fromJson(Map<String, dynamic> data) {
    final custMap =
        (data['customer'] as Map?)?.cast<String, dynamic>() ?? const {};
    final salesMap =
        (data['sales_summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final arMap =
        (data['ar_summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawOrders = data['recent_orders'];
    final orders = rawOrders is List
        ? rawOrders
            .whereType<Map>()
            .map((e) => CustomerRecentOrder.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <CustomerRecentOrder>[];
    final rawCheckin = data['active_checkin'];

    return CustomerDashboardData(
      customer: CustomerDetailInfo.fromJson(custMap),
      salesSummary: CustomerSalesSummary.fromJson(salesMap),
      arSummary: CustomerArSummary.fromJson(arMap),
      recentOrders: orders,
      activeCheckin: rawCheckin is Map
          ? ActiveCheckinInfo.fromJson(Map<String, dynamic>.from(rawCheckin))
          : null,
    );
  }
}

class CheckinOutcome {
  final bool success;
  final bool alreadyCheckedIn;
  final String message;
  final ActiveCheckinInfo? checkin;
  final ActiveCheckinInfo? conflictActiveCheckin;

  const CheckinOutcome({
    required this.success,
    required this.message,
    this.alreadyCheckedIn = false,
    this.checkin,
    this.conflictActiveCheckin,
  });
}

class SalesActivityItem {
  final int id;
  final String activityType;
  final int? customerId;
  final String title;
  final String subtitle;
  final String timeLabel;
  final String badgeText;
  final String badgeTone;
  final String occurredAt;

  const SalesActivityItem({
    required this.id,
    required this.activityType,
    this.customerId,
    required this.title,
    required this.subtitle,
    required this.timeLabel,
    required this.badgeText,
    required this.badgeTone,
    required this.occurredAt,
  });

  factory SalesActivityItem.fromJson(Map<String, dynamic> json) {
    return SalesActivityItem(
      id: _asInt(json['id']),
      activityType: (json['activity_type'] ?? 'GENERAL').toString(),
      customerId: json['customer_id'] != null ? _asInt(json['customer_id']) : null,
      title: (json['title'] ?? '-').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      timeLabel: (json['time_label'] ?? '').toString(),
      badgeText: (json['badge_text'] ?? '').toString(),
      badgeTone: (json['badge_tone'] ?? 'maroon').toString(),
      occurredAt: (json['occurred_at'] ?? '').toString(),
    );
  }
}

class SalesActivitiesResponse {
  final String filter;
  final int todayCount;
  final int yesterdayCount;
  final int sevenDaysCount;
  final List<SalesActivityItem> activities;

  const SalesActivitiesResponse({
    required this.filter,
    required this.todayCount,
    required this.yesterdayCount,
    required this.sevenDaysCount,
    required this.activities,
  });

  factory SalesActivitiesResponse.fromJson(Map<String, dynamic> data) {
    final counts = (data['counts'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawList = data['activities'];
    final items = rawList is List
        ? rawList
            .whereType<Map>()
            .map((e) => SalesActivityItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <SalesActivityItem>[];

    return SalesActivitiesResponse(
      filter: (data['filter'] ?? 'today').toString(),
      todayCount: _asInt(counts['today']),
      yesterdayCount: _asInt(counts['yesterday']),
      sevenDaysCount: _asInt(counts['7days']),
      activities: items,
    );
  }
}

class SoWarehouseInfo {
  final int id;
  final String code;
  final String name;

  const SoWarehouseInfo({
    required this.id,
    required this.code,
    required this.name,
  });

  factory SoWarehouseInfo.fromJson(Map<String, dynamic> json) {
    return SoWarehouseInfo(
      id: _asInt(json['id']),
      code: (json['code'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
    );
  }
}

class SoCutoffInfo {
  final bool isOpen;
  final String status;
  final String reason;
  final String closeTime;

  const SoCutoffInfo({
    this.isOpen = true,
    this.status = 'OPEN',
    this.reason = '',
    this.closeTime = '17:00',
  });

  factory SoCutoffInfo.fromJson(Map<String, dynamic> json) {
    return SoCutoffInfo(
      isOpen: json['is_open'] != false,
      status: (json['status'] ?? 'OPEN').toString(),
      reason: (json['reason'] ?? '').toString(),
      closeTime: (json['close_time'] ?? '17:00').toString(),
    );
  }
}

class SoCreditInfo {
  final int creditLimit;
  final int usedLimit;
  final int remainingLimit;
  final bool isEligible;
  final String reason;

  const SoCreditInfo({
    this.creditLimit = 0,
    this.usedLimit = 0,
    this.remainingLimit = 0,
    this.isEligible = true,
    this.reason = '',
  });

  factory SoCreditInfo.fromJson(Map<String, dynamic> json) {
    return SoCreditInfo(
      creditLimit: _asInt(json['credit_limit']),
      usedLimit: _asInt(json['used_limit']),
      remainingLimit: _asInt(json['remaining_limit']),
      isEligible: json['is_eligible'] == true,
      reason: (json['reason'] ?? '').toString(),
    );
  }
}

class SoProductItem {
  final int id;
  final String sku;
  final String name;
  final String denom;
  final String uom;
  final String typeKey;
  final String typeLabel;
  final int typeOrder;
  final int availableQty;
  final int normalPrice;

  const SoProductItem({
    required this.id,
    required this.sku,
    required this.name,
    this.denom = '',
    this.uom = 'PCS',
    required this.typeKey,
    required this.typeLabel,
    this.typeOrder = 1,
    required this.availableQty,
    required this.normalPrice,
  });

  factory SoProductItem.fromJson(Map<String, dynamic> json) {
    return SoProductItem(
      id: _asInt(json['id']),
      sku: (json['sku'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      denom: (json['denom'] ?? '').toString(),
      uom: (json['uom'] ?? 'PCS').toString(),
      typeKey: (json['type_key'] ?? 'PERDANA').toString(),
      typeLabel: (json['type_label'] ?? 'Perdana').toString(),
      typeOrder: _asInt(json['type_order'], fallback: 1),
      availableQty: _asInt(json['available_qty']),
      normalPrice: _asInt(json['normal_price']),
    );
  }
}

class SoProgramRule {
  final int productId;
  final String priceMode;
  final int priceValue;
  final int promoUnitPrice;
  final int minQty;
  final String notes;

  const SoProgramRule({
    required this.productId,
    required this.priceMode,
    required this.priceValue,
    required this.promoUnitPrice,
    this.minQty = 1,
    this.notes = '',
  });

  factory SoProgramRule.fromJson(Map<String, dynamic> json) {
    return SoProgramRule(
      productId: _asInt(json['product_id']),
      priceMode: (json['price_mode'] ?? 'FIXED').toString(),
      priceValue: _asInt(json['price_value']),
      promoUnitPrice: _asInt(json['promo_unit_price']),
      minQty: _asInt(json['min_qty'], fallback: 1),
      notes: (json['notes'] ?? '').toString(),
    );
  }
}

class SoProgramEvent {
  final int id;
  final String code;
  final String name;
  final String description;
  final String? endDate;
  final Map<int, SoProgramRule> rulesByProductId;

  const SoProgramEvent({
    required this.id,
    required this.code,
    required this.name,
    this.description = '',
    this.endDate,
    required this.rulesByProductId,
  });

  factory SoProgramEvent.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final Map<int, SoProgramRule> map = {};
    if (rawItems is List) {
      for (final raw in rawItems.whereType<Map>()) {
        final rule = SoProgramRule.fromJson(Map<String, dynamic>.from(raw));
        if (rule.productId > 0) {
          map[rule.productId] = rule;
        }
      }
    }
    return SoProgramEvent(
      id: _asInt(json['id']),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      endDate: json['end_date']?.toString(),
      rulesByProductId: map,
    );
  }
}

class SoCatalogResponse {
  final SoWarehouseInfo warehouse;
  final SoCutoffInfo cutoff;
  final SoCreditInfo credit;
  final List<SoProductItem> products;
  final List<SoProgramEvent> programs;

  const SoCatalogResponse({
    required this.warehouse,
    required this.cutoff,
    required this.credit,
    required this.products,
    required this.programs,
  });

  factory SoCatalogResponse.fromJson(Map<String, dynamic> data) {
    final whMap =
        (data['warehouse'] as Map?)?.cast<String, dynamic>() ?? const {};
    final cutMap =
        (data['cutoff'] as Map?)?.cast<String, dynamic>() ?? const {};
    final credMap =
        (data['credit'] as Map?)?.cast<String, dynamic>() ?? const {};

    final rawProducts = data['products'];
    final products = rawProducts is List
        ? rawProducts
            .whereType<Map>()
            .map((e) => SoProductItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <SoProductItem>[];

    final rawPrograms = data['programs'];
    final programs = rawPrograms is List
        ? rawPrograms
            .whereType<Map>()
            .map((e) => SoProgramEvent.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <SoProgramEvent>[];

    return SoCatalogResponse(
      warehouse: SoWarehouseInfo.fromJson(whMap),
      cutoff: SoCutoffInfo.fromJson(cutMap),
      credit: SoCreditInfo.fromJson(credMap),
      products: products,
      programs: programs,
    );
  }
}

class SoSubmitReceiptItem {
  final int productId;
  final String sku;
  final String name;
  final String typeKey;
  final String typeLabel;
  final int quantity;
  final int normalUnitPrice;
  final int unitPrice;
  final int subtotal;
  final bool isPromo;
  final int stockAfter;

  const SoSubmitReceiptItem({
    required this.productId,
    required this.sku,
    required this.name,
    required this.typeKey,
    required this.typeLabel,
    required this.quantity,
    required this.normalUnitPrice,
    required this.unitPrice,
    required this.subtotal,
    required this.isPromo,
    required this.stockAfter,
  });

  factory SoSubmitReceiptItem.fromJson(Map<String, dynamic> json) {
    return SoSubmitReceiptItem(
      productId: _asInt(json['product_id']),
      sku: (json['sku'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      typeKey: (json['type_key'] ?? 'PERDANA').toString(),
      typeLabel: (json['type_label'] ?? 'Perdana').toString(),
      quantity: _asInt(json['quantity']),
      normalUnitPrice: _asInt(json['normal_unit_price']),
      unitPrice: _asInt(json['unit_price']),
      subtotal: _asInt(json['subtotal']),
      isPromo: json['is_promo'] == true,
      stockAfter: _asInt(json['stock_after']),
    );
  }
}

class SoReceiptMeta {
  final String companyName;
  final String companySubtitle;
  final String branchLabel;
  final String companyAddress;
  final String footerNote;

  const SoReceiptMeta({
    this.companyName = 'PT WAHANA PUTRA YUDHA',
    this.companySubtitle = 'Authorized Telco Distribution',
    this.branchLabel = 'Kantor Cabang Operasional',
    this.companyAddress = 'Bukti Penyerahan Barang & Faktur Resmi',
    this.footerNote =
        'Barang telah diterima dalam kondisi baik & sesuai.\nSimpan struk ini sebagai bukti transaksi sah.',
  });

  factory SoReceiptMeta.fromJson(Map<String, dynamic> json) {
    String nonEmpty(dynamic v, String def) {
      final s = (v ?? '').toString().trim();
      return s.isEmpty ? def : s;
    }

    return SoReceiptMeta(
      companyName: nonEmpty(json['company_name'], 'PT WAHANA PUTRA YUDHA'),
      companySubtitle:
          nonEmpty(json['company_subtitle'], 'Authorized Telco Distribution'),
      branchLabel: nonEmpty(json['branch_label'], 'Kantor Cabang Operasional'),
      companyAddress: nonEmpty(
        json['company_address'],
        'Bukti Penyerahan Barang & Faktur Resmi',
      ),
      footerNote: nonEmpty(
        json['footer_note'],
        'Barang telah diterima dalam kondisi baik & sesuai.\nSimpan struk ini sebagai bukti transaksi sah.',
      ),
    );
  }
}

class SoSubmitResult {
  final int soId;
  final int gdId;
  final int arId;
  final String soNumber;
  final String gdNumber;
  final String arNumber;
  final String orderDate;
  final String orderTime;
  final String dueDate;
  final String salesName;
  final String salesCode;
  final String tapName;
  final String customerName;
  final String customerCode;
  final String customerAddress;
  final String warehouseName;
  final String? programName;
  final String? notes;
  final int totalItems;
  final int totalQty;
  final int normalSubtotal;
  final int promoSaving;
  final int grandTotal;
  final int remainingCreditLimit;
  final SoReceiptMeta receiptMeta;
  final List<SoSubmitReceiptItem> items;

  const SoSubmitResult({
    required this.soId,
    required this.gdId,
    required this.arId,
    required this.soNumber,
    required this.gdNumber,
    required this.arNumber,
    required this.orderDate,
    this.orderTime = '-',
    required this.dueDate,
    this.salesName = '-',
    this.salesCode = '-',
    this.tapName = '-',
    required this.customerName,
    required this.customerCode,
    this.customerAddress = '-',
    required this.warehouseName,
    this.programName,
    this.notes,
    required this.totalItems,
    required this.totalQty,
    required this.normalSubtotal,
    required this.promoSaving,
    required this.grandTotal,
    required this.remainingCreditLimit,
    this.receiptMeta = const SoReceiptMeta(),
    required this.items,
  });

  factory SoSubmitResult.fromJson(Map<String, dynamic> data) {
    final rawItems = data['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => SoSubmitReceiptItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <SoSubmitReceiptItem>[];
    final rawMeta = data['receipt_meta'];
    final meta = rawMeta is Map
        ? SoReceiptMeta.fromJson(Map<String, dynamic>.from(rawMeta))
        : const SoReceiptMeta();

    return SoSubmitResult(
      soId: _asInt(data['so_id']),
      gdId: _asInt(data['gd_id']),
      arId: _asInt(data['ar_id']),
      soNumber: (data['so_number'] ?? '-').toString(),
      gdNumber: (data['gd_number'] ?? '-').toString(),
      arNumber: (data['ar_number'] ?? '-').toString(),
      orderDate: (data['order_date'] ?? '-').toString(),
      orderTime: (data['order_time'] ?? '-').toString(),
      dueDate: (data['due_date'] ?? '-').toString(),
      salesName: (data['sales_name'] ?? '-').toString(),
      salesCode: (data['sales_code'] ?? '-').toString(),
      tapName: (data['tap_name'] ?? '-').toString(),
      customerName: (data['customer_name'] ?? '-').toString(),
      customerCode: (data['customer_code'] ?? '-').toString(),
      customerAddress: (data['customer_address'] ?? '-').toString(),
      warehouseName: (data['warehouse_name'] ?? '-').toString(),
      programName: data['program_name']?.toString(),
      notes: data['notes']?.toString(),
      totalItems: _asInt(data['total_items']),
      totalQty: _asInt(data['total_qty']),
      normalSubtotal: _asInt(data['normal_subtotal']),
      promoSaving: _asInt(data['promo_saving']),
      grandTotal: _asInt(data['grand_total']),
      remainingCreditLimit: _asInt(data['remaining_credit_limit']),
      receiptMeta: meta,
      items: items,
    );
  }
}

int _asInt(dynamic v, {int fallback = 0}) {
  if (v is int) return v;
  if (v is num) return v.round();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double? _asDoubleOrNull(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}
