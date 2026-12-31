import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../services/thermal_printer_service.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/mobile_scope_filter.dart';
import '../widgets/neu_box.dart';
import '../widgets/outlet_combined_receipt_sheet.dart';
import '../widgets/printer_settings_sheet.dart';
import '../widgets/so_cart_fx.dart';
import 'deposit_receipt_preview_screen.dart';
import 'login_screen.dart';
import 'so_receipt_preview_screen.dart';

class SalesHistoryScreen extends StatefulWidget {
  final MobileScopeFiltersData? initialScopeFilters;
  final MobileScopeSelection? initialScopeSelection;

  const SalesHistoryScreen({
    super.key,
    this.initialScopeFilters,
    this.initialScopeSelection,
  });

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  bool _loading = true;
  String? _error;
  SalesHistoryResponse? _data;

  // Scope Filter (GM / BM / SPV; otomatis terbawa dari Dashboard)
  MobileScopeFiltersData? _scopeFilters;
  MobileScopeSelection _scopeSelection = const MobileScopeSelection();

  // Mode switcher: 'FISIK' | 'DEPOSIT'
  String _historyMode = 'FISIK';
  bool _loadingDeposits = false;
  String? _depositError;
  DepositHistoryResponse? _depositData;
  String _selectedDepositType = 'ALL'; // ALL | LA | FINPAY

  String _preset = 'today'; // today | yesterday | this_month | last_month | custom
  DateTime? _customStart;
  DateTime? _customEnd;

