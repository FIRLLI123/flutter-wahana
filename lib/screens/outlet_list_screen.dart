import 'dart:async';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/neu_box.dart';
import '../widgets/skeleton_view.dart';
import '../widgets/slime_refresh_view.dart';
import 'create_outlet_request_screen.dart';
import 'customer_dashboard_screen.dart';
import 'login_screen.dart';
import 'my_outlet_requests_screen.dart';

/// Halaman Daftar Outlet berpaginasi (infinite scroll) dengan scope per level jabatan:
/// - SALES : outlet pada PJP sales tersebut (bisa filter Semua PJP / PJP Hari Ini)
/// - SPV   : seluruh outlet aktif dalam 1 TAP
/// - BM    : seluruh outlet aktif dalam 1 TAP
/// - GM    : seluruh outlet aktif dalam 1 Cluster
///
/// Pencarian menggunakan tombol Cari / Enter dengan proteksi anti-spam:
/// 1. Tombol terkunci (disabled + spinner) selama request berlangsung
/// 2. Abaikan klik ulang jika kata kunci belum berubah dari pencarian terakhir
/// 3. Cooldown 1 detik setelah pencarian selesai
class OutletListScreen extends StatefulWidget {
  const OutletListScreen({super.key});

  @override
  State<OutletListScreen> createState() => _OutletListScreenState();
}

class _OutletListScreenState extends State<OutletListScreen> {
  static const int _perPage = 20;

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  List<OutletListItem> _items = <OutletListItem>[];
  int _currentPage = 1;
  int _total = 0;
  bool _hasMore = false;

  String _salesLevel = 'SALES';
  String _scopeLabel = 'Daftar Outlet';
  String _scopeSummary = '';
  List<OutletScopeRule> _scopeRules = const <OutletScopeRule>[];
  bool _canTransact = true;
  String _todayDay = '';

  String _pjpFilter = 'ALL'; // 'ALL' | 'TODAY' (khusus SALES)
  String _lastSubmittedKeyword = '';

