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
              .map(
                (e) =>
                    CustomerSearchItem.fromJson(Map<String, dynamic>.from(e)),
              )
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
              .map(
                (e) =>
                    CustomerOpenInvoice.fromJson(Map<String, dynamic>.from(e)),
              )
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

class CustomerRecentDeposit {
  final int id;
  final String docNumber;
  final String depositType; // LA | FINPAY
  final String depositDate;
  final String depositDateRaw;
  final int amount;
  final String nomorRs;
  final String digiposId;
  final String status;

  const CustomerRecentDeposit({
    required this.id,
    required this.docNumber,
    required this.depositType,
    required this.depositDate,
    this.depositDateRaw = '',
    required this.amount,
    this.nomorRs = '',
    this.digiposId = '',
    this.status = 'CONFIRMED',
  });

  factory CustomerRecentDeposit.fromJson(Map<String, dynamic> json) {
    return CustomerRecentDeposit(
      id: _asInt(json['id']),
      docNumber: (json['doc_number'] ?? '-').toString(),
      depositType: (json['deposit_type_label'] ?? json['deposit_type'] ?? 'LA')
          .toString()
          .toUpperCase(),
      depositDate: (json['deposit_date'] ?? '-').toString(),
      depositDateRaw: (json['deposit_date_raw'] ?? '').toString(),
      amount: _asInt(json['amount']),
      nomorRs: (json['nomor_rs'] ?? '').toString(),
      digiposId: (json['digipos_id'] ?? '').toString(),
      status: (json['status'] ?? 'CONFIRMED').toString(),
    );
  }
}

class OutletReceiptPhysicalLine {
  final String soNumber;
  final String sku;
  final String name;
  final String uom;
  final int quantity;
  final int unitPrice;
  final int subtotal;

  const OutletReceiptPhysicalLine({
    this.soNumber = '-',
    this.sku = '-',
    required this.name,
    this.uom = 'PCS',
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
  });