  String _selectedTypeKey = 'ALL';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _scopeFilters = widget.initialScopeFilters;
    _scopeSelection = widget.initialScopeSelection ?? const MobileScopeSelection();
    _fetchHistory();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmtDateParam(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _formatRupiah(int amount) {
    final digits = amount.abs().toString();
    final sb = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) sb.write('.');
      sb.write(digits[i]);
    }
    return 'Rp ${amount < 0 ? '-' : ''}$sb';
  }

  Future<void> _fetchHistory() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _navigateToLogin();
      return;
    }

    try {
      if (_scopeFilters == null) {
        try {
          final sf = await ApiClient.fetchScopeFilters(token);
          if (mounted) {
            _scopeFilters = sf;
          }
        } catch (_) {}
      }
      final res = await ApiClient.fetchOrderHistory(
        token: token,
        preset: _preset,
        startDate: _preset == 'custom' && _customStart != null
            ? _fmtDateParam(_customStart!)
            : null,
        endDate: _preset == 'custom' && _customEnd != null
            ? _fmtDateParam(_customEnd!)
            : null,
        clusterId: _scopeSelection.clusterId,
        tapId: _scopeSelection.tapId,
        salesId: _scopeSelection.salesId,
      );
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
        _error = null;
      });
      if (_historyMode == 'DEPOSIT') {
        _fetchDepositHistory();
      }
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
        return;
      }
      setState(() {
        _loading = false;
        _error = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat riwayat penjualan: $e';
      });
    }
  }

  Future<void> _fetchDepositHistory() async {
    setState(() {
      _loadingDeposits = true;
      _depositError = null;
    });

    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _navigateToLogin();
      return;
    }

    try {
      final res = await ApiClient.fetchDepositHistory(
        token: token,
        preset: _preset,
        startDate: _preset == 'custom' && _customStart != null
            ? _fmtDateParam(_customStart!)
            : null,
        endDate: _preset == 'custom' && _customEnd != null
            ? _fmtDateParam(_customEnd!)
            : null,
        depositType: 'ALL',
      );
      if (!mounted) return;
      setState(() {
        _depositData = res;
        _loadingDeposits = false;
        _depositError = null;
      });
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
        return;
      }
      setState(() {
        _loadingDeposits = false;
        _depositError = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingDeposits = false;
        _depositError = 'Gagal memuat riwayat deposit: $e';
      });
    }
  }

  List<DepositHistoryItem> _filteredDeposits(DepositHistoryResponse data) {
    final q = _searchQuery.trim().toLowerCase();
    return data.deposits.where((d) {
      if (_selectedDepositType != 'ALL' && d.depositType != _selectedDepositType) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = d.docNumber.toLowerCase().contains(q) ||
            d.arNumber.toLowerCase().contains(q) ||
            d.customerName.toLowerCase().contains(q) ||
            d.customerCode.toLowerCase().contains(q) ||
            (d.customerNomorRs ?? '').toLowerCase().contains(q) ||
            (d.customerDigiposId ?? '').toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  void _navigateToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 12.5)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  List<SalesHistoryOutletDeposit> _filteredOutletDeposits(
    SalesHistoryResponse data,
  ) {
    if (_selectedTypeKey != 'ALL') return const [];
    final q = _searchQuery.trim().toLowerCase();
    return data.outletDeposits.where((d) {
      if (q.isEmpty) return true;
      return d.docNumber.toLowerCase().contains(q) ||
          d.customerName.toLowerCase().contains(q) ||
          d.customerCode.toLowerCase().contains(q) ||
          d.depositType.toLowerCase().contains(q) ||
          d.nomorRs.toLowerCase().contains(q) ||
          d.digiposId.toLowerCase().contains(q);
    }).toList();
  }

  /// Bangun Struk Gabungan Per Outlet pada Tanggal Tertentu (Barang Fisik + Deposit LA/Finpay)
  /// supaya saat sales klik Print/Share di Riwayat, outlet langsung melihat total bayar lengkap.
  void _openCombinedOutletReceipt({
    required SalesHistoryResponse data,
    required int customerId,
    required String customerCode,
    required String customerName,
    required String customerAddress,
    required String dateRaw,
    required String dateLabel,
  }) {
    bool sameOutlet(int cId, String cCode) {
      if (customerId > 0 && cId > 0) return cId == customerId;
      return cCode.toUpperCase() == customerCode.toUpperCase();
    }

    final physLines = <OutletReceiptPhysicalLine>[];
    int physTotal = 0;
    for (final ord in data.orders) {
      if (ord.orderDate != dateRaw || !sameOutlet(ord.customerId, ord.customerCode)) {
        continue;
      }
      for (final it in ord.items) {
        physLines.add(
          OutletReceiptPhysicalLine(
            soNumber: ord.docNumber,
            sku: it.sku,
            name: it.name,
            uom: 'pcs',
            quantity: it.quantity,
            unitPrice: it.unitPrice,
            subtotal: it.subtotal,
          ),
        );
        physTotal += it.subtotal;
      }
    }

    final depLines = <OutletReceiptDepositLine>[];
    int depTotal = 0;
    for (final dep in data.outletDeposits) {
      if (dep.depositDate != dateRaw || !sameOutlet(dep.customerId, dep.customerCode)) {
        continue;
      }
      depLines.add(
        OutletReceiptDepositLine(
          id: dep.id,
          docNumber: dep.docNumber,
          depositType: dep.depositType,
          amount: dep.amount,
          nomorRs: dep.nomorRs,
          digiposId: dep.digiposId,
          time: dep.depositTime,
        ),
      );
      depTotal += dep.amount;
    }

    final combined = OutletCombinedReceiptData(
      dateRaw: dateRaw,
      dateLabel: dateLabel,
      customerId: customerId,
      customerName: customerName,
      customerCode: customerCode,
      customerAddress: customerAddress,
      salesName: data.salesName,
      salesCode: data.salesCode,
      tapName: data.tapName,
      physicalTotal: physTotal,
      depositTotal: depTotal,
      grandTotal: physTotal + depTotal,
      physicalItems: physLines,
      deposits: depLines,
    );

    OutletCombinedReceiptSheet.show(context, receipt: combined);
  }

  List<SalesHistoryOrder> _filteredOrders(SalesHistoryResponse data) {
    final q = _searchQuery.trim().toLowerCase();
    return data.orders.where((ord) {
      if (_selectedTypeKey != 'ALL' && !ord.typeKeys.contains(_selectedTypeKey)) {
        return false;
      }
      if (q.isNotEmpty) {
        final matchOrder = ord.docNumber.toLowerCase().contains(q) ||
            ord.customerName.toLowerCase().contains(q) ||
            ord.customerCode.toLowerCase().contains(q) ||
            ord.salesName.toLowerCase().contains(q) ||
            ord.items.any((it) =>
                it.name.toLowerCase().contains(q) ||
                it.sku.toLowerCase().contains(q));
        if (!matchOrder) return false;
      }
      return true;
    }).toList();
  }

  /// Ringkasan produk agregat (tanpa info outlet) untuk Print Rekap per Tanggal / per Tipe.
  List<SalesRecapLine> _buildRecapLines(
    SalesHistoryResponse data, {
    String? onlyTypeKey,
  }) {
    final Map<String, _RecapAccumulator> map = {};
    final Map<String, int> typeOrderMap = {
      for (final t in data.productTypes) t.key: t.order,
    };

    for (final ord in data.orders) {
      for (final it in ord.items) {
        if (onlyTypeKey != null && it.typeKey != onlyTypeKey) continue;
        final key = '${it.typeKey}::${it.productId}';
        final acc = map.putIfAbsent(
          key,
          () => _RecapAccumulator(
            productId: it.productId,
            sku: it.sku,
            name: it.name,
            typeKey: it.typeKey,
            typeLabel: it.typeLabel,
            typeOrder: typeOrderMap[it.typeKey] ?? 999,
          ),
        );
        acc.totalQty += it.quantity;
        acc.totalAmount += it.subtotal;
      }
    }

    final list = map.values.toList()
      ..sort((a, b) {
        final cmpType = a.typeOrder.compareTo(b.typeOrder);
        if (cmpType != 0) return cmpType;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return list
        .map((a) => SalesRecapLine(
              productId: a.productId,
              sku: a.sku,
              name: a.name,
              typeKey: a.typeKey,
              typeLabel: a.typeLabel,
              totalQty: a.totalQty,
              totalAmount: a.totalAmount,
            ))
        .toList();
  }

  Future<void> _openPeriodPickerSheet() async {
    final String? chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: WahanaColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
        ),
        padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 24.0),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38.0,
                  height: 4.0,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD5DBE8),
                    borderRadius: BorderRadius.circular(2.0),
                  ),
                ),
              ),
              const SizedBox(height: 14.0),
              const Text(
                'Pilih Periode Riwayat',
                style: TextStyle(
                  fontSize: 16.0,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 10.0),
              _buildPeriodOptionTile(ctx, 'today', 'Hari Ini', Icons.today_rounded),
              _buildPeriodOptionTile(ctx, 'yesterday', 'Kemarin', Icons.history_rounded),
              _buildPeriodOptionTile(ctx, 'this_month', 'Bulan Ini', Icons.calendar_month_rounded),
              _buildPeriodOptionTile(ctx, 'last_month', 'Bulan Kemarin', Icons.date_range_rounded),
              _buildPeriodOptionTile(
                ctx,
                'custom',
                'Custom Tanggal (Maks. 1 Bulan)',
                Icons.edit_calendar_rounded,
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || chosen == null) return;

    if (chosen == 'custom') {
      final now = DateTime.now();
      final initialStart = _customStart ?? now.subtract(const Duration(days: 6));
      final initialEnd = _customEnd ?? now;

      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 2, 1, 1),
        lastDate: now,
        initialDateRange: DateTimeRange(
          start: initialStart.isAfter(now) ? now : initialStart,
          end: initialEnd.isAfter(now) ? now : initialEnd,
        ),
        helpText: 'Pilih Rentang Tanggal (Maks. 31 Hari)',
        saveText: 'Terapkan',
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: WahanaColors.maroon,
                onPrimary: WahanaColors.white,
                surface: WahanaColors.white,
                onSurface: WahanaColors.ink,
              ),
            ),
            child: child!,
          );
        },
      );

      if (!mounted || picked == null) return;
      final diffDays = picked.end.difference(picked.start).inDays;
      if (diffDays > 31) {
        _showToast('Rentang custom tanggal maksimal 1 bulan (31 hari).');
        return;
      }

      setState(() {
        _preset = 'custom';
        _customStart = picked.start;
        _customEnd = picked.end;
      });
      await _fetchHistory();
      return;
    }

    setState(() => _preset = chosen);
    await _fetchHistory();
  }

  Widget _buildPeriodOptionTile(
    BuildContext ctx,
    String key,
    String label,
    IconData icon,
  ) {
    final bool selected = _preset == key;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 2.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.0)),
      tileColor: selected ? const Color(0xFFFDE7ED) : Colors.transparent,
      leading: Icon(
        icon,
        size: 20.0,
        color: selected ? WahanaColors.maroon : WahanaColors.textSecondary,
      ),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? WahanaColors.maroon : WahanaColors.ink,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check_circle_rounded, color: WahanaColors.maroon, size: 19.0)
          : null,
      onTap: () => Navigator.of(ctx).pop(key),
    );
  }

  Future<void> _openRecapPrintChooser(SalesHistoryResponse data) async {
    if (data.orders.isEmpty) {
      _showToast('Belum ada transaksi pada periode ini untuk dicetak.');
      return;
    }

    // Kumpulkan tipe yang punya transaksi di periode ini
    final Map<String, ({String label, int qty, int amount})> activeTypes = {};
    for (final ord in data.orders) {
      for (final it in ord.items) {
        final prev = activeTypes[it.typeKey];
        activeTypes[it.typeKey] = (
          label: it.typeLabel,
          qty: (prev?.qty ?? 0) + it.quantity,
          amount: (prev?.amount ?? 0) + it.subtotal,
        );
      }
    }

    final String? mode = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: WahanaColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
        ),
        padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 24.0),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38.0,
                  height: 4.0,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD5DBE8),
                    borderRadius: BorderRadius.circular(2.0),
                  ),
                ),
              ),
              const SizedBox(height: 14.0),
              const Text(
                'Print Rekap Penjualan',
                style: TextStyle(
                  fontSize: 16.0,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 3.0),
              Text(
                'Periode: ${data.periodLabel} • Format ringkas per tipe (tanpa info outlet)',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: WahanaColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14.0),
              // 1. Print Semua Tipe
              InkWell(
                borderRadius: BorderRadius.circular(14.0),
                onTap: () => Navigator.of(ctx).pop('ALL'),
                child: Container(
                  padding: const EdgeInsets.all(13.0),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                    ),
                    borderRadius: BorderRadius.circular(14.0),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.print_rounded, color: WahanaColors.white, size: 22.0),
                      const SizedBox(width: 12.0),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Print Semua Tipe (1 Periode)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: WahanaColors.white,
                              ),
                            ),
                            Text(
                              '${data.totalOrders} SO • ${data.totalQty} pcs • ${_formatRupiah(data.totalAmount)}',
                              style: const TextStyle(
                                fontSize: 11.0,
                                color: Color(0xE6FFFFFF),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: WahanaColors.white),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12.0),
              const Text(
                'Atau Print Khusus Per Tipe:',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6.0),
              for (final entry in activeTypes.entries)
                ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10.0),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
                  leading: SoProductTileBadge(typeKey: entry.key, size: 34.0),
                  title: Text(
                    entry.value.label,
                    style: const TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                      color: WahanaColors.ink,
                    ),
                  ),
                  subtitle: Text(
                    '${entry.value.qty} pcs • ${_formatRupiah(entry.value.amount)}',
                    style: const TextStyle(fontSize: 11.0, color: WahanaColors.textSecondary),
                  ),
                  trailing: const Icon(Icons.print_outlined, size: 18.0, color: WahanaColors.maroon),
                  onTap: () => Navigator.of(ctx).pop(entry.key),
                ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || mode == null) return;

    final String? onlyTypeKey = mode == 'ALL' ? null : mode;
    final String? typeLabel = onlyTypeKey != null ? activeTypes[onlyTypeKey]?.label : null;
    final lines = _buildRecapLines(data, onlyTypeKey: onlyTypeKey);
    final int orderCount = onlyTypeKey == null
        ? data.totalOrders
        : data.orders.where((o) => o.typeKeys.contains(onlyTypeKey)).length;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SalesRecapPrintSheet(
        periodLabel: data.periodLabel,
        salesName: data.salesName,
        salesCode: data.salesCode,
        tapName: data.tapName,
        totalOrders: orderCount,
        filterTypeLabel: typeLabel,
        lines: lines,
      ),
    );
  }

  void _openSoReceiptPreview(SalesHistoryOrder order) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SoReceiptPreviewScreen(receipt: order.receipt),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 6.0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const NeuBox(
                      style: NeuStyle.raised,
                      radius: 13.0,
                      padding: EdgeInsets.all(9.0),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16.0,
                        color: WahanaColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12.0),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Riwayat Penjualan',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          'Rekap & cetak ulang struk Sales Order',
                          style: TextStyle(
                            fontSize: 11.0,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_historyMode == 'FISIK' &&
                      data != null &&
                      data.orders.isNotEmpty &&
                      data.printConfig.fisikEnabled)
                    GestureDetector(
                      onTap: () => _openRecapPrintChooser(data),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11.0,
                          vertical: 8.0,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                          ),
                          borderRadius: BorderRadius.circular(12.0),
                          boxShadow: const [
                            BoxShadow(
                              color: WahanaColors.pillGlow,
                              blurRadius: 8.0,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.print_rounded, size: 15.0, color: WahanaColors.white),
                            SizedBox(width: 5.0),
                            Text(
                              'Print Rekap',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: WahanaColors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Scope Filter Pill (khusus GM / BM / SPV; otomatis terbawa dari Dashboard)
            if (_scopeFilters != null && _scopeFilters!.canFilter)
              Padding(
                padding: const EdgeInsets.fromLTRB(12.0, 2.0, 12.0, 6.0),
                child: MobileScopeFilterPill(
                  filters: _scopeFilters!,
                  selection: _scopeSelection,
                  loading: _loading,
                  onTap: () async {
                    final picked = await showMobileScopeFilterSheet(
                      context,
                      filters: _scopeFilters!,
                      current: _scopeSelection,
                    );
                    if (!mounted || picked == null) return;
                    setState(() => _scopeSelection = picked);
                    _fetchHistory();
                  },
                  onClear: _scopeSelection.hasAnyFilter
                      ? () {
                          setState(
                            () => _scopeSelection = const MobileScopeSelection(),
                          );
                          _fetchHistory();
                        }
                      : null,
                ),
              ),

            // 1 Field Filter Periode Tanggal (Murni Penjualan SO Fisik — tanpa Deposit)
            Padding(
              padding: const EdgeInsets.fromLTRB(12.0, 2.0, 12.0, 6.0),
              child: GestureDetector(
                onTap: _openPeriodPickerSheet,
                child: NeuBox(
                  style: NeuStyle.raised,
                  radius: 14.0,
                  padding: const EdgeInsets.symmetric(horizontal: 13.0, vertical: 10.0),
                  child: Row(
                    children: [
                      Container(
                        width: 30.0,
                        height: 30.0,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDE7ED),
                          borderRadius: BorderRadius.circular(9.0),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.calendar_today_rounded,
                          size: 15.0,
                          color: WahanaColors.maroon,
                        ),
                      ),
                      const SizedBox(width: 10.0),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Periode Penjualan',
                              style: TextStyle(
                                fontSize: 10.0,
                                fontWeight: FontWeight.w600,
                                color: WahanaColors.textSecondary,
                              ),
                            ),
                            Text(
                              data?.periodLabel ?? _presetFallbackLabel(),
                              style: const TextStyle(
                                fontSize: 13.0,
                                fontWeight: FontWeight.w700,
                                color: WahanaColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Body
            Expanded(
              child: _historyMode == 'DEPOSIT'
                  ? _buildDepositHistoryBody()
                  : (_loading
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DotsLoadingView(),
                          SizedBox(height: 10.0),
                          Text(
                            'Memuat riwayat penjualan...',
                            style: TextStyle(
                              fontSize: 12.0,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  size: 40.0,
                                  color: WahanaColors.maroon,
                                ),
                                const SizedBox(height: 10.0),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: WahanaColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 14.0),
                                ElevatedButton(
                                  onPressed: _fetchHistory,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: WahanaColors.maroon,
                                    foregroundColor: WahanaColors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12.0),
                                    ),
                                  ),
                                  child: const Text('Coba Lagi'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : data == null
                          ? const SizedBox.shrink()
                          : _buildBody(data)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDepositHistoryBody() {
    if (_loadingDeposits) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DotsLoadingView(color: Color(0xFF0284C7)),
            SizedBox(height: 10.0),
            Text(
              'Memuat riwayat deposit...',
              style: TextStyle(
                fontSize: 12.0,
                color: WahanaColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    if (_depositError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 40.0,
                color: Color(0xFF0284C7),
              ),
              const SizedBox(height: 10.0),
              Text(
                _depositError!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: WahanaColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14.0),
              ElevatedButton(
                onPressed: _fetchDepositHistory,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: WahanaColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                ),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final dData = _depositData;
    if (dData == null) return const SizedBox.shrink();

    final filtered = _filteredDeposits(dData);
    int kpiAmount = 0;
    for (final item in filtered) {
      kpiAmount += item.amount;
    }

    return RefreshIndicator(
      color: const Color(0xFF0284C7),
      onRefresh: _fetchDepositHistory,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 28.0),
        children: [
          // KPI Summary Card Deposit
          Container(
            padding: const EdgeInsets.all(15.0),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0369A1), Color(0xFF0284C7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18.0),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x330284C7),
                  blurRadius: 12.0,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Deposit (${filtered.length} Trx)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFFE0F2FE),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8.0,
                        vertical: 3.0,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(20.0),
                      ),
                      child: Text(
                        dData.periodLabel,
                        style: const TextStyle(
                          fontSize: 10.0,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6.0),
                Text(
                  _formatRupiah(kpiAmount),
                  style: const TextStyle(
                    fontSize: 22.0,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10.0),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 7.0,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'LA (${dData.countLa})',
                              style: const TextStyle(
                                fontSize: 10.0,
                                color: Color(0xFFE0F2FE),
                              ),
                            ),
                            Text(
                              _formatRupiah(dData.totalLa),
                              style: const TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8.0),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 7.0,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'FINPAY (${dData.countFinpay})',
                              style: const TextStyle(
                                fontSize: 10.0,
                                color: Color(0xFFE0F2FE),
                              ),
                            ),
                            Text(
                              _formatRupiah(dData.totalFinpay),
                              style: const TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12.0),

          // Filter Pill Tipe Deposit (Semua | LA | FINPAY)
          Row(
            children: [
              _depositTypeFilterPill('ALL', 'Semua (${dData.totalDeposits})'),
              const SizedBox(width: 8.0),
              _depositTypeFilterPill('LA', 'LA (${dData.countLa})'),
              const SizedBox(width: 8.0),
              _depositTypeFilterPill('FINPAY', 'FINPAY (${dData.countFinpay})'),
            ],
          ),

          const SizedBox(height: 12.0),

          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40.0),
              child: Column(
                children: const [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 44.0,
                    color: Color(0xFF94A3B8),
                  ),
                  SizedBox(height: 10.0),
                  Text(
                    'Belum ada transaksi Deposit pada periode ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            ...filtered.map((dep) {
              final bool isFinpay = dep.depositType.startsWith('FINPAY');
              final Color badgeColor = isFinpay
                  ? const Color(0xFF7C3AED)
                  : const Color(0xFF0284C7);
              return GestureDetector(
                onTap: () {
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          DepositReceiptPreviewScreen(receipt: dep.receipt),
                    ),
                  );
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10.0),
                  padding: const EdgeInsets.all(14.0),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.0),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8.0,
                              vertical: 3.0,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8.0),
                            ),
                            child: Text(
                              'DEP ${dep.depositType}',
                              style: TextStyle(
                                fontSize: 10.0,
                                fontWeight: FontWeight.w800,
                                color: badgeColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: Text(
                              dep.docNumber,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w700,
                                color: WahanaColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${dep.depositDateLabel} • ${dep.depositTime}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8.0),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dep.customerName,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: WahanaColors.ink,
                                  ),
                                ),
                                Text(
                                  '${dep.customerCode}'
                                  '${dep.customerNomorRs != null && dep.customerNomorRs!.isNotEmpty ? ' • RS: ${dep.customerNomorRs}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: WahanaColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _formatRupiah(dep.amount),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: badgeColor,
                                ),
                              ),
                              Text(
                                'AR: ${dep.arStatus}',
                                style: TextStyle(
                                  fontSize: 10.0,
                                  fontWeight: FontWeight.w700,
                                  color: dep.arStatus == 'PAID'
                                      ? WahanaColors.success
                                      : const Color(0xFFD97706),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _depositTypeFilterPill(String typeKey, String label) {
    final bool active = _selectedDepositType == typeKey;
    final Color activeColor = typeKey == 'FINPAY'
        ? const Color(0xFF7C3AED)
        : const Color(0xFF0284C7);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedDepositType = typeKey);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 7.0),
        decoration: BoxDecoration(
          color: active ? activeColor : Colors.white,
          borderRadius: BorderRadius.circular(20.0),
          border: Border.all(
            color: active ? activeColor : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : WahanaColors.ink,
          ),
        ),
      ),
    );
  }

  String _presetFallbackLabel() {
    switch (_preset) {
      case 'yesterday':
        return 'Kemarin';
      case 'this_month':
        return 'Bulan Ini';
      case 'last_month':
        return 'Bulan Kemarin';
      case 'custom':
        if (_customStart != null && _customEnd != null) {
          return '${_fmtDateParam(_customStart!)} s/d ${_fmtDateParam(_customEnd!)}';
        }
        return 'Custom Tanggal';
      default:
        return 'Hari Ini';
    }
  }

  Widget _buildBody(SalesHistoryResponse data) {
    final filtered = _filteredOrders(data);

    // Hitung KPI sesuai tab yang dipilih
    int kpiOrders = filtered.length;
    int kpiQty = 0;
    int kpiAmount = 0;
    for (final ord in filtered) {
      if (_selectedTypeKey == 'ALL') {
        kpiQty += ord.totalQty;
        kpiAmount += ord.grandTotal;
      } else {
        for (final it in ord.items) {
          if (it.typeKey == _selectedTypeKey) {
            kpiQty += it.quantity;
            kpiAmount += it.subtotal;
          }
        }
      }
    }

    // Tab tipe dinamis
    final List<({String key, String label})> tabs = [
      (key: 'ALL', label: 'Semua (${data.orders.length})'),
    ];
    final Set<String> seen = {};
    for (final t in data.productTypes) {
      if (seen.add(t.key)) {
        final cnt = data.orders.where((o) => o.typeKeys.contains(t.key)).length;
        tabs.add((key: t.key, label: '${t.label} ($cnt)'));
      }
    }

    return RefreshIndicator(
      color: WahanaColors.maroon,
      onRefresh: _fetchHistory,
      child: Column(
        children: [
          // KPI Ringkas
          Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 2.0, 12.0, 6.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16.0),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF8A1538), Color(0xFFB7244E)],
                ),
                boxShadow: const [
                  BoxShadow(
                    color: WahanaColors.pillGlow,
                    blurRadius: 10.0,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Penjualan',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: Color(0xCCFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        Text(
                          _formatRupiah(kpiAmount),
                          style: const TextStyle(
                            fontSize: 18.0,
                            fontWeight: FontWeight.w800,
                            color: WahanaColors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildKpiMiniBadge('$kpiOrders', 'SO'),
                  const SizedBox(width: 8.0),
                  _buildKpiMiniBadge('$kpiQty', 'Pcs'),
                ],
              ),
            ),
          ),

          // Kotak Pencarian
          Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 4.0),
            child: NeuBox(
              style: NeuStyle.inset,
              radius: 14.0,
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 1.0),
              child: Row(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    size: 17.0,
                    color: WahanaColors.textSecondary,
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(fontSize: 12.5, color: WahanaColors.ink),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 9.0),
                        hintText: 'Cari No. SO, outlet, atau nama produk…',
                        hintStyle: TextStyle(
                          fontSize: 12.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                      child: const Icon(
                        Icons.close_rounded,
                        size: 16.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Tab Tipe Produk Dinamis
          SizedBox(
            height: 40.0,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
              itemCount: tabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8.0),
              itemBuilder: (ctx, i) {
                final tab = tabs[i];
                final active = _selectedTypeKey == tab.key;
                return GestureDetector(
                  onTap: () => setState(() => _selectedTypeKey = tab.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 13.0, vertical: 5.0),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12.0),
                      gradient: active
                          ? const LinearGradient(
                              colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                            )
                          : null,
                      color: active ? null : WahanaColors.skeleton,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      tab.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? WahanaColors.white : WahanaColors.ink,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // List Gabungan: SO Fisik + Deposit (Khusus Struk Outlet; Deposit tidak masuk total penjualan fisik)
          Expanded(
            child: Builder(
              builder: (_) {
                final filteredDeps = _filteredOutletDeposits(data);
                final int totalListCount = filtered.length + filteredDeps.length;
                if (totalListCount == 0) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80.0),
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 44.0,
                        color: Color(0xFF939CB2),
                      ),
                      SizedBox(height: 10.0),
                      Text(
                        'Belum ada riwayat penjualan pada filter ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 20.0),
                  itemCount: totalListCount,
                  itemBuilder: (_, idx) {
                    if (idx < filtered.length) {
                      return _buildOrderCard(data, filtered[idx]);
                    }
                    return _buildOutletDepositCard(
                      data,
                      filteredDeps[idx - filtered.length],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiMiniBadge(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
      decoration: BoxDecoration(
        color: const Color(0x29FFFFFF),
        borderRadius: BorderRadius.circular(11.0),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 14.0,
              fontWeight: FontWeight.w800,
              color: WahanaColors.white,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              color: Color(0xD9FFFFFF),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(SalesHistoryResponse data, SalesHistoryOrder ord) {
    final visibleItems = _selectedTypeKey == 'ALL'
        ? ord.items
        : ord.items.where((it) => it.typeKey == _selectedTypeKey).toList();
    final bool hasPairedDeposit = data.outletDeposits.any(
      (d) =>
          d.depositDate == ord.orderDate &&
          ((ord.customerId > 0 && d.customerId == ord.customerId) ||
              d.customerCode.toUpperCase() == ord.customerCode.toUpperCase()),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 18.0,
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header SO: No. SO, Tanggal/Jam, Status
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ord.docNumber,
                        style: const TextStyle(
                          fontSize: 13.0,
                          fontWeight: FontWeight.w800,
                          color: WahanaColors.maroon,
                        ),
                      ),
                      const SizedBox(height: 1.0),
                      Text(
                        '${ord.orderDateLabel} • ${ord.orderTime} WIB',
                        style: const TextStyle(
                          fontSize: 11.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                      if (_scopeFilters?.canFilter == true &&
                          ord.salesName.isNotEmpty) ...[
                        const SizedBox(height: 2.0),
                        Text(
                          'Sales: ${ord.salesName}${ord.tapName.isNotEmpty ? ' • ${ord.tapName}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6F6EF),
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  child: Text(
                    ord.status,
                    style: const TextStyle(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0E7A53),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8.0),

            // Info Outlet & Program
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
              decoration: BoxDecoration(
                color: WahanaColors.bg,
                borderRadius: BorderRadius.circular(11.0),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.storefront_rounded,
                    size: 16.0,
                    color: WahanaColors.ink,
                  ),
                  const SizedBox(width: 7.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ord.customerName,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          ord.programName != null && ord.programName!.isNotEmpty
                              ? '${ord.customerCode} • Promo: ${ord.programName}'
                              : ord.customerCode,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 9.0),

            // Rincian Item
            for (int i = 0; i < visibleItems.length; i++) ...[
              if (i > 0)
                const Divider(height: 10.0, thickness: 0.7, color: Color(0xFFE6EAF2)),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          visibleItems[i].name,
                          style: const TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: WahanaColors.skeleton,
                                borderRadius: BorderRadius.circular(5.0),
                              ),
                              child: Text(
                                visibleItems[i].typeLabel,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6.0),
                            Text(
                              '${visibleItems[i].quantity} × ${_formatRupiah(visibleItems[i].unitPrice)}',
                              style: const TextStyle(
                                fontSize: 10.8,
                                color: WahanaColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatRupiah(visibleItems[i].subtotal),
                    style: const TextStyle(
                      fontSize: 12.0,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.ink,
                    ),
                  ),
                ],
              ),
            ],

            if (ord.notes != null && ord.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 6.0),
              Text(
                'Catatan: ${ord.notes}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontStyle: FontStyle.italic,
                  color: WahanaColors.textSecondary,
                ),
              ),
            ],

            const Divider(height: 16.0, thickness: 1.0, color: Color(0xFFE2E7F0)),

            // Footer Total & Tombol Print Ulang per SO
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total (${ord.totalQty} pcs)',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                      Text(
                        _formatRupiah(ord.grandTotal),
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: WahanaColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => hasPairedDeposit
                      ? _openCombinedOutletReceipt(
                          data: data,
                          customerId: ord.customerId,
                          customerCode: ord.customerCode,
                          customerName: ord.customerName,
                          customerAddress: ord.receipt.customerAddress,
                          dateRaw: ord.orderDate,
                          dateLabel: ord.orderDateLabel,
                        )
                      : _openSoReceiptPreview(ord),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDE7ED),
                      borderRadius: BorderRadius.circular(11.0),
                      border: Border.all(color: const Color(0xFFF5C2D1)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.print_rounded,
                          size: 15.0,
                          color: WahanaColors.maroon,
                        ),
                        const SizedBox(width: 5.0),
                        Text(
                          hasPairedDeposit ? 'Print + Deposit' : 'Print Ulang',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.maroon,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOutletDepositCard(
    SalesHistoryResponse data,
    SalesHistoryOutletDeposit dep,
  ) {
    final bool isFinpay = dep.depositType.startsWith('FINPAY');
    final Color accent = isFinpay
        ? const Color(0xFF6D28D9)
        : const Color(0xFF0369A1);
    final Color softBg = isFinpay
        ? const Color(0xFFF5F3FF)
        : const Color(0xFFF0F9FF);
    final Color softBorder = isFinpay
        ? const Color(0xFFDDD6FE)
        : const Color(0xFFBAE6FD);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 18.0,
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: softBg,
                    borderRadius: BorderRadius.circular(8.0),
                    border: Border.all(color: softBorder),
                  ),
                  child: Text(
                    'DEPOSIT ${dep.depositType} • STRUK OUTLET',
                    style: TextStyle(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '${dep.depositDateLabel} • ${dep.depositTime}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8.0),
            Text(
              '${dep.customerName} (${dep.customerCode})',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: WahanaColors.ink,
              ),
            ),
            const SizedBox(height: 2.0),
            Text(
              '${dep.docNumber}${dep.nomorRs.isNotEmpty ? ' • RS: ${dep.nomorRs}' : (dep.digiposId.isNotEmpty ? ' • Digipos: ${dep.digiposId}' : '')}',
              style: const TextStyle(
                fontSize: 11.0,
                color: WahanaColors.textSecondary,
              ),
            ),
            const Divider(height: 16.0, thickness: 1.0, color: Color(0xFFE2E7F0)),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Nominal Deposit (Non-Omzet Fisik)',
                        style: TextStyle(
                          fontSize: 10.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                      Text(
                        _formatRupiah(dep.amount),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => _openCombinedOutletReceipt(
                    data: data,
                    customerId: dep.customerId,
                    customerCode: dep.customerCode,
                    customerName: dep.customerName,
                    customerAddress: dep.customerAddress,
                    dateRaw: dep.depositDate,
                    dateLabel: dep.depositDateLabel,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                    decoration: BoxDecoration(
                      color: softBg,
                      borderRadius: BorderRadius.circular(11.0),
                      border: Border.all(color: softBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.print_rounded, size: 15.0, color: accent),
                        const SizedBox(width: 5.0),
                        Text(
                          'Print / Share',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecapAccumulator {
  final int productId;
  final String sku;
  final String name;
  final String typeKey;
  final String typeLabel;
  final int typeOrder;
  int totalQty = 0;
  int totalAmount = 0;

  _RecapAccumulator({
    required this.productId,
    required this.sku,
    required this.name,
    required this.typeKey,
    required this.typeLabel,
    required this.typeOrder,
  });
}

/// Bottom Sheet Pratinjau & Cetak Struk Rekap Penjualan (Tanpa Info Outlet, Rapi Per Tipe).
class _SalesRecapPrintSheet extends StatefulWidget {
  final String periodLabel;
  final String salesName;
  final String salesCode;
  final String tapName;
  final int totalOrders;
  final String? filterTypeLabel;
  final List<SalesRecapLine> lines;

  const _SalesRecapPrintSheet({
    required this.periodLabel,
    required this.salesName,
    required this.salesCode,
    required this.tapName,
    required this.totalOrders,
    required this.lines,
    this.filterTypeLabel,
  });

  @override
  State<_SalesRecapPrintSheet> createState() => _SalesRecapPrintSheetState();
}

class _SalesRecapPrintSheetState extends State<_SalesRecapPrintSheet> {
  SavedPrinterConfig _printer = const SavedPrinterConfig(name: '', macAddress: '');
  bool _printing = false;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _loadPrinter();
  }

  Future<void> _loadPrinter() async {
    final p = await SessionManager.getSavedPrinter();
    if (mounted) setState(() => _printer = p);
  }

  String _rp(int amount) {
    final digits = amount.abs().toString();
    final sb = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) sb.write('.');
      sb.write(digits[i]);
    }
    return 'Rp ${amount < 0 ? '-' : ''}$sb';
  }

  Future<void> _printThermal() async {
    if (_printing) return;
    if (!_printer.isConfigured) {
      await PrinterSettingsSheet.show(context, salesName: widget.salesName);
      await _loadPrinter();
      if (!_printer.isConfigured) return;
    }

    setState(() => _printing = true);
    try {
      final bytes = ThermalPrinterService.buildSalesRecapEscPosBytes(
        periodLabel: widget.periodLabel,
        salesName: widget.salesName,
        salesCode: widget.salesCode,
        tapName: widget.tapName,
        totalOrders: widget.totalOrders,
        lines: widget.lines,
        filterTypeLabel: widget.filterTypeLabel,
        paperWidthMm: _printer.paperWidthMm,
      );
      final res = await ThermalPrinterService.printRawEscPos(
        macAddress: _printer.macAddress,
        bytes: bytes,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.success
                ? 'Struk rekap berhasil dicetak ke ${_printer.name}.'
                : res.message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _shareRecap() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final text = ThermalPrinterService.buildSalesRecapShareText(
        periodLabel: widget.periodLabel,
        salesName: widget.salesName,
        salesCode: widget.salesCode,
        tapName: widget.tapName,
        totalOrders: widget.totalOrders,
        lines: widget.lines,
        filterTypeLabel: widget.filterTypeLabel,
      );
      await ThermalPrinterService.shareReceipt(
        text: text,
        subject: 'Rekap Penjualan ${widget.periodLabel}',
        fileName: 'rekap_penjualan.txt',
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, List<SalesRecapLine>> grouped = {};
    final Map<String, String> labels = {};
    int grandQty = 0;
    int grandAmount = 0;

    for (final l in widget.lines) {
      grouped.putIfAbsent(l.typeKey, () => []).add(l);
      labels[l.typeKey] = l.typeLabel;
      grandQty += l.totalQty;
      grandAmount += l.totalAmount;
    }

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      decoration: const BoxDecoration(
        color: WahanaColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      padding: const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 18.0),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38.0,
                height: 4.0,
                decoration: BoxDecoration(
                  color: const Color(0xFFD5DBE8),
                  borderRadius: BorderRadius.circular(2.0),
                ),
              ),
            ),
            const SizedBox(height: 12.0),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pratinjau Struk Rekap',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.ink,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () async {
                    await PrinterSettingsSheet.show(
                      context,
                      salesName: widget.salesName,
                    );
                    await _loadPrinter();
                  },
                  child: Text(
                    _printer.isConfigured ? _printer.name : 'Atur Printer',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.maroon,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10.0),

            // Kertas Struk Thermal Preview
            Flexible(
              child: SingleChildScrollView(
                child: Container(
                  padding: const EdgeInsets.all(14.0),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFBFD),
                    borderRadius: BorderRadius.circular(14.0),
                    border: Border.all(color: const Color(0xFFE2E7F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'PT WAHANA PUTRA YUDHA',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.0,
                          fontWeight: FontWeight.w800,
                          color: WahanaColors.ink,
                        ),
                      ),
                      const Text(
                        'REKAP PENJUALAN SALES',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.0,
                          fontWeight: FontWeight.w700,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                      const Divider(height: 16.0),
                      _kv('Periode', widget.periodLabel),
                      _kv('Sales', '${widget.salesName} (${widget.salesCode})'),
                      _kv('Tipe', widget.filterTypeLabel ?? 'Semua Tipe'),
                      _kv('Total SO', '${widget.totalOrders} Transaksi'),
                      const Divider(height: 16.0),

                      for (final entry in grouped.entries) ...[
                        Text(
                          '[ ${(labels[entry.key] ?? entry.key).toUpperCase()} ]',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: WahanaColors.maroon,
                          ),
                        ),
                        const SizedBox(height: 4.0),
                        for (final item in entry.value)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4.0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${item.name} (${item.totalQty} pcs)',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: WahanaColors.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  _rp(item.totalAmount),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: WahanaColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 8.0),
                      ],

                      const Divider(height: 14.0),
                      _kv('Total Qty', '$grandQty pcs', bold: true),
                      const SizedBox(height: 2.0),
                      _kv('GRAND TOTAL', _rp(grandAmount), bold: true, accent: true),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14.0),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _sharing ? null : _shareRecap,
                    icon: const Icon(Icons.share_rounded, size: 17.0),
                    label: const Text('Bagikan'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: WahanaColors.ink,
                      side: const BorderSide(color: Color(0xFFD5DBE8)),
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13.0),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _printing ? null : _printThermal,
                    icon: _printing
                        ? const SizedBox(
                            width: 16.0,
                            height: 16.0,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.0,
                              color: WahanaColors.white,
                            ),
                          )
                        : const Icon(Icons.print_rounded, size: 17.0),
                    label: Text(_printing ? 'Mencetak...' : 'Cetak Thermal'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: WahanaColors.maroon,
                      foregroundColor: WahanaColors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13.0),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v, {bool bold = false, bool accent = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            k,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: WahanaColors.textSecondary,
            ),
          ),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: accent ? 13.5 : 11.5,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: accent ? WahanaColors.maroon : WahanaColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
