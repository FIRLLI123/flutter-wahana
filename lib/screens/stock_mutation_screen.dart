import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/stock_mutation_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/neu_box.dart';
import 'login_screen.dart';

class StockMutationScreen extends StatefulWidget {
  const StockMutationScreen({super.key});

  @override
  State<StockMutationScreen> createState() => _StockMutationScreenState();
}

class _StockMutationScreenState extends State<StockMutationScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _initializing = true;
  bool _loading = false;
  bool _loadingMore = false;
  bool _searchCooldown = false;
  String? _errorMessage;

  StockMutationFiltersResponse _filters = const StockMutationFiltersResponse();
  StockMutationSummary _summary = const StockMutationSummary();
  String _dateFrom = '';
  String _dateTo = '';

  final List<StockMutationItem> _items = [];
  int _currentPage = 1;
  bool _hasMore = false;

  // Filter states
  String _range = '7D'; // TODAY | 7D | 30D | CUSTOM
  String? _customStart;
  String? _customEnd;
  String _mutationType = 'ALL'; // ALL | IN | OUT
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
      _loadMutations(reset: false);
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
      await _loadMutations(reset: true);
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
        _errorMessage = 'Gagal memuat filter mutasi stok: $e';
      });
    }
  }

  Future<void> _loadMutations({required bool reset}) async {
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
      final res = await ApiClient.fetchStockMutations(
        token: token,
        range: _range,
        startDate: _range == 'CUSTOM' ? _customStart : null,
        endDate: _range == 'CUSTOM' ? _customEnd : null,
        mutationType: _mutationType,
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
        _dateFrom = res.dateFrom;
        _dateTo = res.dateTo;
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
        _errorMessage = 'Gagal memuat mutasi stok: $e';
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
    await _loadMutations(reset: true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) setState(() => _searchCooldown = false);
  }

  void _clearSearch() {
    _searchCtrl.clear();
    if (_submittedQuery.isEmpty) return;
    setState(() => _submittedQuery = '');
    _loadMutations(reset: true);
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final initialStart = _customStart != null
        ? DateTime.tryParse(_customStart!) ??
            now.subtract(const Duration(days: 6))
        : now.subtract(const Duration(days: 6));
    final initialEnd = _customEnd != null
        ? DateTime.tryParse(_customEnd!) ?? now
        : now;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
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

    if (picked == null || !mounted) return;
    setState(() {
      _range = 'CUSTOM';
      _customStart = _fmtYmd(picked.start);
      _customEnd = _fmtYmd(picked.end);
    });
    _loadMutations(reset: true);
  }

  String _fmtYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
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
                            // 1. Filter TAP (Khusus GM)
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

                            // 2. Jenis Gudang (BM & GM)
                            if (level == 'BM' || level == 'GM') ...[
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

                            // 3. Pilih Gudang MAIN / INVENTORY spesifik (BM & GM)
                            if ((level == 'BM' || level == 'GM') &&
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

                            // 4. Filter SPV (BM & GM, saat ALL atau SALES)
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

                            // 5. Pilih Sales (SPV, BM, GM)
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
                          });
                          Navigator.of(sheetCtx).pop();
                          _loadMutations(reset: true);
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
                  'Cakupan Mutasi Stok per Jabatan',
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
                  'Melihat mutasi keluar-masuk gudang sales pribadi.',
                  isCurrent: level == 'SALES',
                ),
                _buildScopeInfoRow(
                  'SPV',
                  'Memantau & memilih mutasi gudang tim sales binaan (1 TAP).',
                  isCurrent: level == 'SPV',
                ),
                _buildScopeInfoRow(
                  'BM',
                  'Memantau mutasi Gudang MAIN, INVENTORY & seluruh sales (bisa filter per SPV) dalam 1 TAP.',
                  isCurrent: level == 'BM',
                ),
                _buildScopeInfoRow(
                  'GM',
                  'Memantau mutasi Gudang MAIN, INVENTORY & seluruh sales lintas TAP dalam 1 Cluster.',
                  isCurrent: level == 'GM',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMutationDetailSheet(StockMutationItem item) {
    HapticFeedback.selectionClick();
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
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9.0,
                        vertical: 4.0,
                      ),
                      decoration: BoxDecoration(
                        color: item.isIn
                            ? WahanaColors.logoGreenSoft
                            : const Color(0xFFFDF2F4),
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      child: Text(
                        item.isIn ? 'STOK MASUK (IN)' : 'STOK KELUAR (OUT)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: item.isIn
                              ? WahanaColors.logoGreenDark
                              : WahanaColors.maroon,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${item.isIn ? '+' : '-'}${item.quantity} ${item.uom}',
                      style: TextStyle(
                        fontSize: 17.0,
                        fontWeight: FontWeight.w800,
                        color: item.isIn
                            ? WahanaColors.logoGreenDark
                            : WahanaColors.maroon,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10.0),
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
                  'SKU: ${item.productSku}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WahanaColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12.0),
                Container(
                  padding: const EdgeInsets.all(12.0),
                  decoration: BoxDecoration(
                    color: WahanaColors.white,
                    borderRadius: BorderRadius.circular(14.0),
                    border: Border.all(color: const Color(0xFFE2E6F0)),
                  ),
                  child: Column(
                    children: [
                      _buildDetailKV('No. Dokumen',
                          '${item.docNumber} (${item.docType})'),
                      _buildDetailKV(
                        'Tanggal & Jam',
                        item.time.isNotEmpty
                            ? '${item.date} • ${item.time}'
                            : item.date,
                      ),
                      _buildDetailKV(
                        'Gudang',
                        '${item.warehouseName} (${item.warehouseType})',
                      ),
                      if (item.tapName.isNotEmpty)
                        _buildDetailKV('TAP', item.tapName),
                      _buildDetailKV(
                        'Saldo Akhir',
                        '${item.balanceAfter} ${item.uom}',
                        boldValue: true,
                      ),
                      if (item.notes.isNotEmpty)
                        _buildDetailKV('Catatan', item.notes),
                    ],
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
                          'Mutasi Stok',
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
                          onRefresh: () => _loadMutations(reset: true),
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

                              // 3. Chip Rentang Tanggal
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _buildRangeChip('TODAY', 'Hari Ini'),
                                    const SizedBox(width: 7.0),
                                    _buildRangeChip('7D', '7 Hari'),
                                    const SizedBox(width: 7.0),
                                    _buildRangeChip('30D', '30 Hari'),
                                    const SizedBox(width: 7.0),
                                    _buildCustomRangeChip(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8.0),

                              // 4. Filter Arah Mutasi (Semua | Masuk | Keluar)
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildDirectionPill('ALL', 'Semua'),
                                  ),
                                  const SizedBox(width: 7.0),
                                  Expanded(
                                    child:
                                        _buildDirectionPill('IN', 'Masuk (IN)'),
                                  ),
                                  const SizedBox(width: 7.0),
                                  Expanded(
                                    child: _buildDirectionPill(
                                        'OUT', 'Keluar (OUT)'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 9.0),

                              // 5. Search Manual Anti-Spam
                              _buildManualSearchBar(),
                              const SizedBox(height: 10.0),

                              // 6. List Mutasi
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
                                  _buildMutationCard(
                                    item,
                                    showWarehouseTag: !isSales,
                                  ),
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
                                          _loadMutations(reset: false),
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
    final periodText = (_dateFrom.isNotEmpty && _dateTo.isNotEmpty)
        ? (_dateFrom == _dateTo ? _dateFrom : '$_dateFrom s/d $_dateTo')
        : 'Periode Aktif';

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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 3.5),
            decoration: BoxDecoration(
              color: WahanaColors.logoGreen.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(9.0),
              border: Border.all(
                color: WahanaColors.logoGreenBright.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              periodText,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: WahanaColors.logoGreenBright,
              ),
            ),
          ),
          const SizedBox(height: 11.0),
          Row(
            children: [
              Expanded(
                child: _buildKpiTile(
                  label: 'Masuk',
                  value: '+${_formatNum(_summary.totalIn)}',
                  color: WahanaColors.logoGreenBright,
                ),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: _buildKpiTile(
                  label: 'Keluar',
                  value: '-${_formatNum(_summary.totalOut)}',
                  color: const Color(0xFFFDA4AF),
                ),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: _buildKpiTile(
                  label: 'Mutasi',
                  value: _formatNum(_summary.totalRows),
                  color: WahanaColors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMutationCard(
    StockMutationItem item, {
    required bool showWarehouseTag,
  }) {
    final bool isIn = item.isIn;
    final Color accent =
        isIn ? WahanaColors.logoGreenDark : WahanaColors.maroon;
    final Color softBg =
        isIn ? WahanaColors.logoGreenSoft : const Color(0xFFFDF2F4);

    return NeuBox(
      style: NeuStyle.raised,
      radius: 16.0,
      interactive: true,
      onTap: () => _showMutationDetailSheet(item),
      padding: const EdgeInsets.all(12.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Ikon Arah Mutasi
          Container(
            width: 38.0,
            height: 38.0,
            decoration: BoxDecoration(
              color: softBg,
              borderRadius: BorderRadius.circular(12.0),
            ),
            alignment: Alignment.center,
            child: Icon(
              isIn
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              size: 19.0,
              color: accent,
            ),
          ),
          const SizedBox(width: 11.0),

          // Informasi Produk & Dokumen
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  maxLines: 1,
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
                    if (item.docType.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5.5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: WahanaColors.skeleton,
                          borderRadius: BorderRadius.circular(5.0),
                        ),
                        child: Text(
                          item.docType,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: WahanaColors.ink,
                          ),
                        ),
                      ),
                    Text(
                      item.docNumber.isNotEmpty ? item.docNumber : item.productSku,
                      style: const TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3.0),
                Text(
                  [
                    item.time.isNotEmpty ? '${item.date} • ${item.time}' : item.date,
                    if (showWarehouseTag) item.warehouseName,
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

          // Qty & Saldo Akhir
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isIn ? '+' : '-'}${_formatNum(item.quantity)}',
                style: TextStyle(
                  fontSize: 15.0,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
              const SizedBox(height: 2.0),
              Text(
                'Saldo ${_formatNum(item.balanceAfter)}',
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

  Widget _buildRangeChip(String key, String label) {
    final bool selected = _range == key;
    return GestureDetector(
      onTap: () {
        if (_range == key) return;
        HapticFeedback.selectionClick();
        setState(() => _range = key);
        _loadMutations(reset: true);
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

  Widget _buildCustomRangeChip() {
    final bool selected = _range == 'CUSTOM';
    return GestureDetector(
      onTap: _pickCustomDateRange,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? WahanaColors.ink : WahanaColors.white,
          borderRadius: BorderRadius.circular(11.0),
          border: Border.all(
            color: selected ? WahanaColors.ink : const Color(0xFFDDE2EE),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.date_range_rounded,
              size: 13.5,
              color: selected ? WahanaColors.white : WahanaColors.ink,
            ),
            const SizedBox(width: 5.0),
            Text(
              'Pilih Tanggal',
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w700,
                color: selected ? WahanaColors.white : WahanaColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDirectionPill(String key, String label) {
    final bool selected = _mutationType == key;
    final Color activeColor = key == 'IN'
        ? WahanaColors.logoGreenDark
        : key == 'OUT'
            ? WahanaColors.maroon
            : WahanaColors.ink;

    return GestureDetector(
      onTap: () {
        if (_mutationType == key) return;
        HapticFeedback.selectionClick();
        setState(() => _mutationType = key);
        _loadMutations(reset: true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        decoration: BoxDecoration(
          color: selected ? activeColor : WahanaColors.white,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(
            color: selected ? activeColor : const Color(0xFFDDE2EE),
          ),
        ),
        alignment: Alignment.center,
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
                hintText: 'Cari produk, SKU, no. dokumen…',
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

  Widget _buildDetailKV(String label, String value, {bool boldValue = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105.0,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: WahanaColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11.8,
                fontWeight: boldValue ? FontWeight.w800 : FontWeight.w600,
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
            Icons.swap_vert_circle_outlined,
            size: 44.0,
            color: Color(0xFFB7C0D1),
          ),
          SizedBox(height: 10.0),
          Text(
            'Belum ada mutasi stok pada periode dan filter ini.',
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
