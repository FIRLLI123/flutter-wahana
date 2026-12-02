import 'dart:async';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../theme/wahana_colors.dart';
import '../widgets/glass_tab_bar.dart';
import '../widgets/neu_box.dart';
import '../widgets/sales_chart_view.dart';
import '../widgets/skeleton_view.dart';
import '../widgets/target_ring_view.dart';
import '../widgets/wahana_icons.dart';
import 'login_screen.dart';

/// Port 1:1 dari DashboardActivity.java & activity_dashboard.xml:
/// - Skeleton shimmer 1.800 ms saat pertama masuk
/// - Tab 0 Beranda: Header + Keluar, Kartu Penjualan Terpadu (Nama Sales, Kode Sales, Cluster dari sesi login,
///   count-up Omzet & pcs terjual, grafik 7 hari + titik berdenyut), Target Hari Ini (Cincin Target),
///   Banner otomatis 2 slide, 5 Menu (Order, Stok Sales, PNL, History, Outlet), 3 Transaksi Terakhir
/// - Tab 1 Statistik: Omzet harian 7 batang beranimasi + Produk terlaris
/// - Tab 2 Notifikasi: 3 kartu notifikasi
/// - Tab 3 Profil: Avatar cekung + Nama Sales & Kode/Cluster + Shift + Printer struk
/// - GlassTabBar bawah berpegas ganda.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const int _skeletonDurationMs = 1800;
  static const int _todayPcsSold = 49;
  static const int _todayOmzet = 1250000;
  static const int _targetOmzet = 1500000;
  static const List<double> _weeklyOmzet = [
    780000.0,
    945000.0,
    1200000.0,
    1500000.0,
    1320000.0,
    900000.0,
    1250000.0,
  ];

  final ScrollController _scrollController = ScrollController();

  SalesProfile _profile = const SalesProfile(
    userId: 0,
    userName: '',
    userEmail: '',
    salesId: 0,
    salesCode: '-',
    salesName: '-',
    tapName: '-',
    clusterName: '-',
  );

  int _activeTab = 0;
  bool _skeletonDone = false;
  bool _appResumed = true;
  int _homePlayTrigger = 0;
  int _statsPlayTrigger = 0;

  Timer? _skeletonTimer;
  late final AnimationController _tabEnterController;
  late final Animation<double> _tabFadeAnim;
  late final Animation<Offset> _tabSlideAnim;

  late final AnimationController _counterController;
  late final Animation<double> _counterAnim;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _tabEnterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 1.0,
    );
    const Cubic tabCurve = Cubic(0.16, 1.0, 0.3, 1.0);
    _tabFadeAnim = CurvedAnimation(
      parent: _tabEnterController,
      curve: tabCurve,
    );
    _tabSlideAnim = Tween<Offset>(
      begin: const Offset(0.0, 20.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _tabEnterController, curve: tabCurve));

    _counterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _counterAnim = CurvedAnimation(
      parent: _counterController,
      curve: Curves.decelerate,
    );

    _initializeSessionAndProfile();

    _skeletonTimer = Timer(
      const Duration(milliseconds: _skeletonDurationMs),
      _finishSkeleton,
    );
  }

  Future<void> _initializeSessionAndProfile() async {
    final String? token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _navigateToLogin();
      return;
    }

    final SalesProfile cached = await SessionManager.getCachedProfile();
    if (!mounted) return;
    setState(() => _profile = cached);

    try {
      final SalesProfile fresh = await ApiClient.fetchMe(token);
      if (!mounted) return;
      await SessionManager.updateProfile(fresh);
      if (!mounted) return;
      setState(() => _profile = fresh);
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err.message),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
        _navigateToLogin();
      }
    } catch (_) {
      // Pertahankan data sesi lokal apabila koneksi sedang tidak stabil
    }
  }

  void _finishSkeleton() {
    if (!mounted) return;
    setState(() {
      _skeletonDone = true;
    });
    _showTabContent(_activeTab, animate: true);
  }

  void _showTabContent(int index, {required bool animate}) {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0.0);
    }

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    setState(() {
      _activeTab = index;
      if (index == 0) {
        _homePlayTrigger++;
      } else if (index == 1) {
        _statsPlayTrigger++;
      }
    });

    if (animate && !disableAnimations) {
      _tabEnterController.forward(from: 0.0);
    } else {
      _tabEnterController.value = 1.0;
    }

    if (index == 0) {
      if (disableAnimations) {
        _counterController.value = 1.0;
      } else {
        _counterController.forward(from: 0.0);
      }
    } else {
      _counterController.stop();
    }
  }

  Future<void> _performLogout() async {
    final String? token = await SessionManager.getToken();
    await SessionManager.clearSession();
    unawaited(ApiClient.logout(token));
    if (!mounted) return;
    _navigateToLogin();
  }

  void _navigateToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, __, ___) => const LoginScreen(),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
      (route) => false,
    );
  }

  void _showComingSoonToast(String menuName) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Menu $menuName segera hadir',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.0, color: WahanaColors.white),
        ),
        backgroundColor: WahanaColors.cardDark,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(32.0, 0.0, 32.0, 16.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.0),
        ),
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  static String _formatRupiah(int amount) {
    final String digits = amount.abs().toString();
    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        sb.write('.');
      }
      sb.write(digits[i]);
    }
    return 'Rp ${amount < 0 ? '-' : ''}$sb';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool resumed = state == AppLifecycleState.resumed;
    if (_appResumed != resumed && mounted) {
      setState(() => _appResumed = resumed);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _skeletonTimer?.cancel();
    _tabEnterController.dispose();
    _counterController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool homeHostActive =
        _appResumed && _skeletonDone && _activeTab == 0;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(8.0, 0.0, 8.0, 12.0),
                child: !_skeletonDone
                    ? const SkeletonView()
                    : AnimatedBuilder(
                        animation: _tabEnterController,
                        builder: (context, child) {
                          return Opacity(
                            opacity: _tabFadeAnim.value.clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: _tabSlideAnim.value,
                              child: child,
                            ),
                          );
                        },
                        child: _buildActiveTab(homeHostActive),
                      ),
              ),
            ),
            GlassTabBar(
              selectedIndex: _activeTab,
              onTabSelected: (idx) {
                if (_skeletonDone) {
                  _showTabContent(idx, animate: true);
                } else {
                  setState(() => _activeTab = idx);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTab(bool homeHostActive) {
    switch (_activeTab) {
      case 0:
        return _buildHomeTab(homeHostActive);
      case 1:
        return _buildStatsTab();
      case 2:
        return _buildNotifTab();
      case 3:
      default:
        return _buildProfileTab();
    }
  }

  // ==================== TAB 0: BERANDA ====================
  Widget _buildHomeTab(bool homeHostActive) {
    final int omzetPercent = _targetOmzet <= 0
        ? 0
        : ((_todayOmzet * 100.0) / _targetOmzet).round().clamp(0, 100);
    final String targetStatusText = _todayOmzet >= _targetOmzet
        ? WahanaStrings.targetReached
        : 'Kurang ${_formatRupiah(_targetOmzet - _todayOmzet)}';
    final String targetFromText = 'dari target ${_formatRupiah(_targetOmzet)}';

    const List<String> dayLabels = [
      'Rab',
      'Kam',
      'Jum',
      'Sab',
      'Min',
      'Sen',
      'Sel',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Header Brand Ringkas + Tombol Keluar
        Padding(
          padding: const EdgeInsets.only(left: 14.0, top: 10.0, right: 2.0),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        WahanaStrings.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19.0,
                          fontWeight: FontWeight.w500,
                          color: WahanaColors.ink,
                        ),
                      ),
                      SizedBox(height: 1.0),
                      Text(
                        WahanaStrings.tagline,
                        style: TextStyle(
                          fontSize: 11.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              NeuBox(
                style: NeuStyle.raised,
                radius: 18.0,
                width: 70.0,
                height: 70.0,
                interactive: true,
                semanticLabel: WahanaStrings.logout,
                alignment: Alignment.center,
                onTap: _performLogout,
                child: const WahanaIcon(
                  WahanaIconType.logout,
                  size: 20.0,
                  color: WahanaColors.maroon,
                ),
              ),
            ],
          ),
        ),

        // 2.1 Kartu Penjualan Terpadu (Identitas Sales + Omzet + Grafik 7 Hari)
        NeuBox(
          style: NeuStyle.dark,
          radius: 24.0,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Flexible(
                    flex: 0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150.0),
                      child: Text(
                        _profile.salesName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.0,
                          fontWeight: FontWeight.w500,
                          color: WahanaColors.white,
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6.0),
                    child: Text(
                      '•',
                      style: TextStyle(
                        fontSize: 12.0,
                        color: WahanaColors.chartLine,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _profile.salesCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w500,
                        color: WahanaColors.chartLine,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.0,
                      vertical: 2.0,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x1CFFFFFF),
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(
                        color: const Color(0x2EFFFFFF),
                        width: 1.0,
                      ),
                    ),
                    child: Text(
                      _profile.formattedClusterLabel,
                      style: const TextStyle(
                        fontSize: 10.0,
                        fontWeight: FontWeight.w500,
                        color: WahanaColors.cardDarkCaption,
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                height: 1.0,
                margin: const EdgeInsets.only(top: 9.0, bottom: 8.0),
                color: const Color(0x1FFFFFFF),
              ),
              AnimatedBuilder(
                animation: _counterAnim,
                builder: (context, _) {
                  final double f = _counterAnim.value;
                  final int curPcs = (_todayPcsSold * f).round();
                  final int curOmzet = (_todayOmzet * f).round();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              WahanaStrings.salesToday,
                              style: TextStyle(
                                fontSize: 11.0,
                                color: WahanaColors.cardDarkCaption,
                              ),
                            ),
                          ),
                          Text(
                            '$curPcs pcs terjual',
                            style: const TextStyle(
                              fontSize: 11.0,
                              color: WahanaColors.cardDarkCaption,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2.0),
                      Text(
                        _formatRupiah(curOmzet),
                        style: const TextStyle(
                          fontSize: 26.0,
                          fontWeight: FontWeight.w500,
                          color: WahanaColors.white,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 6.0),
              SalesChartView(
                values: _weeklyOmzet,
                playTrigger: _homePlayTrigger,
                hostActive: homeHostActive,
              ),
              const SizedBox(height: 4.0),
              Row(
                children: List<Widget>.generate(7, (i) {
                  TextAlign align = TextAlign.center;
                  if (i == 0) align = TextAlign.left;
                  if (i == 6) align = TextAlign.right;
                  return Expanded(
                    child: Text(
                      dayLabels[i],
                      textAlign: align,
                      style: const TextStyle(
                        fontSize: 11.0,
                        color: WahanaColors.cardDarkCaption,
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),

        // 2.2 Target Hari Ini
        const Padding(
          padding: EdgeInsets.fromLTRB(14.0, 6.0, 14.0, 2.0),
          child: Text(
            WahanaStrings.targetToday,
            style: TextStyle(
              fontSize: 17.0,
              fontWeight: FontWeight.w500,
              color: WahanaColors.ink,
            ),
          ),
        ),
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          padding: const EdgeInsets.all(14.0),
          child: Row(
            children: [
              TargetRingView(
                targetPercent: omzetPercent,
                playTrigger: _homePlayTrigger,
              ),
              const SizedBox(width: 14.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      targetStatusText,
                      style: const TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w500,
                        color: WahanaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      targetFromText,
                      style: const TextStyle(
                        fontSize: 12.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 2.4 Banner otomatis (2 slide, geser tiap 3.500 ms)
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          margin: const EdgeInsets.only(top: 2.0),
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18.0),
            child: _AutoSlidingBanner(active: homeHostActive),
          ),
        ),

        // 2.5 Menu (5 Item: Order, Stok Sales, PNL, History, Outlet)
        const Padding(
          padding: EdgeInsets.fromLTRB(14.0, 6.0, 14.0, 2.0),
          child: Text(
            WahanaStrings.menuTitle,
            style: TextStyle(
              fontSize: 17.0,
              fontWeight: FontWeight.w500,
              color: WahanaColors.ink,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.0),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: _buildMenuCard('Order', WahanaIconType.cart),
              ),
              Expanded(
                flex: 2,
                child: _buildMenuCard('Stok Sales', WahanaIconType.packageBox),
              ),
              Expanded(
                flex: 2,
                child: _buildMenuCard('PNL', WahanaIconType.pnl),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.0),
          child: Row(
            children: [
              const Spacer(flex: 1),
              Expanded(
                flex: 2,
                child: _buildMenuCard('History', WahanaIconType.history),
              ),
              Expanded(
                flex: 2,
                child: _buildMenuCard('Outlet', WahanaIconType.outlet),
              ),
              const Spacer(flex: 1),
            ],
          ),
        ),

        // Transaksi Terakhir
        const Padding(
          padding: EdgeInsets.fromLTRB(14.0, 6.0, 14.0, 4.0),
          child: Text(
            'Transaksi terakhir',
            style: TextStyle(
              fontSize: 17.0,
              fontWeight: FontWeight.w500,
              color: WahanaColors.ink,
            ),
          ),
        ),
        _buildInfoRowCard(
          title: 'Perdana internet × 2',
          subtitle: 'Tunai • 14.10',
          trailing: 'Rp 50.000',
          trailingColor: WahanaColors.ink,
        ),
        _buildInfoRowCard(
          title: 'Voucher internet × 3',
          subtitle: 'Tunai • 13.42',
          trailing: 'Rp 45.000',
          trailingColor: WahanaColors.ink,
        ),
        _buildInfoRowCard(
          title: 'Orbit × 1',
          subtitle: 'Tunai • 11.05',
          trailing: 'Rp 350.000',
          trailingColor: WahanaColors.ink,
        ),
      ],
    );
  }

  Widget _buildMenuCard(String label, WahanaIconType icon) {
    return NeuBox(
      style: NeuStyle.raised,
      radius: 18.0,
      customDepth: 4.0,
      height: 102.0,
      interactive: true,
      semanticLabel: label,
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      alignment: Alignment.center,
      onTap: () => _showComingSoonToast(label),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          WahanaIcon(icon, size: 24.0, color: WahanaColors.maroon),
          const SizedBox(height: 6.0),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.0,
              color: WahanaColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 1: STATISTIK ====================
  Widget _buildStatsTab() {
    const List<String> days = ['Rab', 'Kam', 'Jum', 'Sab', 'Min', 'Sen', 'Sel'];
    const List<int> percents = [52, 63, 80, 100, 88, 60, 83];
    const List<String> values = [
      '780 rb',
      '945 rb',
      '1,2 jt',
      '1,5 jt',
      '1,32 jt',
      '900 rb',
      '1,25 jt',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTabHeader(
          title: WahanaStrings.tabStats,
          subtitle: 'Data contoh 7 hari terakhir',
        ),
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          padding: const EdgeInsets.all(18.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 8.0),
                child: Text(
                  'Omzet harian',
                  style: TextStyle(
                    fontSize: 17.0,
                    fontWeight: FontWeight.w500,
                    color: WahanaColors.ink,
                  ),
                ),
              ),
              for (int i = 0; i < days.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7.0),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 34.0,
                        child: Text(
                          days[i],
                          style: const TextStyle(
                            fontSize: 12.0,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: AnimatedBarView(
                          targetPercent: percents[i],
                          playTrigger: _statsPlayTrigger,
                          duration: const Duration(milliseconds: 1000),
                          startDelay: Duration(milliseconds: i * 45),
                          height: 9.0,
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      SizedBox(
                        width: 54.0,
                        child: Text(
                          values[i],
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w500,
                            color: WahanaColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        _buildInfoRowCard(
          title: 'Produk terlaris',
          subtitle: 'Minggu ini',
          trailing: 'Voucher internet',
          trailingColor: WahanaColors.ink,
        ),
      ],
    );
  }

  // ==================== TAB 2: NOTIFIKASI ====================
  Widget _buildNotifTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTabHeader(
          title: WahanaStrings.tabNotif,
          subtitle: 'Data contoh',
        ),
        _buildInfoRowCard(
          title: 'Stok voucher diterima',
          subtitle: 'Hari ini, 09.00',
          trailing: '+ 20 pcs',
          trailingColor: WahanaColors.success,
        ),
        _buildInfoRowCard(
          title: 'Stok perdana menipis',
          subtitle: 'Hari ini, 08.15',
          trailing: 'Sisa 5',
          trailingColor: WahanaColors.maroon,
        ),
        _buildInfoRowCard(
          title: 'Tutup kasir berhasil',
          subtitle: 'Kemarin, 21.00',
          trailing: 'Selesai',
          trailingColor: WahanaColors.ink,
        ),
      ],
    );
  }

  // ==================== TAB 3: PROFIL ====================
  Widget _buildProfileTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTabHeader(
          title: WahanaStrings.tabProfile,
          subtitle: 'Akun sales',
        ),
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              const NeuBox(
                style: NeuStyle.inset,
                radius: 40.0,
                width: 80.0,
                height: 80.0,
                alignment: Alignment.center,
                child: WahanaIcon(
                  WahanaIconType.user,
                  size: 38.0,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 12.0),
              Text(
                _profile.salesName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17.0,
                  fontWeight: FontWeight.w500,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 2.0),
              Text(
                '${_profile.salesCode} • ${_profile.formattedClusterLabel}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.0,
                  color: WahanaColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        _buildInfoRowCard(
          title: 'Shift',
          subtitle: 'Jadwal hari ini',
          trailing: 'Pagi',
          trailingColor: WahanaColors.ink,
        ),
        _buildInfoRowCard(
          title: 'Printer struk',
          subtitle: 'Bluetooth',
          trailing: 'Belum ada',
          trailingColor: WahanaColors.ink,
        ),
      ],
    );
  }

  Widget _buildTabHeader({
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14.0, 14.0, 14.0, 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20.0,
              fontWeight: FontWeight.w500,
              color: WahanaColors.ink,
            ),
          ),
          const SizedBox(height: 2.0),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12.0,
              color: WahanaColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRowCard({
    required String title,
    required String subtitle,
    required String trailing,
    required Color trailingColor,
  }) {
    return NeuBox(
      style: NeuStyle.raised,
      radius: 18.0,
      padding: const EdgeInsets.all(14.0),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.0,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12.0,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Text(
            trailing,
            style: TextStyle(
              fontSize: 14.0,
              fontWeight: FontWeight.w500,
              color: trailingColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _AutoSlidingBanner extends StatefulWidget {
  final bool active;

  const _AutoSlidingBanner({required this.active});

  @override
  State<_AutoSlidingBanner> createState() => _AutoSlidingBannerState();
}

class _AutoSlidingBannerState extends State<_AutoSlidingBanner>
    with SingleTickerProviderStateMixin {
  static const List<({String title, String subtitle})> _slides = [
    (
      title: 'Stok perdana menipis',
      subtitle: 'Sisa 5 pcs, segera minta tambahan',
    ),
    (
      title: 'Info promo',
      subtitle: 'Bonus untuk penjualan voucher',
    ),
  ];

  static const Cubic _ease = Cubic(0.25, 0.1, 0.25, 1.0);

  late final AnimationController _slideController;
  late final Animation<double> _slideAnim;
  Timer? _flipTimer;
  int _currentIndex = 0;
  int _previousIndex = 0;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
      value: 1.0,
    );
    _slideAnim = CurvedAnimation(parent: _slideController, curve: _ease);
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _AutoSlidingBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _flipTimer?.cancel();
    if (widget.active) {
      _flipTimer = Timer.periodic(
        const Duration(milliseconds: 3500),
        (_) => _advanceSlide(),
      );
    }
  }

  void _advanceSlide() {
    if (!mounted) return;
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    setState(() {
      _previousIndex = _currentIndex;
      _currentIndex = (_currentIndex + 1) % _slides.length;
    });
    if (disableAnimations) {
      _slideController.value = 1.0;
    } else {
      _slideController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _flipTimer?.cancel();
    _slideController.dispose();
    super.dispose();
  }

  Widget _buildSlideContent(int index) {
    final slide = _slides[index];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 5.0,
            color: WahanaColors.maroon,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 14.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    slide.title,
                    style: const TextStyle(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w500,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    slide.subtitle,
                    style: const TextStyle(
                      fontSize: 12.0,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _slideAnim,
      builder: (context, _) {
        final double k = _slideAnim.value;
        if (k >= 0.999) {
          return _buildSlideContent(_currentIndex);
        }
        return Stack(
          children: [
            FractionalTranslation(
              translation: Offset(-k, 0.0),
              child: _buildSlideContent(_previousIndex),
            ),
            FractionalTranslation(
              translation: Offset(1.0 - k, 0.0),
              child: _buildSlideContent(_currentIndex),
            ),
          ],
        );
      },
    );
  }
}
