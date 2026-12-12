class ReceivableInvoiceItem {
  final int id;
  final String docNumber;
  final String refDocNumber;
  final String categoryKey; // FISIK | DEPOSIT_LA | DEPOSIT_FINPAY
  final String categoryLabel;
  final String invoiceDate;
  final String? dueDate;
  final bool isOverdue;
  final double totalAmount;
  final double paidAmount;
  final double balanceAmount;
  final String status; // UNPAID | PARTIAL
  final String salesName;

  const ReceivableInvoiceItem({
    required this.id,
    required this.docNumber,
    this.refDocNumber = '',
    this.categoryKey = 'FISIK',
    this.categoryLabel = 'Fisik',
    this.invoiceDate = '',
    this.dueDate,
    this.isOverdue = false,
    this.totalAmount = 0.0,
    this.paidAmount = 0.0,
    this.balanceAmount = 0.0,
    this.status = 'UNPAID',
    this.salesName = '',
  });

  factory ReceivableInvoiceItem.fromJson(Map<String, dynamic> json) {
    return ReceivableInvoiceItem(
      id: _toInt(json['id']),
      docNumber: (json['doc_number'] ?? '').toString(),
      refDocNumber: (json['ref_doc_number'] ?? '').toString(),
      categoryKey: (json['category_key'] ?? 'FISIK').toString(),
      categoryLabel: (json['category_label'] ?? 'Fisik').toString(),
      invoiceDate: (json['invoice_date'] ?? '').toString(),
      dueDate: json['due_date']?.toString(),
      isOverdue: json['is_overdue'] == true,
      totalAmount: _toDouble(json['total_amount']),
      paidAmount: _toDouble(json['paid_amount']),
      balanceAmount: _toDouble(json['balance_amount']),
      status: (json['status'] ?? 'UNPAID').toString().toUpperCase(),
      salesName: (json['sales_name'] ?? '').toString(),
    );
  }
}

class ReceivableOutletGroup {
  final int customerId;
  final String customerCode;
  final String customerName;
  final String digiposId;
  final String phone;
  final String address;
  final String kecamatan;
  final String kota;
  final String tapName;
  final double totalOutstanding;
  final int invoiceCount;
  final int overdueCount;
  final String? nearestDueDate;
  final List<String> categories;
  final List<ReceivableInvoiceItem> invoices;

  const ReceivableOutletGroup({
    required this.customerId,
    this.customerCode = '',
    required this.customerName,
    this.digiposId = '',
    this.phone = '',
    this.address = '',
    this.kecamatan = '',
    this.kota = '',
    this.tapName = '',
    this.totalOutstanding = 0.0,
    this.invoiceCount = 0,
    this.overdueCount = 0,
    this.nearestDueDate,
    this.categories = const [],
    this.invoices = const [],
  });

  factory ReceivableOutletGroup.fromJson(Map<String, dynamic> json) {
    final rawCats = json['categories'];
    final cats = rawCats is List
        ? rawCats.map((e) => e.toString()).toList()
        : const <String>[];

    final rawInv = json['invoices'];
    final invs = rawInv is List
        ? rawInv
            .whereType<Map>()
            .map((e) =>
                ReceivableInvoiceItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <ReceivableInvoiceItem>[];

    return ReceivableOutletGroup(
      customerId: _toInt(json['customer_id']),
      customerCode: (json['customer_code'] ?? '').toString(),
      customerName: (json['customer_name'] ?? '').toString(),
      digiposId: (json['digipos_id'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      kecamatan: (json['kecamatan'] ?? '').toString(),
      kota: (json['kota'] ?? '').toString(),
      tapName: (json['tap_name'] ?? '').toString(),
      totalOutstanding: _toDouble(json['total_outstanding']),
      invoiceCount: _toInt(json['invoice_count']),
      overdueCount: _toInt(json['overdue_count']),
      nearestDueDate: json['nearest_due_date']?.toString(),
      categories: cats,
      invoices: invs,
    );
  }
}

class ReceivableSummary {
  final double totalOutstanding;
  final int totalOutlets;
  final int totalInvoices;
  final int overdueInvoices;
  final double overdueAmount;

  const ReceivableSummary({
    this.totalOutstanding = 0.0,
    this.totalOutlets = 0,
    this.totalInvoices = 0,
    this.overdueInvoices = 0,
    this.overdueAmount = 0.0,
  });

  factory ReceivableSummary.fromJson(Map<String, dynamic> json) {
    return ReceivableSummary(
      totalOutstanding: _toDouble(json['total_outstanding']),
      totalOutlets: _toInt(json['total_outlets']),
      totalInvoices: _toInt(json['total_invoices']),
      overdueInvoices: _toInt(json['overdue_invoices']),
      overdueAmount: _toDouble(json['overdue_amount']),
    );
  }
}

class ReceivableListResponse {
  final String salesLevel;
  final String scopeLabel;
  final ReceivableSummary summary;
  final List<ReceivableOutletGroup> outlets;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool hasMore;

  const ReceivableListResponse({
    this.salesLevel = 'SALES',
    this.scopeLabel = '',
    this.summary = const ReceivableSummary(),
    this.outlets = const [],
    this.currentPage = 1,
    this.lastPage = 1,
    this.total = 0,
    this.hasMore = false,
  });

  factory ReceivableListResponse.fromJson(Map<String, dynamic> json) {
    final summaryMap =
        (json['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final pageMap =
        (json['pagination'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawOutlets = json['outlets'];
    final outlets = rawOutlets is List
        ? rawOutlets
            .whereType<Map>()
            .map((e) =>
                ReceivableOutletGroup.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <ReceivableOutletGroup>[];

    return ReceivableListResponse(
      salesLevel: (json['sales_level'] ?? 'SALES').toString().toUpperCase(),
      scopeLabel: (json['scope_label'] ?? '').toString(),
      summary: ReceivableSummary.fromJson(summaryMap),
      outlets: outlets,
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

double _toDouble(dynamic v, {double fallback = 0.0}) {
  if (v == null) return fallback;
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? fallback;
}
