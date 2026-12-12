import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/receivable_models.dart';
import '../models/stock_mutation_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/neu_box.dart';
import 'login_screen.dart';

class ReceivablesScreen extends StatefulWidget {
  const ReceivablesScreen({super.key});

  @override
  State<ReceivablesScreen> createState() => _ReceivablesScreenState();
}

class _ReceivablesScreenState extends State<ReceivablesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _initializing = true;
  bool _loading = false;
  bool _loadingMore = false;
  bool _searchCooldown = false;
  String? _errorMessage;

  StockMutationFiltersResponse _filters = const StockMutationFiltersResponse();
  ReceivableSummary _summary = const ReceivableSummary();
  String _scopeLabel = '';

  final List<ReceivableOutletGroup> _outlets = [];
  int _currentPage = 1;
  bool _hasMore = false;

  // Filter states
  String _category = 'ALL'; // ALL | FISIK | DEPOSIT_LA | DEPOSIT_FINPAY
  bool _overdueOnly = false;
  String _submittedQuery = '';

  // Role-scoped filter states (SPV / BM / GM)
  int? _selectedTapId;
  int? _selectedSpvId;
  int? _selectedSalesId;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _initScreen();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loading || _loadingMore || !_hasMore) return;
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 160) {
      _loadReceivables(reset: false);
    }
  }

  Future<String?> _requireToken() async {
    final token = await SessionManager.getToken();
    if (!mounted) return null;
    if (token == null || token.isEmpty) {
      await SessionManager.clearSession();
      if (!mounted) return null;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
      return null;
    }
    return token;
  }

  Future<void> _initScreen() async {
    setState(() {
      _initializing = true;
      _errorMessage = null;
    });

    final token = await _requireToken();
    if (token == null) return;

    try {
      final f = await ApiClient.fetchStockMutationFilters(token: token);
      if (!mounted) return;
      setState(() {
        _filters = f;
        _initializing = false;
      });
      await _loadReceivables(reset: true);
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
        return;
      }
      setState(() {
        _initializing = false;
        _errorMessage = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _errorMessage = 'Gagal memuat data piutang: $e';
      });
    }
  }

  Future<void> _loadReceivables({required bool reset}) async {
    final token = await _requireToken();
    if (token == null) return;

    if (reset) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    final nextPage = reset ? 1 : (_currentPage + 1);
    try {
      final res = await ApiClient.fetchReceivables(
        token: token,
        category: _category,
        overdueOnly: _overdueOnly,
        tapId: _selectedTapId,
        spvId: _selectedSpvId,
        salesId: _selectedSalesId,
        query: _submittedQuery,
        page: nextPage,
        perPage: 20,
      );
      if (!mounted) return;

      setState(() {
        _summary = res.summary;
        _scopeLabel = res.scopeLabel;
        if (reset) {
          _outlets
            ..clear()
            ..addAll(res.outlets);
        } else {
          _outlets.addAll(res.outlets);
        }
        _currentPage = res.currentPage;
        _hasMore = res.hasMore;
        _loading = false;
        _loadingMore = false;
        _errorMessage = null;
      });
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
        return;
      }
      setState(() {
        _loading = false;
        _loadingMore = false;
        _errorMessage = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _errorMessage = 'Gagal memuat piutang: $e';
      });
    }
  }

  Future<void> _submitManualSearch() async {
    if (_loading || _searchCooldown) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    setState(() {
      _submittedQuery = _searchCtrl.text.trim();
      _searchCooldown = true;
    });
    await _loadReceivables(reset: true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) setState(() => _searchCooldown = false);
  }

  void _clearSearch() {
    _searchCtrl.clear();
    if (_submittedQuery.isEmpty) return;
    setState(() => _submittedQuery = '');
    _loadReceivables(reset: true);
  }

  String get _activeRoleFilterSummary {
    final parts = <String>[];
    if (_selectedTapId != null) {
      final t = _filters.taps.where((e) => e.id == _selectedTapId).firstOrNull;
      if (t != null) parts.add('TAP ${t.name}');
    }
    if (_selectedSpvId != null) {
      final sp = _filters.supervisors
          .where((e) => e.id == _selectedSpvId)
          .firstOrNull;
      if (sp != null) parts.add('SPV ${sp.name}');
    }
    if (_selectedSalesId != null) {
      final s = _filters.salesList
          .where((e) => e.id == _selectedSalesId)
          .firstOrNull;
      if (s != null) parts.add(s.name);
    }
    if (parts.isEmpty) {
      return _scopeLabel.isNotEmpty ? _scopeLabel : 'Semua Sales Sesuai Akses';
    }
    return parts.join(' • ');
  }

  bool get _hasActiveRoleFilter =>
      _selectedTapId != null ||
      _selectedSpvId != null ||
      _selectedSalesId != null;

  void _openScopeFilterSheet() {
    HapticFeedback.selectionClick();
    final level = _filters.salesLevel;

    int? draftTapId = _selectedTapId;
    int? draftSpvId = _selectedSpvId;
    int? draftSalesId = _selectedSalesId;
    String salesSearch = '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filteredSpvs = _filters.supervisors.where((sp) {
              if (draftTapId != null && sp.tapId != draftTapId) return false;
              return true;
            }).toList();

            final filteredSales = _filters.salesList.where((s) {
              if (draftTapId != null && s.tapId != draftTapId) return false;
              if (draftSpvId != null && s.supervisorId != draftSpvId) {
                return false;
              }
              if (salesSearch.trim().isNotEmpty) {
                final q = salesSearch.trim().toLowerCase();
                final hay = '${s.code} ${s.name} ${s.tapName}'.toLowerCase();
                if (!hay.contains(q)) return false;
              }
              return true;
            }).toList();

            return SafeArea(
              top: false,
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.80,
                ),
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom,
                ),
                decoration: const BoxDecoration(
                  color: WahanaColors.bg,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(24.0)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10.0),
                    Center(
                      child: Container(
                        width: 42.0,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD2E1),
                          borderRadius: BorderRadius.circular(4.0),
                        ),
                      ),
                    ),
                    Padding(
                      padding:
                          const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 10.0),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Filter Wilayah & Sales',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: WahanaColors.ink,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                draftTapId = null;
                                draftSpvId = null;
                                draftSalesId = null;
                                salesSearch = '';
                              });
                            },
                            child: const Text(
                              'Reset',
                              style: TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w700,
                                color: WahanaColors.maroon,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1.0, color: Color(0xFFE2E6F0)),
                    Flexible(
                      child: SingleChildScrollView(
                        padding:
                            const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (level == 'GM' && _filters.taps.isNotEmpty) ...[
                              _buildSheetLabel('Wilayah TAP'),
                              const SizedBox(height: 6.0),
                              Wrap(
                                spacing: 7.0,
                                runSpacing: 7.0,
                                children: [
                                  _buildChoiceChip(
                                    label: 'Semua TAP',
                                    selected: draftTapId == null,
                                    onTap: () => setSheetState(() {
                                      draftTapId = null;
                                      draftSpvId = null;
                                      draftSalesId = null;
                                    }),
                                  ),
                                  for (final t in _filters.taps)
                                    _buildChoiceChip(
                                      label: t.name,
                                      selected: draftTapId == t.id,
                                      onTap: () => setSheetState(() {
                                        draftTapId = t.id;
                                        draftSpvId = null;
                                        draftSalesId = null;
                                      }),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14.0),
                            ],
                            if ((level == 'BM' || level == 'GM') &&
                                filteredSpvs.isNotEmpty) ...[
                              _buildSheetLabel('Berdasarkan SPV'),
                              const SizedBox(height: 6.0),
                              Wrap(
                                spacing: 7.0,
                                runSpacing: 7.0,
                                children: [
                                  _buildChoiceChip(
                                    label: 'Semua SPV',
                                    selected: draftSpvId == null,
                                    onTap: () => setSheetState(() {
                                      draftSpvId = null;
                                      draftSalesId = null;
                                    }),
                                  ),
                                  for (final sp in filteredSpvs)
                                    _buildChoiceChip(
                                      label: sp.name,
                                      selected: draftSpvId == sp.id,
                                      onTap: () => setSheetState(() {
                                        draftSpvId = sp.id;
                                        draftSalesId = null;
                                      }),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14.0),
                            ],
                            _buildSheetLabel('Pilih Sales'),
                            const SizedBox(height: 6.0),
                            if (_filters.salesList.length > 6) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11.0,
                                  vertical: 2.0,
                                ),
                                decoration: BoxDecoration(
                                  color: WahanaColors.white,
                                  borderRadius: BorderRadius.circular(12.0),
                                  border: Border.all(
                                    color: const Color(0xFFDDE2EE),
                                  ),
                                ),
                                child: TextField(
                                  onChanged: (v) =>
                                      setSheetState(() => salesSearch = v),
                                  style: const TextStyle(
                                    fontSize: 12.2,
                                    color: WahanaColors.ink,
                                  ),
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    isDense: true,
                                    icon: Icon(
                                      Icons.search_rounded,
                                      size: 17.0,
                                      color: WahanaColors.textSecondary,
                                    ),
                                    hintText: 'Cari nama sales…',
                                    hintStyle: TextStyle(fontSize: 11.8),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8.0),
                            ],
                            Wrap(
                              spacing: 7.0,
                              runSpacing: 7.0,
                              children: [
                                _buildChoiceChip(
                                  label: 'Semua Sales',
                                  selected: draftSalesId == null,
                                  onTap: () =>
                                      setSheetState(() => draftSalesId = null),
                                ),
                                for (final s in filteredSales)
                                  _buildChoiceChip(
                                    label: s.name,
                                    selected: draftSalesId == s.id,
                                    onTap: () =>
                                        setSheetState(() => draftSalesId = s.id),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18.0, 8.0, 18.0, 16.0),
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedTapId = draftTapId;
                            _selectedSpvId = draftSpvId;
                            _selectedSalesId = draftSalesId;
                          });
                          Navigator.of(sheetCtx).pop();
                          _loadReceivables(reset: true);
                        },
                        child: Container(
                          height: 46.0,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14.0),
                            gradient: const LinearGradient(
                              colors: [
                                WahanaColors.pillStart,
                                WahanaColors.pillEnd,
                              ],
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Terapkan Filter',
                            style: TextStyle(
                              fontSize: 13.2,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showScopeInfoSheet() {
    HapticFeedback.selectionClick();
    final level = _filters.salesLevel;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 24.0),
            decoration: const BoxDecoration(
              color: WahanaColors.bg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42.0,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD2E1),
                      borderRadius: BorderRadius.circular(4.0),
                    ),
                  ),
                ),
                const SizedBox(height: 14.0),
                const Text(
                  'Cakupan Piutang per Jabatan',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink,
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  'Jabatan Anda saat ini: $level',
                  style: const TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w600,
                    color: WahanaColors.logoGreenDark,
                  ),
                ),
                const SizedBox(height: 12.0),
                _buildScopeInfoRow(
                  'SALES',
                  'Menampilkan piutang outlet belum lunas dari transaksi Anda sendiri.',
                  isCurrent: level == 'SALES',
                ),
                _buildScopeInfoRow(
                  'SPV',
                  'Menampilkan & memilih piutang belum lunas dari tim sales binaan (1 TAP).',
                  isCurrent: level == 'SPV',
                ),
                _buildScopeInfoRow(
                  'BM',
                  'Menampilkan piutang belum lunas seluruh sales (bisa filter per SPV) dalam 1 TAP.',
                  isCurrent: level == 'BM',
                ),
                _buildScopeInfoRow(
                  'GM',
                  'Menampilkan piutang belum lunas seluruh sales lintas TAP dalam 1 Cluster.',
                  isCurrent: level == 'GM',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showOutletInvoicesSheet(ReceivableOutletGroup outlet) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.80,
            ),
            padding: const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 22.0),
            decoration: const BoxDecoration(
              color: WahanaColors.bg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42.0,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD2E1),
                      borderRadius: BorderRadius.circular(4.0),
                    ),
                  ),
                ),
                const SizedBox(height: 14.0),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            outlet.customerName,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2.0),
                          Text(
                            [
                              outlet.customerCode,
                              if (outlet.digiposId.isNotEmpty)
                                'Digipos: ${outlet.digiposId}',
                              if (outlet.tapName.isNotEmpty) outlet.tapName,
                            ].join(' • '),
                            style: const TextStyle(
                              fontSize: 11.2,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10.0),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Total Sisa',
                          style: TextStyle(
                            fontSize: 10.2,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                        Text(
                          _formatRupiah(outlet.totalOutstanding.round()),
                          style: const TextStyle(
                            fontSize: 15.0,
                            fontWeight: FontWeight.w800,
                            color: WahanaColors.maroon,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12.0),
                Text(
                  'Rincian Faktur Belum Lunas (${outlet.invoiceCount})',
                  style: const TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink,
                  ),
                ),
                const SizedBox(height: 8.0),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final inv in outlet.invoices)
                          _buildInvoiceDetailCard(inv),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInvoiceDetailCard(ReceivableInvoiceItem inv) {
    final catColors = _categoryColors(inv.categoryKey);
    return Container(
      margin: const EdgeInsets.only(bottom: 8.5),
      padding: const EdgeInsets.all(12.5),
      decoration: BoxDecoration(
        color: WahanaColors.white,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(
          color: inv.isOverdue
              ? WahanaColors.maroon.withValues(alpha: 0.35)
              : const Color(0xFFE2E6F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  inv.docNumber,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: WahanaColors.ink,
                  ),
                ),
              ),
              _buildTag(inv.categoryLabel, bg: catColors.bg, fg: catColors.fg),
              if (inv.isOverdue) ...[
                const SizedBox(width: 5.0),
                _buildTag(
                  'Jatuh Tempo',
                  bg: const Color(0xFFFEE2E2),
                  fg: const Color(0xFFB91C1C),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4.0),
          Text(
            [
              'Tgl ${inv.invoiceDate}',
              if (inv.dueDate != null && inv.dueDate!.isNotEmpty)
                'JT ${inv.dueDate}',
              if (inv.salesName.isNotEmpty) inv.salesName,
            ].join(' • '),
            style: const TextStyle(
              fontSize: 10.8,
              color: WahanaColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8.0),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tagihan',
                      style: TextStyle(
                        fontSize: 10.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                    Text(
                      _formatRupiah(inv.totalAmount.round()),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Terbayar',
                      style: TextStyle(
                        fontSize: 10.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                    Text(
                      _formatRupiah(inv.paidAmount.round()),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.logoGreenDark,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Sisa Piutang',
                      style: TextStyle(
                        fontSize: 10.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                    Text(
                      _formatRupiah(inv.balanceAmount.round()),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: WahanaColors.maroon,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isSales = _filters.salesLevel == 'SALES';
    final String subtitle = isSales
        ? 'Outstanding AR Transaksi Anda'
        : _activeRoleFilterSummary;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12.0, 10.0, 12.0, 6.0),
              child: Row(
                children: [
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 15.0,
                    width: 44.0,
                    height: 44.0,
                    interactive: true,
                    alignment: Alignment.center,
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20.0,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Piutang (AR)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        const SizedBox(height: 1.5),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.2,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 14.0,
                    width: 40.0,
                    height: 40.0,
                    interactive: true,
                    alignment: Alignment.center,
                    onTap: _showScopeInfoSheet,
                    child: const Icon(
                      Icons.info_outline_rounded,
                      size: 19.0,
                      color: WahanaColors.logoGreenDark,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: _initializing
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: WahanaColors.maroon,
                      ),
                    )
                  : _errorMessage != null && _outlets.isEmpty
                      ? _buildErrorState(_errorMessage!)
                      : RefreshIndicator(
                          color: WahanaColors.maroon,
                          onRefresh: () => _loadReceivables(reset: true),
                          child: ListView(
                            controller: _scrollCtrl,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding:
                                const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 24.0),
                            children: [
                              // 1. Kartu Summary Outstanding AR
                              _buildSummaryCard(),
                              const SizedBox(height: 10.0),

                              // 2. Bar Filter Wilayah / Tim (SPV / BM / GM)
                              if (!isSales) ...[
                                GestureDetector(
                                  onTap: _openScopeFilterSheet,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13.0,
                                      vertical: 10.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _hasActiveRoleFilter
                                          ? WahanaColors.logoGreenSoft
                                          : WahanaColors.white,
                                      borderRadius: BorderRadius.circular(15.0),
                                      border: Border.all(
                                        color: _hasActiveRoleFilter
                                            ? WahanaColors.logoGreen
                                                .withValues(alpha: 0.55)
                                            : const Color(0xFFDDE2EE),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.tune_rounded,
                                          size: 17.5,
                                          color: _hasActiveRoleFilter
                                              ? WahanaColors.logoGreenDark
                                              : WahanaColors.ink,
                                        ),
                                        const SizedBox(width: 9.0),
                                        Expanded(
                                          child: Text(
                                            _activeRoleFilterSummary,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.0,
                                              fontWeight: FontWeight.w700,
                                              color: _hasActiveRoleFilter
                                                  ? WahanaColors.logoGreenDark
                                                  : WahanaColors.ink,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6.0),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9.0,
                                            vertical: 4.0,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _hasActiveRoleFilter
                                                ? WahanaColors.logoGreenDark
                                                : WahanaColors.ink,
                                            borderRadius:
                                                BorderRadius.circular(9.0),
                                          ),
                                          child: const Text(
                                            'Pilih',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: WahanaColors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 9.0),
                              ],

                              // 3. Filter Kategori AR + Chip Jatuh Tempo
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _buildCategoryPill('ALL', 'Semua'),
                                    const SizedBox(width: 7.0),
                                    _buildCategoryPill('FISIK', 'Fisik'),
                                    const SizedBox(width: 7.0),
                                    _buildCategoryPill(
                                        'DEPOSIT_LA', 'Deposit LA'),
                                    const SizedBox(width: 7.0),
                                    _buildCategoryPill(
                                        'DEPOSIT_FINPAY', 'Deposit Finpay'),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8.0),

                              // 4. Search Manual + Toggle Jatuh Tempo
                              _buildManualSearchBar(),
                              const SizedBox(height: 6.0),
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(
                                          () => _overdueOnly = !_overdueOnly);
                                      _loadReceivables(reset: true);
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10.0,
                                        vertical: 5.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _overdueOnly
                                            ? const Color(0xFFFEE2E2)
                                            : WahanaColors.white,
                                        borderRadius:
                                            BorderRadius.circular(10.0),
                                        border: Border.all(
                                          color: _overdueOnly
                                              ? WahanaColors.maroon
                                              : const Color(0xFFDDE2EE),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _overdueOnly
                                                ? Icons.check_box_rounded
                                                : Icons
                                                    .check_box_outline_blank_rounded,
                                            size: 16.5,
                                            color: _overdueOnly
                                                ? WahanaColors.maroon
                                                : WahanaColors.textSecondary,
                                          ),
                                          const SizedBox(width: 6.0),
                                          Text(
                                            'Hanya Jatuh Tempo',
                                            style: TextStyle(
                                              fontSize: 11.2,
                                              fontWeight: FontWeight.w600,
                                              color: _overdueOnly
                                                  ? WahanaColors.maroon
                                                  : WahanaColors.ink,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${_summary.totalOutlets} Outlet',
                                    style: const TextStyle(
                                      fontSize: 11.0,
                                      fontWeight: FontWeight.w600,
                                      color: WahanaColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10.0),

                              // 5. List Kartu Outlet
                              if (_loading)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 30.0),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      color: WahanaColors.maroon,
                                    ),
                                  ),
                                )
                              else if (_outlets.isEmpty)
                                _buildEmptyState()
                              else ...[
                                for (final outlet in _outlets) ...[
                                  _buildOutletReceivableCard(outlet),
                                  const SizedBox(height: 8.5),
                                ],
                                if (_loadingMore)
                                  const Padding(
                                    padding:
                                        EdgeInsets.symmetric(vertical: 14.0),
                                    child: Center(
                                      child: SizedBox(
                                        width: 22.0,
                                        height: 22.0,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                          color: WahanaColors.maroon,
                                        ),
                                      ),
                                    ),
                                  )
                                else if (_hasMore)
                                  Center(
                                    child: TextButton(
                                      onPressed: () =>
                                          _loadReceivables(reset: false),
                                      child: const Text(
                                        'Muat lebih banyak',
                                        style: TextStyle(
                                          fontSize: 12.0,
                                          fontWeight: FontWeight.w700,
                                          color: WahanaColors.maroon,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(15.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20.0),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F2437), Color(0xFF2B314A)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26171923),
            blurRadius: 14.0,
            offset: Offset(0.0, 5.0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Total Sisa Piutang (Belum Lunas)',
            style: TextStyle(
              fontSize: 11.2,
              color: WahanaColors.cardDarkCaption,
            ),
          ),
          const SizedBox(height: 3.0),
          Text(
            _formatRupiah(_summary.totalOutstanding.round()),
            style: const TextStyle(
              fontSize: 22.0,
              fontWeight: FontWeight.w800,
              color: WahanaColors.white,
            ),
          ),
          const SizedBox(height: 12.0),
          Row(
            children: [
              Expanded(
                child: _buildKpiTile(
                  label: 'Outlet',
                  value: '${_summary.totalOutlets}',
                  color: WahanaColors.logoGreenBright,
                ),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: _buildKpiTile(
                  label: 'Faktur AR',
                  value: '${_summary.totalInvoices}',
                  color: WahanaColors.white,
                ),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: _buildKpiTile(
                  label: 'Jatuh Tempo',
                  value: '${_summary.overdueInvoices}',
                  color: _summary.overdueInvoices > 0
                      ? const Color(0xFFFDA4AF)
                      : WahanaColors.cardDarkCaption,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOutletReceivableCard(ReceivableOutletGroup outlet) {
    final bool hasOverdue = outlet.overdueCount > 0;
    return NeuBox(
      style: NeuStyle.raised,
      radius: 16.0,
      interactive: true,
      onTap: () => _showOutletInvoicesSheet(outlet),
      padding: const EdgeInsets.all(13.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      outlet.customerName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      [
                        outlet.customerCode,
                        if (outlet.tapName.isNotEmpty) outlet.tapName,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.8,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10.0),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatRupiah(outlet.totalOutstanding.round()),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.maroon,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    '${outlet.invoiceCount} Faktur',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8.0),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 5.0,
                  runSpacing: 4.0,
                  children: [
                    for (final cat in outlet.categories)
                      _buildTag(
                        cat,
                        bg: cat.contains('LA')
                            ? const Color(0xFFE0F2FE)
                            : cat.contains('Finpay')
                                ? const Color(0xFFF3E8FF)
                                : WahanaColors.skeleton,
                        fg: cat.contains('LA')
                            ? const Color(0xFF0369A1)
                            : cat.contains('Finpay')
                                ? const Color(0xFF7E22CE)
                                : WahanaColors.ink,
                      ),
                    if (hasOverdue)
                      _buildTag(
                        '${outlet.overdueCount} Jatuh Tempo',
                        bg: const Color(0xFFFEE2E2),
                        fg: const Color(0xFFB91C1C),
                      ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18.0,
                color: WahanaColors.textSecondary,
              ),
            ],
          ),
        ],
      ),
    );
  }

  ({Color bg, Color fg}) _categoryColors(String key) {
    if (key == 'DEPOSIT_LA') {
      return (bg: const Color(0xFFE0F2FE), fg: const Color(0xFF0369A1));
    }
    if (key == 'DEPOSIT_FINPAY') {
      return (bg: const Color(0xFFF3E8FF), fg: const Color(0xFF7E22CE));
    }
    return (bg: WahanaColors.skeleton, fg: WahanaColors.ink);
  }

  Widget _buildTag(String text, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6.0),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.8,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildKpiTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16.0,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 1.0),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.2,
              color: WahanaColors.cardDarkCaption,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPill(String key, String label) {
    final bool selected = _category == key;
    return GestureDetector(
      onTap: () {
        if (_category == key) return;
        HapticFeedback.selectionClick();
        setState(() => _category = key);
        _loadReceivables(reset: true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? WahanaColors.ink : WahanaColors.white,
          borderRadius: BorderRadius.circular(11.0),
          border: Border.all(
            color: selected ? WahanaColors.ink : const Color(0xFFDDE2EE),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.2,
            fontWeight: FontWeight.w700,
            color: selected ? WahanaColors.white : WahanaColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _buildManualSearchBar() {
    return NeuBox(
      style: NeuStyle.inset,
      radius: 15.0,
      padding: const EdgeInsets.fromLTRB(12.0, 3.0, 5.0, 3.0),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            size: 18.0,
            color: WahanaColors.textSecondary,
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _submitManualSearch(),
              style: const TextStyle(fontSize: 12.5, color: WahanaColors.ink),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 9.0),
                hintText: 'Cari outlet, kode, atau no. AR…',
                hintStyle: TextStyle(
                  fontSize: 11.8,
                  color: WahanaColors.textSecondary,
                ),
              ),
            ),
          ),
          if (_searchCtrl.text.isNotEmpty || _submittedQuery.isNotEmpty)
            GestureDetector(
              onTap: _clearSearch,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6.0),
                child: Icon(
                  Icons.close_rounded,
                  size: 17.0,
                  color: WahanaColors.textSecondary,
                ),
              ),
            ),
          GestureDetector(
            onTap: (_loading || _searchCooldown) ? null : _submitManualSearch,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 7.5,
              ),
              decoration: BoxDecoration(
                color: (_loading || _searchCooldown)
                    ? const Color(0xFFBFC6D6)
                    : WahanaColors.ink,
                borderRadius: BorderRadius.circular(11.0),
              ),
              child: const Text(
                'Cari',
                style: TextStyle(
                  fontSize: 11.2,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSheetLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12.0,
        fontWeight: FontWeight.w700,
        color: WahanaColors.ink,
      ),
    );
  }

  Widget _buildChoiceChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? WahanaColors.logoGreenDark : WahanaColors.white,
          borderRadius: BorderRadius.circular(10.0),
          border: Border.all(
            color:
                selected ? WahanaColors.logoGreenDark : const Color(0xFFDDE2EE),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.2,
            fontWeight: FontWeight.w600,
            color: selected ? WahanaColors.white : WahanaColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _buildScopeInfoRow(String role, String desc, {required bool isCurrent}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8.0),
      padding: const EdgeInsets.all(11.0),
      decoration: BoxDecoration(
        color: isCurrent ? WahanaColors.logoGreenSoft : WahanaColors.white,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(
          color: isCurrent
              ? WahanaColors.logoGreen.withValues(alpha: 0.6)
              : const Color(0xFFE2E6F0),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
            decoration: BoxDecoration(
              color: isCurrent
                  ? WahanaColors.logoGreenDark
                  : WahanaColors.skeleton,
              borderRadius: BorderRadius.circular(8.0),
            ),
            child: Text(
              role,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: isCurrent ? WahanaColors.white : WahanaColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 10.0),
          Expanded(
            child: Text(
              desc,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: WahanaColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 42.0, horizontal: 20.0),
      child: Column(
        children: [
          Icon(
            Icons.verified_outlined,
            size: 44.0,
            color: WahanaColors.logoGreen,
          ),
          SizedBox(height: 10.0),
          Text(
            'Tidak ada piutang belum lunas pada filter ini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: WahanaColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String msg) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 42.0,
              color: WahanaColors.maroon,
            ),
            const SizedBox(height: 10.0),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.8, color: WahanaColors.ink),
            ),
            const SizedBox(height: 14.0),
            ElevatedButton(
              onPressed: _initScreen,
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
    );
  }

  String _formatRupiah(int amount) {
    final String s = amount.abs().toString();
    final StringBuffer buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final int rev = s.length - i;
      buf.write(s[i]);
      if (rev > 1 && rev % 3 == 1) buf.write('.');
    }
    return amount < 0 ? '-Rp ${buf.toString()}' : 'Rp ${buf.toString()}';
  }
}
