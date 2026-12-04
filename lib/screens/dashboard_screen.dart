import 'dart:async';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/mobile_menu.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/dynamic_menu_icon.dart';
import '../widgets/glass_tab_bar.dart';
import '../widgets/neu_box.dart';
import '../widgets/sales_chart_view.dart';
import '../widgets/skeleton_view.dart';
import '../widgets/slime_refresh_view.dart';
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
  List<MobileMenuHeader> _menus = MobileMenuHeader.defaultFallbackMenus();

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
    final List<MobileMenuHeader> cachedMenus =
        await SessionManager.getCachedMenus();
    if (!mounted) return;
    setState(() {
      _profile = cached;
      _menus = cachedMenus;
    });

    try {
      final MeSyncResult sync = await ApiClient.fetchMeWithMenus(token);
      if (!mounted) return;
      await SessionManager.updateProfile(sync.profile, menus: sync.menus);
      if (!mounted) return;
      setState(() {
        _profile = sync.profile;
        if (sync.menus != null) {
          _menus = sync.menus!;
        }
      });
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

  /// Swipe refresh: sinkron ulang profil + menu dari server.
  /// Mengembalikan true bila berhasil, false bila offline (data lokal dipertahankan).
  Future<bool> _refreshFromServer() async {
    final String? token = await SessionManager.getToken();
    if (!mounted) return false;
    if (token == null) {
      _navigateToLogin();
      return false;
    }

    try {
      final MeSyncResult sync = await ApiClient.fetchMeWithMenus(token);
      if (!mounted) return false;
      await SessionManager.updateProfile(sync.profile, menus: sync.menus);
      if (!mounted) return false;
      setState(() {
        _profile = sync.profile;
        if (sync.menus != null) {
          _menus = sync.menus!;
        }
        if (_activeTab == 0) {
          _homePlayTrigger++;
        } else if (_activeTab == 1) {
          _statsPlayTrigger++;
        }
      });
      if (_activeTab == 0) {
        _counterController.forward(from: 0.0);
      }
      return true;
    } on ApiFailure catch (err) {
      if (!mounted) return false;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err.message),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
        _navigateToLogin();
      }
      return false;
    } catch (_) {
      return false;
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

  Future<void> _openChangePasswordSheet() async {
    final String? token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _navigateToLogin();
      return;
    }

    final _ChangePwdOutcome? outcome =
        await showModalBottomSheet<_ChangePwdOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66171923),
      builder: (ctx) => _ChangePasswordSheet(token: token),
    );

    if (!mounted || outcome == null) return;

    if (outcome.unauthorized) {
      await SessionManager.clearSession();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
      _navigateToLogin();
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          outcome.message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.0, color: WahanaColors.white),
        ),
        backgroundColor: WahanaColors.success,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(32.0, 0.0, 32.0, 16.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.0),
        ),
        duration: const Duration(milliseconds: 2200),
      ),
    );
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
              child: SlimeRefreshView(
                enabled: _skeletonDone,
                scrollController: _scrollController,
                onRefresh: _refreshFromServer,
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

        // 2.5 Menu Dinamis dari Database (Header + opsional Detail Sub-Menu)
        ..._buildDynamicMenuSection(),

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

  List<Widget> _buildDynamicMenuSection() {
    if (_menus.isEmpty) {
      return const [];
    }

    final List<Widget> widgets = <Widget>[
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
    ];

    // Bagi per baris maksimal 3 kartu dengan posisi simetris di tengah
    for (int i = 0; i < _menus.length; i += 3) {
      final int end = (i + 3 < _menus.length) ? i + 3 : _menus.length;
      final List<MobileMenuHeader> rowItems = _menus.sublist(i, end);

      List<Widget> rowChildren;
      if (rowItems.length == 3) {
        rowChildren = [
          Expanded(flex: 2, child: _buildDynamicMenuCard(rowItems[0])),
          Expanded(flex: 2, child: _buildDynamicMenuCard(rowItems[1])),
          Expanded(flex: 2, child: _buildDynamicMenuCard(rowItems[2])),
        ];
      } else if (rowItems.length == 2) {
        rowChildren = [
          const Spacer(flex: 1),
          Expanded(flex: 2, child: _buildDynamicMenuCard(rowItems[0])),
          Expanded(flex: 2, child: _buildDynamicMenuCard(rowItems[1])),
          const Spacer(flex: 1),
        ];
      } else {
        rowChildren = [
          const Spacer(flex: 2),
          Expanded(flex: 2, child: _buildDynamicMenuCard(rowItems[0])),
          const Spacer(flex: 2),
        ];
      }

      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.0),
          child: Row(children: rowChildren),
        ),
      );
    }

    return widgets;
  }

  Widget _buildDynamicMenuCard(MobileMenuHeader menu) {
    final bool locked = !menu.isEnabled;

    return Opacity(
      opacity: locked ? 0.62 : 1.0,
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 18.0,
        customDepth: 4.0,
        height: 102.0,
        interactive: true,
        semanticLabel: menu.title,
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        alignment: Alignment.center,
        onTap: () => _onHeaderMenuTapped(menu),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DynamicMenuIcon(
                  iconType: menu.iconType,
                  iconValue: menu.iconValue,
                  resolvedSvgPath: menu.resolvedSvgPath,
                  size: 24.0,
                  color: locked
                      ? WahanaColors.textSecondary
                      : WahanaColors.maroon,
                ),
                const SizedBox(height: 6.0),
                Text(
                  menu.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.0,
                    color: locked
                        ? WahanaColors.textSecondary
                        : WahanaColors.ink,
                  ),
                ),
              ],
            ),
            if (menu.badgeText != null && menu.badgeText!.isNotEmpty)
              Positioned(
                top: -12.0,
                right: 2.0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5.0,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: WahanaColors.maroon,
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  child: Text(
                    menu.badgeText!,
                    style: const TextStyle(
                      fontSize: 8.0,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _onHeaderMenuTapped(MobileMenuHeader menu) async {
    if (!menu.isEnabled) {
      final String msg = (menu.disabledMessage != null &&
              menu.disabledMessage!.isNotEmpty)
          ? menu.disabledMessage!
          : 'Menu ${menu.title} sedang ditutup sementara';
      _showCustomInfoSnackBar(msg);
      return;
    }

    // Jika Header memiliki Sub-Menu Detail aktif -> buka Bottom Sheet Neumorphism
    if (menu.hasDetails) {
      final MobileMenuDetail? chosen =
          await showModalBottomSheet<MobileMenuDetail>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: const Color(0x66171923),
        builder: (_) => _MenuDetailsSheet(header: menu),
      );

      if (!mounted || chosen == null) return;
      _onDetailMenuTapped(chosen);
      return;
    }

    // Jika Header TANPA Detail -> langsung eksekusi aksi Header
    _executeMenuAction(
      title: menu.title,
      actionType: menu.actionType,
      targetKey: menu.targetKey,
      customMessage: menu.disabledMessage,
    );
  }

  void _onDetailMenuTapped(MobileMenuDetail detail) {
    if (!detail.isEnabled) {
      final String msg = (detail.disabledMessage != null &&
              detail.disabledMessage!.isNotEmpty)
          ? detail.disabledMessage!
          : 'Sub-menu ${detail.title} sedang ditutup sementara';
      _showCustomInfoSnackBar(msg);
      return;
    }

    _executeMenuAction(
      title: detail.title,
      actionType: detail.actionType,
      targetKey: detail.targetKey,
      customMessage: detail.disabledMessage,
    );
  }

  void _executeMenuAction({
    required String title,
    required String actionType,
    String? targetKey,
    String? customMessage,
  }) {
    // Router modul internal berdasarkan targetKey akan ditambahkan di sini seiring modul selesai.
    if (customMessage != null && customMessage.isNotEmpty) {
      _showCustomInfoSnackBar(customMessage);
      return;
    }
    _showComingSoonToast(title);
  }

  void _showCustomInfoSnackBar(String text) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.0, color: WahanaColors.white),
        ),
        backgroundColor: WahanaColors.cardDark,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(32.0, 0.0, 32.0, 16.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.0),
        ),
        duration: const Duration(milliseconds: 2000),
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
    final bool isActive = _profile.status.toUpperCase() == 'ACTIVE';
    final String initials = _profile.initials;
    final String userSalesIdText = _profile.userId > 0
        ? '#${_profile.userId} • Sales #${_profile.salesId}'
        : '-';
    final String warehouseSubtitle = _profile.warehouseCode;
    final double limitRatio = _profile.salesLimit > 0
        ? (_profile.sisaLimit / _profile.salesLimit).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTabHeader(
          title: WahanaStrings.tabProfile,
          subtitle: 'Informasi akun & wilayah kerja',
        ),

        // 1. Kartu Header Identitas Sales
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 18.0),
          child: Column(
            children: [
              NeuBox(
                style: NeuStyle.inset,
                radius: 40.0,
                width: 78.0,
                height: 78.0,
                alignment: Alignment.center,
                child: initials.isNotEmpty
                    ? Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 24.0,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                          color: WahanaColors.maroon,
                        ),
                      )
                    : const WahanaIcon(
                        WahanaIconType.user,
                        size: 36.0,
                        color: WahanaColors.ink,
                      ),
              ),
              const SizedBox(height: 12.0),
              Text(
                _profile.salesName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18.0,
                  fontWeight: FontWeight.w600,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 8.0),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6.0,
                runSpacing: 6.0,
                children: [
                  _buildProfileBadge(
                    label: _profile.salesCode,
                    bgColor: const Color(0x16A0243C),
                    textColor: WahanaColors.maroon,
                  ),
                  _buildProfileBadge(
                    label: _profile.formattedRoleBadge,
                    bgColor: WahanaColors.skeleton,
                    textColor: WahanaColors.ink,
                  ),
                  _buildProfileBadge(
                    label: isActive ? 'AKTIF' : 'NON-AKTIF',
                    bgColor: isActive
                        ? const Color(0x1A1F6B45)
                        : const Color(0x1AA0243C),
                    textColor:
                        isActive ? WahanaColors.success : WahanaColors.maroon,
                  ),
                ],
              ),
            ],
          ),
        ),

        // 2. Kartu Akun & Kontak
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'AKUN & KONTAK',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.9,
                  color: WahanaColors.maroon,
                ),
              ),
              const SizedBox(height: 8.0),
              _buildProfileDetailRow(
                label: 'ID Akun',
                value: userSalesIdText,
              ),
              _buildProfileDivider(),
              _buildProfileDetailRow(
                label: 'Kode Sales',
                value: _profile.salesCode,
              ),
              _buildProfileDivider(),
              _buildProfileDetailRow(
                label: 'Email',
                value: _profile.userEmail,
              ),
              _buildProfileDivider(),
              _buildProfileDetailRow(
                label: 'No. Telepon',
                value: _profile.phone,
              ),
              if (_profile.bakulkuPhone != '-') ...[
                _buildProfileDivider(),
                _buildProfileDetailRow(
                  label: 'No. Digipos',
                  value: _profile.formattedDigipos,
                ),
              ],
            ],
          ),
        ),

        // 3. Kartu Wilayah & Gudang Kanvas
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'WILAYAH & GUDANG',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.9,
                  color: WahanaColors.maroon,
                ),
              ),
              const SizedBox(height: 8.0),
              _buildProfileDetailRow(
                label: 'Cluster',
                value: _profile.formattedClusterLabel,
                subValue: _profile.clusterCode.isNotEmpty
                    ? _profile.clusterCode
                    : null,
              ),
              _buildProfileDivider(),
              _buildProfileDetailRow(
                label: 'TAP',
                value: _profile.tapName,
                subValue:
                    _profile.tapCode.isNotEmpty ? _profile.tapCode : null,
              ),
              _buildProfileDivider(),
              _buildProfileDetailRow(
                label: 'Gudang Sales',
                value: _profile.warehouseName,
                subValue:
                    warehouseSubtitle.isNotEmpty ? warehouseSubtitle : null,
              ),
            ],
          ),
        ),

        // 4. Kartu Sisa Limit Kanvas (Plafon)
        if (_profile.salesLimit > 0)
          NeuBox(
            style: NeuStyle.raised,
            radius: 18.0,
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 14.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Sisa limit kanvas',
                        style: TextStyle(
                          fontSize: 13.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    ),
                    Text(
                      _formatRupiah(_profile.sisaLimit),
                      style: const TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.ink,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8.0),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4.0),
                  child: SizedBox(
                    height: 6.0,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(color: WahanaColors.skeleton),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: limitRatio,
                          child: Container(color: WahanaColors.maroon),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6.0),
                Text(
                  'Plafon total ${_formatRupiah(_profile.salesLimit)}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 11.0,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),

        // 5. Tombol Ubah Password
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          interactive: true,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
          onTap: _openChangePasswordSheet,
          child: Row(
            children: const [
              WahanaIcon(
                WahanaIconType.lock,
                size: 18.0,
                color: WahanaColors.maroon,
              ),
              SizedBox(width: 10.0),
              Expanded(
                child: Text(
                  'Ubah password',
                  style: TextStyle(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w500,
                    color: WahanaColors.ink,
                  ),
                ),
              ),
              Text(
                'Atur',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: WahanaColors.maroon,
                ),
              ),
            ],
          ),
        ),

        // 6. Tombol Keluar Ringkas di Bawah Profil
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          interactive: true,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
          onTap: _performLogout,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              WahanaIcon(
                WahanaIconType.logout,
                size: 18.0,
                color: WahanaColors.maroon,
              ),
              SizedBox(width: 8.0),
              Text(
                'Keluar dari akun',
                style: TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w500,
                  color: WahanaColors.maroon,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileBadge({
    required String label,
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10.0),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.0,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildProfileDivider() {
    return Container(
      height: 1.0,
      margin: const EdgeInsets.symmetric(vertical: 9.0),
      color: const Color(0xFFDCE1EE),
    );
  }

  Widget _buildProfileDetailRow({
    required String label,
    required String value,
    String? subValue,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 98.0,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: WahanaColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8.0),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w500,
                  color: WahanaColors.ink,
                ),
              ),
              if (subValue != null && subValue.isNotEmpty) ...[
                const SizedBox(height: 1.5),
                Text(
                  subValue,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 11.0,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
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

class _ChangePwdOutcome {
  final String message;
  final bool unauthorized;

  const _ChangePwdOutcome({
    required this.message,
    this.unauthorized = false,
  });
}

class _ChangePasswordSheet extends StatefulWidget {
  final String token;

  const _ChangePasswordSheet({required this.token});

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet>
    with SingleTickerProviderStateMixin {
  final TextEditingController _oldCtrl = TextEditingController();
  final TextEditingController _newCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();

  final FocusNode _oldFocus = FocusNode();
  final FocusNode _newFocus = FocusNode();
  final FocusNode _confirmFocus = FocusNode();

  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnim;
  int _shakeFieldIndex = -1; // 0 = old, 1 = new, 2 = confirm

  bool _showOld = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _isSubmitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -11.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -11.0, end: 11.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 11.0, end: -8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -8.0, end: 8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: -4.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -4.0, end: 4.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 4.0, end: 0.0), weight: 1),
    ]).animate(_shakeController);
  }

  /// Pesan validasi langsung (real-time) saat user mengetik.
  ({String text, Color color})? _computeLiveFeedback() {
    if (_submitError != null && _submitError!.isNotEmpty) {
      return (text: _submitError!, color: WahanaColors.maroon);
    }

    final String oldVal = _oldCtrl.text;
    final String newVal = _newCtrl.text;
    final String confirmVal = _confirmCtrl.text;

    // Jika mulai mengisi password baru/konfirmasi tapi password lama belum diisi
    if (oldVal.isEmpty && (newVal.isNotEmpty || confirmVal.isNotEmpty)) {
      return (
        text: 'Masukkan password lama terlebih dahulu.',
        color: WahanaColors.maroon,
      );
    }

    if (newVal.isNotEmpty && newVal.length < 6) {
      return (
        text: 'Password baru minimal 6 karakter.',
        color: WahanaColors.maroon,
      );
    }

    if (oldVal.isNotEmpty && newVal.isNotEmpty && oldVal == newVal) {
      return (
        text: 'Password baru tidak boleh sama dengan password lama.',
        color: WahanaColors.maroon,
      );
    }

    if (confirmVal.isNotEmpty) {
      if (confirmVal != newVal) {
        return (
          text: 'Ulangi password baru belum sama dengan password baru.',
          color: WahanaColors.maroon,
        );
      }
      if (newVal.length >= 6) {
        return (
          text: 'Konfirmasi password baru sudah cocok.',
          color: WahanaColors.success,
        );
      }
    }

    return null;
  }

  void _triggerFieldError(String message, int fieldIndex, FocusNode focus) {
    setState(() {
      _submitError = message;
      _shakeFieldIndex = fieldIndex;
    });
    focus.requestFocus();
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!disableAnimations) {
      _shakeController.forward(from: 0.0);
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    final String oldVal = _oldCtrl.text;
    final String newVal = _newCtrl.text;
    final String confirmVal = _confirmCtrl.text;

    if (oldVal.isEmpty) {
      _triggerFieldError(
        'Masukkan password lama terlebih dahulu.',
        0,
        _oldFocus,
      );
      return;
    }

    if (newVal.isEmpty) {
      _triggerFieldError('Masukkan password baru terlebih dahulu.', 1, _newFocus);
      return;
    }

    if (newVal.length < 6) {
      _triggerFieldError('Password baru minimal 6 karakter.', 1, _newFocus);
      return;
    }

    if (newVal == oldVal) {
      _triggerFieldError(
        'Password baru tidak boleh sama dengan password lama.',
        1,
        _newFocus,
      );
      return;
    }

    if (confirmVal.isEmpty || confirmVal != newVal) {
      _triggerFieldError(
        'Ulangi password baru belum sama dengan password baru.',
        2,
        _confirmFocus,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _submitError = null;
      _isSubmitting = true;
    });

    try {
      final String msg = await ApiClient.changePassword(
        token: widget.token,
        currentPassword: oldVal,
        newPassword: newVal,
        confirmPassword: confirmVal,
      );
      if (!mounted) return;
      Navigator.of(context).pop(_ChangePwdOutcome(message: msg));
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        Navigator.of(context).pop(
          _ChangePwdOutcome(message: err.message, unauthorized: true),
        );
        return;
      }
      setState(() => _isSubmitting = false);
      final String f = err.field.toLowerCase();
      if (f.contains('confirmation')) {
        _triggerFieldError(err.message, 2, _confirmFocus);
      } else if (f.contains('new')) {
        _triggerFieldError(err.message, 1, _newFocus);
      } else {
        _triggerFieldError(err.message, 0, _oldFocus);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _triggerFieldError('Terjadi kesalahan: $e', 0, _oldFocus);
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    _oldFocus.dispose();
    _newFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
    final ({String text, Color color})? feedback = _computeLiveFeedback();
    final bool oldFilled = _oldCtrl.text.isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardBottom),
      child: Container(
        decoration: const BoxDecoration(
          color: WahanaColors.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28.0)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40.0,
                    height: 4.0,
                    decoration: BoxDecoration(
                      color: WahanaColors.shadowDark,
                      borderRadius: BorderRadius.circular(2.0),
                    ),
                  ),
                ),
                const SizedBox(height: 16.0),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ubah password',
                            style: TextStyle(
                              fontSize: 19.0,
                              fontWeight: FontWeight.w600,
                              color: WahanaColors.ink,
                            ),
                          ),
                          SizedBox(height: 2.0),
                          Text(
                            'Masukkan password lama lalu buat password baru.',
                            style: TextStyle(
                              fontSize: 12.0,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(20.0),
                      onTap: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 6.0,
                        ),
                        child: Text(
                          'Batal',
                          style: TextStyle(
                            fontSize: 13.0,
                            fontWeight: FontWeight.w500,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16.0),

                // 1. Password Lama
                _buildPasswordField(
                  fieldIndex: 0,
                  label: 'Password lama',
                  hint: 'Masukkan password saat ini',
                  controller: _oldCtrl,
                  focusNode: _oldFocus,
                  visible: _showOld,
                  enabled: !_isSubmitting,
                  textInputAction: TextInputAction.next,
                  onToggleVisible: () => setState(() => _showOld = !_showOld),
                  onSubmitted: () => _newFocus.requestFocus(),
                ),
                const SizedBox(height: 12.0),

                // 2. Password Baru (aktif penuh setelah password lama mulai diisi)
                Opacity(
                  opacity: oldFilled ? 1.0 : 0.65,
                  child: _buildPasswordField(
                    fieldIndex: 1,
                    label: 'Password baru',
                    hint: 'Minimal 6 karakter',
                    controller: _newCtrl,
                    focusNode: _newFocus,
                    visible: _showNew,
                    enabled: !_isSubmitting,
                    textInputAction: TextInputAction.next,
                    onToggleVisible: () => setState(() => _showNew = !_showNew),
                    onSubmitted: () => _confirmFocus.requestFocus(),
                  ),
                ),
                const SizedBox(height: 12.0),

                // 3. Ulangi Password Baru
                Opacity(
                  opacity: (oldFilled && _newCtrl.text.isNotEmpty) ? 1.0 : 0.65,
                  child: _buildPasswordField(
                    fieldIndex: 2,
                    label: 'Ulangi password baru',
                    hint: 'Ketik ulang password baru',
                    controller: _confirmCtrl,
                    focusNode: _confirmFocus,
                    visible: _showConfirm,
                    enabled: !_isSubmitting,
                    textInputAction: TextInputAction.done,
                    onToggleVisible: () =>
                        setState(() => _showConfirm = !_showConfirm),
                    onSubmitted: _submit,
                  ),
                ),

                // Info validasi real-time / error inline
                Container(
                  constraints: const BoxConstraints(minHeight: 24.0),
                  margin: const EdgeInsets.only(
                    left: 6.0,
                    right: 6.0,
                    top: 10.0,
                    bottom: 4.0,
                  ),
                  alignment: Alignment.centerLeft,
                  child: feedback != null
                      ? Text(
                          feedback.text,
                          style: TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w500,
                            color: feedback.color,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),

                // Tombol Simpan Password
                NeuBox(
                  style: NeuStyle.accent,
                  radius: 16.0,
                  height: 70.0,
                  interactive: true,
                  enabled: !_isSubmitting,
                  alignment: Alignment.center,
                  onTap: _submit,
                  child: _isSubmitting
                      ? const DotsLoadingView(color: WahanaColors.white)
                      : const Text(
                          'Simpan password',
                          style: TextStyle(
                            fontSize: 15.0,
                            fontWeight: FontWeight.w500,
                            color: WahanaColors.white,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required int fieldIndex,
    required String label,
    required String hint,
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool visible,
    required bool enabled,
    required TextInputAction textInputAction,
    required VoidCallback onToggleVisible,
    required VoidCallback onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6.0, bottom: 5.0),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.0,
              fontWeight: FontWeight.w500,
              color: WahanaColors.ink,
            ),
          ),
        ),
        AnimatedBuilder(
          animation: _shakeAnim,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(
                _shakeFieldIndex == fieldIndex ? _shakeAnim.value : 0.0,
                0.0,
              ),
              child: child,
            );
          },
          child: NeuBox(
            style: NeuStyle.inset,
            radius: 16.0,
            height: 50.0,
            padding: const EdgeInsets.only(left: 16.0, right: 4.0),
            child: Row(
              children: [
                const WahanaIcon(
                  WahanaIconType.lock,
                  size: 19.0,
                  color: WahanaColors.maroon,
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    enabled: enabled,
                    obscureText: !visible,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: textInputAction,
                    style: const TextStyle(
                      fontSize: 14.0,
                      color: WahanaColors.ink,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: hint,
                      hintStyle: const TextStyle(
                        fontSize: 13.5,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                    onChanged: (_) {
                      setState(() {
                        if (_submitError != null) _submitError = null;
                      });
                    },
                    onSubmitted: (_) => onSubmitted(),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(24.0),
                  onTap: enabled ? onToggleVisible : null,
                  child: SizedBox(
                    width: 44.0,
                    height: 44.0,
                    child: Center(
                      child: WahanaIcon(
                        visible ? WahanaIconType.eyeOff : WahanaIconType.eye,
                        size: 19.0,
                        color: WahanaColors.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Bottom Sheet Light Neumorphism untuk menampilkan daftar Sub-Menu Detail
/// apabila sebuah Header Menu memiliki item detail aktif dari database.
class _MenuDetailsSheet extends StatelessWidget {
  final MobileMenuHeader header;

  const _MenuDetailsSheet({required this.header});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WahanaColors.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.0)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40.0,
                    height: 4.0,
                    decoration: BoxDecoration(
                      color: WahanaColors.shadowDark,
                      borderRadius: BorderRadius.circular(2.0),
                    ),
                  ),
                ),
                const SizedBox(height: 16.0),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6.0),
                  child: Row(
                    children: [
                      NeuBox(
                        style: NeuStyle.inset,
                        radius: 14.0,
                        width: 44.0,
                        height: 44.0,
                        alignment: Alignment.center,
                        child: DynamicMenuIcon(
                          iconType: header.iconType,
                          iconValue: header.iconValue,
                          resolvedSvgPath: header.resolvedSvgPath,
                          size: 22.0,
                          color: WahanaColors.maroon,
                        ),
                      ),
                      const SizedBox(width: 12.0),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              header.title,
                              style: const TextStyle(
                                fontSize: 18.0,
                                fontWeight: FontWeight.w600,
                                color: WahanaColors.ink,
                              ),
                            ),
                            if (header.subtitle != null &&
                                header.subtitle!.isNotEmpty) ...[
                              const SizedBox(height: 2.0),
                              Text(
                                header.subtitle!,
                                style: const TextStyle(
                                  fontSize: 12.0,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(20.0),
                        onTap: () => Navigator.of(context).pop(),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10.0,
                            vertical: 6.0,
                          ),
                          child: Text(
                            'Tutup',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12.0),
                for (final MobileMenuDetail dtl in header.details)
                  Opacity(
                    opacity: dtl.isEnabled ? 1.0 : 0.62,
                    child: NeuBox(
                      style: NeuStyle.raised,
                      radius: 18.0,
                      customDepth: 4.0,
                      interactive: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14.0,
                        vertical: 12.0,
                      ),
                      onTap: () => Navigator.of(context).pop(dtl),
                      child: Row(
                        children: [
                          NeuBox(
                            style: NeuStyle.inset,
                            radius: 12.0,
                            width: 40.0,
                            height: 40.0,
                            alignment: Alignment.center,
                            child: DynamicMenuIcon(
                              iconType: dtl.iconType,
                              iconValue: dtl.iconValue,
                              resolvedSvgPath: dtl.resolvedSvgPath,
                              size: 20.0,
                              color: dtl.isEnabled
                                  ? WahanaColors.maroon
                                  : WahanaColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 12.0),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        dtl.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14.0,
                                          fontWeight: FontWeight.w500,
                                          color: dtl.isEnabled
                                              ? WahanaColors.ink
                                              : WahanaColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    if (dtl.badgeText != null &&
                                        dtl.badgeText!.isNotEmpty) ...[
                                      const SizedBox(width: 6.0),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6.0,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: WahanaColors.maroon,
                                          borderRadius:
                                              BorderRadius.circular(8.0),
                                        ),
                                        child: Text(
                                          dtl.badgeText!,
                                          style: const TextStyle(
                                            fontSize: 9.0,
                                            fontWeight: FontWeight.w700,
                                            color: WahanaColors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (dtl.subtitle != null &&
                                    dtl.subtitle!.isNotEmpty) ...[
                                  const SizedBox(height: 2.0),
                                  Text(
                                    dtl.subtitle!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: WahanaColors.textSecondary,
                                    ),
                                  ),
                                ],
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
        ),
      ),
    );
  }
}
