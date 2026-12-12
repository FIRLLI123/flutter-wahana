import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/visit_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/neu_box.dart';
import 'customer_dashboard_screen.dart';
import 'login_screen.dart';

class VisitCallPlanScreen extends StatefulWidget {
  /// Jika diisi (drill-down dari SPV/BM/GM), tampilkan Call Plan milik sales tersebut (read-only).
  final int? monitorSalesId;
  final String? monitorSalesName;

  const VisitCallPlanScreen({
    super.key,
    this.monitorSalesId,
    this.monitorSalesName,
  });

  @override
  State<VisitCallPlanScreen> createState() => _VisitCallPlanScreenState();
}

class _VisitCallPlanScreenState extends State<VisitCallPlanScreen> {
  static const List<String> _allDays = [
    'SENIN',
    'SELASA',
    'RABU',
    'KAMIS',
    'JUMAT',
    'SABTU',
    'MINGGU',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _loading = true;
  bool _loadingMore = false;
  bool _searchCooldown = false;
  String? _errorMessage;

  VisitCallPlanResponse? _data;
  final List<VisitOutletItem> _outlets = [];
  int _currentPage = 1;
  bool _hasMore = false;

  // Tab & Filter (mode SALES / MONITOR_DETAIL)
  int _activeTabIndex = 0; // 0 = PJP Hari Ini, 1 = Jadwal Hari Lain
  String _selectedOtherDay = 'SENIN';
  String _statusFilter = 'ALL'; // ALL | NOT_VISITED | VISITED | EC
  String _submittedQuery = '';

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _loadData(reset: true);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loading || _loadingMore || !_hasMore) return;
    if (_data?.isTeamMode == true) return;
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 160) {
      _loadData(reset: false);
    }
  }

  String get _effectiveDayParam {
    if (_activeTabIndex == 0) return 'TODAY';
    return _selectedOtherDay;
  }

  Future<void> _loadData({required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      await SessionManager.clearSession();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
      return;
    }

    final nextPage = reset ? 1 : (_currentPage + 1);
    try {
      final res = await ApiClient.fetchVisitCallPlan(
        token: token,
        salesId: widget.monitorSalesId,
        day: _effectiveDayParam,
        status: _activeTabIndex == 0 ? _statusFilter : 'ALL',
        query: _submittedQuery,
        page: nextPage,
        perPage: 20,
      );
      if (!mounted) return;

      setState(() {
        _data = res;
        if (reset) {
          _outlets
            ..clear()
            ..addAll(res.outlets);
          // Default hari di Tab 2: pilih hari selain hari ini pertama kali
          if (_activeTabIndex == 0 && res.todayDay.isNotEmpty) {
            final idx = _allDays.indexOf(res.todayDay);
            if (idx >= 0) {
              _selectedOtherDay = _allDays[(idx + 1) % _allDays.length];
            }
          }
        } else {
          _outlets.addAll(res.outlets);
        }
        _currentPage = res.pagination.currentPage;
        _hasMore = res.pagination.hasMore;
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
        _errorMessage = 'Gagal memuat data kunjungan: $e';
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
    await _loadData(reset: true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      setState(() => _searchCooldown = false);
    }
  }

  void _clearSearch() {
    _searchCtrl.clear();
    if (_submittedQuery.isEmpty) return;
    setState(() => _submittedQuery = '');
    _loadData(reset: true);
  }

  Future<void> _openCustomerDashboard(VisitOutletItem item) async {
    final bool readOnly = _data?.isReadOnly ?? false;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CustomerDashboardScreen(
          customerId: item.id,
          initialCustomerName: item.name,
          orderChannel: 'FISIK',
          readOnly: readOnly,
        ),
      ),
    );
    if (!mounted) return;
    // Refresh otomatis supaya progres Visit & EC langsung ter-update
    _loadData(reset: true);
  }

  Future<void> _openSalesMonitorDetail(VisitTeamSalesRow row) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => VisitCallPlanScreen(
          monitorSalesId: row.salesId,
          monitorSalesName: row.salesName,
        ),
      ),
    );
    if (!mounted) return;
    _loadData(reset: true);
  }

  void _showScopeInfoSheet() {
    HapticFeedback.selectionClick();
    final level = _data?.salesLevel ?? 'SALES';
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
                  'Cakupan Data Menu Kunjungan',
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
                _buildScopeRow(
                  'SALES',
                  'Menampilkan daftar jadwal PJP pribadi beserta progres kunjungan & Kunjungan Efektif khusus PJP hari ini.',
                  isCurrent: level == 'SALES',
                ),
                _buildScopeRow(
                  'SPV',
                  'Menampilkan rekap progres kunjungan tim sales binaan dalam 1 TAP yang sama (mode pantau).',
                  isCurrent: level == 'SPV',
                ),
                _buildScopeRow(
                  'BM',
                  'Menampilkan rekap progres kunjungan seluruh sales aktif dalam 1 TAP (mode pantau).',
                  isCurrent: level == 'BM',
                ),
                _buildScopeRow(
                  'GM',
                  'Menampilkan rekap progres kunjungan seluruh sales aktif dalam 1 Cluster (mode pantau).',
                  isCurrent: level == 'GM',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildScopeRow(String role, String desc, {required bool isCurrent}) {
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

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final bool isTeam = data?.isTeamMode ?? false;
    final bool isDrillDown = widget.monitorSalesId != null;

    final String headerTitle = isDrillDown
        ? (widget.monitorSalesName ?? data?.salesName ?? 'Detail Kunjungan')
        : (isTeam ? 'Rekap Kunjungan Tim' : 'Kunjungan (PJP)');

    final String headerSubtitle = data == null
        ? 'Memuat jadwal kunjungan...'
        : isDrillDown
            ? 'Mode Pantau • ${data.salesTapName.isNotEmpty ? data.salesTapName : data.todayDay}'
            : '${data.todayDay} • ${data.scopeLabel}';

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
                        Text(
                          headerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        const SizedBox(height: 1.5),
                        Text(
                          headerSubtitle,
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

            // Body
            Expanded(
              child: _loading && _data == null
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: WahanaColors.maroon,
                      ),
                    )
                  : _errorMessage != null && _data == null
                      ? _buildErrorState(_errorMessage!)
                      : RefreshIndicator(
                          color: WahanaColors.maroon,
                          onRefresh: () => _loadData(reset: true),
                          child: isTeam
                              ? _buildTeamMonitorBody(data!)
                              : _buildSalesCallPlanBody(data!),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // MODE 1: SALES CALL PLAN (dan DRILL-DOWN READ-ONLY DARI SPV/BM/GM)
  // ===========================================================================
  Widget _buildSalesCallPlanBody(VisitCallPlanResponse data) {
    final s = data.summary;
    final double progressVal =
        s.targetPjp > 0 ? (s.visitedCount / s.targetPjp).clamp(0.0, 1.0) : 0.0;

    return ListView(
      controller: _scrollCtrl,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 24.0),
      children: [
        // 1. Kartu Summary Kunjungan Hari Ini (Strict PJP Hari Ini)
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20.0),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1F2437), Color(0xFF2B314A)],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x28171923),
                blurRadius: 14.0,
                offset: Offset(0.0, 6.0),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9.0,
                      vertical: 4.0,
                    ),
                    decoration: BoxDecoration(
                      color: WahanaColors.logoGreen.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(
                        color: WahanaColors.logoGreenBright
                            .withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      'PJP ${data.todayDay} • ${data.todayDate}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.logoGreenBright,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${s.visitPct}%',
                    style: const TextStyle(
                      fontSize: 20.0,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10.0),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Progres Kunjungan Hari Ini',
                    style: TextStyle(
                      fontSize: 12.0,
                      color: WahanaColors.cardDarkCaption,
                    ),
                  ),
                  Text(
                    '${s.visitedCount} / ${s.targetPjp} Outlet',
                    style: const TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7.0),
              ClipRRect(
                borderRadius: BorderRadius.circular(8.0),
                child: LinearProgressIndicator(
                  value: progressVal,
                  minHeight: 8.5,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    WahanaColors.logoGreenBright,
                  ),
                ),
              ),
              const SizedBox(height: 14.0),
              Row(
                children: [
                  Expanded(
                    child: _buildKpiMiniTile(
                      label: 'Belum Visit',
                      value: '${s.notVisitedCount}',
                      color: const Color(0xFFFBBF24),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: _buildKpiMiniTile(
                      label: 'Sudah Visit',
                      value: '${s.visitedCount}',
                      color: const Color(0xFF60A5FA),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: _buildKpiMiniTile(
                      label: 'Kunjungan Efektif',
                      value: '${s.ecCount}',
                      color: WahanaColors.logoGreenBright,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12.0),

        // 2. Tab Utama: PJP Hari Ini | Jadwal Hari Lain
        Row(
          children: [
            Expanded(
              child: _buildMainTabButton(
                label: 'PJP Hari Ini (${s.targetPjp})',
                active: _activeTabIndex == 0,
                onTap: () {
                  if (_activeTabIndex == 0) return;
                  HapticFeedback.selectionClick();
                  setState(() {
                    _activeTabIndex = 0;
                    _statusFilter = 'ALL';
                  });
                  _loadData(reset: true);
                },
              ),
            ),
            const SizedBox(width: 8.0),
            Expanded(
              child: _buildMainTabButton(
                label: 'Jadwal Hari Lain',
                active: _activeTabIndex == 1,
                onTap: () {
                  if (_activeTabIndex == 1) return;
                  HapticFeedback.selectionClick();
                  setState(() {
                    _activeTabIndex = 1;
                    _statusFilter = 'ALL';
                  });
                  _loadData(reset: true);
                },
              ),
            ),
          ],
        ),

        const SizedBox(height: 10.0),

        // 3. Sub-filter: Status Chips (Tab 1) atau Hari Senin-Minggu (Tab 2)
        if (_activeTabIndex == 0)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterPill('ALL', 'Semua (${s.targetPjp})'),
                const SizedBox(width: 7.0),
                _buildFilterPill('NOT_VISITED', 'Belum Visit (${s.notVisitedCount})'),
                const SizedBox(width: 7.0),
                _buildFilterPill('VISITED', 'Sudah Visit (${s.visitedCount})'),
                const SizedBox(width: 7.0),
                _buildFilterPill('EC', 'Kunjungan Efektif (${s.ecCount})'),
              ],
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final day in _allDays) ...[
                  _buildDayPill(
                    day: day,
                    count: data.dayCounts[day] ?? 0,
                    isToday: day == data.todayDay,
                  ),
                  const SizedBox(width: 7.0),
                ],
              ],
            ),
          ),

        const SizedBox(height: 10.0),

        // 4. Search Bar Manual (Anti-Spam)
        _buildManualSearchBar(
          hint: 'Cari nama outlet, kode, ID Digipos, No RS…',
        ),

        const SizedBox(height: 10.0),

        // 5. Loading indicator saat ganti filter/search
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28.0),
            child: Center(
              child: CircularProgressIndicator(color: WahanaColors.maroon),
            ),
          )
        else if (_outlets.isEmpty)
          _buildEmptyState(
            _activeTabIndex == 0
                ? 'Tidak ada outlet PJP hari ini yang cocok dengan filter.'
                : 'Belum ada jadwal outlet PJP pada hari $_selectedOtherDay.',
          )
        else ...[
          for (final item in _outlets) ...[
            _buildOutletVisitCard(item),
            const SizedBox(height: 9.0),
          ],
          if (_loadingMore)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14.0),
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
            Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: Center(
                child: TextButton(
                  onPressed: () => _loadData(reset: false),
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
            ),
        ],
      ],
    );
  }

  Widget _buildOutletVisitCard(VisitOutletItem item) {
    final badge = _visitStatusStyle(item.visitStatus);
    final locParts = <String>[
      if (item.kecamatan.isNotEmpty) item.kecamatan,
      if (item.kabupaten.isNotEmpty) item.kabupaten,
    ];

    return NeuBox(
      style: NeuStyle.raised,
      radius: 17.0,
      interactive: true,
      onTap: () => _openCustomerDashboard(item),
      padding: const EdgeInsets.all(13.5),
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
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2.5),
                    Text(
                      [
                        item.code,
                        if (item.idDigipos.isNotEmpty) 'Digipos: ${item.idDigipos}',
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8.0),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9.0,
                  vertical: 4.5,
                ),
                decoration: BoxDecoration(
                  color: badge.bg,
                  borderRadius: BorderRadius.circular(10.0),
                  border: Border.all(color: badge.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badge.icon, size: 12.5, color: badge.fg),
                    const SizedBox(width: 4.0),
                    Text(
                      badge.label,
                      style: TextStyle(
                        fontSize: 10.2,
                        fontWeight: FontWeight.w700,
                        color: badge.fg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (item.address.isNotEmpty || locParts.isNotEmpty) ...[
            const SizedBox(height: 6.0),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 13.5,
                  color: WahanaColors.textSecondary,
                ),
                const SizedBox(width: 4.0),
                Expanded(
                  child: Text(
                    item.address.isNotEmpty
                        ? item.address
                        : locParts.join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.2,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (item.checkinTime != null || item.totalSalesToday > 0) ...[
            const SizedBox(height: 7.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 4.0,
              children: [
                if (item.checkinTime != null)
                  _buildTinyChip(
                    icon: Icons.access_time_rounded,
                    text: item.checkoutTime != null
                        ? '${item.checkinTime} – ${item.checkoutTime}'
                        : 'Check-in ${item.checkinTime}',
                    color: WahanaColors.ink,
                  ),
                if (item.totalSalesToday > 0)
                  _buildTinyChip(
                    icon: Icons.receipt_long_rounded,
                    text:
                        '${item.orderCountToday + item.depositCountToday} Trx • ${_formatRupiah(item.totalSalesToday.round())}',
                    color: WahanaColors.logoGreenDark,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // MODE 2: REKAP KUNJUNGAN TIM (SPV / BM / GM)
  // ===========================================================================
  Widget _buildTeamMonitorBody(VisitCallPlanResponse data) {
    final ts = data.teamSummary;
    final double teamProgress = ts.totalTargetPjp > 0
        ? (ts.totalVisited / ts.totalTargetPjp).clamp(0.0, 1.0)
        : 0.0;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 24.0),
      children: [
        // 1. Kartu Summary Tim Hari Ini
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20.0),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1F2437), Color(0xFF2B314A)],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x28171923),
                blurRadius: 14.0,
                offset: Offset(0.0, 6.0),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9.0,
                      vertical: 4.0,
                    ),
                    decoration: BoxDecoration(
                      color: WahanaColors.logoGreen.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(
                        color: WahanaColors.logoGreenBright
                            .withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      '${ts.totalSales} Sales • ${data.todayDay}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.logoGreenBright,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${ts.visitPct}%',
                    style: const TextStyle(
                      fontSize: 20.0,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10.0),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Progres PJP Tim Hari Ini',
                    style: TextStyle(
                      fontSize: 12.0,
                      color: WahanaColors.cardDarkCaption,
                    ),
                  ),
                  Text(
                    '${ts.totalVisited} / ${ts.totalTargetPjp} Outlet',
                    style: const TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7.0),
              ClipRRect(
                borderRadius: BorderRadius.circular(8.0),
                child: LinearProgressIndicator(
                  value: teamProgress,
                  minHeight: 8.5,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    WahanaColors.logoGreenBright,
                  ),
                ),
              ),
              const SizedBox(height: 14.0),
              Row(
                children: [
                  Expanded(
                    child: _buildKpiMiniTile(
                      label: 'Belum Visit',
                      value: '${ts.totalNotVisited}',
                      color: const Color(0xFFFBBF24),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: _buildKpiMiniTile(
                      label: 'Sudah Visit',
                      value: '${ts.totalVisited}',
                      color: const Color(0xFF60A5FA),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: _buildKpiMiniTile(
                      label: 'Kunjungan Efektif',
                      value: '${ts.totalEc}',
                      color: WahanaColors.logoGreenBright,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12.0),

        // 2. Search Bar Sales (Manual)
        _buildManualSearchBar(
          hint: 'Cari nama sales, kode, atau TAP…',
        ),

        const SizedBox(height: 10.0),

        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28.0),
            child: Center(
              child: CircularProgressIndicator(color: WahanaColors.maroon),
            ),
          )
        else if (data.salesRows.isEmpty)
          _buildEmptyState(
            'Belum ada data sales aktif di cakupan wilayah Anda.',
          )
        else
          for (final row in data.salesRows) ...[
            _buildTeamSalesCard(row),
            const SizedBox(height: 9.0),
          ],
      ],
    );
  }

  Widget _buildTeamSalesCard(VisitTeamSalesRow row) {
    final double pctVal =
        row.targetPjp > 0 ? (row.visitedCount / row.targetPjp).clamp(0.0, 1.0) : 0.0;

    return NeuBox(
      style: NeuStyle.raised,
      radius: 17.0,
      interactive: true,
      onTap: () => _openSalesMonitorDetail(row),
      padding: const EdgeInsets.all(14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.salesName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      [
                        row.salesCode,
                        if (row.tapName.isNotEmpty) row.tapName,
                      ].join(' • '),
                      style: const TextStyle(
                        fontSize: 11.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9.0,
                  vertical: 4.5,
                ),
                decoration: BoxDecoration(
                  color: row.visitPct >= 80
                      ? WahanaColors.logoGreenSoft
                      : const Color(0xFFFDF2F4),
                  borderRadius: BorderRadius.circular(10.0),
                ),
                child: Text(
                  '${row.visitPct}%',
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w800,
                    color: row.visitPct >= 80
                        ? WahanaColors.logoGreenDark
                        : WahanaColors.maroon,
                  ),
                ),
              ),
              const SizedBox(width: 4.0),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18.0,
                color: WahanaColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 9.0),
          ClipRRect(
            borderRadius: BorderRadius.circular(6.0),
            child: LinearProgressIndicator(
              value: pctVal,
              minHeight: 6.5,
              backgroundColor: WahanaColors.skeleton,
              valueColor: AlwaysStoppedAnimation<Color>(
                row.visitPct >= 80
                    ? WahanaColors.logoGreenDark
                    : WahanaColors.maroon,
              ),
            ),
          ),
          const SizedBox(height: 9.0),
          Row(
            children: [
              _buildTinyChip(
                icon: Icons.store_outlined,
                text: 'Visit ${row.visitedCount}/${row.targetPjp}',
                color: WahanaColors.ink,
              ),
              const SizedBox(width: 8.0),
              _buildTinyChip(
                icon: Icons.check_circle_outline_rounded,
                text: 'Efektif ${row.ecCount}',
                color: WahanaColors.logoGreenDark,
              ),
              const Spacer(),
              if (row.totalSalesToday > 0)
                Text(
                  _formatRupiah(row.totalSalesToday.round()),
                  style: const TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink,
                  ),
                ),
            ],
          ),
          if (row.activeOutletName != null &&
              row.activeOutletName!.isNotEmpty) ...[
            const SizedBox(height: 7.0),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.5,
                vertical: 4.0,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8.0),
                border: Border.all(color: const Color(0xFFFED7AA)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.radio_button_checked_rounded,
                    size: 12.0,
                    color: Color(0xFFEA580C),
                  ),
                  const SizedBox(width: 5.0),
                  Flexible(
                    child: Text(
                      'Sedang Check-in: ${row.activeOutletName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFC2410C),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // HELPER WIDGETS
  // ===========================================================================
  Widget _buildKpiMiniTile({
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
            style: TextStyle(
              fontSize: 17.0,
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

  Widget _buildMainTabButton({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10.5, horizontal: 10.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14.0),
          gradient: active
              ? const LinearGradient(
                  colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                )
              : null,
          color: active ? null : WahanaColors.white,
          border: Border.all(
            color: active ? Colors.transparent : const Color(0xFFDDE2EE),
          ),
          boxShadow: active
              ? const [
                  BoxShadow(
                    color: WahanaColors.pillGlow,
                    blurRadius: 10.0,
                    offset: Offset(0.0, 3.0),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.0,
            fontWeight: FontWeight.w700,
            color: active ? WahanaColors.white : WahanaColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterPill(String key, String label) {
    final bool selected = _statusFilter == key;
    return GestureDetector(
      onTap: () {
        if (_statusFilter == key) return;
        HapticFeedback.selectionClick();
        setState(() => _statusFilter = key);
        _loadData(reset: true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? WahanaColors.logoGreenDark : WahanaColors.white,
          borderRadius: BorderRadius.circular(11.0),
          border: Border.all(
            color:
                selected ? WahanaColors.logoGreenDark : const Color(0xFFDDE2EE),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.0,
            fontWeight: FontWeight.w700,
            color: selected ? WahanaColors.white : WahanaColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _buildDayPill({
    required String day,
    required int count,
    required bool isToday,
  }) {
    final bool selected = _selectedOtherDay == day;
    final String shortName =
        day.substring(0, 1) + day.substring(1).toLowerCase();
    return GestureDetector(
      onTap: () {
        if (_selectedOtherDay == day) return;
        HapticFeedback.selectionClick();
        setState(() => _selectedOtherDay = day);
        _loadData(reset: true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? WahanaColors.ink : WahanaColors.white,
          borderRadius: BorderRadius.circular(11.0),
          border: Border.all(
            color: selected
                ? WahanaColors.ink
                : isToday
                    ? WahanaColors.logoGreen
                    : const Color(0xFFDDE2EE),
          ),
        ),
        child: Text(
          '$shortName ($count)',
          style: TextStyle(
            fontSize: 11.0,
            fontWeight: FontWeight.w700,
            color: selected ? WahanaColors.white : WahanaColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _buildManualSearchBar({required String hint}) {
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
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 9.0),
                hintText: hint,
                hintStyle: const TextStyle(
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

  Widget _buildTinyChip({
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: color),
        const SizedBox(width: 4.0),
        Text(
          text,
          style: TextStyle(
            fontSize: 10.8,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36.0, horizontal: 20.0),
      child: Column(
        children: [
          const Icon(
            Icons.event_note_rounded,
            size: 44.0,
            color: Color(0xFFB7C0D1),
          ),
          const SizedBox(height: 10.0),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: WahanaColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String message) {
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
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.8,
                color: WahanaColors.ink,
              ),
            ),
            const SizedBox(height: 14.0),
            ElevatedButton(
              onPressed: () => _loadData(reset: true),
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

  ({String label, Color bg, Color fg, Color border, IconData icon})
      _visitStatusStyle(String status) {
    switch (status) {
      case 'EC':
        return (
          label: 'Kunjungan Efektif',
          bg: WahanaColors.logoGreenSoft,
          fg: WahanaColors.logoGreenDark,
          border: WahanaColors.logoGreen.withValues(alpha: 0.45),
          icon: Icons.verified_rounded,
        );
      case 'VISITED':
        return (
          label: 'Sudah Visit',
          bg: const Color(0xFFEFF6FF),
          fg: const Color(0xFF1D4ED8),
          border: const Color(0xFFBFDBFE),
          icon: Icons.check_circle_rounded,
        );
      case 'CHECKED_IN':
        return (
          label: 'Sedang Check-in',
          bg: const Color(0xFFFFF7ED),
          fg: const Color(0xFFC2410C),
          border: const Color(0xFFFED7AA),
          icon: Icons.radio_button_checked_rounded,
        );
      case 'SCHEDULED':
        return (
          label: 'Terjadwal',
          bg: const Color(0xFFF1F5F9),
          fg: const Color(0xFF475569),
          border: const Color(0xFFCBD5E1),
          icon: Icons.calendar_today_rounded,
        );
      default:
        return (
          label: 'Belum Visit',
          bg: const Color(0xFFF8FAFC),
          fg: const Color(0xFF64748B),
          border: const Color(0xFFE2E8F0),
          icon: Icons.schedule_rounded,
        );
    }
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
