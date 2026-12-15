import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/stock_balance_models.dart';
import '../models/stock_mutation_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/neu_box.dart';
import '../widgets/so_cart_fx.dart';
import 'login_screen.dart';

class StockBalanceScreen extends StatefulWidget {
  const StockBalanceScreen({super.key});

  @override
  State<StockBalanceScreen> createState() => _StockBalanceScreenState();
}

class _StockBalanceScreenState extends State<StockBalanceScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _initializing = true;
  bool _loading = false;
  bool _loadingMore = false;
  bool _searchCooldown = false;
  String? _errorMessage;

  StockMutationFiltersResponse _filters = const StockMutationFiltersResponse();
  StockBalanceSummary _summary = const StockBalanceSummary();
  List<StockBalanceProductTypeTab> _productTypes = const [];
  int _warehouseCount = 0;

  final List<StockBalanceItem> _items = [];
  int _currentPage = 1;
  bool _hasMore = false;

  // Filter states
  bool _includeZero = false;
  String _selectedType = 'ALL'; // ALL | EXPIRED | <type_key>
  String _submittedQuery = '';

  // Role-scoped filter states (SPV / BM / GM)
  int? _selectedTapId;
  String _selectedWarehouseType = 'ALL'; // ALL | MAIN | INVENTORY | SALES
  int? _selectedSpvId;
  int? _selectedSalesId;
  int? _selectedWarehouseId;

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
      _loadBalances(reset: false);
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
      await _loadBalances(reset: true);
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
        _errorMessage = 'Gagal memuat filter stok: $e';
      });
    }
  }

  Future<void> _loadBalances({required bool reset}) async {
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
      final res = await ApiClient.fetchStockBalances(
        token: token,
        includeZero: _includeZero,
        type: _selectedType,
        tapId: _selectedTapId,
        warehouseType: _selectedWarehouseType,
        spvId: _selectedSpvId,
        salesId: _selectedSalesId,
        warehouseId: _selectedWarehouseId,
        query: _submittedQuery,
        page: nextPage,
        perPage: 25,
      );
      if (!mounted) return;

      setState(() {
        _summary = res.summary;
        _productTypes = res.productTypes;
        _warehouseCount = res.warehouseCount;
        if (reset) {
          _items
            ..clear()
            ..addAll(res.items);
        } else {
          _items.addAll(res.items);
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
        _errorMessage = 'Gagal memuat data stok: $e';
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
    await _loadBalances(reset: true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) setState(() => _searchCooldown = false);
  }

  void _clearSearch() {
    _searchCtrl.clear();
    if (_submittedQuery.isEmpty) return;
    setState(() => _submittedQuery = '');
    _loadBalances(reset: true);
  }

  String get _activeScopeFilterSummary {
    final parts = <String>[];
    if (_selectedTapId != null) {
      final t = _filters.taps.where((e) => e.id == _selectedTapId).firstOrNull;
      if (t != null) parts.add('TAP ${t.name}');
    }
    if (_selectedWarehouseId != null) {
      final w = _filters.nonSalesWarehouses
          .where((e) => e.id == _selectedWarehouseId)
          .firstOrNull;
      if (w != null) parts.add(w.name);
    } else if (_selectedWarehouseType != 'ALL') {
      parts.add('Gudang $_selectedWarehouseType');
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
      if (_filters.salesLevel == 'SPV') {
        return 'Gudang MAIN, INVENTORY & Tim Sales (1 TAP)';
      }
      return _filters.scopeLabel.isNotEmpty
          ? _filters.scopeLabel
          : 'Semua Gudang Sesuai Akses';
    }
    return parts.join(' • ');
  }

  bool get _hasActiveRoleFilter =>
      _selectedTapId != null ||
      _selectedWarehouseType != 'ALL' ||
      _selectedSpvId != null ||
      _selectedSalesId != null ||
      _selectedWarehouseId != null;

  void _openScopeFilterSheet() {
    HapticFeedback.selectionClick();
    final level = _filters.salesLevel;

    int? draftTapId = _selectedTapId;
    String draftWhType = _selectedWarehouseType;
    int? draftSpvId = _selectedSpvId;
    int? draftSalesId = _selectedSalesId;
    int? draftWhId = _selectedWarehouseId;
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

            final filteredNonSalesWh = _filters.nonSalesWarehouses.where((w) {
              if (draftTapId != null && w.tapId != draftTapId) return false;
              if (draftWhType == 'MAIN' && w.type != 'MAIN') return false;
              if (draftWhType == 'INVENTORY' && w.type != 'INVENTORY') {
                return false;
              }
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
                  maxHeight: MediaQuery.of(ctx).size.height * 0.82,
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
                              'Filter Gudang & Sales',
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
                                draftWhType = 'ALL';
                                draftSpvId = null;
                                draftSalesId = null;
                                draftWhId = null;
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
                                      draftWhId = null;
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
                                        draftWhId = null;
                                      }),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14.0),
                            ],
                            if (level == 'SPV' ||
                                level == 'BM' ||
                                level == 'GM') ...[
                              _buildSheetLabel('Jenis Gudang'),
                              const SizedBox(height: 6.0),
                              Wrap(
                                spacing: 7.0,
                                runSpacing: 7.0,
                                children: [
                                  for (final entry in const [
                                    ('ALL', 'Semua'),
                                    ('MAIN', 'Gudang MAIN'),
                                    ('INVENTORY', 'Gudang INVENTORY'),
                                    ('SALES', 'Gudang SALES'),
                                  ])
                                    _buildChoiceChip(
                                      label: entry.$2,
                                      selected: draftWhType == entry.$1,
                                      onTap: () => setSheetState(() {
                                        draftWhType = entry.$1;
                                        draftWhId = null;
                                        if (draftWhType == 'MAIN' ||
                                            draftWhType == 'INVENTORY') {
                                          draftSpvId = null;
                                          draftSalesId = null;
                                        }
                                      }),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14.0),
                            ],
                            if ((level == 'SPV' ||
                                    level == 'BM' ||
                                    level == 'GM') &&
                                (draftWhType == 'MAIN' ||
                                    draftWhType == 'INVENTORY') &&
                                filteredNonSalesWh.isNotEmpty) ...[
                              _buildSheetLabel('Pilih Gudang $draftWhType'),
                              const SizedBox(height: 6.0),
                              Wrap(
                                spacing: 7.0,
                                runSpacing: 7.0,
                                children: [
                                  _buildChoiceChip(
                                    label: 'Semua $draftWhType',
                                    selected: draftWhId == null,
                                    onTap: () =>
                                        setSheetState(() => draftWhId = null),
                                  ),
                                  for (final w in filteredNonSalesWh)
                                    _buildChoiceChip(
                                      label: w.name,
                                      selected: draftWhId == w.id,
                                      onTap: () =>
                                          setSheetState(() => draftWhId = w.id),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14.0),
                            ],
                            if ((level == 'BM' || level == 'GM') &&
                                (draftWhType == 'ALL' ||
                                    draftWhType == 'SALES') &&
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
                                        draftWhId = null;
                                      }),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14.0),
                            ],
                            if (draftWhType == 'ALL' ||
                                draftWhType == 'SALES') ...[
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
                                    onTap: () => setSheetState(
                                        () => draftSalesId = null),
                                  ),
                                  for (final s in filteredSales)
                                    _buildChoiceChip(
                                      label: s.name,
                                      selected: draftSalesId == s.id,
                                      onTap: () => setSheetState(() {
                                        draftSalesId = s.id;
                                        draftWhId = null;
                                      }),
                                    ),
                                ],
                              ),
                            ],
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
                            _selectedWarehouseType = draftWhType;
                            _selectedSpvId = draftSpvId;
                            _selectedSalesId = draftSalesId;
                            _selectedWarehouseId = draftWhId;
                            _selectedType = 'ALL';
                          });
                          Navigator.of(sheetCtx).pop();
                          _loadBalances(reset: true);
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
                  'Cakupan Stok per Jabatan',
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
                  'Melihat stok produk di gudang sales pribadi.',
                  isCurrent: level == 'SALES',
                ),
                _buildScopeInfoRow(
                  'SPV',
                  'Melihat stok Gudang MAIN, INVENTORY & tim sales binaan (1 TAP).',
                  isCurrent: level == 'SPV',
                ),
                _buildScopeInfoRow(
                  'BM',
                  'Melihat stok Gudang MAIN, INVENTORY & seluruh sales (bisa filter per SPV) dalam 1 TAP.',
                  isCurrent: level == 'BM',
                ),
                _buildScopeInfoRow(
                  'GM',
                  'Melihat stok Gudang MAIN, INVENTORY & seluruh sales lintas TAP dalam 1 Cluster.',
                  isCurrent: level == 'GM',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showItemBreakdownSheet(StockBalanceItem item) {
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
              maxHeight: MediaQuery.of(ctx).size.height * 0.72,
            ),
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
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.productName,
                            style: const TextStyle(
                              fontSize: 15.0,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2.0),
                          Text(
                            '${item.sku} • ${item.typeLabel}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8.0),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatNum(item.availableQty),
                          style: TextStyle(
                            fontSize: 20.0,
                            fontWeight: FontWeight.w800,
                            color: item.isExpired
                                ? const Color(0xFF6B7280)
                                : item.availableQty <= 0
                                    ? WahanaColors.maroon
                                    : WahanaColors.logoGreenDark,
                          ),
                        ),
                        Text(
                          item.uom,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (item.expiredDate != null &&
                    item.expiredDate!.isNotEmpty) ...[
                  const SizedBox(height: 8.0),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9.0,
                      vertical: 4.0,
                    ),
                    decoration: BoxDecoration(
                      color: item.isExpired
                          ? const Color(0xFFFEE2E2)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Text(
                      item.isExpired
                          ? 'EXPIRED: ${item.expiredDate}'
                          : 'Berlaku s/d ${item.expiredDate}',
                      style: TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w700,
                        color: item.isExpired
                            ? const Color(0xFFB91C1C)
                            : WahanaColors.ink,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12.0),
                Text(
                  'Sebaran Stok (${item.warehouses.length} Gudang)',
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
                        for (final wh in item.warehouses)
                          Container(
                            margin: const EdgeInsets.only(bottom: 7.0),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12.0,
                              vertical: 10.0,
                            ),
                            decoration: BoxDecoration(
                              color: WahanaColors.white,
                              borderRadius: BorderRadius.circular(13.0),
                              border:
                                  Border.all(color: const Color(0xFFE2E6F0)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        wh.warehouseName,
                                        style: const TextStyle(
                                          fontSize: 12.2,
                                          fontWeight: FontWeight.w700,
                                          color: WahanaColors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 1.5),
                                      Text(
                                        [
                                          wh.warehouseType,
                                          if (wh.tapName.isNotEmpty) wh.tapName,
                                        ].join(' • '),
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: WahanaColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${_formatNum(wh.availableQty)} ${item.uom}',
                                  style: TextStyle(
                                    fontSize: 13.0,
                                    fontWeight: FontWeight.w800,
                                    color: wh.availableQty > 0
                                        ? WahanaColors.logoGreenDark
                                        : WahanaColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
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

  @override
  Widget build(BuildContext context) {
    final bool isSales = _filters.salesLevel == 'SALES';
    final String subtitle = isSales
        ? (_filters.ownWarehouseName.isNotEmpty
            ? _filters.ownWarehouseName
            : 'Gudang Sales Pribadi')
        : _activeScopeFilterSummary;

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
                          'Stok Gudang',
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
                  : _errorMessage != null && _items.isEmpty
                      ? _buildErrorState(_errorMessage!)
                      : RefreshIndicator(
                          color: WahanaColors.maroon,
                          onRefresh: () => _loadBalances(reset: true),
                          child: ListView(
                            controller: _scrollCtrl,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding:
                                const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 24.0),
                            children: [
                              // 1. Kartu Summary Ringkas
                              _buildSummaryCard(),
                              const SizedBox(height: 10.0),

                              // 2. Bar Filter Wilayah / Tim (Khusus SPV / BM / GM)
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
                                            _activeScopeFilterSummary,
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

                              // 3. Tab Tipe Produk + Expired
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _buildTypeTab(
                                      'ALL',
                                      'Semua (${_summary.totalSku})',
                                    ),
                                    for (final t in _productTypes) ...[
                                      const SizedBox(width: 7.0),
                                      _buildTypeTab(
                                        t.key,
                                        '${t.label} (${t.count})',
                                      ),
                                    ],
                                    if (_summary.expiredCount > 0) ...[
                                      const SizedBox(width: 7.0),
                                      _buildTypeTab(
                                        'EXPIRED',
                                        'Expired (${_summary.expiredCount})',
                                        isDanger: true,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8.0),

                              // 4. Search Manual + Checkbox Tampilkan Stok 0
                              _buildManualSearchBar(),
                              const SizedBox(height: 6.0),
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(
                                          () => _includeZero = !_includeZero);
                                      _loadBalances(reset: true);
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10.0,
                                        vertical: 5.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _includeZero
                                            ? WahanaColors.logoGreenSoft
                                            : WahanaColors.white,
                                        borderRadius:
                                            BorderRadius.circular(10.0),
                                        border: Border.all(
                                          color: _includeZero
                                              ? WahanaColors.logoGreen
                                              : const Color(0xFFDDE2EE),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _includeZero
                                                ? Icons.check_box_rounded
                                                : Icons
                                                    .check_box_outline_blank_rounded,
                                            size: 16.5,
                                            color: _includeZero
                                                ? WahanaColors.logoGreenDark
                                                : WahanaColors.textSecondary,
                                          ),
                                          const SizedBox(width: 6.0),
                                          Text(
                                            'Tampilkan stok 0',
                                            style: TextStyle(
                                              fontSize: 11.2,
                                              fontWeight: FontWeight.w600,
                                              color: _includeZero
                                                  ? WahanaColors.logoGreenDark
                                                  : WahanaColors.ink,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (_warehouseCount > 1)
                                    Text(
                                      '$_warehouseCount gudang',
                                      style: const TextStyle(
                                        fontSize: 11.0,
                                        fontWeight: FontWeight.w600,
                                        color: WahanaColors.textSecondary,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10.0),

                              // 5. List Produk Stok
                              if (_loading)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 30.0),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      color: WahanaColors.maroon,
                                    ),
                                  ),
                                )
                              else if (_items.isEmpty)
                                _buildEmptyState()
                              else ...[
                                for (final item in _items) ...[
                                  _buildStockItemCard(item),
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
                                          _loadBalances(reset: false),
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
    final int alertCount = _summary.lowStockCount + _summary.expiredCount;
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
      child: Row(
        children: [
          Expanded(
            child: _buildKpiTile(
              label: 'Total Qty',
              value: _formatNum(_summary.totalQty),
              color: WahanaColors.logoGreenBright,
            ),
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: _buildKpiTile(
              label: 'Total SKU',
              value: _formatNum(_summary.totalSku),
              color: WahanaColors.white,
            ),
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: _buildKpiTile(
              label: 'Menipis / Exp',
              value: _formatNum(alertCount),
              color: alertCount > 0
                  ? const Color(0xFFFBBF24)
                  : WahanaColors.cardDarkCaption,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStockItemCard(StockBalanceItem item) {
    final bool isZero = item.availableQty <= 0;
    final Color qtyColor = item.isExpired
        ? const Color(0xFF6B7280)
        : isZero
            ? WahanaColors.maroon
            : item.isLowStock
                ? const Color(0xFFD97706)
                : WahanaColors.logoGreenDark;

    return Opacity(
      opacity: (item.isExpired || isZero) ? 0.78 : 1.0,
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 16.0,
        interactive: true,
        onTap: () => _showItemBreakdownSheet(item),
        padding: const EdgeInsets.all(12.5),
        child: Row(
          children: [
            SoProductTileBadge(
              typeKey: item.typeKey,
              size: 46.0,
              isExpired: item.isExpired,
            ),
            const SizedBox(width: 11.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3.0),
                  Wrap(
                    spacing: 5.0,
                    runSpacing: 3.0,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildTag(
                        item.typeLabel,
                        bg: WahanaColors.skeleton,
                        fg: WahanaColors.ink,
                      ),
                      if (item.isExpired)
                        _buildTag(
                          'EXPIRED',
                          bg: const Color(0xFFFEE2E2),
                          fg: const Color(0xFFB91C1C),
                        )
                      else if (isZero)
                        _buildTag(
                          'HABIS',
                          bg: const Color(0xFFFDF2F4),
                          fg: WahanaColors.maroon,
                        )
                      else if (item.isLowStock)
                        _buildTag(
                          'MENIPIS',
                          bg: const Color(0xFFFEF3C7),
                          fg: const Color(0xFFB45309),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2.5),
                  Text(
                    [
                      item.sku,
                      if (item.warehouses.length > 1)
                        '${item.warehouses.length} gudang'
                      else if (item.warehouses.length == 1 &&
                          _filters.salesLevel != 'SALES')
                        item.warehouses.first.warehouseName,
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8.0),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatNum(item.availableQty),
                  style: TextStyle(
                    fontSize: 17.0,
                    fontWeight: FontWeight.w800,
                    color: qtyColor,
                  ),
                ),
                Text(
                  item.uom,
                  style: const TextStyle(
                    fontSize: 10.2,
                    fontWeight: FontWeight.w600,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String text, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5.5),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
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
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 1.0),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.2,
              color: WahanaColors.cardDarkCaption,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeTab(String key, String label, {bool isDanger = false}) {
    final bool selected = _selectedType == key;
    final Color activeBg = isDanger ? WahanaColors.maroon : WahanaColors.ink;
    return GestureDetector(
      onTap: () {
        if (_selectedType == key) return;
        HapticFeedback.selectionClick();
        setState(() => _selectedType = key);
        _loadBalances(reset: true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11.5, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? activeBg : WahanaColors.white,
          borderRadius: BorderRadius.circular(11.0),
          border: Border.all(
            color: selected
                ? activeBg
                : isDanger
                    ? WahanaColors.maroon.withValues(alpha: 0.35)
                    : const Color(0xFFDDE2EE),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.2,
            fontWeight: FontWeight.w700,
            color: selected
                ? WahanaColors.white
                : isDanger
                    ? WahanaColors.maroon
                    : WahanaColors.ink,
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
                hintText: 'Cari nama produk atau SKU…',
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
            Icons.inventory_2_outlined,
            size: 44.0,
            color: Color(0xFFB7C0D1),
          ),
          SizedBox(height: 10.0),
          Text(
            'Tidak ada item stok yang sesuai dengan filter saat ini.',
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

  String _formatNum(int n) {
    final String s = n.abs().toString();
    final StringBuffer buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final int rev = s.length - i;
      buf.write(s[i]);
      if (rev > 1 && rev % 3 == 1) buf.write('.');
    }
    return n < 0 ? '-${buf.toString()}' : buf.toString();
  }
}