  factory OutletReceiptPhysicalLine.fromJson(Map<String, dynamic> json) {
    return OutletReceiptPhysicalLine(
      soNumber: (json['so_number'] ?? '-').toString(),
      sku: (json['sku'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      uom: (json['uom'] ?? 'PCS').toString(),
      quantity: _asInt(json['quantity']),
      unitPrice: _asInt(json['unit_price']),
      subtotal: _asInt(json['subtotal']),
    );
  }
}

class OutletReceiptDepositLine {
  final int id;
  final String docNumber;
  final String depositType; // LA | FINPAY
  final int amount;
  final String nomorRs;
  final String digiposId;
  final String time;

  const OutletReceiptDepositLine({
    this.id = 0,
    required this.docNumber,
    required this.depositType,
    required this.amount,
    this.nomorRs = '',
    this.digiposId = '',
    this.time = '',
  });

  factory OutletReceiptDepositLine.fromJson(Map<String, dynamic> json) {
    return OutletReceiptDepositLine(
      id: _asInt(json['id']),
      docNumber: (json['doc_number'] ?? '-').toString(),
      depositType: (json['deposit_type_label'] ?? json['deposit_type'] ?? 'LA')
          .toString()
          .toUpperCase(),
      amount: _asInt(json['amount']),
      nomorRs: (json['nomor_rs'] ?? '').toString(),
      digiposId: (json['digipos_id'] ?? '').toString(),
      time: (json['time'] ?? '').toString(),
    );
  }
}

class OutletCombinedReceiptData {
  final String dateRaw;
  final String dateLabel;
  final int customerId;
  final String customerName;
  final String customerCode;
  final String customerAddress;
  final String salesName;
  final String salesCode;
  final String tapName;
  final int physicalTotal;
  final int depositTotal;
  final int grandTotal;
  final List<OutletReceiptPhysicalLine> physicalItems;
  final List<OutletReceiptDepositLine> deposits;

  const OutletCombinedReceiptData({
    required this.dateRaw,
    required this.dateLabel,
    required this.customerId,
    required this.customerName,
    required this.customerCode,
    this.customerAddress = '-',
    required this.salesName,
    required this.salesCode,
    this.tapName = '-',
    required this.physicalTotal,
    required this.depositTotal,
    required this.grandTotal,
    required this.physicalItems,
    required this.deposits,
  });

  bool get hasTransactions => physicalItems.isNotEmpty || deposits.isNotEmpty;
  int get totalPhysicalQty =>
      physicalItems.fold<int>(0, (sum, it) => sum + it.quantity);

  factory OutletCombinedReceiptData.fromJson(Map<String, dynamic> json) {
    final rawPhys = json['physical_items'];
    final phys = rawPhys is List
        ? rawPhys
              .whereType<Map>()
              .map(
                (e) => OutletReceiptPhysicalLine.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <OutletReceiptPhysicalLine>[];

    final rawDeps = json['deposits'];
    final deps = rawDeps is List
        ? rawDeps
              .whereType<Map>()
              .map(
                (e) => OutletReceiptDepositLine.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <OutletReceiptDepositLine>[];

    final pTotal = _asInt(json['physical_total']);
    final dTotal = _asInt(json['deposit_total']);
    final gTotal = json['grand_total'] != null
        ? _asInt(json['grand_total'])
        : (pTotal + dTotal);

    return OutletCombinedReceiptData(
      dateRaw: (json['date_raw'] ?? '').toString(),
      dateLabel: (json['date_label'] ?? '-').toString(),
      customerId: _asInt(json['customer_id']),
      customerName: (json['customer_name'] ?? '-').toString(),
      customerCode: (json['customer_code'] ?? '-').toString(),
      customerAddress: (json['customer_address'] ?? '-').toString(),
      salesName: (json['sales_name'] ?? '-').toString(),
      salesCode: (json['sales_code'] ?? '-').toString(),
      tapName: (json['tap_name'] ?? '-').toString(),
      physicalTotal: pTotal,
      depositTotal: dTotal,
      grandTotal: gTotal,
      physicalItems: phys,
      deposits: deps,
    );
  }
}

class CustomerDashboardData {
  final CustomerDetailInfo customer;
  final CustomerSalesSummary salesSummary;
  final CustomerArSummary arSummary;
  final List<CustomerRecentOrder> recentOrders;
  final List<CustomerRecentDeposit> recentDeposits;
  final OutletCombinedReceiptData? todayOutletReceipt;
  final ActiveCheckinInfo? activeCheckin;
  final bool canTransact;
  final String salesLevel;

  const CustomerDashboardData({
    required this.customer,
    required this.salesSummary,
    required this.arSummary,
    required this.recentOrders,
    this.recentDeposits = const [],
    this.todayOutletReceipt,
    this.activeCheckin,
    this.canTransact = true,
    this.salesLevel = 'SALES',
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
              .map(
                (e) =>
                    CustomerRecentOrder.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <CustomerRecentOrder>[];
    final rawDeps = data['recent_deposits'];
    final deps = rawDeps is List
        ? rawDeps
              .whereType<Map>()
              .map(
                (e) => CustomerRecentDeposit.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <CustomerRecentDeposit>[];
    final rawTodayReceipt = data['today_outlet_receipt'];
    final rawCheckin = data['active_checkin'];

    return CustomerDashboardData(
      customer: CustomerDetailInfo.fromJson(custMap),
      salesSummary: CustomerSalesSummary.fromJson(salesMap),
      arSummary: CustomerArSummary.fromJson(arMap),
      recentOrders: orders,
      recentDeposits: deps,
      todayOutletReceipt: rawTodayReceipt is Map
          ? OutletCombinedReceiptData.fromJson(
              Map<String, dynamic>.from(rawTodayReceipt),
            )
          : null,
      activeCheckin: rawCheckin is Map
          ? ActiveCheckinInfo.fromJson(Map<String, dynamic>.from(rawCheckin))
          : null,
      canTransact: data['can_transact'] == null ? true : data['can_transact'] == true,
      salesLevel: (data['sales_level'] ?? 'SALES').toString().toUpperCase(),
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
    this.referenceType,
    this.referenceId,
    this.clickable = false,
    this.target,
    required this.occurredAt,
  });

  final String? referenceType;
  final int? referenceId;
  final bool clickable;
  final String? target;

  factory SalesActivityItem.fromJson(Map<String, dynamic> json) {
    return SalesActivityItem(
      id: _asInt(json['id']),
      activityType: (json['activity_type'] ?? 'GENERAL').toString(),
      customerId: json['customer_id'] != null
          ? _asInt(json['customer_id'])
          : null,
      title: (json['title'] ?? '-').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      timeLabel: (json['time_label'] ?? '').toString(),
      badgeText: (json['badge_text'] ?? '').toString(),
      badgeTone: (json['badge_tone'] ?? 'maroon').toString(),
      referenceType: json['reference_type']?.toString(),
      referenceId: json['reference_id'] != null
          ? _asInt(json['reference_id'])
          : null,
      clickable: json['clickable'] == true,
      target: json['target']?.toString(),
      occurredAt: (json['occurred_at'] ?? '').toString(),
    );
  }
}

class SalesActivitiesResponse {
  final String filter;
  final int todayCount;
  final int yesterdayCount;
  final int sevenDaysCount;
  final int spvPendingStockRequests;
  final List<SalesActivityItem> activities;

  const SalesActivitiesResponse({
    required this.filter,
    required this.todayCount,
    required this.yesterdayCount,
    required this.sevenDaysCount,
    this.spvPendingStockRequests = 0,
    required this.activities,
  });

  factory SalesActivitiesResponse.fromJson(Map<String, dynamic> data) {
    final counts =
        (data['counts'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawList = data['activities'];
    final items = rawList is List
        ? rawList
              .whereType<Map>()
              .map(
                (e) => SalesActivityItem.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <SalesActivityItem>[];

    return SalesActivitiesResponse(
      filter: (data['filter'] ?? 'today').toString(),
      todayCount: _asInt(counts['today']),
      yesterdayCount: _asInt(counts['yesterday']),
      sevenDaysCount: _asInt(counts['7days']),
      spvPendingStockRequests: _asInt(data['spv_pending_stock_requests']),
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

class SoProductTypeOption {
  final String key;
  final String label;
  final int order;

  const SoProductTypeOption({
    required this.key,
    required this.label,
    this.order = 1,
  });

  factory SoProductTypeOption.fromJson(Map<String, dynamic> json) {
    return SoProductTypeOption(
      key: (json['key'] ?? 'OTHER').toString(),
      label: (json['label'] ?? 'Lainnya').toString(),
      order: _asInt(json['order'], fallback: 1),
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
  final bool isExpired;
  final String? expiredDate;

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
    this.isExpired = false,
    this.expiredDate,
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
      isExpired: json['is_expired'] == true,
      expiredDate: json['expired_date']?.toString(),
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

class SoDescriptionOption {
  final int id;
  final int clusterId;
  final String code;
  final String name;

  const SoDescriptionOption({
    required this.id,
    required this.clusterId,
    required this.code,
    required this.name,
  });

  factory SoDescriptionOption.fromJson(Map<String, dynamic> j) {
    return SoDescriptionOption(
      id: _asInt(j['id']),
      clusterId: _asInt(j['cluster_id']),
      code: (j['code'] ?? '').toString(),
      name: (j['name'] ?? '').toString(),
    );
  }
}

class SoCatalogResponse {
  final SoWarehouseInfo warehouse;
  final SoCutoffInfo cutoff;
  final SoCreditInfo credit;
  final List<SoProductTypeOption> productTypes;
  final List<SoProductItem> products;
  final List<SoProgramEvent> programs;
  final List<SoDescriptionOption> soDescriptions;

  const SoCatalogResponse({
    required this.warehouse,
    required this.cutoff,
    required this.credit,
    this.productTypes = const [],
    required this.products,
    required this.programs,
    this.soDescriptions = const [],
  });

  factory SoCatalogResponse.fromJson(Map<String, dynamic> data) {
    final whMap =
        (data['warehouse'] as Map?)?.cast<String, dynamic>() ?? const {};
    final cutMap =
        (data['cutoff'] as Map?)?.cast<String, dynamic>() ?? const {};
    final credMap =
        (data['credit'] as Map?)?.cast<String, dynamic>() ?? const {};

    final rawTypes = data['product_types'];
    final productTypes = rawTypes is List
        ? rawTypes
              .whereType<Map>()
              .map(
                (e) =>
                    SoProductTypeOption.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <SoProductTypeOption>[];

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

    final rawSoDescriptions = data['so_descriptions'];
    final soDescriptions = rawSoDescriptions is List
        ? rawSoDescriptions
              .whereType<Map>()
              .map(
                (e) =>
                    SoDescriptionOption.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <SoDescriptionOption>[];

    return SoCatalogResponse(
      warehouse: SoWarehouseInfo.fromJson(whMap),
      cutoff: SoCutoffInfo.fromJson(cutMap),
      credit: SoCreditInfo.fromJson(credMap),
      productTypes: productTypes,
      products: products,
      programs: programs,
      soDescriptions: soDescriptions,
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
    this.companySubtitle = 'Telkomsel Authorized Partner',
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
      companySubtitle: nonEmpty(
        json['company_subtitle'],
        'Telkomsel Authorized Partner',
      ),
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
    this.printConfig = const MobilePrintConfig(),
    required this.items,
  });

  final MobilePrintConfig printConfig;

  factory SoSubmitResult.fromJson(Map<String, dynamic> data) {
    final rawItems = data['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (e) =>
                    SoSubmitReceiptItem.fromJson(Map<String, dynamic>.from(e)),
              )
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
      printConfig: data['print_config'] is Map
          ? MobilePrintConfig.fromJson(
              Map<String, dynamic>.from(data['print_config'] as Map),
            )
          : const MobilePrintConfig(),
      items: items,
    );
  }
}

class SalesHistoryOutletDeposit {
  final int id;
  final int customerId;
  final String docNumber;
  final String depositType; // LA | FINPAY
  final String depositDate;
  final String depositDateLabel;
  final String depositTime;
  final int amount;
  final String nomorRs;
  final String digiposId;
  final String? notes;
  final String status;
  final String customerName;
  final String customerCode;
  final String customerAddress;

  const SalesHistoryOutletDeposit({
    required this.id,
    required this.customerId,
    required this.docNumber,
    required this.depositType,
    required this.depositDate,
    required this.depositDateLabel,
    required this.depositTime,
    required this.amount,
    this.nomorRs = '',
    this.digiposId = '',
    this.notes,
    this.status = 'CONFIRMED',
    required this.customerName,
    required this.customerCode,
    this.customerAddress = '-',
  });

  factory SalesHistoryOutletDeposit.fromJson(Map<String, dynamic> json) {
    return SalesHistoryOutletDeposit(
      id: _asInt(json['id']),
      customerId: _asInt(json['customer_id']),
      docNumber: (json['doc_number'] ?? '-').toString(),
      depositType: (json['deposit_type_label'] ?? json['deposit_type'] ?? 'LA')
          .toString()
          .toUpperCase(),
      depositDate: (json['deposit_date'] ?? '').toString(),
      depositDateLabel: (json['deposit_date_label'] ?? '-').toString(),
      depositTime: (json['deposit_time'] ?? '-').toString(),
      amount: _asInt(json['amount']),
      nomorRs: (json['nomor_rs'] ?? '').toString(),
      digiposId: (json['digipos_id'] ?? '').toString(),
      notes: json['notes']?.toString(),
      status: (json['status'] ?? 'CONFIRMED').toString(),
      customerName: (json['customer_name'] ?? '-').toString(),
      customerCode: (json['customer_code'] ?? '-').toString(),
      customerAddress: (json['customer_address'] ?? '-').toString(),
    );
  }
}

class SalesHistoryOrder {
  final int id;
  final int customerId;
  final String docNumber;
  final String orderDate;
  final String orderDateLabel;
  final String orderTime;
  final String status;
  final String customerName;
  final String customerCode;
  final String salesName;
  final String tapName;
  final String? programName;
  final String? notes;
  final int totalQty;
  final int grandTotal;
  final List<String> typeKeys;
  final List<SoSubmitReceiptItem> items;
  final SoSubmitResult receipt;

  const SalesHistoryOrder({
    required this.id,
    this.customerId = 0,
    required this.docNumber,
    required this.orderDate,
    required this.orderDateLabel,
    required this.orderTime,
    required this.status,
    required this.customerName,
    required this.customerCode,
    this.salesName = '',
    this.tapName = '',
    this.programName,
    this.notes,
    required this.totalQty,
    required this.grandTotal,
    required this.typeKeys,
    required this.items,
    required this.receipt,
  });

  factory SalesHistoryOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (e) =>
                    SoSubmitReceiptItem.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <SoSubmitReceiptItem>[];

    final rawTypeKeys = json['type_keys'];
    final typeKeys = rawTypeKeys is List
        ? rawTypeKeys.map((e) => e.toString()).toList()
        : const <String>[];

    final rawReceipt =
        (json['receipt'] as Map?)?.cast<String, dynamic>() ?? const {};

    return SalesHistoryOrder(
      id: _asInt(json['id']),
      customerId: _asInt(json['customer_id']),
      docNumber: (json['doc_number'] ?? '-').toString(),
      orderDate: (json['order_date'] ?? '').toString(),
      orderDateLabel: (json['order_date_label'] ?? '-').toString(),
      orderTime: (json['order_time'] ?? '-').toString(),
      status: (json['status'] ?? 'APPROVED').toString(),
      customerName: (json['customer_name'] ?? '-').toString(),
      customerCode: (json['customer_code'] ?? '-').toString(),
      salesName: (json['sales_name'] ?? '').toString(),
      tapName: (json['tap_name'] ?? '').toString(),
      programName: json['program_name']?.toString(),
      notes: json['notes']?.toString(),
      totalQty: _asInt(json['total_qty']),
      grandTotal: _asInt(json['grand_total']),
      typeKeys: typeKeys,
      items: items,
      receipt: SoSubmitResult.fromJson(rawReceipt),
    );
  }
}

class SalesHistoryResponse {
  final String preset;
  final String startDate;
  final String endDate;
  final String periodLabel;
  final int totalOrders;
  final int totalQty;
  final int totalAmount;
  final String salesName;
  final String salesCode;
  final String tapName;
  final List<SoProductTypeOption> productTypes;
  final MobilePrintConfig printConfig;
  final List<SalesHistoryOrder> orders;
  final List<SalesHistoryOutletDeposit> outletDeposits;

  const SalesHistoryResponse({
    required this.preset,
    required this.startDate,
    required this.endDate,
    required this.periodLabel,
    required this.totalOrders,
    required this.totalQty,
    required this.totalAmount,
    required this.salesName,
    required this.salesCode,
    required this.tapName,
    required this.productTypes,
    this.printConfig = const MobilePrintConfig(),
    required this.orders,
    this.outletDeposits = const [],
  });

  factory SalesHistoryResponse.fromJson(Map<String, dynamic> data) {
    final filter =
        (data['filter'] as Map?)?.cast<String, dynamic>() ?? const {};
    final summary =
        (data['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final sales = (data['sales'] as Map?)?.cast<String, dynamic>() ?? const {};

    final rawTypes = data['product_types'];
    final productTypes = rawTypes is List
        ? rawTypes
              .whereType<Map>()
              .map(
                (e) =>
                    SoProductTypeOption.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <SoProductTypeOption>[];

    final rawOrders = data['orders'];
    final orders = rawOrders is List
        ? rawOrders
              .whereType<Map>()
              .map(
                (e) => SalesHistoryOrder.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <SalesHistoryOrder>[];

    final rawOutletDeps = data['outlet_deposits'];
    final outletDeps = rawOutletDeps is List
        ? rawOutletDeps
              .whereType<Map>()
              .map(
                (e) => SalesHistoryOutletDeposit.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <SalesHistoryOutletDeposit>[];

    return SalesHistoryResponse(
      preset: (filter['preset'] ?? 'today').toString(),
      startDate: (filter['start_date'] ?? '').toString(),
      endDate: (filter['end_date'] ?? '').toString(),
      periodLabel: (filter['period_label'] ?? 'Hari Ini').toString(),
      totalOrders: _asInt(summary['total_orders']),
      totalQty: _asInt(summary['total_qty']),
      totalAmount: _asInt(summary['total_amount']),
      salesName: (sales['name'] ?? '-').toString(),
      salesCode: (sales['code'] ?? '-').toString(),
      tapName: (sales['tap_name'] ?? '-').toString(),
      productTypes: productTypes,
      printConfig: data['print_config'] is Map
          ? MobilePrintConfig.fromJson(
              Map<String, dynamic>.from(data['print_config'] as Map),
            )
          : const MobilePrintConfig(),
      orders: orders,
      outletDeposits: outletDeps,
    );
  }
}

class SalesRecapLine {
  final int productId;
  final String sku;
  final String name;
  final String typeKey;
  final String typeLabel;
  final int totalQty;
  final int totalAmount;

  const SalesRecapLine({
    required this.productId,
    required this.sku,
    required this.name,
    required this.typeKey,
    required this.typeLabel,
    required this.totalQty,
    required this.totalAmount,
  });
}

class MobilePrintConfig {
  final bool fisikEnabled;
  final bool depositEnabled;

  const MobilePrintConfig({
    this.fisikEnabled = true,
    this.depositEnabled = false,
  });

  factory MobilePrintConfig.fromJson(Map<String, dynamic> json) {
    return MobilePrintConfig(
      fisikEnabled: json['fisik_enabled'] != false,
      depositEnabled: json['deposit_enabled'] == true,
    );
  }
}

class DepositCutoffStatus {
  final bool isOpen;
  final String status;
  final String reason;
  final String closeTime;

  const DepositCutoffStatus({
    this.isOpen = true,
    this.status = 'OPEN',
    this.reason = 'Pemesanan dibuka',
    this.closeTime = '17:00',
  });

  factory DepositCutoffStatus.fromJson(Map<String, dynamic> json) {
    return DepositCutoffStatus(
      isOpen: json['is_open'] != false,
      status: (json['status'] ?? 'OPEN').toString(),
      reason: (json['reason'] ?? '').toString(),
      closeTime: (json['close_time'] ?? '17:00').toString(),
    );
  }
}

class DepositInitData {
  final int customerId;
  final String customerCode;
  final String customerName;
  final String? nomorRs;
  final String? digiposId;
  final String customerAddress;
  final String salesName;
  final String tapName;
  final DepositCutoffStatus cutoff;
  final MobilePrintConfig printConfig;

  const DepositInitData({
    required this.customerId,
    required this.customerCode,
    required this.customerName,
    this.nomorRs,
    this.digiposId,
    this.customerAddress = '-',
    this.salesName = '-',
    this.tapName = '-',
    this.cutoff = const DepositCutoffStatus(),
    this.printConfig = const MobilePrintConfig(),
  });

  factory DepositInitData.fromJson(Map<String, dynamic> data) {
    final cust = (data['customer'] as Map?)?.cast<String, dynamic>() ?? const {};
    final sales = (data['sales'] as Map?)?.cast<String, dynamic>() ?? const {};
    final cutoffMap = (data['cutoff'] as Map?)?.cast<String, dynamic>() ?? const {};
    final printMap = (data['print_config'] as Map?)?.cast<String, dynamic>() ?? const {};

    return DepositInitData(
      customerId: _asInt(cust['id']),
      customerCode: (cust['code'] ?? '-').toString(),
      customerName: (cust['name'] ?? '-').toString(),
      nomorRs: cust['nomor_rs']?.toString(),
      digiposId: cust['digipos_id']?.toString(),
      customerAddress: (cust['address'] ?? '-').toString(),
      salesName: (sales['name'] ?? '-').toString(),
      tapName: (sales['tap_name'] ?? '-').toString(),
      cutoff: DepositCutoffStatus.fromJson(cutoffMap),
      printConfig: MobilePrintConfig.fromJson(printMap),
    );
  }
}

class DepositSubmitResult {
  final int depositId;
  final int arId;
  final String depositNumber;
  final String arNumber;
  final String depositType;
  final String depositDate;
  final String depositTime;
  final String dueDate;
  final String salesName;
  final String salesCode;
  final String tapName;
  final int customerId;
  final String customerName;
  final String customerCode;
  final String? customerNomorRs;
  final String? customerDigiposId;
  final String customerAddress;
  final int amount;
  final String arStatus;
  final String? notes;
  final String? externalRef;
  final SoReceiptMeta receiptMeta;
  final MobilePrintConfig printConfig;
  final List<DepositSubmitResult> createdDeposits;
  final OutletCombinedReceiptData? combinedReceipt;

  const DepositSubmitResult({
    required this.depositId,
    required this.arId,
    required this.depositNumber,
    required this.arNumber,
    required this.depositType,
    required this.depositDate,
    required this.depositTime,
    required this.dueDate,
    required this.salesName,
    required this.salesCode,
    required this.tapName,
    required this.customerId,
    required this.customerName,
    required this.customerCode,
    this.customerNomorRs,
    this.customerDigiposId,
    this.customerAddress = '-',
    required this.amount,
    this.arStatus = 'UNPAID',
    this.notes,
    this.externalRef,
    this.receiptMeta = const SoReceiptMeta(),
    this.printConfig = const MobilePrintConfig(),
    this.createdDeposits = const [],
    this.combinedReceipt,
  });

  factory DepositSubmitResult.fromJson(Map<String, dynamic> data) {
    final rawMeta = data['receipt_meta'];
    final meta = rawMeta is Map
        ? SoReceiptMeta.fromJson(Map<String, dynamic>.from(rawMeta))
        : const SoReceiptMeta();
    final rawPrint = data['print_config'];
    final printCfg = rawPrint is Map
        ? MobilePrintConfig.fromJson(Map<String, dynamic>.from(rawPrint))
        : const MobilePrintConfig();
    final rawList = data['deposits'];
    final list = rawList is List
        ? rawList
              .whereType<Map>()
              .map(
                (e) => DepositSubmitResult.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <DepositSubmitResult>[];
    final rawCombined = data['combined_receipt'];

    return DepositSubmitResult(
      depositId: _asInt(data['deposit_id']),
      arId: _asInt(data['ar_id']),
      depositNumber: (data['deposit_number'] ?? '-').toString(),
      arNumber: (data['ar_number'] ?? '-').toString(),
      depositType: (data['deposit_type_label'] ?? data['deposit_type'] ?? 'LA')
          .toString(),
      depositDate: (data['deposit_date'] ?? '-').toString(),
      depositTime: (data['deposit_time'] ?? '-').toString(),
      dueDate: (data['due_date'] ?? '-').toString(),
      salesName: (data['sales_name'] ?? '-').toString(),
      salesCode: (data['sales_code'] ?? '-').toString(),
      tapName: (data['tap_name'] ?? '-').toString(),
      customerId: _asInt(data['customer_id']),
      customerName: (data['customer_name'] ?? '-').toString(),
      customerCode: (data['customer_code'] ?? '-').toString(),
      customerNomorRs: data['customer_nomor_rs']?.toString(),
      customerDigiposId: data['customer_digipos_id']?.toString(),
      customerAddress: (data['customer_address'] ?? '-').toString(),
      amount: _asInt(data['amount']),
      arStatus: (data['ar_status'] ?? 'UNPAID').toString(),
      notes: data['notes']?.toString(),
      externalRef: data['external_ref']?.toString(),
      receiptMeta: meta,
      printConfig: printCfg,
      createdDeposits: list,
      combinedReceipt: rawCombined is Map
          ? OutletCombinedReceiptData.fromJson(
              Map<String, dynamic>.from(rawCombined),
            )
          : null,
    );
  }
}

class DepositHistoryItem {
  final int id;
  final String docNumber;
  final String arNumber;
  final String depositType;
  final String depositDate;
  final String depositDateLabel;
  final String depositTime;
  final String status;
  final String arStatus;
  final String customerName;
  final String customerCode;
  final String? customerNomorRs;
  final String? customerDigiposId;
  final int amount;
  final String? notes;
  final DepositSubmitResult receipt;

  const DepositHistoryItem({
    required this.id,
    required this.docNumber,
    required this.arNumber,
    required this.depositType,
    required this.depositDate,
    required this.depositDateLabel,
    required this.depositTime,
    required this.status,
    required this.arStatus,
    required this.customerName,
    required this.customerCode,
    this.customerNomorRs,
    this.customerDigiposId,
    required this.amount,
    this.notes,
    required this.receipt,
  });

  factory DepositHistoryItem.fromJson(Map<String, dynamic> json) {
    final rawReceipt =
        (json['receipt'] as Map?)?.cast<String, dynamic>() ?? const {};
    return DepositHistoryItem(
      id: _asInt(json['id']),
      docNumber: (json['doc_number'] ?? '-').toString(),
      arNumber: (json['ar_number'] ?? '-').toString(),
      depositType: (json['deposit_type_label'] ?? json['deposit_type'] ?? 'LA')
          .toString(),
      depositDate: (json['deposit_date'] ?? '').toString(),
      depositDateLabel: (json['deposit_date_label'] ?? '-').toString(),
      depositTime: (json['deposit_time'] ?? '-').toString(),
      status: (json['status'] ?? 'CONFIRMED').toString(),
      arStatus: (json['ar_status'] ?? 'UNPAID').toString(),
      customerName: (json['customer_name'] ?? '-').toString(),
      customerCode: (json['customer_code'] ?? '-').toString(),
      customerNomorRs: json['customer_nomor_rs']?.toString(),
      customerDigiposId: json['customer_digipos_id']?.toString(),
      amount: _asInt(json['amount']),
      notes: json['notes']?.toString(),
      receipt: DepositSubmitResult.fromJson(rawReceipt),
    );
  }
}

class DepositHistoryResponse {
  final String preset;
  final String startDate;
  final String endDate;
  final String periodLabel;
  final int totalDeposits;
  final int totalAmount;
  final int totalLa;
  final int countLa;
  final int totalFinpay;
  final int countFinpay;
  final String salesName;
  final String salesCode;
  final String tapName;
  final MobilePrintConfig printConfig;
  final List<DepositHistoryItem> deposits;

  const DepositHistoryResponse({
    required this.preset,
    required this.startDate,
    required this.endDate,
    required this.periodLabel,
    required this.totalDeposits,
    required this.totalAmount,
    required this.totalLa,
    required this.countLa,
    required this.totalFinpay,
    required this.countFinpay,
    required this.salesName,
    required this.salesCode,
    required this.tapName,
    this.printConfig = const MobilePrintConfig(),
    required this.deposits,
  });

  factory DepositHistoryResponse.fromJson(Map<String, dynamic> data) {
    final filter =
        (data['filter'] as Map?)?.cast<String, dynamic>() ?? const {};
    final summary =
        (data['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final sales = (data['sales'] as Map?)?.cast<String, dynamic>() ?? const {};
    final printMap =
        (data['print_config'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawDeposits = data['deposits'];
    final deposits = rawDeposits is List
        ? rawDeposits
            .whereType<Map>()
            .map((e) => DepositHistoryItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <DepositHistoryItem>[];

    return DepositHistoryResponse(
      preset: (filter['preset'] ?? 'today').toString(),
      startDate: (filter['start_date'] ?? '').toString(),
      endDate: (filter['end_date'] ?? '').toString(),
      periodLabel: (filter['period_label'] ?? 'Hari Ini').toString(),
      totalDeposits: _asInt(summary['total_deposits']),
      totalAmount: _asInt(summary['total_amount']),
      totalLa: _asInt(summary['total_la']),
      countLa: _asInt(summary['count_la']),
      totalFinpay: _asInt(summary['total_finpay']),
      countFinpay: _asInt(summary['count_finpay']),
      salesName: (sales['name'] ?? '-').toString(),
      salesCode: (sales['code'] ?? '-').toString(),
      tapName: (sales['tap_name'] ?? '-').toString(),
      printConfig: MobilePrintConfig.fromJson(printMap),
      deposits: deposits,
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

// =============================================================================
// STOCK REQUEST MODELS (Sales Request Stok & SPV Approval Stok)
// =============================================================================

class StockRequestProduct {
  final int id;
  final String sku;
  final String name;
  final String uom;
  final String typeKey;
  final String typeLabel;
  final int currentSalesStock;

  const StockRequestProduct({
    required this.id,
    required this.sku,
    required this.name,
    required this.uom,
    required this.typeKey,
    required this.typeLabel,
    required this.currentSalesStock,
  });

  factory StockRequestProduct.fromJson(Map<String, dynamic> json) {
    return StockRequestProduct(
      id: _asInt(json['id']),
      sku: (json['sku'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      uom: (json['uom'] ?? 'PCS').toString(),
      typeKey: (json['type_key'] ?? 'OTHER').toString(),
      typeLabel: (json['type_label'] ?? 'Produk').toString(),
      currentSalesStock: _asInt(json['current_sales_stock']),
    );
  }
}

class StockRequestItemLine {
  final int productId;
  final String sku;
  final String productName;
  final String uom;
  final int quantity;
  final int? tapMainStock;
  final int? tapInvStock;
  final int? tapTotalStock;
  final bool hasMainWh;
  final bool hasInvWh;

  const StockRequestItemLine({
    required this.productId,
    required this.sku,
    required this.productName,
    required this.uom,
    required this.quantity,
    this.tapMainStock,
    this.tapInvStock,
    this.tapTotalStock,
    this.hasMainWh = false,
    this.hasInvWh = false,
  });

  factory StockRequestItemLine.fromJson(Map<String, dynamic> json) {
    final hasTapStock = json.containsKey('tap_total_stock') &&
        json['tap_total_stock'] != null;
    return StockRequestItemLine(
      productId: _asInt(json['product_id']),
      sku: (json['sku'] ?? '-').toString(),
      productName: (json['product_name'] ?? '-').toString(),
      uom: (json['uom'] ?? 'PCS').toString(),
      quantity: _asInt(json['quantity']),
      tapMainStock: hasTapStock ? _asInt(json['tap_main_stock']) : null,
      tapInvStock: hasTapStock ? _asInt(json['tap_inv_stock']) : null,
      tapTotalStock: hasTapStock ? _asInt(json['tap_total_stock']) : null,
      hasMainWh: json['has_main_wh'] == true,
      hasInvWh: json['has_inv_wh'] == true,
    );
  }
}

class StockRequestRecord {
  final int id;
  final String docNumber;
  final String requestDate;
  final String requestDateLabel;
  final String requestTime;
  final String status;
  final String statusLabel;
  final bool isResubmitted;
  final int resubmitCount;
  final int salesId;
  final String salesName;
  final String salesCode;
  final String supervisorName;
  final String destWarehouseName;
  final String? sourceWarehouseName;
  final String? smNumber;
  final String? notes;
  final String? spvActionByName;
  final String? spvActionAtLabel;
  final String? spvNotes;
  final String? adminActionByName;
  final String? adminActionAtLabel;
  final String? adminNotes;
  final String? rejectionReason;
  final String? rejectedBy;
  final bool canEdit;
  final bool canCancel;
  final int totalItems;
  final int totalQty;
  final List<StockRequestItemLine> items;

  const StockRequestRecord({
    required this.id,
    required this.docNumber,
    required this.requestDate,
    required this.requestDateLabel,
    required this.requestTime,
    required this.status,
    required this.statusLabel,
    this.isResubmitted = false,
    this.resubmitCount = 0,
    required this.salesId,
    required this.salesName,
    required this.salesCode,
    required this.supervisorName,
    required this.destWarehouseName,
    this.sourceWarehouseName,
    this.smNumber,
    this.notes,
    this.spvActionByName,
    this.spvActionAtLabel,
    this.spvNotes,
    this.adminActionByName,
    this.adminActionAtLabel,
    this.adminNotes,
    this.rejectionReason,
    this.rejectedBy,
    this.canEdit = false,
    this.canCancel = false,
    required this.totalItems,
    required this.totalQty,
    required this.items,
  });

  factory StockRequestRecord.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => StockRequestItemLine.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <StockRequestItemLine>[];

    return StockRequestRecord(
      id: _asInt(json['id']),
      docNumber: (json['doc_number'] ?? '-').toString(),
      requestDate: (json['request_date'] ?? '').toString(),
      requestDateLabel: (json['request_date_label'] ?? '-').toString(),
      requestTime: (json['request_time'] ?? '-').toString(),
      status: (json['status'] ?? 'PENDING_SPV').toString(),
      statusLabel: (json['status_label'] ?? '-').toString(),
      isResubmitted: json['is_resubmitted'] == true,
      resubmitCount: _asInt(json['resubmit_count']),
      salesId: _asInt(json['sales_id']),
      salesName: (json['sales_name'] ?? '-').toString(),
      salesCode: (json['sales_code'] ?? '-').toString(),
      supervisorName: (json['supervisor_name'] ?? '-').toString(),
      destWarehouseName: (json['dest_warehouse_name'] ?? '-').toString(),
      sourceWarehouseName: json['source_warehouse_name']?.toString(),
      smNumber: json['sm_number']?.toString(),
      notes: json['notes']?.toString(),
      spvActionByName: json['spv_action_by_name']?.toString(),
      spvActionAtLabel: json['spv_action_at_label']?.toString(),
      spvNotes: json['spv_notes']?.toString(),
      adminActionByName: json['admin_action_by_name']?.toString(),
      adminActionAtLabel: json['admin_action_at_label']?.toString(),
      adminNotes: json['admin_notes']?.toString(),
      rejectionReason: json['rejection_reason']?.toString(),
      rejectedBy: json['rejected_by']?.toString(),
      canEdit: json['can_edit'] == true,
      canCancel: json['can_cancel'] == true,
      totalItems: _asInt(json['total_items']),
      totalQty: _asInt(json['total_qty']),
      items: items,
    );
  }
}

class StockRequestCatalogData {
  final bool canCreateNew;
  final String? blockReason;
  final String? supervisorName;
  final String? warehouseName;
  final StockRequestRecord? activeRequest;
  final List<SoProductTypeOption> productTypes;
  final List<StockRequestProduct> products;

  const StockRequestCatalogData({
    required this.canCreateNew,
    this.blockReason,
    this.supervisorName,
    this.warehouseName,
    this.activeRequest,
    required this.productTypes,
    required this.products,
  });

  factory StockRequestCatalogData.fromJson(Map<String, dynamic> data) {
    final rawTypes = data['product_types'];
    final types = rawTypes is List
        ? rawTypes
            .whereType<Map>()
            .map((e) => SoProductTypeOption.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <SoProductTypeOption>[];

    final rawProds = data['products'];
    final prods = rawProds is List
        ? rawProds
            .whereType<Map>()
            .map((e) => StockRequestProduct.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <StockRequestProduct>[];

    final rawActive = data['active_request'];

    return StockRequestCatalogData(
      canCreateNew: data['can_create_new'] == true,
      blockReason: data['block_reason']?.toString(),
      supervisorName: data['supervisor_name']?.toString(),
      warehouseName: data['warehouse_name']?.toString(),
      activeRequest: rawActive is Map
          ? StockRequestRecord.fromJson(Map<String, dynamic>.from(rawActive))
          : null,
      productTypes: types,
      products: prods,
    );
  }
}

class MyStockRequestsData {
  final bool canCreateNew;
  final String? blockReason;
  final String? supervisorName;
  final String? warehouseName;
  final StockRequestRecord? activeRequest;
  final List<StockRequestRecord> requests;

  const MyStockRequestsData({
    required this.canCreateNew,
    this.blockReason,
    this.supervisorName,
    this.warehouseName,
    this.activeRequest,
    required this.requests,
  });

  factory MyStockRequestsData.fromJson(Map<String, dynamic> data) {
    final rawActive = data['active_request'];
    final rawList = data['requests'];
    final list = rawList is List
        ? rawList
            .whereType<Map>()
            .map((e) => StockRequestRecord.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <StockRequestRecord>[];

    return MyStockRequestsData(
      canCreateNew: data['can_create_new'] == true,
      blockReason: data['block_reason']?.toString(),
      supervisorName: data['supervisor_name']?.toString(),
      warehouseName: data['warehouse_name']?.toString(),
      activeRequest: rawActive is Map
          ? StockRequestRecord.fromJson(Map<String, dynamic>.from(rawActive))
          : null,
      requests: list,
    );
  }
}

class SpvStockRequestsData {
  final String tab;
  final int pendingCount;
  final List<StockRequestRecord> requests;

  const SpvStockRequestsData({
    required this.tab,
    required this.pendingCount,
    required this.requests,
  });

  factory SpvStockRequestsData.fromJson(Map<String, dynamic> data) {
    final rawList = data['requests'];
    final list = rawList is List
        ? rawList
            .whereType<Map>()
            .map((e) => StockRequestRecord.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <StockRequestRecord>[];

    return SpvStockRequestsData(
      tab: (data['tab'] ?? 'pending').toString(),
      pendingCount: _asInt(data['pending_count']),
      requests: list,
    );
  }
}

// =====================================================================
// MODUL DAFTAR OUTLET (PAGINASI & SCOPE PER LEVEL JABATAN)
// =====================================================================

class OutletScopeRule {
  final String level;
  final String title;
  final String description;

  const OutletScopeRule({
    required this.level,
    required this.title,
    required this.description,
  });

  factory OutletScopeRule.fromJson(Map<String, dynamic> json) {
    return OutletScopeRule(
      level: (json['level'] ?? '').toString().toUpperCase(),
      title: (json['title'] ?? '-').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class OutletListItem {
  final int id;
  final String code;
  final String name;
  final String ownerName;
  final String phone;
  final String nomorRs;
  final String digiposId;
  final String address;
  final int tapId;
  final String tapName;
  final int creditLimit;
  final List<String> pjpDays;
  final bool isPjpToday;
  final bool isCheckedInHere;

  const OutletListItem({
    required this.id,
    required this.code,
    required this.name,
    this.ownerName = '',
    this.phone = '',
    this.nomorRs = '',
    this.digiposId = '',
    this.address = '',
    this.tapId = 0,
    this.tapName = '-',
    this.creditLimit = 0,
    this.pjpDays = const [],
    this.isPjpToday = false,
    this.isCheckedInHere = false,
  });

  factory OutletListItem.fromJson(Map<String, dynamic> json) {
    final rawDays = json['pjp_days'];
    final days = rawDays is List
        ? rawDays.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];

    return OutletListItem(
      id: _asInt(json['id']),
      code: (json['code'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      ownerName: (json['owner_name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      nomorRs: (json['nomor_rs'] ?? '').toString(),
      digiposId: (json['digipos_id'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      tapId: _asInt(json['tap_id']),
      tapName: (json['tap_name'] ?? '-').toString(),
      creditLimit: _asInt(json['credit_limit']),
      pjpDays: days,
      isPjpToday: json['is_pjp_today'] == true,
      isCheckedInHere: json['is_checked_in_here'] == true,
    );
  }
}

class OutletListResponse {
  final List<OutletListItem> items;
  final int currentPage;
  final int perPage;
  final int total;
  final int lastPage;
  final bool hasMore;
  final String salesLevel;
  final String scopeLabel;
  final String scopeSummary;
  final List<OutletScopeRule> scopeRules;
  final bool canTransact;
  final String todayDay;

  const OutletListResponse({
    required this.items,
    required this.currentPage,
    required this.perPage,
    required this.total,
    required this.lastPage,
    required this.hasMore,
    required this.salesLevel,
    required this.scopeLabel,
    required this.scopeSummary,
    required this.scopeRules,
    required this.canTransact,
    required this.todayDay,
  });

  factory OutletListResponse.fromJson(Map<String, dynamic> data) {
    final rawItems = data['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => OutletListItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <OutletListItem>[];

    final pag =
        (data['pagination'] as Map?)?.cast<String, dynamic>() ?? const {};
    final scope =
        (data['scope'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawRules = scope['rules'];
    final rules = rawRules is List
        ? rawRules
            .whereType<Map>()
            .map((e) => OutletScopeRule.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <OutletScopeRule>[];

    return OutletListResponse(
      items: items,
      currentPage: _asInt(pag['current_page'], fallback: 1),
      perPage: _asInt(pag['per_page'], fallback: 20),
      total: _asInt(pag['total']),
      lastPage: _asInt(pag['last_page'], fallback: 1),
      hasMore: pag['has_more'] == true,
      salesLevel: (scope['sales_level'] ?? 'SALES').toString().toUpperCase(),
      scopeLabel: (scope['scope_label'] ?? 'Daftar Outlet').toString(),
      scopeSummary: (scope['scope_summary'] ?? '').toString(),
      scopeRules: rules,
      canTransact: data['can_transact'] == true,
      todayDay: (data['today_day'] ?? '').toString(),
    );
  }
}

// =====================================================================
// MODUL PENGAJUAN OUTLET BARU (KHUSUS SALES -> PENDING -> APPROVAL WEB)
// =====================================================================

class RegionOption {
  final int id;
  final String name;

  const RegionOption({required this.id, required this.name});

  factory RegionOption.fromJson(Map<String, dynamic> json) {
    return RegionOption(
      id: _asInt(json['id']),
      name: (json['name'] ?? '').toString(),
    );
  }
}

class OutletRequestRecord {
  final int id;
  final String requestCode;
  final String name;
  final String nomorRs;
  final bool isDigipos;
  final String digiposId;
  final String customerPic;
  final String phone;
  final String customerKtp;
  final String npwp;
  final String alamatNpwp;
  final String hariPjp;
  final String provinsiName;
  final String kotaName;
  final String kecamatanName;
  final String address;
  final double latitude;
  final double longitude;
  final String notes;
  final String status; // PENDING | APPROVED | REJECTED
  final int? approvedCustomerId;
  final String approvedCustomerCode;
  final String approvedHariPjp;
  final String reviewedByName;
  final String? reviewedAtLabel;
  final String rejectionReason;
  final String createdAtLabel;

  const OutletRequestRecord({
    required this.id,
    required this.requestCode,
    required this.name,
    this.nomorRs = '',
    this.isDigipos = false,
    this.digiposId = '',
    this.customerPic = '',
    this.phone = '',
    this.customerKtp = '',
    this.npwp = '',
    this.alamatNpwp = '',
    this.hariPjp = '',
    this.provinsiName = '',
    this.kotaName = '',
    this.kecamatanName = '',
    this.address = '',
    this.latitude = 0.0,
    this.longitude = 0.0,
    this.notes = '',
    this.status = 'PENDING',
    this.approvedCustomerId,
    this.approvedCustomerCode = '',
    this.approvedHariPjp = '',
    this.reviewedByName = '',
    this.reviewedAtLabel,
    this.rejectionReason = '',
    this.createdAtLabel = '-',
  });

  factory OutletRequestRecord.fromJson(Map<String, dynamic> json) {
    return OutletRequestRecord(
      id: _asInt(json['id']),
      requestCode: (json['request_code'] ?? '-').toString(),
      name: (json['name'] ?? '-').toString(),
      nomorRs: (json['nomor_rs'] ?? '').toString(),
      isDigipos: json['is_digipos'] == true || json['is_digipos'] == 1,
      digiposId: (json['digipos_id'] ?? '').toString(),
      customerPic: (json['customer_pic'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      customerKtp: (json['customer_ktp'] ?? '').toString(),
      npwp: (json['npwp'] ?? '').toString(),
      alamatNpwp: (json['alamat_npwp'] ?? '').toString(),
      hariPjp: (json['hari_pjp'] ?? '').toString(),
      provinsiName: (json['provinsi_name'] ?? '').toString(),
      kotaName: (json['kota_name'] ?? '').toString(),
      kecamatanName: (json['kecamatan_name'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      latitude: _asDoubleOrNull(json['latitude']) ?? 0.0,
      longitude: _asDoubleOrNull(json['longitude']) ?? 0.0,
      notes: (json['notes'] ?? '').toString(),
      status: (json['status'] ?? 'PENDING').toString().toUpperCase(),
      approvedCustomerId: json['approved_customer_id'] != null
          ? _asInt(json['approved_customer_id'])
          : null,
      approvedCustomerCode: (json['approved_customer_code'] ?? '').toString(),
      approvedHariPjp: (json['approved_hari_pjp'] ?? '').toString(),
      reviewedByName: (json['reviewed_by_name'] ?? '').toString(),
      reviewedAtLabel: json['reviewed_at_label']?.toString(),
      rejectionReason: (json['rejection_reason'] ?? '').toString(),
      createdAtLabel: (json['created_at_label'] ?? '-').toString(),
    );
  }
}

class MyOutletRequestsData {
  final int pendingCount;
  final int approvedCount;
  final int rejectedCount;
  final List<OutletRequestRecord> requests;

  const MyOutletRequestsData({
    this.pendingCount = 0,
    this.approvedCount = 0,
    this.rejectedCount = 0,
    this.requests = const [],
  });

  factory MyOutletRequestsData.fromJson(Map<String, dynamic> data) {
    final counts =
        (data['counts'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawList = data['requests'];
    final list = rawList is List
        ? rawList
            .whereType<Map>()
            .map((e) => OutletRequestRecord.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <OutletRequestRecord>[];

    return MyOutletRequestsData(
      pendingCount: _asInt(counts['pending']),
      approvedCount: _asInt(counts['approved']),
      rejectedCount: _asInt(counts['rejected']),
      requests: list,
    );
  }
}