  bool _loadingInitial = true;
  bool _loadingMore = false;
  bool _searching = false;
  bool _searchCooldown = false;
  String? _errorMsg;

  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadPage(page: 1, reset: true);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_loadingInitial || _loadingMore || !_hasMore) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 220.0) {
      _loadPage(page: _currentPage + 1, reset: false);
    }
  }

  void _startSearchCooldown() {
    _cooldownTimer?.cancel();
    if (!mounted) return;
    setState(() => _searchCooldown = true);
    _cooldownTimer = Timer(const Duration(milliseconds: 1000), () {
      if (mounted) {
        setState(() => _searchCooldown = false);
      }
    });
  }

  Future<void> _onSearchSubmitted({bool forceReset = false}) async {
    if (_loadingInitial || _searching) return;
    if (!forceReset && _searchCooldown) return;

    final String keyword = _searchController.text.trim();
    if (!forceReset && keyword == _lastSubmittedKeyword) {
      // Kata kunci belum berubah -> hindari hit server berulang
      _searchFocus.unfocus();
      return;
    }

    _searchFocus.unfocus();
    setState(() {
      _searching = true;
      _lastSubmittedKeyword = keyword;
    });

    await _loadPage(page: 1, reset: true, fromSearch: true);

    if (mounted) {
      setState(() => _searching = false);
      _startSearchCooldown();
    }
  }

  Future<void> _onClearSearch() async {
    _searchController.clear();
    if (_lastSubmittedKeyword.isEmpty) {
      setState(() {});
      return;
    }
    await _onSearchSubmitted(forceReset: true);
  }

  Future<void> _onPjpFilterChanged(String newFilter) async {
    if (_pjpFilter == newFilter || _loadingInitial || _searching) return;
    setState(() => _pjpFilter = newFilter);
    await _loadPage(page: 1, reset: true);
  }

  Future<bool> _loadPage({
    required int page,
    required bool reset,
    bool fromSearch = false,
  }) async {
    if (reset) {
      setState(() {
        if (!fromSearch) _loadingInitial = true;
        _errorMsg = null;
      });
    } else {
      if (_loadingMore) return false;
      setState(() => _loadingMore = true);
    }

    final String? token = await SessionManager.getToken();
    if (!mounted) return false;
    if (token == null) {
      _navigateToLogin();
      return false;
    }

    try {
      final res = await ApiClient.fetchOutletList(
        token: token,
        page: page,
        perPage: _perPage,
        search: _lastSubmittedKeyword,
        pjpFilter: _pjpFilter,
      );
      if (!mounted) return false;

      setState(() {
        if (reset) {
          _items = List<OutletListItem>.from(res.items);
        } else {
          final existingIds = _items.map((e) => e.id).toSet();
          for (final it in res.items) {
            if (!existingIds.contains(it.id)) {
              _items.add(it);
            }
          }
        }
        _currentPage = res.currentPage;
        _total = res.total;
        _hasMore = res.hasMore;
        _salesLevel = res.salesLevel;
        _scopeLabel = res.scopeLabel;
        _scopeSummary = res.scopeSummary;
        _scopeRules = res.scopeRules;
        _canTransact = res.canTransact;
        _todayDay = res.todayDay;
        _loadingInitial = false;
        _loadingMore = false;
        _errorMsg = null;
      });
      return true;
    } on ApiFailure catch (err) {
      if (!mounted) return false;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return false;
        _navigateToLogin();
        return false;
      }
      setState(() {
        _loadingInitial = false;
        _loadingMore = false;
        if (reset) {
          _errorMsg = err.message;
        }
      });
      if (!reset) {
        _showSnack(err.message);
      }
      return false;
    } catch (_) {
      if (!mounted) return false;
      setState(() {
        _loadingInitial = false;
        _loadingMore = false;
        if (reset) {
          _errorMsg = 'Gagal memuat daftar outlet. Periksa koneksi Anda.';
        }
      });
      return false;
    }
  }

  void _navigateToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _showSnack(String msg) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          msg,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: WahanaColors.white),
        ),
        backgroundColor: WahanaColors.cardDark,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(24.0, 0.0, 24.0, 16.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.0),
        ),
        duration: const Duration(milliseconds: 2000),
      ),
    );
  }

  Future<void> _openCreateOutletRequest() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const CreateOutletRequestScreen(),
      ),
    );
    if (created == true && mounted) {
      unawaited(_openMyOutletRequests());
    }
  }

  Future<void> _openMyOutletRequests() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const MyOutletRequestsScreen(),
      ),
    );
    if (!mounted) return;
    unawaited(_loadPage(page: 1, reset: true));
  }

  Future<void> _openOutletDashboard(OutletListItem outlet) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CustomerDashboardScreen(
          customerId: outlet.id,
          initialCustomerName: outlet.name,
          readOnly: !_canTransact,
        ),
      ),
    );
    if (!mounted) return;
    // Refresh ringan jika sales kembali dari dashboard (misal habis check-in)
    if (_canTransact) {
      unawaited(_loadPage(page: 1, reset: true));
    }
  }

  void _showScopeInfoSheet() {
    final rules = _scopeRules.isNotEmpty
        ? _scopeRules
        : const <OutletScopeRule>[
            OutletScopeRule(
              level: 'SALES',
              title: 'Sales',
              description:
                  'Melihat semua outlet yang masuk jadwal PJP Anda dan bisa langsung Check-in / Order.',
            ),
            OutletScopeRule(
              level: 'SPV',
              title: 'SPV',
              description:
                  'Melihat seluruh outlet aktif dalam 1 TAP Anda (mode lihat saja).',
            ),
            OutletScopeRule(
              level: 'BM',
              title: 'BM',
              description:
                  'Melihat seluruh outlet aktif dalam 1 TAP Anda (mode lihat saja).',
            ),
            OutletScopeRule(
              level: 'GM',
              title: 'GM',
              description:
                  'Melihat seluruh outlet aktif dalam 1 Cluster Anda (mode lihat saja).',
            ),
          ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66171923),
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: WahanaColors.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26.0)),
          ),
          padding: EdgeInsets.fromLTRB(
            18.0,
            12.0,
            18.0,
            MediaQuery.of(ctx).padding.bottom + 18.0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42.0,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(4.0),
                  ),
                ),
              ),
              const SizedBox(height: 14.0),
              Row(
                children: [
                  Container(
                    width: 34.0,
                    height: 34.0,
                    decoration: BoxDecoration(
                      color: WahanaColors.maroon.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10.0),
                    ),
                    child: const Icon(
                      Icons.info_outline_rounded,
                      size: 19.0,
                      color: WahanaColors.maroon,
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Info Cakupan Outlet',
                          style: TextStyle(
                            fontSize: 16.0,
                            fontWeight: FontWeight.w800,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          'Data outlet yang tampil menyesuaikan jabatan Anda',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14.0),
              ...rules.map((rule) {
                final bool isMine =
                    rule.level.toUpperCase() == _salesLevel.toUpperCase();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Container(
                    padding: const EdgeInsets.all(12.0),
                    decoration: BoxDecoration(
                      color: isMine
                          ? WahanaColors.maroon.withValues(alpha: 0.08)
                          : WahanaColors.card,
                      borderRadius: BorderRadius.circular(14.0),
                      border: Border.all(
                        color: isMine
                            ? WahanaColors.maroon.withValues(alpha: 0.4)
                            : const Color(0xFFE2E8F0),
                        width: isMine ? 1.3 : 1.0,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8.0,
                            vertical: 3.0,
                          ),
                          decoration: BoxDecoration(
                            color: isMine
                                ? WahanaColors.maroon
                                : const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                          child: Text(
                            rule.title,
                            style: TextStyle(
                              fontSize: 11.0,
                              fontWeight: FontWeight.w700,
                              color: isMine
                                  ? WahanaColors.white
                                  : WahanaColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10.0),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (isMine)
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 2.0),
                                  child: Text(
                                    'Jabatan Anda saat ini',
                                    style: TextStyle(
                                      fontSize: 10.0,
                                      fontWeight: FontWeight.w700,
                                      color: WahanaColors.maroon,
                                    ),
                                  ),
                                ),
                              Text(
                                rule.description,
                                style: const TextStyle(
                                  fontSize: 12.0,
                                  height: 1.35,
                                  color: WahanaColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 6.0),
              SizedBox(
                height: 44.0,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: WahanaColors.ink,
                    foregroundColor: WahanaColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.0),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text(
                    'Mengerti',
                    style: TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isBusySearch = _loadingInitial || _searching;
    final bool searchBtnDisabled = isBusySearch || _searchCooldown;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      floatingActionButton: (!_loadingInitial && _salesLevel == 'SALES')
          ? FloatingActionButton.extended(
              onPressed: _openCreateOutletRequest,
              backgroundColor: WahanaColors.maroon,
              foregroundColor: WahanaColors.white,
              elevation: 4.0,
              icon: const Icon(Icons.add_business_rounded, size: 19.0),
              label: const Text(
                'Outlet Baru',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            // Header Atas + Icon Info Cakupan Jabatan di Ujung Kanan
            Padding(
              padding: const EdgeInsets.fromLTRB(14.0, 12.0, 14.0, 8.0),
              child: Row(
                children: [
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 14.0,
                    width: 42.0,
                    height: 42.0,
                    margin: EdgeInsets.zero,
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
                          'Daftar Outlet',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          _loadingInitial
                              ? 'Memuat daftar outlet...'
                              : '$_scopeLabel • $_total outlet',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  // Icon kecil info cakupan per level jabatan
                  Tooltip(
                    message: 'Info cakupan per jabatan',
                    child: NeuBox(
                      style: NeuStyle.raised,
                      radius: 14.0,
                      width: 38.0,
                      height: 38.0,
                      margin: EdgeInsets.zero,
                      interactive: true,
                      alignment: Alignment.center,
                      onTap: _showScopeInfoSheet,
                      child: const Icon(
                        Icons.info_outline_rounded,
                        size: 19.0,
                        color: WahanaColors.maroon,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Search Bar (Cari saat tekan Enter / Tombol Cari + Anti-Spam)
            Padding(
              padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 8.0),
              child: Row(
                children: [
                  Expanded(
                    child: NeuBox(
                      style: NeuStyle.inset,
                      radius: 15.0,
                      margin: EdgeInsets.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            size: 19.0,
                            color: WahanaColors.textSecondary,
                          ),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              focusNode: _searchFocus,
                              enabled: !isBusySearch,
                              textInputAction: TextInputAction.search,
                              onSubmitted: (_) => _onSearchSubmitted(),
                              onChanged: (_) => setState(() {}),
                              style: const TextStyle(
                                fontSize: 13.0,
                                fontWeight: FontWeight.w500,
                                color: WahanaColors.ink,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Cari nama, kode, No. RS, Digipos...',
                                hintStyle: TextStyle(
                                  fontSize: 12.0,
                                  color: WahanaColors.textSecondary,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 11.5,
                                ),
                              ),
                            ),
                          ),
                          if (_searchController.text.isNotEmpty)
                            GestureDetector(
                              onTap: isBusySearch ? null : _onClearSearch,
                              child: const Padding(
                                padding: EdgeInsets.all(4.0),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 17.0,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  GestureDetector(
                    onTap: searchBtnDisabled ? null : () => _onSearchSubmitted(),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: searchBtnDisabled ? 0.55 : 1.0,
                      child: Container(
                        height: 43.0,
                        padding: const EdgeInsets.symmetric(horizontal: 15.0),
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
                        child: _searching
                            ? const SizedBox(
                                width: 18.0,
                                height: 18.0,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: WahanaColors.white,
                                ),
                              )
                            : const Text(
                                'Cari',
                                style: TextStyle(
                                  fontSize: 12.5,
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

            // Filter Cepat PJP (Khusus Level SALES) atau Info Mode Lihat (SPV/BM/GM)
            if (!_loadingInitial)
              Padding(
                padding: const EdgeInsets.fromLTRB(14.0, 0.0, 14.0, 8.0),
                child: Row(
                  children: [
                    if (_salesLevel == 'SALES') ...[
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildFilterChip(
                                label: 'Semua PJP',
                                active: _pjpFilter == 'ALL',
                                onTap: () => _onPjpFilterChanged('ALL'),
                              ),
                              const SizedBox(width: 7.0),
                              _buildFilterChip(
                                label: _todayDay.isNotEmpty
                                    ? 'PJP Hari Ini ($_todayDay)'
                                    : 'PJP Hari Ini',
                                active: _pjpFilter == 'TODAY',
                                onTap: () => _onPjpFilterChanged('TODAY'),
                              ),
                              const SizedBox(width: 7.0),
                              GestureDetector(
                                onTap: _openMyOutletRequests,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11.0,
                                    vertical: 6.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEEF2FF),
                                    borderRadius: BorderRadius.circular(12.0),
                                    border: Border.all(
                                      color: const Color(0xFFC7D2FE),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.pending_actions_rounded,
                                        size: 13.5,
                                        color: Color(0xFF4338CA),
                                      ),
                                      SizedBox(width: 4.0),
                                      Text(
                                        'Pengajuan Saya',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF3730A3),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10.0,
                            vertical: 6.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(10.0),
                            border: Border.all(
                              color: const Color(0xFFC7D2FE),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.visibility_outlined,
                                size: 14.0,
                                color: Color(0xFF4338CA),
                              ),
                              const SizedBox(width: 6.0),
                              Expanded(
                                child: Text(
                                  _scopeSummary.isNotEmpty
                                      ? _scopeSummary
                                      : 'Mode Lihat ($_salesLevel) • $_scopeLabel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF3730A3),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // Daftar Outlet Berpaginasi
            Expanded(
              child: SlimeRefreshView(
                enabled: !_loadingInitial && !_searching,
                scrollController: _scrollController,
                onRefresh: () => _loadPage(page: 1, reset: true),
                padding: const EdgeInsets.fromLTRB(12.0, 2.0, 12.0, 18.0),
                child: _loadingInitial
                    ? const SkeletonView()
                    : (_errorMsg != null && _items.isEmpty)
                        ? _buildErrorState(_errorMsg!)
                        : _items.isEmpty
                            ? _buildEmptyState()
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_lastSubmittedKeyword.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        4.0,
                                        0.0,
                                        4.0,
                                        8.0,
                                      ),
                                      child: Text(
                                        'Hasil pencarian "$_lastSubmittedKeyword": $_total outlet ditemukan',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: WahanaColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ..._items.map(_buildOutletCard),
                                  if (_loadingMore)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 16.0,
                                      ),
                                      child: Center(
                                        child: DotsLoadingView(
                                          color: WahanaColors.maroon,
                                        ),
                                      ),
                                    )
                                  else if (_hasMore)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6.0),
                                      child: Center(
                                        child: TextButton(
                                          onPressed: () => _loadPage(
                                            page: _currentPage + 1,
                                            reset: false,
                                          ),
                                          child: const Text(
                                            'Muat Outlet Lainnya',
                                            style: TextStyle(
                                              fontSize: 12.0,
                                              fontWeight: FontWeight.w700,
                                              color: WahanaColors.maroon,
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (_items.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 8.0,
                                        bottom: 4.0,
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Semua $_total outlet telah ditampilkan',
                                          style: const TextStyle(
                                            fontSize: 11.0,
                                            color: WahanaColors.textSecondary,
                                          ),
                                        ),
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
  }

  Widget _buildFilterChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.5),
        decoration: BoxDecoration(
          color: active ? WahanaColors.maroon : WahanaColors.card,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(
            color: active ? WahanaColors.maroon : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? WahanaColors.white : WahanaColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildOutletCard(OutletListItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 16.0,
        margin: EdgeInsets.zero,
        interactive: true,
        onTap: () => _openOutletDashboard(item),
        padding: const EdgeInsets.all(13.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38.0,
                  height: 38.0,
                  decoration: BoxDecoration(
                    color: item.isCheckedInHere
                        ? WahanaColors.success.withValues(alpha: 0.14)
                        : WahanaColors.maroon.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(11.0),
                  ),
                  child: Icon(
                    Icons.storefront_rounded,
                    size: 20.0,
                    color: item.isCheckedInHere
                        ? WahanaColors.success
                        : WahanaColors.maroon,
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.0,
                          fontWeight: FontWeight.w700,
                          color: WahanaColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3.0),
                      Wrap(
                        spacing: 5.0,
                        runSpacing: 4.0,
                        children: [
                          _miniBadge(
                            item.code,
                            bg: const Color(0xFFF1F5F9),
                            fg: const Color(0xFF475569),
                          ),
                          if (_salesLevel == 'GM' && item.tapName.isNotEmpty)
                            _miniBadge(
                              item.tapName,
                              bg: const Color(0xFFEEF2FF),
                              fg: const Color(0xFF4338CA),
                            ),
                          if (item.isCheckedInHere)
                            _miniBadge(
                              'CHECK-IN',
                              bg: const Color(0xFFDCFCE7),
                              fg: const Color(0xFF15803D),
                            ),
                          if (_salesLevel == 'SALES' && item.isPjpToday)
                            _miniBadge(
                              'PJP HARI INI',
                              bg: const Color(0xFFFEF3C7),
                              fg: const Color(0xFFB45309),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20.0,
                  color: WahanaColors.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: 8.0),
            if (item.nomorRs.isNotEmpty || item.digiposId.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4.0),
                child: Row(
                  children: [
                    if (item.nomorRs.isNotEmpty) ...[
                      const Icon(
                        Icons.sim_card_outlined,
                        size: 13.0,
                        color: WahanaColors.textSecondary,
                      ),
                      const SizedBox(width: 4.0),
                      Flexible(
                        child: Text(
                          'RS: ${item.nomorRs}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                    if (item.nomorRs.isNotEmpty && item.digiposId.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6.0),
                        child: Text(
                          '•',
                          style: TextStyle(color: WahanaColors.textSecondary),
                        ),
                      ),
                    if (item.digiposId.isNotEmpty)
                      Flexible(
                        child: Text(
                          'Digipos: ${item.digiposId}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.textPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (item.address.isNotEmpty && item.address != '-')
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1.5),
                    child: Icon(
                      Icons.location_on_outlined,
                      size: 13.0,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 4.0),
                  Expanded(
                    child: Text(
                      item.address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.2,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            if (_salesLevel == 'SALES' && item.pjpDays.isNotEmpty) ...[
              const SizedBox(height: 6.0),
              Wrap(
                spacing: 4.0,
                runSpacing: 4.0,
                children: item.pjpDays.map((d) {
                  final bool isToday = d == _todayDay;
                  return _miniBadge(
                    d,
                    bg: isToday
                        ? const Color(0xFFFEF3C7)
                        : const Color(0xFFF8FAFC),
                    fg: isToday
                        ? const Color(0xFFB45309)
                        : const Color(0xFF64748B),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _miniBadge(String text, {required Color bg, required Color fg}) {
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

  Widget _buildEmptyState() {
    final bool hasSearch = _lastSubmittedKeyword.isNotEmpty;
    final String title = hasSearch
        ? 'Outlet Tidak Ditemukan'
        : (_salesLevel == 'SALES'
            ? (_pjpFilter == 'TODAY'
                ? 'Tidak Ada Jadwal PJP Hari Ini'
                : 'Belum Ada Outlet di PJP Anda')
            : 'Belum Ada Outlet Aktif');
    final String subtitle = hasSearch
        ? 'Tidak ada outlet yang cocok dengan "$_lastSubmittedKeyword". Coba kata kunci lain.'
        : (_salesLevel == 'SALES'
            ? (_pjpFilter == 'TODAY'
                ? 'Coba pilih "Semua PJP" untuk melihat seluruh outlet binaan Anda.'
                : 'Hubungi Admin/SPV untuk pengaturan jadwal PJP outlet Anda.')
            : 'Belum ada data outlet aktif pada wilayah cakupan Anda.');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42.0, horizontal: 14.0),
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 20.0,
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Icon(
              Icons.store_mall_directory_outlined,
              size: 42.0,
              color: WahanaColors.textSecondary,
            ),
            const SizedBox(height: 12.0),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: WahanaColors.ink,
              ),
            ),
            const SizedBox(height: 6.0),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.0,
                height: 1.4,
                color: WahanaColors.textSecondary,
              ),
            ),
            if (hasSearch) ...[
              const SizedBox(height: 14.0),
              TextButton(
                onPressed: _onClearSearch,
                child: const Text(
                  'Reset Pencarian',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.maroon,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String msg) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42.0, horizontal: 14.0),
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 20.0,
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 40.0,
              color: WahanaColors.textSecondary,
            ),
            const SizedBox(height: 12.0),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: WahanaColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14.0),
            NeuBox(
              style: NeuStyle.raised,
              radius: 14.0,
              interactive: true,
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 10.0,
              ),
              onTap: () => _loadPage(page: 1, reset: true),
              child: const Text(
                'Coba Lagi',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.maroon,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
