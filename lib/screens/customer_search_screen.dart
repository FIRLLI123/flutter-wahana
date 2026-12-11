import 'dart:async';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../services/location_service.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/neu_box.dart';
import 'customer_dashboard_screen.dart';
import 'login_screen.dart';

/// Halaman Pencarian Customer untuk Order Fisik:
/// - Awal kosong (tidak memuat semua customer sekaligus).
/// - Minimal 4 huruf untuk mencari ke Nama Toko, Kode, Nomor RS, & Digipos ID sesuai TAP sales.
/// - Menampilkan ilustrasi abu-abu halus saat awal kosong maupun saat pencarian tidak ditemukan.
/// - Menampilkan banner kunjungan aktif (Lanjut ke Dashboard Toko / Checkout langsung) bila sales belum checkout.
class CustomerSearchScreen extends StatefulWidget {
  final String orderChannel;
  final String tapName;

  const CustomerSearchScreen({
    super.key,
    this.orderChannel = 'FISIK',
    this.tapName = '',
  });

  @override
  State<CustomerSearchScreen> createState() => _CustomerSearchScreenState();
}

class _CustomerSearchScreenState extends State<CustomerSearchScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  Timer? _cooldownTimer;
  int _minChars = 2;
  int _searchRequestId = 0;

  bool _searching = false;
  bool _searchCooldown = false;
  bool _hasSearched = false;
  bool _showingPjpToday = false;
  String _lastSubmittedKeyword = '';
  bool _checkingOutBanner = false;
  String? _errorMsg;

  ActiveCheckinInfo? _activeCheckin;
  List<CustomerSearchItem> _results = const [];

  late final AnimationController _listAnimCtrl;

  @override
  void initState() {
    super.initState();
    _listAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: 1.0,
    );
    _loadInitStatus();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _listAnimCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitStatus() async {
    final String? token = await SessionManager.getToken();
    if (!mounted || token == null) return;

    try {
      final init = await ApiClient.fetchOrderFlowInit(token);
      if (!mounted) return;
      setState(() {
        _minChars = 2;
        _activeCheckin = init.activeCheckin;
      });
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
      }
    } catch (_) {
      // Tetap gunakan default minChars = 4 bila jaringan lambat saat inisialisasi
    }
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    if (!mounted) return;
    setState(() => _searchCooldown = true);
    _cooldownTimer = Timer(const Duration(milliseconds: 1000), () {
      if (mounted) {
        setState(() => _searchCooldown = false);
      }
    });
  }

  void _onSearchSubmitted() {
    if (_searching || _searchCooldown) return;
    final String trimmed = _searchCtrl.text.trim();

    if (trimmed.length < _minChars) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Ketik minimal $_minChars huruf untuk mencari outlet.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: WahanaColors.white),
            ),
            backgroundColor: WahanaColors.cardDark,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(24.0, 0.0, 24.0, 16.0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14.0),
            ),
            duration: const Duration(milliseconds: 1800),
          ),
        );
      return;
    }

    if (!_showingPjpToday && trimmed == _lastSubmittedKeyword && _hasSearched) {
      _searchFocus.unfocus();
      return;
    }

    _searchFocus.unfocus();
    setState(() {
      _searching = true;
      _showingPjpToday = false;
      _lastSubmittedKeyword = trimmed;
      _errorMsg = null;
    });

    _performSearch(trimmed, pjpToday: false);
  }

  void _onLoadPjpToday() {
    if (_searching || _searchCooldown) return;
    _searchFocus.unfocus();
    _searchCtrl.clear();
    setState(() {
      _searching = true;
      _showingPjpToday = true;
      _lastSubmittedKeyword = '';
      _errorMsg = null;
    });
    _performSearch('', pjpToday: true);
  }

  void _onClearSearch() {
    _searchCtrl.clear();
    _searchRequestId++;
    setState(() {
      _searching = false;
      _hasSearched = false;
      _showingPjpToday = false;
      _lastSubmittedKeyword = '';
      _errorMsg = null;
      _results = const [];
    });
  }

  Future<void> _performSearch(String query, {bool pjpToday = false}) async {
    final int reqId = ++_searchRequestId;
    final String? token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _navigateToLogin();
      return;
    }

    try {
      final res = await ApiClient.searchCustomers(
        token: token,
        query: query,
        pjpToday: pjpToday,
      );
      if (!mounted || reqId != _searchRequestId) return;

      final bool disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;

      setState(() {
        _results = res.customers;
        _activeCheckin = res.activeCheckin;
        _searching = false;
        _hasSearched = true;
        _errorMsg = null;
      });
      _startCooldown();

      if (!disableAnimations && res.customers.isNotEmpty) {
        _listAnimCtrl.forward(from: 0.0);
      } else {
        _listAnimCtrl.value = 1.0;
      }
    } on ApiFailure catch (err) {
      if (!mounted || reqId != _searchRequestId) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
        return;
      }
      setState(() {
        _searching = false;
        _hasSearched = true;
        _errorMsg = err.message;
      });
      _startCooldown();
    } catch (e) {
      if (!mounted || reqId != _searchRequestId) return;
      setState(() {
        _searching = false;
        _hasSearched = true;
        _errorMsg = 'Gagal mencari customer: $e';
      });
      _startCooldown();
    }
  }

  Future<void> _handleBannerCheckout(ActiveCheckinInfo active) async {
    if (_checkingOutBanner) return;
    setState(() => _checkingOutBanner = true);

    try {
      final String? token = await SessionManager.getToken();
      if (!mounted || token == null) return;

      final loc = await LocationService.captureCurrentLocation();
      if (!mounted) return;

      final res = await ApiClient.checkOutCustomer(
        token: token,
        checkinId: active.id,
        latitude: loc.latitude,
        longitude: loc.longitude,
        accuracy: loc.accuracy,
      );

      if (!mounted) return;
      setState(() {
        _activeCheckin = res.activeCheckin;
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              res.message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.0, color: WahanaColors.white),
            ),
            backgroundColor: WahanaColors.success,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(32.0, 0.0, 32.0, 16.0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14.0),
            ),
            duration: const Duration(milliseconds: 2000),
          ),
        );

      if (_showingPjpToday) {
        await _performSearch('', pjpToday: true);
      } else if (_lastSubmittedKeyword.length >= _minChars) {
        await _performSearch(_lastSubmittedKeyword, pjpToday: false);
      }
    } on ApiFailure catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err.message),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _checkingOutBanner = false);
      }
    }
  }

  Future<void> _openCustomerDashboard({
    required int customerId,
    required String customerName,
  }) async {
    _searchFocus.unfocus();
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => CustomerDashboardScreen(
          customerId: customerId,
          initialCustomerName: customerName,
          orderChannel: widget.orderChannel,
        ),
        transitionsBuilder: (_, anim, __, child) {
          final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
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
    await _loadInitStatus();
    final String currentQ = _searchCtrl.text.trim();
    if (currentQ.length >= _minChars) {
      await _performSearch(currentQ);
    }
  }

  void _navigateToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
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
  Widget build(BuildContext context) {
    final String tapSubtitle = (widget.tapName.isNotEmpty && widget.tapName != '-')
        ? 'Order ${widget.orderChannel} • ${widget.tapName}'
        : 'Order ${widget.orderChannel} • Cari outlet tujuan';

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Header Bar Neumorphism
            Padding(
              padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 4.0),
              child: Row(
                children: [
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 16.0,
                    width: 48.0,
                    height: 48.0,
                    interactive: true,
                    alignment: Alignment.center,
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20.0,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pilih Customer',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18.0,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          tapSubtitle,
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
                ],
              ),
            ),

            // 2. Banner Kunjungan Check-in Aktif (Jika sales belum checkout di outlet sebelumnya)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: _activeCheckin == null
                  ? const SizedBox.shrink()
                  : Padding(
                      key: ValueKey<int>(_activeCheckin!.id),
                      padding: const EdgeInsets.symmetric(horizontal: 8.0),
                      child: NeuBox(
                        style: NeuStyle.dark,
                        radius: 20.0,
                        padding: const EdgeInsets.all(14.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8.5,
                                  height: 8.5,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF4ADE80),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8.0),
                                Expanded(
                                  child: Text(
                                    'Sedang Check-in • ${_activeCheckin!.checkinTimeLabel}',
                                    style: const TextStyle(
                                      fontSize: 11.0,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF6EE7B7),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5.0),
                            Text(
                              _activeCheckin!.customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: WahanaColors.white,
                              ),
                            ),
                            const SizedBox(height: 2.0),
                            Text(
                              '${_activeCheckin!.customerCode} • ${_activeCheckin!.customerAddress}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.0,
                                color: WahanaColors.cardDarkCaption,
                              ),
                            ),
                            const SizedBox(height: 11.0),
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _openCustomerDashboard(
                                      customerId: _activeCheckin!.customerId,
                                      customerName:
                                          _activeCheckin!.customerName,
                                    ),
                                    child: Container(
                                      height: 36.0,
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(11.0),
                                        gradient: const LinearGradient(
                                          colors: [
                                            WahanaColors.pillStart,
                                            WahanaColors.pillEnd,
                                          ],
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        'Lanjut ke Toko',
                                        style: TextStyle(
                                          fontSize: 12.0,
                                          fontWeight: FontWeight.w600,
                                          color: WahanaColors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8.0),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: _checkingOutBanner
                                        ? null
                                        : () => _handleBannerCheckout(
                                              _activeCheckin!,
                                            ),
                                    child: Container(
                                      height: 36.0,
                                      decoration: BoxDecoration(
                                        color: const Color(0x1FFFFFFF),
                                        borderRadius:
                                            BorderRadius.circular(11.0),
                                        border: Border.all(
                                          color: const Color(0x36FFFFFF),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: _checkingOutBanner
                                          ? const SizedBox(
                                              height: 14.0,
                                              child: DotsLoadingView(
                                                color: WahanaColors.white,
                                              ),
                                            )
                                          : const Text(
                                              'Checkout',
                                              style: TextStyle(
                                                fontSize: 12.0,
                                                fontWeight: FontWeight.w600,
                                                color: WahanaColors.white,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
            ),

            // 3. Kotak Pencarian Inset Neumorphism + Tombol Cari Anti-Spam
            Padding(
              padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 8.0),
              child: Row(
                children: [
                  Expanded(
                    child: NeuBox(
                      style: NeuStyle.inset,
                      radius: 16.0,
                      margin: EdgeInsets.zero,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12.0,
                        vertical: 2.0,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            size: 19.0,
                            color: WahanaColors.maroon,
                          ),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              focusNode: _searchFocus,
                              enabled: !_searching,
                              textInputAction: TextInputAction.search,
                              onSubmitted: (_) => _onSearchSubmitted(),
                              onChanged: (_) => setState(() {}),
                              style: const TextStyle(
                                fontSize: 13.0,
                                color: WahanaColors.ink,
                              ),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 11.0,
                                ),
                                hintText: 'Cari nama, kode, No. RS, Digipos...',
                                hintStyle: TextStyle(
                                  fontSize: 12.0,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          if (_searchCtrl.text.isNotEmpty)
                            GestureDetector(
                              onTap: _searching ? null : _onClearSearch,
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
                    onTap: (_searching || _searchCooldown)
                        ? null
                        : _onSearchSubmitted,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: (_searching || _searchCooldown) ? 0.55 : 1.0,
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
                        child: _searching && !_showingPjpToday
                            ? const SizedBox(
                                width: 17.0,
                                height: 17.0,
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

            // 3b. Pilihan Cepat PJP Hari Ini (Opsi B: dimuat saat diklik)
            Padding(
              padding: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 8.0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: (_searching || _searchCooldown)
                        ? null
                        : _onLoadPjpToday,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: (_searching || _searchCooldown) ? 0.6 : 1.0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13.0,
                          vertical: 7.5,
                        ),
                        decoration: BoxDecoration(
                          color: _showingPjpToday
                              ? WahanaColors.logoGreenDark
                              : WahanaColors.logoGreenSoft,
                          borderRadius: BorderRadius.circular(12.0),
                          border: Border.all(
                            color: _showingPjpToday
                                ? WahanaColors.logoGreenDark
                                : WahanaColors.logoGreen.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.today_rounded,
                              size: 14.5,
                              color: _showingPjpToday
                                  ? WahanaColors.white
                                  : WahanaColors.logoGreenDark,
                            ),
                            const SizedBox(width: 6.0),
                            Text(
                              'PJP Hari Ini',
                              style: TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w700,
                                color: _showingPjpToday
                                    ? WahanaColors.white
                                    : WahanaColors.logoGreenDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_hasSearched) ...[
                    const SizedBox(width: 8.0),
                    Expanded(
                      child: Text(
                        _showingPjpToday
                            ? 'Menampilkan ${_results.length} outlet PJP hari ini'
                            : 'Hasil "$_lastSubmittedKeyword": ${_results.length} outlet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w600,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // 4. Area Konten Utama
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                child: _buildMainArea(_showingPjpToday ? 'PJP Hari Ini' : _lastSubmittedKeyword),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainArea(String query) {
    if (_searching) {
      return Center(
        key: const ValueKey<String>('searching'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            SizedBox(
              height: 22.0,
              child: DotsLoadingView(color: WahanaColors.maroon),
            ),
            SizedBox(height: 10.0),
            Text(
              'Mencari outlet di TAP kamu…',
              style: TextStyle(
                fontSize: 12.5,
                color: WahanaColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMsg != null) {
      return Center(
        key: const ValueKey<String>('error'),
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 42.0,
                color: Color(0xFF9AA3B5),
              ),
              const SizedBox(height: 12.0),
              Text(
                _errorMsg!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: WahanaColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Awal kosong (belum ketik >= minChars)
    if (query.length < _minChars || !_hasSearched) {
      return Center(
        key: const ValueKey<String>('empty_prompt'),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 136.0,
                height: 118.0,
                child: CustomPaint(
                  painter: _GrayCustomerStatePainter(notFound: false),
                ),
              ),
              const SizedBox(height: 14.0),
              const Text(
                'Cari Outlet Tujuan',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6F7689),
                ),
              ),
              const SizedBox(height: 6.0),
              Text(
                'Masukkan minimal $_minChars huruf Nama Toko, Kode Customer, Nomor RS, atau Digipos ID untuk menampilkan daftar outlet.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.0,
                  height: 1.45,
                  color: Color(0xFF8B92A5),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Sudah dicari tapi hasil kosong -> Ilustrasi Abu-Abu Data Tidak Ditemukan
    if (_results.isEmpty) {
      return Center(
        key: ValueKey<String>('not_found_$query'),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 136.0,
                height: 118.0,
                child: CustomPaint(
                  painter: _GrayCustomerStatePainter(notFound: true),
                ),
              ),
              const SizedBox(height: 14.0),
              const Text(
                'Customer tidak ditemukan',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6F7689),
                ),
              ),
              const SizedBox(height: 6.0),
              Text(
                'Tidak ada outlet aktif di TAP kamu yang cocok dengan kata kunci "$query".',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.0,
                  height: 1.45,
                  color: Color(0xFF8B92A5),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Daftar hasil pencarian dengan animasi staggered halus
    return AnimatedBuilder(
      key: ValueKey<String>('results_${query}_${_results.length}'),
      animation: _listAnimCtrl,
      builder: (context, _) {
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(8.0, 2.0, 8.0, 20.0),
          itemCount: _results.length,
          itemBuilder: (context, index) {
            final item = _results[index];
            final double delayStart = (index * 0.06).clamp(0.0, 0.55);
            final double localT = ((_listAnimCtrl.value - delayStart) /
                    (1.0 - delayStart))
                .clamp(0.0, 1.0);
            final double eased = Curves.easeOutCubic.transform(localT);

            return Opacity(
              opacity: eased,
              child: Transform.translate(
                offset: Offset(0.0, (1.0 - eased) * 16.0),
                child: _buildCustomerResultCard(item),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCustomerResultCard(CustomerSearchItem item) {
    final List<String> chips = [];
    if (item.nomorRs.isNotEmpty && item.nomorRs != '-') {
      chips.add('RS: ${item.nomorRs}');
    }
    if (item.digiposId.isNotEmpty && item.digiposId != '-') {
      chips.add('Digipos: ${item.digiposId}');
    }
    final String idMeta = chips.isNotEmpty ? chips.join(' • ') : item.code;

    return NeuBox(
      style: NeuStyle.raised,
      radius: 18.0,
      interactive: true,
      padding: const EdgeInsets.all(14.0),
      onTap: () => _openCustomerDashboard(
        customerId: item.id,
        customerName: item.name,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NeuBox(
            style: NeuStyle.inset,
            radius: 14.0,
            width: 44.0,
            height: 44.0,
            margin: EdgeInsets.zero,
            alignment: Alignment.center,
            child: Icon(
              item.isCheckedInHere
                  ? Icons.where_to_vote_rounded
                  : Icons.storefront_rounded,
              size: 21.0,
              color: item.isCheckedInHere
                  ? WahanaColors.success
                  : WahanaColors.maroon,
            ),
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.0,
                          fontWeight: FontWeight.w600,
                          color: WahanaColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6.0),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18.0,
                      color: WahanaColors.textSecondary,
                    ),
                  ],
                ),
                const SizedBox(height: 4.0),
                Wrap(
                  spacing: 6.0,
                  runSpacing: 4.0,
                  children: [
                    _buildSmallBadge(
                      label: item.code,
                      bg: WahanaColors.skeleton,
                      fg: WahanaColors.ink,
                    ),
                    if (item.isPjpToday)
                      _buildSmallBadge(
                        label: 'PJP Hari Ini',
                        bg: const Color(0x1E1F6B45),
                        fg: WahanaColors.success,
                      ),
                    if (item.isCheckedInHere)
                      _buildSmallBadge(
                        label: 'Sedang Check-in',
                        bg: const Color(0x16A0243C),
                        fg: WahanaColors.maroon,
                      ),
                  ],
                ),
                const SizedBox(height: 5.0),
                Text(
                  idMeta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: WahanaColors.maroon,
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  item.address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.0,
                    color: WahanaColors.textSecondary,
                  ),
                ),
                if (item.creditLimit > 0) ...[
                  const SizedBox(height: 3.0),
                  Text(
                    'Plafon ${_formatRupiah(item.creditLimit)}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmallBadge({
    required String label,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2.0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7.0),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.0,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

/// Ilustrasi vektor abu-abu bergaya Neumorphism lembut untuk kondisi awal kosong
/// maupun kondisi hasil pencarian tidak ditemukan.
class _GrayCustomerStatePainter extends CustomPainter {
  final bool notFound;

  const _GrayCustomerStatePainter({required this.notFound});

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width * 0.5;
    final double cy = size.height * 0.52;

    final Paint fill = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Bayangan elips lembut di bawah toko
    fill.color = const Color(0xFFD6DCEB);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy + 40.0), width: 92.0, height: 11.0),
      fill,
    );

    // Lingkaran latar abu-abu lembut
    fill.color = const Color(0xFFE2E6F1);
    canvas.drawCircle(Offset(cx - 4.0, cy - 4.0), 42.0, fill);

    // Bangunan toko abu-abu
    final RRect shopBody = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx - 6.0, cy + 8.0), width: 62.0, height: 46.0),
      const Radius.circular(8.0),
    );
    fill.color = const Color(0xFFF3F5FA);
    canvas.drawRRect(shopBody, fill);
    stroke
      ..color = const Color(0xFFA2AABF)
      ..strokeWidth = 2.2;
    canvas.drawRRect(shopBody, stroke);

    // Kanopi atap toko bergelombang
    final Path awning = Path()
      ..moveTo(cx - 41.0, cy - 12.0)
      ..lineTo(cx - 33.0, cy - 26.0)
      ..lineTo(cx + 21.0, cy - 26.0)
      ..lineTo(cx + 29.0, cy - 12.0)
      ..close();
    fill.color = const Color(0xFFC5CDDF);
    canvas.drawPath(awning, fill);
    canvas.drawPath(awning, stroke);

    // Pintu & jendela toko
    final RRect door = RRect.fromRectAndRadius(
      Rect.fromLTRB(cx - 26.0, cy + 7.0, cx - 10.0, cy + 31.0),
      const Radius.circular(4.0),
    );
    fill.color = const Color(0xFFD7DFEE);
    canvas.drawRRect(door, fill);
    stroke.strokeWidth = 1.8;
    canvas.drawRRect(door, stroke);

    // Kaca pembesar (Magnifying Glass) di kanan bawah
    final Offset lensCenter = Offset(cx + 22.0, cy + 14.0);
    const double lensR = 17.5;

    // Gagang kaca pembesar
    stroke
      ..color = const Color(0xFF8C95AB)
      ..strokeWidth = 5.0;
    canvas.drawLine(
      Offset(lensCenter.dx + 12.0, lensCenter.dy + 12.0),
      Offset(lensCenter.dx + 22.0, lensCenter.dy + 22.0),
      stroke,
    );

    // Kaca bundar
    fill.color = const Color(0xFFECEFF6);
    canvas.drawCircle(lensCenter, lensR, fill);
    stroke
      ..color = const Color(0xFF8C95AB)
      ..strokeWidth = 2.6;
    canvas.drawCircle(lensCenter, lensR, stroke);

    if (notFound) {
      // Tanda silang / tidak ditemukan abu-abu halus di dalam kaca pembesar
      stroke
        ..color = const Color(0xFF939CB2)
        ..strokeWidth = 2.4;
      canvas.drawLine(
        Offset(lensCenter.dx - 5.5, lensCenter.dy - 5.5),
        Offset(lensCenter.dx + 5.5, lensCenter.dy + 5.5),
        stroke,
      );
      canvas.drawLine(
        Offset(lensCenter.dx + 5.5, lensCenter.dy - 5.5),
        Offset(lensCenter.dx - 5.5, lensCenter.dy + 5.5),
        stroke,
      );
    } else {
      // Kilau kaca halus saat mode siap mencari
      stroke
        ..color = const Color(0xFFB3BCCF)
        ..strokeWidth = 2.0;
      canvas.drawArc(
        Rect.fromCircle(center: lensCenter, radius: 10.5),
        -2.4,
        1.1,
        false,
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GrayCustomerStatePainter oldDelegate) {
    return oldDelegate.notFound != notFound;
  }
}
