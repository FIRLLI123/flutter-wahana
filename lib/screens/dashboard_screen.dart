import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../config/app_version.dart';
import '../models/dashboard_summary.dart';
import '../models/mobile_menu.dart';
import '../models/mobile_stats_models.dart';
import '../models/order_flow_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dashboard_home_components.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/force_update_dialog.dart';
import '../widgets/glass_tab_bar.dart';
import '../widgets/gradient_tile_menu_icon.dart';
import '../widgets/neu_box.dart';
import '../widgets/printer_settings_sheet.dart';
import '../widgets/skeleton_view.dart';
import '../widgets/slime_refresh_view.dart';
import '../widgets/target_ring_view.dart';
import '../widgets/wahana_icons.dart';
import 'consignment_screen.dart';
import 'customer_search_screen.dart';
import 'login_screen.dart';
import 'outlet_list_screen.dart';
import 'receivables_screen.dart';
import 'sales_history_screen.dart';
import 'sales_stock_movement_screen.dart';
import 'sales_stock_request_screen.dart';
import 'spv_stock_approval_screen.dart';
import 'stock_balance_screen.dart';
import 'stock_mutation_screen.dart';
import 'visit_call_plan_screen.dart';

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
  static const int _loadTimeoutMs = 10000;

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
  DashboardSummary? _summary;
  bool _loadingDashboard = true;
  bool _loadFailed = false;
  int _counterFromAmount = 0;
  int _counterToAmount = 0;

  int _activeTab = 0;
  bool _skeletonDone = false;
  bool _appResumed = true;
  int _homePlayTrigger = 0;
  int _statsPlayTrigger = 0;

  // State Tab 1: Statistik Dinamis
  String _statsPeriod = '7D'; // 7D | THIS_MONTH | LAST_MONTH
  bool _loadingStats = false;
  String? _statsError;
  MobileStatsResponse? _statsData;

  // State Tab Notifikasi (Aktivitas Sales: Hari Ini, Kemarin, 7 Hari)
  String _activityFilter = 'today'; // 'today' | 'yesterday' | '7days'
  bool _loadingActivities = false;
  int _actCountToday = 0;
  int _actCountYesterday = 0;
  int _actCountSevenDays = 0;
  int _notifSeenTodayCount = 0;
  List<SalesActivityItem> _activities = const [];
  int _spvPendingStockRequests = 0;

  SavedPrinterConfig _savedPrinter = const SavedPrinterConfig(
    name: '',
    macAddress: '',
  );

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
      duration: const Duration(milliseconds: 700),
    );
    _counterAnim = CurvedAnimation(
      parent: _counterController,
      curve: Curves.decelerate,
    );

    _initializeSessionAndProfile();

    _skeletonTimer = Timer(
      const Duration(milliseconds: _loadTimeoutMs),
      () {
        if (!mounted) return;
        if (_loadingDashboard && _summary == null) {
          setState(() {
            _loadingDashboard = false;
            _skeletonDone = true;
            _loadFailed = true;
          });
        }
      },
    );
  }

  void _animateCounterTo(int newTarget, {required bool isRefresh}) {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final int currentDisplayed =
        (_counterFromAmount + (_counterToAmount - _counterFromAmount) * _counterAnim.value)
            .round();
    _counterFromAmount = isRefresh ? currentDisplayed : 0;
    _counterToAmount = newTarget;
    _counterController.duration = Duration(milliseconds: isRefresh ? 400 : 700);
    if (disableAnimations) {
      _counterController.value = 1.0;
    } else {
      _counterController.forward(from: 0.0);
    }
  }

  void _showRefreshFailedSnackBar() {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Expanded(
              child: Text(
                'Gagal memperbarui',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.0, color: WahanaColors.white),
              ),
            ),
            const SizedBox(width: 8.0),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                messenger.hideCurrentSnackBar();
                unawaited(_refreshFromServer());
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                child: Text(
                  'Coba lagi',
                  style: TextStyle(
                    fontSize: 13.0,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.accent,
                  ),
                ),
              ),
            ),
          ],
        ),
        backgroundColor: WahanaColors.cardDark,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(18.0, 0.0, 18.0, 86.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.0),
        ),
        duration: const Duration(seconds: 4),
      ),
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
    final SavedPrinterConfig savedPrinter =
        await SessionManager.getSavedPrinter();
    final DashboardSummary? cachedSummary =
        await SessionManager.getCachedDashboardSummary();
    final int seenToday = await SessionManager.getNotifSeenCountToday();
    if (!mounted) return;

    final bool hasCache = cachedSummary != null;
    setState(() {
      _profile = cached;
      _menus = cachedMenus;
      _savedPrinter = savedPrinter;
      _notifSeenTodayCount = seenToday;
      if (hasCache) {
        _summary = cachedSummary;
        _loadingDashboard = false;
        _skeletonDone = true;
        _loadFailed = false;
        _homePlayTrigger++;
      }
    });
    if (hasCache) {
      _animateCounterTo(cachedSummary.salesTodayAmount, isRefresh: false);
    }

    try {
      final MeSyncResult sync = await ApiClient.fetchMeWithMenus(token);
      if (!mounted) return;
      final DashboardSummary resolvedSummary = sync.dashboard ??
          DashboardSummary(
            companyName: WahanaStrings.tagline,
            salesName: sync.profile.salesName,
            salesCode: sync.profile.salesCode,
            clusterName: sync.profile.clusterName,
          );
      await SessionManager.updateProfile(
        sync.profile,
        menus: sync.menus,
        dashboard: resolvedSummary,
      );
      if (!mounted) return;
      final bool wasLoaded = _summary != null;
      _skeletonTimer?.cancel();
      setState(() {
        _profile = sync.profile;
        if (sync.menus != null) {
          _menus = sync.menus!;
        }
        _summary = resolvedSummary;
        _loadingDashboard = false;
        _skeletonDone = true;
        _loadFailed = false;
        if (!wasLoaded) {
          _homePlayTrigger++;
        }
      });
      _animateCounterTo(
        resolvedSummary.salesTodayAmount,
        isRefresh: wasLoaded,
      );
      unawaited(_loadSalesActivities(_activityFilter, silent: true));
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
        return;
      }
      _skeletonTimer?.cancel();
      if (_summary != null) {
        _showRefreshFailedSnackBar();
      } else {
        setState(() {
          _loadingDashboard = false;
          _skeletonDone = true;
          _loadFailed = true;
        });
      }
    } catch (_) {
      if (!mounted) return;
      _skeletonTimer?.cancel();
      if (_summary != null) {
        _showRefreshFailedSnackBar();
      } else {
        setState(() {
          _loadingDashboard = false;
          _skeletonDone = true;
          _loadFailed = true;
        });
      }
    }
  }

  /// Muat ulang profil, menu, dan ringkasan dashboard dari server.
  Future<bool> _refreshFromServer({bool silent = false}) async {
    final String? token = await SessionManager.getToken();
    if (!mounted) return false;
    if (token == null) {
      _navigateToLogin();
      return false;
    }

    if (!silent && _summary == null) {
      setState(() {
        _loadingDashboard = true;
        _loadFailed = false;
      });
    }

    try {
      final MeSyncResult sync = await ApiClient.fetchMeWithMenus(token);
      if (!mounted) return false;
      final DashboardSummary resolvedSummary = sync.dashboard ??
          DashboardSummary(
            companyName: WahanaStrings.tagline,
            salesName: sync.profile.salesName,
            salesCode: sync.profile.salesCode,
            clusterName: sync.profile.clusterName,
          );
      await SessionManager.updateProfile(
        sync.profile,
        menus: sync.menus,
        dashboard: resolvedSummary,
      );
      if (!mounted) return false;
      final bool hadSummary = _summary != null;
      setState(() {
        _profile = sync.profile;
        if (sync.menus != null) {
          _menus = sync.menus!;
        }
        _summary = resolvedSummary;
        _loadingDashboard = false;
        _skeletonDone = true;
        _loadFailed = false;
        if (_activeTab == 0) {
          _homePlayTrigger++;
        } else if (_activeTab == 1) {
          _statsPlayTrigger++;
        }
      });
      if (_activeTab == 0) {
        _animateCounterTo(
          resolvedSummary.salesTodayAmount,
          isRefresh: hadSummary,
        );
      } else if (_activeTab == 2) {
        await _loadSalesActivities(_activityFilter, silent: true);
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
        return false;
      }
      if (!silent) {
        if (_summary != null) {
          _showRefreshFailedSnackBar();
        } else {
          setState(() {
            _loadingDashboard = false;
            _skeletonDone = true;
            _loadFailed = true;
          });
        }
      }
      return false;
    } catch (_) {
      if (!mounted) return false;
      if (!silent) {
        if (_summary != null) {
          _showRefreshFailedSnackBar();
        } else {
          setState(() {
            _loadingDashboard = false;
            _skeletonDone = true;
            _loadFailed = true;
          });
        }
      }
      return false;
    }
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

    if (index == 1) {
      unawaited(_loadStats(_statsPeriod));
    }

    if (index == 2) {
      _markNotificationsRead();
      unawaited(_loadSalesActivities(_activityFilter));
    }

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

  Future<void> _openPrinterSettings() async {
    final updated = await PrinterSettingsSheet.show(
      context,
      salesName: _profile.salesName,
    );
    if (!mounted) return;
    final latest = updated ?? await SessionManager.getSavedPrinter();
    if (!mounted) return;
    setState(() => _savedPrinter = latest);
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

  Future<void> _confirmLogoutDialog() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WahanaColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18.0),
        ),
        title: const Text(
          'Keluar dari akun?',
          style: TextStyle(
            fontSize: 17.0,
            fontWeight: FontWeight.w700,
            color: WahanaColors.textPrimary,
          ),
        ),
        content: const Text(
          'Sesi Anda akan dihapus dan Anda perlu masuk kembali untuk melanjutkan.',
          style: TextStyle(
            fontSize: 13.5,
            color: WahanaColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Batal',
              style: TextStyle(
                color: WahanaColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: WahanaColors.primary,
              foregroundColor: WahanaColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.0),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Keluar',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _performLogout();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool resumed = state == AppLifecycleState.resumed;
    if (_appResumed != resumed && mounted) {
      setState(() => _appResumed = resumed);
      if (resumed) {
        unawaited(_refreshFromServer(silent: true));
        unawaited(
          ForceUpdateDialog.showIfNeeded(
            context,
            respectOptionalDismiss: true,
          ),
        );
      }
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

  int get _totalTodayNotifCount {
    final int fromSummary = _summary?.unreadNotifCount ?? 0;
    return fromSummary > _actCountToday ? fromSummary : _actCountToday;
  }

  int get _unreadNotifBadgeCount {
    if (_activeTab == 2) return 0;
    final int total = _totalTodayNotifCount;
    int diff = 0;
    if (total > 0) {
      diff = _notifSeenTodayCount > total ? total : (total - _notifSeenTodayCount);
      if (diff < 0) diff = 0;
    }
    // Khusus SPV: selalu tampilkan tanda merah / badge selama masih ada Request Stok yang perlu ACC
    if (_spvPendingStockRequests > diff) {
      return _spvPendingStockRequests;
    }
    return diff;
  }

  void _markNotificationsRead([int? explicitTotal]) {
    final int total = explicitTotal ?? _totalTodayNotifCount;
    if (total != _notifSeenTodayCount) {
      setState(() => _notifSeenTodayCount = total);
    }
    unawaited(SessionManager.markNotifSeenToday(total));
  }

  @override
  Widget build(BuildContext context) {
    final bool homeHostActive =
        _appResumed && !_loadingDashboard && _summary != null && _activeTab == 0;
    final bool isHomeTab = _activeTab == 0;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final int unreadCount = _unreadNotifBadgeCount;

    final SystemUiOverlayStyle overlayStyle = isHomeTab
        ? const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          )
        : const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: WahanaColors.background,
        body: Stack(
          children: [
            if (isHomeTab)
              Positioned.fill(
                child: Column(
                  children: [
                    DashboardMaroonHeader(
                      companyName: _summary?.companyName ?? WahanaStrings.tagline,
                      onLogoutTap: _confirmLogoutDialog,
                    ),
                    Expanded(
                      child: SlimeRefreshView(
                        enabled: _skeletonDone,
                        scrollController: _scrollController,
                        onRefresh: _refreshFromServer,
                        padding: EdgeInsets.only(bottom: bottomInset + 96.0),
                        child: AnimatedBuilder(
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
                          child: _buildHomeTab(homeHostActive),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Positioned.fill(
                child: SafeArea(
                  bottom: false,
                  child: SlimeRefreshView(
                    enabled: _skeletonDone,
                    scrollController: _scrollController,
                    onRefresh: _refreshFromServer,
                    padding: EdgeInsets.fromLTRB(
                      8.0,
                      0.0,
                      8.0,
                      bottomInset + 96.0,
                    ),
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
              ),

            // Tab bar mengambang di atas isi
            Positioned(
              left: 13.0,
              right: 13.0,
              bottom: bottomInset + 8.0,
              child: GlassTabBar(
                selectedIndex: _activeTab,
                unreadNotifCount: unreadCount,
                onTabSelected: (idx) {
                  if (_skeletonDone) {
                    _showTabContent(idx, animate: true);
                  } else {
                    setState(() => _activeTab = idx);
                  }
                },
              ),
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
    // Memuat tanpa cache -> tampilkan skeleton khusus (header & tab bar tetap normal)
    if (_loadingDashboard && _summary == null) {
      return const DashboardHomeSkeleton();
    }

    // Gagal memuat tanpa cache -> kartu error + menu tetap bisa dipakai
    if (_loadFailed && _summary == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 0.0),
            child: Container(
              decoration: BoxDecoration(
                color: WahanaColors.card,
                borderRadius: BorderRadius.circular(16.0),
                boxShadow: const [
                  BoxShadow(
                    color: WahanaColors.cardShadow,
                    blurRadius: 10.0,
                    offset: Offset(0.0, 3.0),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 18.0,
                vertical: 20.0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Data tidak bisa dimuat',
                    style: TextStyle(
                      fontSize: 15.0,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4.0),
                  const Text(
                    'Periksa koneksi internet Anda lalu coba lagi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12.0),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: WahanaColors.primary,
                      side: const BorderSide(
                        color: WahanaColors.primary,
                        width: 1.4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20.0,
                        vertical: 10.0,
                      ),
                    ),
                    onPressed: () => unawaited(_refreshFromServer()),
                    child: const Text(
                      'Coba lagi',
                      style: TextStyle(
                        fontSize: 13.0,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14.0),
          ..._buildDynamicMenuSection(),
        ],
      );
    }

    final DashboardSummary summary = _summary ??
        DashboardSummary(
          companyName: WahanaStrings.tagline,
          salesName: _profile.salesName,
          salesCode: _profile.salesCode,
          clusterName: _profile.clusterName,
        );

    final String effectiveSalesName =
        summary.salesName.trim().isNotEmpty && summary.salesName != '-'
            ? summary.salesName
            : _profile.salesName;
    final String effectiveSalesCode =
        summary.salesCode.trim().isNotEmpty && summary.salesCode != '-'
            ? summary.salesCode
            : _profile.salesCode;
    final String effectiveClusterLabel =
        summary.clusterName.trim().isNotEmpty && summary.clusterName != '-'
            ? (summary.clusterName.toLowerCase().startsWith('cluster ')
                ? summary.clusterName
                : 'Cluster ${summary.clusterName}')
            : _profile.formattedClusterLabel;

    const int menuDelayStart = 180;
    const int recentDelayStart = 300;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Kartu Penjualan Hari Ini
        Padding(
          padding: const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 0.0),
          child: DashboardSectionStagger(
            delayMs: 0,
            playTrigger: _homePlayTrigger,
            child: AnimatedBuilder(
              animation: _counterAnim,
              builder: (context, _) {
                final int shownAmount = (_counterFromAmount +
                        (_counterToAmount - _counterFromAmount) *
                            _counterAnim.value)
                    .round();
                return DashboardHeroSalesCard(
                  salesName: effectiveSalesName,
                  salesCode: effectiveSalesCode,
                  clusterLabel: effectiveClusterLabel,
                  displayedAmount: shownAmount,
                  actualAmount: summary.salesTodayAmount,
                  qtySold: summary.salesTodayQty,
                  chartValues: summary.chartValues,
                  chartLabels: summary.chartDayLabels,
                  playTrigger: _homePlayTrigger,
                  hostActive: homeHostActive,
                  todayFisikAmount: summary.todayFisikAmount,
                  todayFisikCount: summary.todayFisikCount,
                  todayFisikOutletCount: summary.todayFisikOutletCount,
                  yesterdayTotalAmount: summary.yesterdayTotalAmount,
                );
              },
            ),
          ),
        ),

        // 2. Kartu Target Hari Ini
        Padding(
          padding: const EdgeInsets.fromLTRB(18.0, 10.0, 18.0, 0.0),
          child: DashboardSectionStagger(
            delayMs: 60,
            playTrigger: _homePlayTrigger,
            child: DashboardTargetCard(
              summary: summary,
              playTrigger: _homePlayTrigger,
              onTap: _openVisitCallPlan,
            ),
          ),
        ),

        // 3. Banner Bergerak (Stok Menipis & Info Promo, gaya image.png)
        Padding(
          padding: const EdgeInsets.fromLTRB(18.0, 10.0, 18.0, 0.0),
          child: DashboardSectionStagger(
            delayMs: 120,
            playTrigger: _homePlayTrigger,
            child: DashboardLowStockBanner(
              items: summary.lowStock,
              activePrograms: summary.activePrograms,
              playTrigger: _homePlayTrigger,
              hostActive: homeHostActive,
              onTap: _openStockBalance,
              onProgramTap: () =>
                  _showActiveProgramsSheet(summary.activePrograms),
            ),
          ),
        ),

        // 4. Judul & Grid Menu Dinamis (4 kolom, mengikuti mobile-menus web + ikon bergambar)
        const SizedBox(height: 14.0),
        ..._buildDynamicMenuSection(baseDelayMs: menuDelayStart),

        // 5. Judul & Daftar Transaksi Terakhir (Maks. 5 SO, read-only + tombol Lihat Semua)
        Padding(
          padding: const EdgeInsets.fromLTRB(18.0, 14.0, 18.0, 8.0),
          child: DashboardSectionStagger(
            delayMs: recentDelayStart,
            playTrigger: _homePlayTrigger,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  WahanaStrings.recentTransactions,
                  style: TextStyle(
                    fontSize: 18.0,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.textPrimary,
                  ),
                ),
                GestureDetector(
                  onTap: _openSalesHistory,
                  behavior: HitTestBehavior.opaque,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4.0, horizontal: 2.0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Lihat Semua',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.maroon,
                          ),
                        ),
                        SizedBox(width: 2.0),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16.0,
                          color: WahanaColors.maroon,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18.0),
          child: DashboardSectionStagger(
            delayMs: recentDelayStart + 40,
            playTrigger: _homePlayTrigger,
            child: summary.recentTransactions.isEmpty
                ? Container(
                    height: 48.0,
                    decoration: BoxDecoration(
                      color: WahanaColors.card,
                      borderRadius: BorderRadius.circular(14.0),
                      boxShadow: const [
                        BoxShadow(
                          color: WahanaColors.cardShadow,
                          blurRadius: 8.0,
                          offset: Offset(0.0, 2.0),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 14.0),
                    child: const Text(
                      'Belum ada transaksi hari ini',
                      style: TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w400,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int i = 0;
                          i < summary.recentTransactions.take(5).length;
                          i++) ...[
                        if (i > 0) const SizedBox(height: 8.0),
                        DashboardRecentTransactionTile(
                          item: summary.recentTransactions[i],
                          onTap: null,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildDynamicMenuSection({int baseDelayMs = 180}) {
    if (_menus.isEmpty) {
      return const [];
    }

    final List<Widget> widgets = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(18.0, 0.0, 18.0, 8.0),
        child: DashboardSectionStagger(
          delayMs: baseDelayMs,
          playTrigger: _homePlayTrigger,
          child: const Text(
            WahanaStrings.menuTitle,
            style: TextStyle(
              fontSize: 18.0,
              fontWeight: FontWeight.w700,
              color: WahanaColors.textPrimary,
            ),
          ),
        ),
      ),
    ];

    // Susun grid 4 kolom rapi, tinggi tombol mengikuti isi (aman sampai font 130%)
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < _menus.length; i += 4) {
      final int end = (i + 4 < _menus.length) ? i + 4 : _menus.length;
      final List<MobileMenuHeader> rowItems = _menus.sublist(i, end);

      final List<Widget> cells = <Widget>[];
      for (int c = 0; c < 4; c++) {
        if (c > 0) cells.add(const SizedBox(width: 8.0));
        if (c < rowItems.length) {
          final int globalIndex = i + c;
          cells.add(
            Expanded(
              child: DashboardSectionStagger(
                delayMs: baseDelayMs + 40 + globalIndex * 30,
                playTrigger: _homePlayTrigger,
                child: _buildDynamicMenuCard(
                  rowItems[c],
                  menuIndex: globalIndex,
                ),
              ),
            ),
          );
        } else {
          cells.add(const Expanded(child: SizedBox.shrink()));
        }
      }

      if (rows.isNotEmpty) rows.add(const SizedBox(height: 8.0));
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: cells,
        ),
      );
    }

    widgets.add(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        ),
      ),
    );

    return widgets;
  }

  Widget _buildDynamicMenuCard(MobileMenuHeader menu, {int menuIndex = 0}) {
    final bool locked = !menu.isEnabled;
    final bool narrowScreen = MediaQuery.sizeOf(context).width < 360.0;

    return Opacity(
      opacity: locked ? 0.58 : 1.0,
      child: SpringPressable(
        semanticLabel: menu.title,
        onTap: () => _onHeaderMenuTapped(menu),
        child: Container(
          height: 92.0,
          decoration: BoxDecoration(
            color: WahanaColors.card,
            borderRadius: BorderRadius.circular(14.0),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A252938), // textPrimary alpha 10%
                blurRadius: 6.0,
                offset: Offset(0.0, 2.0),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(4.0, 10.0, 4.0, 4.0),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Positioned.fill(
                child: Column(
                  mainAxisSize: MainAxisSize.max,
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GradientTileEntrance(
                      delayMs: 120 + menuIndex * 45,
                      shouldAnimate: _homePlayTrigger <= 1,
                      child: GradientTileMenuIcon(
                        iconType: menu.iconType,
                        iconValue: menu.iconValue,
                        resolvedSvgPath: menu.resolvedSvgPath,
                        menuCode: menu.code,
                        menuTitle: menu.title,
                        tileSize: 44.0,
                        glyphSize: 28.0,
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    Expanded(
                      child: Text(
                        menu.title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: narrowScreen ? 10.2 : 11.5,
                          fontWeight: FontWeight.w500,
                          height: 1.14,
                          color: locked
                              ? WahanaColors.textSecondary
                              : WahanaColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (menu.badgeText != null && menu.badgeText!.isNotEmpty)
                Positioned(
                  top: -6.0,
                  right: 0.0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5.0,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: WahanaColors.badge,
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
      code: menu.code,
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
      code: detail.code,
      title: detail.title,
      actionType: detail.actionType,
      targetKey: detail.targetKey,
      customMessage: detail.disabledMessage,
    );
  }

  void _showActiveProgramsSheet(List<ActiveProgramBannerItem> programs) {
    if (programs.isEmpty) return;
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
                Text(
                  'Program Event Aktif (${programs.length})',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink,
                  ),
                ),
                const SizedBox(height: 10.0),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final prog in programs)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 9.0),
                            padding: const EdgeInsets.all(13.0),
                            decoration: BoxDecoration(
                              color: WahanaColors.white,
                              borderRadius: BorderRadius.circular(14.0),
                              border: Border.all(
                                color: WahanaColors.logoGreen
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7.0,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: WahanaColors.logoGreenSoft,
                                        borderRadius:
                                            BorderRadius.circular(6.0),
                                      ),
                                      child: Text(
                                        prog.code,
                                        style: const TextStyle(
                                          fontSize: 10.0,
                                          fontWeight: FontWeight.w800,
                                          color: WahanaColors.logoGreenDark,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    if (prog.endDate != null &&
                                        prog.endDate!.isNotEmpty)
                                      Text(
                                        's/d ${prog.endDate}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: WahanaColors.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6.0),
                                Text(
                                  prog.name,
                                  style: const TextStyle(
                                    fontSize: 13.8,
                                    fontWeight: FontWeight.w700,
                                    color: WahanaColors.ink,
                                  ),
                                ),
                                if (prog.description.trim().isNotEmpty) ...[
                                  const SizedBox(height: 3.0),
                                  Text(
                                    prog.description.trim(),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: WahanaColors.textSecondary,
                                    ),
                                  ),
                                ],
                                if (prog.itemNamesPreview.isNotEmpty) ...[
                                  const SizedBox(height: 6.0),
                                  Text(
                                    'Item (${prog.itemsCount}): ${prog.itemNamesPreview}',
                                    style: const TextStyle(
                                      fontSize: 11.2,
                                      fontWeight: FontWeight.w600,
                                      color: WahanaColors.logoGreenDark,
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
        );
      },
    );
  }

  Future<void> _openReceivables() async {
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => const ReceivablesScreen(),
        transitionsBuilder: (_, anim, __, child) {
          final curved =
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0.0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    unawaited(_refreshFromServer(silent: true));
  }

  Future<void> _openStockBalance() async {
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => const StockBalanceScreen(),
        transitionsBuilder: (_, anim, __, child) {
          final curved =
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0.0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    unawaited(_refreshFromServer(silent: true));
  }

  Future<void> _openStockMutation() async {
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => const StockMutationScreen(),
        transitionsBuilder: (_, anim, __, child) {
          final curved =
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0.0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    unawaited(_refreshFromServer(silent: true));
  }

  Future<void> _openVisitCallPlan() async {
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => const VisitCallPlanScreen(),
        transitionsBuilder: (_, anim, __, child) {
          final curved =
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0.0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    unawaited(_refreshFromServer(silent: true));
  }

  Future<void> _openOutletList() async {
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => const OutletListScreen(),
        transitionsBuilder: (_, anim, __, child) {
          final curved =
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0.0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    unawaited(_refreshFromServer(silent: true));
  }

  Future<void> _openSalesHistory() async {
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => const SalesHistoryScreen(),
        transitionsBuilder: (_, anim, __, child) {
          final curved =
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0.0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    unawaited(_refreshFromServer(silent: true));
  }

  Future<void> _executeMenuAction({
    String? code,
    required String title,
    required String actionType,
    String? targetKey,
    String? customMessage,
  }) async {
    final String cleanCode = (code ?? '').trim().toUpperCase();
    final String cleanKey = (targetKey ?? '').trim().toLowerCase();
    final String cleanTitle = title.trim().toLowerCase();

    // Navigasi ke modul Piutang / Outstanding AR (HDR_PIUTANG)
    if (cleanCode == 'HDR_PIUTANG' ||
        cleanKey == 'piutang' ||
        cleanKey == 'receivables' ||
        cleanKey == 'ar' ||
        cleanTitle == 'piutang') {
      await _openReceivables();
      return;
    }

    // Navigasi ke modul Cek Stok Gudang (DTL_STOK_SALES_3)
    if (cleanCode == 'DTL_STOK_SALES_3' ||
        cleanKey == 'stock_balance' ||
        cleanKey == 'stok_gudang' ||
        cleanKey == 'stok' ||
        cleanTitle == 'stok') {
      await _openStockBalance();
      return;
    }

    // Navigasi ke modul Mutasi Stok (DTL_STOK_SALES_2)
    if (cleanCode == 'DTL_STOK_SALES_2' ||
        cleanKey == 'stock_mutation' ||
        cleanKey == 'mutasi_stok' ||
        cleanTitle == 'mutasi stok') {
      await _openStockMutation();
      return;
    }

    // Navigasi ke modul Movement Stok antar Sales (DTL_STOK_SALES_5)
    if (cleanCode == 'DTL_STOK_SALES_5' ||
        cleanKey == 'stock_movement' ||
        cleanKey == 'movement_stok' ||
        cleanTitle == 'movement stok') {
      await _openSalesStockMovement(initialTab: 1);
      return;
    }

    // Navigasi ke modul Request Stok Sales (DTL_STOK_SALES_1)
    if (cleanCode == 'DTL_STOK_SALES_1' ||
        cleanKey == 'stock_request' ||
        cleanKey == 'request_stok' ||
        cleanTitle == 'request stok') {
      await _openSalesStockRequest();
      return;
    }

    // Navigasi ke modul Approval Stok (DTL_STOK_SALES_4)
    // SPV -> Approval Request Stok dari Sales; SALES -> Approval Stok Masuk & History
    if (cleanCode == 'DTL_STOK_SALES_4' ||
        cleanKey == 'stock_request_approval' ||
        cleanKey == 'approval_stok' ||
        cleanTitle == 'approval stok') {
      if (_profile.salesLevel.toUpperCase() == 'SPV') {
        await _openSpvStockApproval();
      } else {
        await _openSalesStockMovement(initialTab: 0);
      }
      return;
    }

    // Navigasi ke modul Kunjungan / Call Plan PJP (HDR_KUNJUNGAN)
    if (cleanCode == 'HDR_KUNJUNGAN' ||
        cleanKey == 'kunjungan' ||
        cleanKey == 'call_plan' ||
        cleanTitle == 'kunjungan') {
      await _openVisitCallPlan();
      return;
    }

    // Navigasi ke modul Daftar Outlet (HDR_OUTLET)
    if (cleanCode == 'HDR_OUTLET' ||
        cleanKey == 'outlet' ||
        cleanKey == 'daftar_outlet' ||
        cleanTitle == 'daftar outlet') {
      await _openOutletList();
      return;
    }

    // Navigasi ke modul Riwayat Penjualan (HDR_HISTORY)
    if (cleanCode == 'HDR_HISTORY' ||
        cleanKey == 'sales_history' ||
        cleanKey == 'riwayat_penjualan' ||
        cleanKey == 'history' ||
        cleanTitle == 'riwayat penjualan') {
      await _openSalesHistory();
      return;
    }

    // Navigasi ke modul Order Fisik (Pencarian Customer -> Dashboard -> Check-in -> SO)
    if (cleanKey == 'order_fisik' ||
        cleanKey == 'fisik' ||
        cleanKey == 'so_fisik' ||
        cleanTitle == 'fisik' ||
        cleanTitle == 'order fisik') {
      await Navigator.of(context).push<void>(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (_, __, ___) => CustomerSearchScreen(
            orderChannel: 'FISIK',
            tapName: _profile.tapName,
          ),
          transitionsBuilder: (_, anim, __, child) {
            final curved =
                CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.05, 0.0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        ),
      );
      if (!mounted) return;
      unawaited(_refreshFromServer(silent: true));
      unawaited(_loadSalesActivities(_activityFilter, silent: true));
      return;
    }

    // Navigasi ke modul Order Deposit (LA & FINPAY) -> gunakan Search & Dashboard Outlet terpadu
    if (cleanKey == 'order_deposit' ||
        cleanKey == 'deposit' ||
        cleanKey == 'so_deposit' ||
        cleanTitle == 'deposit' ||
        cleanTitle == 'order deposit') {
      await Navigator.of(context).push<void>(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (_, __, ___) => CustomerSearchScreen(
            orderChannel: 'DEPOSIT',
            tapName: _profile.tapName,
          ),
          transitionsBuilder: (_, anim, __, child) {
            final curved =
                CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.05, 0.0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        ),
      );
      if (!mounted) return;
      unawaited(_refreshFromServer(silent: true));
      unawaited(_loadSalesActivities(_activityFilter, silent: true));
      return;
    }

    // Navigasi ke modul Konsinyasi (HDR_KONSINYASI)
    if (cleanKey == 'consignment' ||
        cleanKey == 'konsinyasi' ||
        cleanKey == 'hdr_konsinyasi' ||
        cleanTitle == 'konsinyasi') {
      await Navigator.of(context).push<void>(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (_, __, ___) => const ConsignmentScreen(),
          transitionsBuilder: (_, anim, __, child) {
            final curved =
                CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.05, 0.0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        ),
      );
      if (!mounted) return;
      unawaited(_refreshFromServer(silent: true));
      unawaited(_loadSalesActivities(_activityFilter, silent: true));
      return;
    }

    if (customMessage != null && customMessage.isNotEmpty) {
      _showCustomInfoSnackBar(customMessage);
      return;
    }
    _showComingSoonToast(title);
  }

  Future<void> _loadSalesActivities(
    String filter, {
    bool silent = false,
  }) async {
    final String? token = await SessionManager.getToken();
    if (!mounted || token == null) return;

    if (!silent) {
      setState(() {
        _activityFilter = filter;
        _loadingActivities = true;
      });
    } else if (_activityFilter != filter) {
      setState(() => _activityFilter = filter);
    }

    try {
      final res = await ApiClient.fetchActivities(
        token: token,
        filter: filter,
      );
      if (!mounted) return;
      setState(() {
        _activityFilter = res.filter;
        _actCountToday = res.todayCount;
        _actCountYesterday = res.yesterdayCount;
        _actCountSevenDays = res.sevenDaysCount;
        _spvPendingStockRequests = res.spvPendingStockRequests;
        _activities = res.activities;
        _loadingActivities = false;
      });
      if (_activeTab == 2) {
        final int latestTotal = res.todayCount > (_summary?.unreadNotifCount ?? 0)
            ? res.todayCount
            : (_summary?.unreadNotifCount ?? 0);
        _markNotificationsRead(latestTotal);
      }
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
        return;
      }
      setState(() => _loadingActivities = false);
    } catch (_) {
      if (mounted) {
        setState(() => _loadingActivities = false);
      }
    }
  }

  Future<void> _openSalesStockRequest() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const SalesStockRequestScreen()),
    );
    if (!mounted) return;
    unawaited(_loadSalesActivities(_activityFilter, silent: true));
  }

  Future<void> _openSalesStockMovement({int initialTab = 1}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SalesStockMovementScreen(initialTab: initialTab),
      ),
    );
    if (!mounted) return;
    unawaited(_refreshFromServer(silent: true));
    unawaited(_loadSalesActivities(_activityFilter, silent: true));
  }

  Future<void> _openSpvStockApproval() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const SpvStockApprovalScreen()),
    );
    if (!mounted) return;
    unawaited(_loadSalesActivities(_activityFilter, silent: true));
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

  // ==================== TAB 1: STATISTIK DINAMIS ====================
  Future<void> _loadStats(String period) async {
    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null || token.isEmpty) return;

    setState(() {
      _statsPeriod = period;
      _loadingStats = true;
      _statsError = null;
    });

    try {
      final res = await ApiClient.fetchStats(token: token, period: period);
      if (!mounted) return;
      setState(() {
        _statsData = res;
        _loadingStats = false;
        _statsError = null;
        _statsPlayTrigger++;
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
        _loadingStats = false;
        _statsError = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStats = false;
        _statsError = 'Gagal memuat statistik: $e';
      });
    }
  }

  void _showStatsScopeInfoSheet() {
    HapticFeedback.selectionClick();
    final level = _statsData?.salesLevel ?? _profile.salesLevel;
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
                  'Cakupan Statistik per Jabatan',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink,
                  ),
                ),
                const SizedBox(height: 10.0),
                for (final row in const [
                  ('SALES', 'Statistik omzet, kunjungan & produk pribadi.'),
                  ('SPV', 'Statistik gabungan tim sales binaan (1 TAP).'),
                  ('BM', 'Statistik gabungan seluruh sales dalam 1 TAP.'),
                  ('GM', 'Statistik gabungan seluruh sales dalam 1 Cluster.'),
                ])
                  Container(
                    margin: const EdgeInsets.only(bottom: 7.0),
                    padding: const EdgeInsets.all(10.0),
                    decoration: BoxDecoration(
                      color: level == row.$1
                          ? WahanaColors.logoGreenSoft
                          : WahanaColors.white,
                      borderRadius: BorderRadius.circular(12.0),
                      border: Border.all(
                        color: level == row.$1
                            ? WahanaColors.logoGreen.withValues(alpha: 0.6)
                            : const Color(0xFFE2E6F0),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8.0,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: level == row.$1
                                ? WahanaColors.logoGreenDark
                                : WahanaColors.skeleton,
                            borderRadius: BorderRadius.circular(7.0),
                          ),
                          child: Text(
                            row.$1,
                            style: TextStyle(
                              fontSize: 10.2,
                              fontWeight: FontWeight.w700,
                              color: level == row.$1
                                  ? WahanaColors.white
                                  : WahanaColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9.0),
                        Expanded(
                          child: Text(
                            row.$2,
                            style: const TextStyle(
                              fontSize: 11.5,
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
        );
      },
    );
  }

  String _compactRupiah(int amount) {
    if (amount >= 1000000000) {
      return '${(amount / 1000000000).toStringAsFixed(1)} M';
    }
    if (amount >= 1000000) {
      final double jt = amount / 1000000.0;
      return '${jt.toStringAsFixed(jt >= 10 ? 1 : 2).replaceAll('.', ',')} jt';
    }
    if (amount >= 1000) {
      return '${(amount / 1000).round()} rb';
    }
    return '$amount';
  }

  Widget _buildStatsTab() {
    final stats = _statsData;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header + Info Scope (i)
          Padding(
            padding: const EdgeInsets.fromLTRB(4.0, 8.0, 4.0, 10.0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        WahanaStrings.tabStats,
                        style: TextStyle(
                          fontSize: 20.0,
                          fontWeight: FontWeight.w800,
                          color: WahanaColors.ink,
                        ),
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        stats != null
                            ? '${stats.scopeLabel} • ${stats.periodLabel}'
                            : 'Memuat statistik...',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                NeuBox(
                  style: NeuStyle.raised,
                  radius: 13.0,
                  width: 38.0,
                  height: 38.0,
                  interactive: true,
                  alignment: Alignment.center,
                  onTap: _showStatsScopeInfoSheet,
                  child: const Icon(
                    Icons.info_outline_rounded,
                    size: 18.5,
                    color: WahanaColors.logoGreenDark,
                  ),
                ),
              ],
            ),
          ),

          // Filter Periode: 7 Hari | Bulan Ini | Bulan Lalu
          NeuBox(
            style: NeuStyle.inset,
            radius: 15.0,
            padding: const EdgeInsets.all(4.0),
            child: Row(
              children: [
                for (final item in const [
                  ('7D', '7 Hari'),
                  ('THIS_MONTH', 'Bulan Ini'),
                  ('LAST_MONTH', 'Bulan Lalu'),
                ])
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (_statsPeriod == item.$1 && !_loadingStats) return;
                        HapticFeedback.selectionClick();
                        _loadStats(item.$1);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 8.5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11.0),
                          gradient: _statsPeriod == item.$1
                              ? const LinearGradient(
                                  colors: [
                                    WahanaColors.pillStart,
                                    WahanaColors.pillEnd,
                                  ],
                                )
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          item.$2,
                          style: TextStyle(
                            fontSize: 11.8,
                            fontWeight: FontWeight.w700,
                            color: _statsPeriod == item.$1
                                ? WahanaColors.white
                                : WahanaColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12.0),

          if (_loadingStats && stats == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48.0),
              child: Center(
                child: CircularProgressIndicator(color: WahanaColors.maroon),
              ),
            )
          else if (_statsError != null && stats == null)
            NeuBox(
              style: NeuStyle.raised,
              radius: 16.0,
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  Text(
                    _statsError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.2,
                      color: WahanaColors.maroon,
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  ElevatedButton(
                    onPressed: () => _loadStats(_statsPeriod),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: WahanaColors.maroon,
                      foregroundColor: WahanaColors.white,
                    ),
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            )
          else if (stats != null) ...[
            if (_loadingStats)
              const Padding(
                padding: EdgeInsets.only(bottom: 8.0),
                child: LinearProgressIndicator(
                  minHeight: 2.5,
                  color: WahanaColors.logoGreenDark,
                  backgroundColor: Colors.transparent,
                ),
              ),

            // 1. Grid 2x2 Kartu KPI Ringkas (Murni SO Fisik)
            Row(
              children: [
                Expanded(
                  child: _buildStatKpiCard(
                    label: 'Total Omzet',
                    value: formatDashboardRupiah(stats.totalOmzet),
                    sub: '${stats.fisikSoCount} SO Fisik',
                    accent: WahanaColors.maroon,
                  ),
                ),
                const SizedBox(width: 9.0),
                Expanded(
                  child: _buildStatKpiCard(
                    label: 'Total Qty',
                    value: '${stats.fisikQty} pcs',
                    sub: '${stats.fisikSoCount} transaksi SO',
                    accent: WahanaColors.logoGreenDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9.0),
            Row(
              children: [
                Expanded(
                  child: _buildStatKpiCard(
                    label: 'Outlet Belanja',
                    value: '${stats.outletCount} Outlet',
                    sub: 'Order fisik periode ini',
                    accent: const Color(0xFF0369A1),
                  ),
                ),
                const SizedBox(width: 9.0),
                Expanded(
                  child: _buildStatKpiCard(
                    label: 'Kunjungan',
                    value: '${stats.visitCount} Visit',
                    sub: '${stats.ecCount} Kunjungan Efektif',
                    accent: const Color(0xFF7E22CE),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12.0),

            // 2. Grafik Batang Omzet Dinamis
            NeuBox(
              style: NeuStyle.raised,
              radius: 18.0,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stats.chartTitle,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  if (stats.bars.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16.0),
                      child: Center(
                        child: Text(
                          'Belum ada data omzet',
                          style: TextStyle(
                            fontSize: 12.0,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    for (int i = 0; i < stats.bars.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 42.0,
                              child: Text(
                                stats.bars[i].label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: stats.bars[i].isPeak
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: stats.bars[i].isPeak
                                      ? WahanaColors.logoGreenDark
                                      : WahanaColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6.0),
                            Expanded(
                              child: AnimatedBarView(
                                targetPercent: stats.bars[i].percent,
                                playTrigger: _statsPlayTrigger,
                                duration: const Duration(milliseconds: 850),
                                startDelay: Duration(milliseconds: i * 40),
                                height: 9.0,
                              ),
                            ),
                            const SizedBox(width: 8.0),
                            SizedBox(
                              width: 58.0,
                              child: Text(
                                _compactRupiah(stats.bars[i].amount),
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: stats.bars[i].isPeak
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: stats.bars[i].isPeak
                                      ? WahanaColors.logoGreenDark
                                      : WahanaColors.ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 12.0),

            // 3. Komposisi Penjualan per Tipe Produk (Dinamis dari product_categories)
            NeuBox(
              style: NeuStyle.raised,
              radius: 18.0,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Komposisi per Tipe Produk',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8.0),
                    child: SizedBox(
                      height: 11.0,
                      child: stats.compositionByType.isEmpty ||
                              stats.totalOmzet <= 0
                          ? Container(color: WahanaColors.skeleton)
                          : Row(
                              children: [
                                for (int i = 0;
                                    i < stats.compositionByType.length;
                                    i++)
                                  if (stats.compositionByType[i].pct > 0)
                                    Expanded(
                                      flex: stats.compositionByType[i].pct,
                                      child: Container(
                                        color: _typeCompColor(i),
                                      ),
                                    ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  if (stats.compositionByType.isEmpty)
                    const Text(
                      'Belum ada penjualan fisik pada periode ini',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: WahanaColors.textSecondary,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 14.0,
                      runSpacing: 8.0,
                      children: [
                        for (int i = 0;
                            i < stats.compositionByType.length;
                            i++)
                          _buildCompLegend(
                            color: _typeCompColor(i),
                            label:
                                '${stats.compositionByType[i].label} ${stats.compositionByType[i].pct}%',
                            amount:
                                '${_compactRupiah(stats.compositionByType[i].amount)} • ${stats.compositionByType[i].qty} pcs',
                          ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12.0),

            // 4. Top 5 Produk Terlaris
            NeuBox(
              style: NeuStyle.raised,
              radius: 18.0,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Top 5 Produk Terlaris',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  if (stats.topProducts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10.0),
                      child: Text(
                        'Belum ada penjualan produk',
                        style: TextStyle(
                          fontSize: 12.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (int i = 0; i < stats.topProducts.length; i++)
                      _buildRankRow(
                        rank: i + 1,
                        title: stats.topProducts[i].name,
                        sub: '${stats.topProducts[i].qty} ${stats.topProducts[i].uom}',
                        trailing: _compactRupiah(stats.topProducts[i].amount),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 12.0),

            // 5. Top 5 Outlet Terbesar
            NeuBox(
              style: NeuStyle.raised,
              radius: 18.0,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Top 5 Outlet Terbesar',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  if (stats.topOutlets.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10.0),
                      child: Text(
                        'Belum ada transaksi outlet',
                        style: TextStyle(
                          fontSize: 12.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (int i = 0; i < stats.topOutlets.length; i++)
                      _buildRankRow(
                        rank: i + 1,
                        title: stats.topOutlets[i].name,
                        sub: '${stats.topOutlets[i].trxCount} transaksi',
                        trailing: _compactRupiah(stats.topOutlets[i].amount),
                      ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatKpiCard({
    required String label,
    required String value,
    required String sub,
    required Color accent,
  }) {
    return NeuBox(
      style: NeuStyle.raised,
      radius: 16.0,
      padding: const EdgeInsets.all(13.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.0,
              fontWeight: FontWeight.w600,
              color: WahanaColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4.0),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16.0,
                fontWeight: FontWeight.w800,
                color: accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2.0),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: WahanaColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Color _typeCompColor(int index) {
    const palette = <Color>[
      WahanaColors.logoGreenDark,
      Color(0xFF0284C7),
      Color(0xFF7E22CE),
      Color(0xFFD97706),
      WahanaColors.maroon,
    ];
    return palette[index % palette.length];
  }

  Widget _buildCompLegend({
    required Color color,
    required String label,
    required String amount,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8.0,
              height: 8.0,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5.0),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.8,
                fontWeight: FontWeight.w700,
                color: WahanaColors.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 1.5),
        Padding(
          padding: const EdgeInsets.only(left: 13.0),
          child: Text(
            'Rp $amount',
            style: const TextStyle(
              fontSize: 10.5,
              color: WahanaColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRankRow({
    required int rank,
    required String title,
    required String sub,
    required String trailing,
  }) {
    final bool isTop = rank == 1;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Container(
            width: 24.0,
            height: 24.0,
            decoration: BoxDecoration(
              color: isTop ? WahanaColors.logoGreenSoft : WahanaColors.skeleton,
              borderRadius: BorderRadius.circular(8.0),
            ),
            alignment: Alignment.center,
            child: Text(
              '#$rank',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: isTop ? WahanaColors.logoGreenDark : WahanaColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 10.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink,
                  ),
                ),
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 10.8,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8.0),
          Text(
            'Rp $trailing',
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: FontWeight.w800,
              color: isTop ? WahanaColors.logoGreenDark : WahanaColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 2: NOTIFIKASI (AKTIVITAS SALES) ====================
  Widget _buildNotifTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTabHeader(
          title: WahanaStrings.tabNotif,
          subtitle: 'Riwayat aktivitas kunjungan & transaksi kamu',
        ),

        // Filter 3 Periode: Hari Ini | Kemarin | 7 Hari
        NeuBox(
          style: NeuStyle.inset,
          radius: 18.0,
          padding: const EdgeInsets.all(5.0),
          child: Row(
            children: [
              _buildActivityFilterChip(
                keyValue: 'today',
                label: 'Hari Ini',
                count: _actCountToday,
              ),
              _buildActivityFilterChip(
                keyValue: 'yesterday',
                label: 'Kemarin',
                count: _actCountYesterday,
              ),
              _buildActivityFilterChip(
                keyValue: '7days',
                label: '7 Hari',
                count: _actCountSevenDays,
              ),
            ],
          ),
        ),

        if (_loadingActivities && _activities.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 42.0),
            child: Center(
              child: SizedBox(
                height: 20.0,
                child: DotsLoadingView(color: WahanaColors.maroon),
              ),
            ),
          )
        else if (_activities.isEmpty)
          NeuBox(
            style: NeuStyle.raised,
            radius: 20.0,
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 34.0,
            ),
            child: Column(
              children: [
                NeuBox(
                  style: NeuStyle.inset,
                  radius: 28.0,
                  width: 56.0,
                  height: 56.0,
                  margin: EdgeInsets.zero,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.history_toggle_off_rounded,
                    size: 26.0,
                    color: Color(0xFF939CB2),
                  ),
                ),
                const SizedBox(height: 12.0),
                Text(
                  _activityFilter == 'today'
                      ? 'Belum ada aktivitas hari ini'
                      : (_activityFilter == 'yesterday'
                          ? 'Tidak ada aktivitas kemarin'
                          : 'Belum ada aktivitas 7 hari terakhir'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6F7689),
                  ),
                ),
                const SizedBox(height: 4.0),
                const Text(
                  'Aktivitas check-in, checkout, dan pembuatan SO kamu akan tercatat otomatis di sini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: Color(0xFF8B92A5),
                  ),
                ),
              ],
            ),
          )
        else
          for (final act in _activities) _buildSalesActivityCard(act),
      ],
    );
  }

  Widget _buildActivityFilterChip({
    required String keyValue,
    required String label,
    required int count,
  }) {
    final bool selected = _activityFilter == keyValue;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_activityFilter != keyValue) {
            _loadSalesActivities(keyValue);
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9.5, horizontal: 6.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13.0),
            gradient: selected
                ? const LinearGradient(
                    colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                  )
                : null,
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: WahanaColors.pillGlow,
                      blurRadius: 8.0,
                      offset: Offset(0.0, 2.0),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? WahanaColors.white
                        : WahanaColors.textSecondary,
                  ),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 5.0),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5.5,
                    vertical: 1.0,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0x33FFFFFF)
                        : const Color(0x16A0243C),
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? WahanaColors.white
                          : WahanaColors.maroon,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSalesActivityCard(SalesActivityItem act) {
    IconData iconData = Icons.notifications_none_rounded;
    if (act.activityType == 'CHECK_IN') {
      iconData = Icons.where_to_vote_rounded;
    } else if (act.activityType == 'CHECK_OUT') {
      iconData = Icons.logout_rounded;
    } else if (act.activityType == 'CREATE_SO') {
      iconData = Icons.shopping_bag_outlined;
    } else if (act.activityType.startsWith('STOCK_REQUEST')) {
      iconData = act.clickable
          ? Icons.assignment_turned_in_rounded
          : Icons.inventory_2_outlined;
    } else if (act.activityType.startsWith('SM_')) {
      iconData = act.activityType == 'SM_INCOMING'
          ? Icons.move_to_inbox_rounded
          : Icons.swap_horiz_rounded;
    } else if (act.activityType == 'DEPOSIT_ORDER') {
      iconData = Icons.account_balance_wallet_outlined;
    }

    Color toneColor = WahanaColors.maroon;
    Color toneBg = const Color(0x16A0243C);
    final String tone = act.badgeTone.toLowerCase();
    if (tone == 'success' || tone == 'emerald') {
      toneColor = WahanaColors.success;
      toneBg = const Color(0x1E1F6B45);
    } else if (tone == 'amber') {
      toneColor = const Color(0xFFB45309);
      toneBg = const Color(0x1FD97706);
    } else if (tone == 'sky') {
      toneColor = const Color(0xFF0284C7);
      toneBg = const Color(0x1A0284C7);
    } else if (tone == 'violet') {
      toneColor = const Color(0xFF7C3AED);
      toneBg = const Color(0x1A7C3AED);
    } else if (tone == 'ink' || tone == 'slate') {
      toneColor = WahanaColors.ink;
      toneBg = WahanaColors.skeleton;
    }

    final bool canOpenSpvApproval =
        act.clickable && act.target == 'stock_request_approval';
    final bool canOpenIncomingSm = act.activityType == 'SM_INCOMING';
    final bool isInteractive = canOpenSpvApproval || canOpenIncomingSm;

    return NeuBox(
      style: NeuStyle.raised,
      radius: 18.0,
      interactive: isInteractive,
      onTap: canOpenSpvApproval
          ? _openSpvStockApproval
          : (canOpenIncomingSm
              ? () => _openSalesStockMovement(initialTab: 0)
              : null),
      padding: const EdgeInsets.all(14.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NeuBox(
            style: NeuStyle.inset,
            radius: 14.0,
            width: 42.0,
            height: 42.0,
            margin: EdgeInsets.zero,
            alignment: Alignment.center,
            child: Icon(iconData, size: 20.0, color: toneColor),
          ),
          const SizedBox(width: 11.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        act.title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: WahanaColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6.0),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7.5,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: toneBg,
                        borderRadius: BorderRadius.circular(7.0),
                      ),
                      child: Text(
                        act.badgeText,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: toneColor,
                        ),
                      ),
                    ),
                  ],
                ),
                if (act.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3.0),
                  Text(
                    act.subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 4.0),
                Row(
                  children: [
                    Text(
                      act.timeLabel,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: WahanaColors.maroon,
                      ),
                    ),
                    if (canOpenSpvApproval) ...[
                      const Spacer(),
                      const Text(
                        'Buka Approval →',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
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

        // 5. Pengaturan Printer Thermal Bluetooth
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          interactive: true,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
          onTap: _openPrinterSettings,
          child: Row(
            children: [
              Icon(
                _savedPrinter.isConfigured
                    ? Icons.print_rounded
                    : Icons.print_outlined,
                size: 19.0,
                color: _savedPrinter.isConfigured
                    ? WahanaColors.success
                    : WahanaColors.maroon,
              ),
              const SizedBox(width: 10.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Printer struk Bluetooth',
                      style: TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w500,
                        color: WahanaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      _savedPrinter.isConfigured
                          ? '${_savedPrinter.name} (${_savedPrinter.paperWidthMm} mm)'
                          : 'Belum ada printer terhubung',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _savedPrinter.isConfigured
                            ? WahanaColors.success
                            : WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Text(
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

        // 6. Tombol Ubah Password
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

        // 7. Info Versi Aplikasi (ringkas di bawah Tab Profil)
        Padding(
          padding: const EdgeInsets.only(top: 10.0, bottom: 4.0),
          child: Text(
            '${AppVersion.fullLabel} • PT. Wahana Putra Yudha',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.0,
              color: WahanaColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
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
                      GradientTileMenuIcon(
                        iconType: header.iconType,
                        iconValue: header.iconValue,
                        resolvedSvgPath: header.resolvedSvgPath,
                        menuCode: header.code,
                        menuTitle: header.title,
                        tileSize: 44.0,
                        glyphSize: 28.0,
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
                          GradientTileMenuIcon(
                            iconType: dtl.iconType,
                            iconValue: dtl.iconValue,
                            resolvedSvgPath: dtl.resolvedSvgPath,
                            menuCode: dtl.code,
                            menuTitle: dtl.title,
                            tileSize: 40.0,
                            glyphSize: 24.0,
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
