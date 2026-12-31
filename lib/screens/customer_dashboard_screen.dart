import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../services/location_service.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/neu_box.dart';
import '../widgets/outlet_combined_receipt_sheet.dart';
import '../widgets/skeleton_view.dart';
import '../widgets/slime_refresh_view.dart';
import 'create_deposit_screen.dart';
import 'create_so_screen.dart';
import 'login_screen.dart';

class CustomerDashboardScreen extends StatefulWidget {
  final int customerId;
  final String initialCustomerName;
  final String orderChannel;
  final bool readOnly;

  const CustomerDashboardScreen({
    super.key,
    required this.customerId,
    this.initialCustomerName = 'Dashboard Outlet',
    this.orderChannel = 'FISIK',
    this.readOnly = false,
  });

  @override
  State<CustomerDashboardScreen> createState() =>
      _CustomerDashboardScreenState();
}

class _CustomerDashboardScreenState extends State<CustomerDashboardScreen>
    with TickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();

  CustomerDashboardData? _data;
  bool _loading = true;
  String? _errorMsg;
  bool _submittingCheckin = false;
  bool _submittingCheckout = false;

  late final AnimationController _enterCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  late final AnimationController _chartCtrl;
  late final Animation<double> _chartAnim;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    const curve = Cubic(0.16, 1.0, 0.3, 1.0);
    _fadeAnim = CurvedAnimation(parent: _enterCtrl, curve: curve);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0.0, 18.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _enterCtrl, curve: curve));

    _chartCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _chartAnim = CurvedAnimation(
      parent: _chartCtrl,
      curve: Curves.easeOutCubic,
    );

    _loadDashboard(initial: true);
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    _chartCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<bool> _loadDashboard({bool initial = false}) async {
    if (initial) {
      setState(() {
        _loading = true;
        _errorMsg = null;
      });
    }

    final String? token = await SessionManager.getToken();
    if (!mounted) return false;
    if (token == null) {
      _navigateToLogin();
      return false;
    }

    try {
      final res = await ApiClient.fetchCustomerDashboard(
        token: token,
        customerId: widget.customerId,
      );
      if (!mounted) return false;

      final bool disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;

      setState(() {
        _data = res;
        _loading = false;
        _errorMsg = null;
      });

      if (disableAnimations) {
        _enterCtrl.value = 1.0;
        _chartCtrl.value = 1.0;
      } else {
        if (initial) {
          _enterCtrl.forward(from: 0.0);
        }
        _chartCtrl.forward(from: 0.0);
      }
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
        _loading = false;
        if (_data == null) {
          _errorMsg = err.message;
        }
      });
      return false;
    } catch (e) {
      if (!mounted) return false;
      setState(() {
        _loading = false;
        if (_data == null) {
          _errorMsg = 'Gagal memuat dashboard toko: $e';
        }
      });
      return false;
    }
  }

  Future<void> _handleCheckInPressed() async {
    final data = _data;
    if (data == null || _submittingCheckin || _submittingCheckout) return;

    final ActiveCheckinInfo? active = data.activeCheckin;

    // Bila sudah check-in di toko ini -> tampilkan popup smooth pilih SO Fisik atau Order Deposit
    if (active != null && active.customerId == data.customer.id) {
      await _showChooseOrderTypeSheet(data.customer, active);
      return;
    }

    // Bila masih check-in di outlet sebelumnya -> tampilkan sheet wajib checkout dulu!
    if (active != null && active.customerId != data.customer.id) {
      await _showMustCheckoutPreviousSheet(active);
      return;
    }

    setState(() => _submittingCheckin = true);
    try {
      final String? token = await SessionManager.getToken();
      if (!mounted || token == null) {
        _navigateToLogin();
        return;
      }

      final loc = await LocationService.captureCurrentLocation();
      if (!mounted) return;

      final outcome = await ApiClient.checkInCustomer(
        token: token,
        customerId: data.customer.id,
        orderChannel: widget.orderChannel,
        latitude: loc.latitude,
        longitude: loc.longitude,
        accuracy: loc.accuracy,
        isMockLocation: loc.isMockLocation,
        deviceInfo: loc.deviceInfo,
      );

      if (!mounted) return;

      if (!outcome.success && outcome.conflictActiveCheckin != null) {
        setState(() {
          _data = CustomerDashboardData(
            customer: data.customer,
            salesSummary: data.salesSummary,
            arSummary: data.arSummary,
            recentOrders: data.recentOrders,
            activeCheckin: outcome.conflictActiveCheckin,
          );
          _submittingCheckin = false;
        });
        await _showMustCheckoutPreviousSheet(outcome.conflictActiveCheckin!);
        return;
      }

      if (outcome.checkin != null) {
        setState(() {
          _data = CustomerDashboardData(
            customer: data.customer,
            salesSummary: data.salesSummary,
            arSummary: data.arSummary,
            recentOrders: data.recentOrders,
            activeCheckin: outcome.checkin,
          );
          _submittingCheckin = false;
        });

        _showFloatingToast(outcome.message, isSuccess: true);
        await _showChooseOrderTypeSheet(data.customer, outcome.checkin!);
      }
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
        return;
      }
      _showFloatingToast(err.message, isSuccess: false);
    } finally {
      if (mounted) {
        setState(() => _submittingCheckin = false);
      }
    }
  }

  Future<void> _handleCheckOutCurrentOutlet(ActiveCheckinInfo target) async {
    if (_submittingCheckout) return;
    setState(() => _submittingCheckout = true);

    try {
      final String? token = await SessionManager.getToken();
      if (!mounted || token == null) {
        _navigateToLogin();
        return;
      }

      final loc = await LocationService.captureCurrentLocation();
      if (!mounted) return;

      final res = await ApiClient.checkOutCustomer(
        token: token,
        checkinId: target.id,
        latitude: loc.latitude,
        longitude: loc.longitude,
        accuracy: loc.accuracy,
      );

      if (!mounted) return;
      _showFloatingToast(res.message, isSuccess: true);
      await _loadDashboard();
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
        return;
      }
      _showFloatingToast(err.message, isSuccess: false);
    } finally {
      if (mounted) {
        setState(() => _submittingCheckout = false);
      }
    }
  }

  Future<void> _showMustCheckoutPreviousSheet(
    ActiveCheckinInfo previousCheckin,
  ) async {
    final bool? didCheckout = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66171923),
      builder: (ctx) => _CheckoutPreviousOutletSheet(
        previousCheckin: previousCheckin,
      ),
    );

    if (!mounted) return;
    if (didCheckout == true) {
      _showFloatingToast(
        'Checkout dari ${previousCheckin.customerName} berhasil. Silakan Check-in sekarang.',
        isSuccess: true,
      );
      await _loadDashboard();
    }
  }

  Future<void> _showChooseOrderTypeSheet(
    CustomerDetailInfo customer,
    ActiveCheckinInfo checkin,
  ) async {
    final String? chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x660F172A),
      builder: (ctx) => _ChooseOrderTypeSheet(
        customerName: customer.name,
        preferredChannel: widget.orderChannel,
      ),
    );

    if (!mounted || chosen == null) return;
    if (chosen == 'FISIK') {
      await _openCreateSoScreen(customer, checkin);
    } else if (chosen == 'DEPOSIT') {
      await _openCreateDepositScreen(customer, checkin);
    }
  }

  Future<void> _openCreateDepositScreen(
    CustomerDetailInfo customer,
    ActiveCheckinInfo checkin,
  ) async {
    final bool? didCreate = await Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => CreateDepositScreen(
          customer: customer,
          checkin: checkin,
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
    if (didCreate == true) {
      await _loadDashboard();
    }
  }

  Future<void> _openCreateSoScreen(
    CustomerDetailInfo customer,
    ActiveCheckinInfo checkin,
  ) async {
    final bool? checkedOutInsideSo = await Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => CreateSoScreen(
          customer: customer,
          checkin: checkin,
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
    if (checkedOutInsideSo == true) {
      await _loadDashboard();
    }
  }

  void _showFloatingToast(String message, {required bool isSuccess}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.0, color: WahanaColors.white),
        ),
        backgroundColor:
            isSuccess ? WahanaColors.success : WahanaColors.cardDark,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(28.0, 0.0, 28.0, 16.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.0),
        ),
        duration: const Duration(milliseconds: 2100),
      ),
    );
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

  static String _shortCompactRupiah(int amount) {
    if (amount >= 1000000) {
      final double jt = amount / 1000000.0;
      return '${jt.toStringAsFixed(jt >= 10 ? 0 : 1).replaceAll('.0', '')} jt';
    }
    if (amount >= 1000) {
      return '${(amount / 1000.0).round()} rb';
    }
    return '$amount';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final String topTitle =
        data != null ? data.customer.name : widget.initialCustomerName;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar Neumorphism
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
                        Text(
                          topTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          data != null
                              ? 'Dashboard Customer • ${data.customer.code}'
                              : 'Memuat profil & performa toko…',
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

            // Body dengan Slime Pull-to-Refresh
            Expanded(
              child: SlimeRefreshView(
                enabled: !_loading,
                scrollController: _scrollController,
                onRefresh: () => _loadDashboard(initial: false),
                padding: const EdgeInsets.fromLTRB(8.0, 2.0, 8.0, 14.0),
                child: _loading
                    ? const SkeletonView()
                    : (_errorMsg != null && data == null)
                        ? _buildErrorState(_errorMsg!)
                        : data != null
                            ? AnimatedBuilder(
                                animation: _enterCtrl,
                                builder: (context, child) {
                                  return Opacity(
                                    opacity: _fadeAnim.value.clamp(0.0, 1.0),
                                    child: Transform.translate(
                                      offset: _slideAnim.value,
                                      child: child,
                                    ),
                                  );
                                },
                                child: _buildDashboardBody(data),
                              )
                            : const SizedBox.shrink(),
              ),
            ),

            // Sticky Action Bar Bawah (Check-in / Lanjut SO / Checkout)
            // Untuk level selain SALES (SPV / BM / GM) -> Mode Lihat (Read-Only)
            if (!_loading && data != null)
              (widget.readOnly || !data.canTransact)
                  ? _buildReadOnlyFooter(data)
                  : _buildBottomActionBar(data),
          ],
        ),
      ),
    );
  }

  Widget _buildReadOnlyFooter(CustomerDashboardData data) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16.0,
        10.0,
        16.0,
        MediaQuery.of(context).padding.bottom + 10.0,
      ),
      decoration: const BoxDecoration(
        color: WahanaColors.bg,
        border: Border(
          top: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.visibility_outlined,
            size: 15.0,
            color: WahanaColors.textSecondary,
          ),
          const SizedBox(width: 6.0),
          Text(
            'Mode Lihat (${data.salesLevel}) • Hanya informasi outlet',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: WahanaColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String msg) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48.0, horizontal: 20.0),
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
                fontSize: 13.0,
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
              onTap: () => _loadDashboard(initial: true),
              child: const Text(
                'Coba Lagi',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: WahanaColors.maroon,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardBody(CustomerDashboardData data) {
    final cust = data.customer;
    final sales = data.salesSummary;
    final ar = data.arSummary;
    final active = data.activeCheckin;

    final double creditRatio = cust.creditLimit > 0
        ? (cust.remainingCreditLimit / cust.creditLimit).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Peringatan jika sales masih ter-checkin di outlet lain
        if (active != null && active.customerId != cust.id)
          NeuBox(
            style: NeuStyle.raised,
            radius: 18.0,
            padding: const EdgeInsets.symmetric(
              horizontal: 14.0,
              vertical: 12.0,
            ),
            child: Row(
              children: [
                Container(
                  width: 34.0,
                  height: 34.0,
                  decoration: BoxDecoration(
                    color: const Color(0x1EA0243C),
                    borderRadius: BorderRadius.circular(11.0),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.info_outline_rounded,
                    size: 19.0,
                    color: WahanaColors.maroon,
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Text(
                    'Kamu masih aktif check-in di ${active.customerName}. Wajib checkout dulu sebelum check-in di sini.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: WahanaColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // 1. Kartu Header Profil Toko (Tanpa Tipe Retail/Grosir sesuai kesepakatan)
        NeuBox(
          style: NeuStyle.raised,
          radius: 20.0,
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NeuBox(
                    style: NeuStyle.inset,
                    radius: 16.0,
                    width: 48.0,
                    height: 48.0,
                    margin: EdgeInsets.zero,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.storefront_rounded,
                      size: 24.0,
                      color: WahanaColors.maroon,
                    ),
                  ),
                  const SizedBox(width: 12.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cust.name,
                          style: const TextStyle(
                            fontSize: 16.0,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.ink,
                          ),
                        ),
                        const SizedBox(height: 5.0),
                        Wrap(
                          spacing: 6.0,
                          runSpacing: 5.0,
                          children: [
                            _buildTagPill(
                              text: cust.code,
                              bg: const Color(0x16A0243C),
                              fg: WahanaColors.maroon,
                            ),
                            if (cust.isPjpToday)
                              _buildTagPill(
                                text: 'PJP Hari Ini',
                                bg: const Color(0x1E1F6B45),
                                fg: WahanaColors.success,
                              ),
                            if (active != null && active.customerId == cust.id)
                              _buildTagPill(
                                text: 'Sedang Check-in',
                                bg: const Color(0x1E1F6B45),
                                fg: WahanaColors.success,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12.0),
              Container(height: 1.0, color: const Color(0xFFDCE1EE)),
              const SizedBox(height: 10.0),
              _buildKeyValueRow('No. RS', cust.nomorRs),
              const SizedBox(height: 6.0),
              _buildKeyValueRow('Digipos ID', cust.digiposId),
              if (cust.ownerName != '-' && cust.ownerName.isNotEmpty) ...[
                const SizedBox(height: 6.0),
                _buildKeyValueRow('PIC / Pemilik', cust.ownerName),
              ],
              if (cust.phone != '-' && cust.phone.isNotEmpty) ...[
                const SizedBox(height: 6.0),
                _buildKeyValueRow('Telepon', cust.phone),
              ],
              const SizedBox(height: 6.0),
              _buildKeyValueRow('Alamat', cust.address),

              if (cust.creditLimit > 0) ...[
                const SizedBox(height: 12.0),
                Container(height: 1.0, color: const Color(0xFFDCE1EE)),
                const SizedBox(height: 10.0),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Sisa Limit Kredit Toko',
                        style: TextStyle(
                          fontSize: 12.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    ),
                    Text(
                      _formatRupiah(cust.remainingCreditLimit),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7.0),
                AnimatedBuilder(
                  animation: _chartAnim,
                  builder: (context, _) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(5.0),
                      child: SizedBox(
                        height: 6.5,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(color: WahanaColors.skeleton),
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor:
                                  (creditRatio * _chartAnim.value).clamp(0.0, 1.0),
                              child: Container(color: WahanaColors.maroon),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 5.0),
                Text(
                  'Plafon total ${_formatRupiah(cust.creditLimit)}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),

        // 2. Kartu Performa Penjualan & Grafik 6 Bulan (Dark Neumorphism)
        NeuBox(
          style: NeuStyle.dark,
          radius: 22.0,
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Performa Pembelian Toko',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.white,
                      ),
                    ),
                  ),
                  Text(
                    '${sales.totalSoCount} SO • ${sales.totalPcs} pcs',
                    style: const TextStyle(
                      fontSize: 11.0,
                      color: WahanaColors.chartLine,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10.0),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Omzet Bulan Ini',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: WahanaColors.cardDarkCaption,
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        AnimatedBuilder(
                          animation: _chartAnim,
                          builder: (_, __) => Text(
                            _formatRupiah(
                              (sales.thisMonthOmzet * _chartAnim.value).round(),
                            ),
                            style: const TextStyle(
                              fontSize: 18.0,
                              fontWeight: FontWeight.w600,
                              color: WahanaColors.white,
                            ),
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
                          'Total Akumulasi',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: WahanaColors.cardDarkCaption,
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        AnimatedBuilder(
                          animation: _chartAnim,
                          builder: (_, __) => Text(
                            _formatRupiah(
                              (sales.totalOmzet * _chartAnim.value).round(),
                            ),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: WahanaColors.cardDarkCaption,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14.0),
              _buildSixMonthChart(sales),
              const SizedBox(height: 8.0),
              Text(
                'Order terakhir: ${sales.lastOrderDate}',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: WahanaColors.cardDarkCaption,
                ),
              ),
            ],
          ),
        ),

        // 2b. Tombol Print Struk Outlet (Membuka UI Detail Print + Share)
        _buildPrintOutletButton(data.todayOutletReceipt),

        // 3. Ringkasan Piutang (AR) Toko
        const Padding(
          padding: EdgeInsets.fromLTRB(14.0, 6.0, 14.0, 2.0),
          child: Text(
            'Status Piutang (AR)',
            style: TextStyle(
              fontSize: 16.0,
              fontWeight: FontWeight.w500,
              color: WahanaColors.ink,
            ),
          ),
        ),
        NeuBox(
          style: NeuStyle.raised,
          radius: 18.0,
          padding: const EdgeInsets.all(15.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Tagihan Belum Lunas',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 3.0),
                        Text(
                          _formatRupiah(ar.unpaidTotal),
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w600,
                            color: ar.unpaidTotal > 0
                                ? WahanaColors.maroon
                                : WahanaColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildTagPill(
                    text: ar.unpaidCount > 0
                        ? '${ar.unpaidCount} Faktur Aktif'
                        : 'Lunas / Bersih',
                    bg: ar.unpaidCount > 0
                        ? const Color(0x16A0243C)
                        : const Color(0x1E1F6B45),
                    fg: ar.unpaidCount > 0
                        ? WahanaColors.maroon
                        : WahanaColors.success,
                  ),
                ],
              ),
              if (ar.overdueCount > 0) ...[
                const SizedBox(height: 10.0),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11.0,
                    vertical: 8.0,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x16A0243C),
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 16.0,
                        color: WahanaColors.maroon,
                      ),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: Text(
                          '${ar.overdueCount} faktur melewati jatuh tempo (${_formatRupiah(ar.overdueTotal)})',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.maroon,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (ar.openInvoices.isNotEmpty) ...[
                const SizedBox(height: 10.0),
                Container(height: 1.0, color: const Color(0xFFDCE1EE)),
                for (final inv in ar.openInvoices) ...[
                  const SizedBox(height: 9.0),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    inv.docNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: WahanaColors.ink,
                                    ),
                                  ),
                                ),
                                if (inv.isOverdue) ...[
                                  const SizedBox(width: 6.0),
                                  _buildTagPill(
                                    text: 'JATUH TEMPO',
                                    bg: const Color(0x22A0243C),
                                    fg: WahanaColors.maroon,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2.0),
                            Text(
                              'Jatuh tempo: ${inv.dueDate}',
                              style: const TextStyle(
                                fontSize: 11.0,
                                color: WahanaColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _formatRupiah(inv.balanceAmount),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: WahanaColors.maroon,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),

        // 4. Riwayat Transaksi Terakhir di Toko Ini (SO Fisik & Deposit)
        const Padding(
          padding: EdgeInsets.fromLTRB(14.0, 6.0, 14.0, 2.0),
          child: Text(
            'Riwayat Transaksi Terakhir',
            style: TextStyle(
              fontSize: 16.0,
              fontWeight: FontWeight.w500,
              color: WahanaColors.ink,
            ),
          ),
        ),
        if (data.recentOrders.isEmpty && data.recentDeposits.isEmpty)
          NeuBox(
            style: NeuStyle.raised,
            radius: 18.0,
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 18.0,
            ),
            child: const Text(
              'Belum ada riwayat transaksi pada toko ini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.0,
                color: WahanaColors.textSecondary,
              ),
            ),
          )
        else ...[
          for (final so in data.recentOrders)
            NeuBox(
              style: NeuStyle.raised,
              radius: 18.0,
              padding: const EdgeInsets.symmetric(
                horizontal: 15.0,
                vertical: 12.0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                so.docNumber,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.0,
                                  fontWeight: FontWeight.w600,
                                  color: WahanaColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6.0),
                            _buildTagPill(
                              text: 'FISIK',
                              bg: const Color(0x16A0243C),
                              fg: WahanaColors.maroon,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2.0),
                        Text(
                          '${so.orderDate} • ${so.totalQty} pcs • ${so.status}',
                          style: const TextStyle(
                            fontSize: 11.0,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatRupiah(so.grandTotal),
                    style: const TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                      color: WahanaColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          for (final dep in data.recentDeposits)
            NeuBox(
              style: NeuStyle.raised,
              radius: 18.0,
              padding: const EdgeInsets.symmetric(
                horizontal: 15.0,
                vertical: 12.0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                dep.docNumber,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.0,
                                  fontWeight: FontWeight.w600,
                                  color: WahanaColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6.0),
                            _buildTagPill(
                              text: 'DEPOSIT ${dep.depositType}',
                              bg: dep.depositType.startsWith('FINPAY')
                                  ? const Color(0x1A6D28D9)
                                  : const Color(0x1A0284C7),
                              fg: dep.depositType.startsWith('FINPAY')
                                  ? const Color(0xFF6D28D9)
                                  : const Color(0xFF0369A1),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2.0),
                        Text(
                          '${dep.depositDate}${dep.nomorRs.isNotEmpty ? ' • RS: ${dep.nomorRs}' : ''}',
                          style: const TextStyle(
                            fontSize: 11.0,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatRupiah(dep.amount),
                    style: const TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0369A1),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildPrintOutletButton(OutletCombinedReceiptData? rec) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        if (rec == null || !rec.hasTransactions) {
          _showFloatingToast(
            'Belum ada transaksi hari ini untuk dicetak',
            isSuccess: false,
          );
          return;
        }
        OutletCombinedReceiptSheet.show(context, receipt: rec);
      },
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 16.0,
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 13.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(
              Icons.print_rounded,
              size: 19.0,
              color: WahanaColors.maroon,
            ),
            SizedBox(width: 9.0),
            Text(
              'Print',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: WahanaColors.maroon,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSixMonthChart(CustomerSalesSummary sales) {
    final labels = sales.chartLabels;
    final values = sales.chartValues;
    if (labels.isEmpty || values.isEmpty) {
      return const SizedBox(height: 84.0);
    }

    final int maxVal = values.fold<int>(0, (prev, el) => math.max(prev, el));

    return AnimatedBuilder(
      animation: _chartAnim,
      builder: (context, _) {
        final double prog = _chartAnim.value;
        return SizedBox(
          height: 110.0,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List<Widget>.generate(labels.length, (i) {
              final int val = i < values.length ? values[i] : 0;
              final double ratio = maxVal > 0 ? (val / maxVal) : 0.0;
              final double barH = math.max(5.0, 62.0 * ratio * prog);
              final bool isLast = i == labels.length - 1;

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        val > 0 ? _shortCompactRupiah(val) : '-',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight:
                              isLast ? FontWeight.w600 : FontWeight.w400,
                          color: isLast
                              ? WahanaColors.white
                              : WahanaColors.cardDarkCaption,
                        ),
                      ),
                      const SizedBox(height: 5.0),
                      Container(
                        height: barH,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(7.0),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isLast
                                ? const [
                                    WahanaColors.pillEnd,
                                    WahanaColors.maroon,
                                  ]
                                : const [
                                    Color(0xFFFF8FA3),
                                    Color(0x66FF7A90),
                                  ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6.0),
                      Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight:
                              isLast ? FontWeight.w600 : FontWeight.w400,
                          color: isLast
                              ? WahanaColors.white
                              : WahanaColors.cardDarkCaption,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }

  Widget _buildBottomActionBar(CustomerDashboardData data) {
    final active = data.activeCheckin;
    final bool checkedInHere =
        active != null && active.customerId == data.customer.id;

    return Container(
      padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 12.0),
      decoration: const BoxDecoration(
        color: WahanaColors.bg,
        border: Border(
          top: BorderSide(color: Color(0xFFDCE1EE), width: 1.0),
        ),
      ),
      child: checkedInHere
          ? Row(
              children: [
                Expanded(
                  flex: 4,
                  child: NeuBox(
                    style: NeuStyle.raised,
                    radius: 16.0,
                    height: 50.0,
                    margin: const EdgeInsets.only(right: 6.0),
                    interactive: !_submittingCheckout,
                    alignment: Alignment.center,
                    onTap: _submittingCheckout
                        ? null
                        : () => _handleCheckOutCurrentOutlet(active),
                    child: _submittingCheckout
                        ? const SizedBox(
                            height: 18.0,
                            child: DotsLoadingView(
                              color: WahanaColors.maroon,
                            ),
                          )
                        : const Text(
                            'Checkout',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: WahanaColors.maroon,
                            ),
                          ),
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: GestureDetector(
                    onTap: _handleCheckInPressed,
                    child: Container(
                      height: 50.0,
                      margin: const EdgeInsets.only(left: 6.0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16.0),
                        gradient: const LinearGradient(
                          colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: WahanaColors.pillGlow,
                            blurRadius: 12.0,
                            offset: Offset(0.0, 4.0),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(
                            Icons.shopping_bag_outlined,
                            size: 18.0,
                            color: WahanaColors.white,
                          ),
                          SizedBox(width: 8.0),
                          Text(
                            'Buat Order',
                            style: TextStyle(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w600,
                              color: WahanaColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            )
          : GestureDetector(
              onTap: _submittingCheckin ? null : _handleCheckInPressed,
              child: Container(
                height: 52.0,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16.0),
                  gradient: const LinearGradient(
                    colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: WahanaColors.pillGlow,
                      blurRadius: 12.0,
                      offset: Offset(0.0, 4.0),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: _submittingCheckin
                    ? const SizedBox(
                        height: 18.0,
                        child: DotsLoadingView(color: WahanaColors.white),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(
                            Icons.pin_drop_rounded,
                            size: 19.0,
                            color: WahanaColors.white,
                          ),
                          SizedBox(width: 8.0),
                          Text(
                            'Check-in & Buat SO',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: WahanaColors.white,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
    );
  }

  Widget _buildTagPill({
    required String text,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildKeyValueRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90.0,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.0,
              color: WahanaColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8.0),
        Expanded(
          child: Text(
            value.isEmpty ? '-' : value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: WahanaColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// Bottom Sheet saat sales mencoba Check-in di toko baru padahal belum Checkout di toko sebelumnya.
class _CheckoutPreviousOutletSheet extends StatefulWidget {
  final ActiveCheckinInfo previousCheckin;

  const _CheckoutPreviousOutletSheet({
    required this.previousCheckin,
  });

  @override
  State<_CheckoutPreviousOutletSheet> createState() =>
      _CheckoutPreviousOutletSheetState();
}

class _CheckoutPreviousOutletSheetState
    extends State<_CheckoutPreviousOutletSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _doCheckout() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final String? token = await SessionManager.getToken();
      if (!mounted || token == null) return;

      final loc = await LocationService.captureCurrentLocation();
      if (!mounted) return;

      await ApiClient.checkOutCustomer(
        token: token,
        checkinId: widget.previousCheckin.id,
        latitude: loc.latitude,
        longitude: loc.longitude,
        accuracy: loc.accuracy,
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Gagal checkout: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final prev = widget.previousCheckin;

    return Container(
      margin: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 14.0),
      padding: const EdgeInsets.fromLTRB(20.0, 14.0, 20.0, 22.0),
      decoration: BoxDecoration(
        color: WahanaColors.bg,
        borderRadius: BorderRadius.circular(26.0),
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
                color: WahanaColors.shadowDark,
                borderRadius: BorderRadius.circular(3.0),
              ),
            ),
          ),
          const SizedBox(height: 16.0),
          Center(
            child: NeuBox(
              style: NeuStyle.inset,
              radius: 28.0,
              width: 56.0,
              height: 56.0,
              margin: EdgeInsets.zero,
              alignment: Alignment.center,
              child: const Icon(
                Icons.store_mall_directory_outlined,
                size: 26.0,
                color: WahanaColors.maroon,
              ),
            ),
          ),
          const SizedBox(height: 14.0),
          const Text(
            'Checkout Outlet Sebelumnya',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w600,
              color: WahanaColors.ink,
            ),
          ),
          const SizedBox(height: 8.0),
          Text(
            'Kamu harus checkout dulu di outlet sebelumnya (${prev.customerName}) sebelum melakukan check-in di outlet baru.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: WahanaColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14.0),
          NeuBox(
            style: NeuStyle.inset,
            radius: 16.0,
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.all(13.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prev.customerName,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: WahanaColors.ink,
                  ),
                ),
                const SizedBox(height: 3.0),
                Text(
                  '${prev.customerCode} • Check-in: ${prev.checkinTimeLabel}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10.0),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.0,
                color: WahanaColors.maroon,
              ),
            ),
          ],
          const SizedBox(height: 16.0),
          GestureDetector(
            onTap: _busy ? null : _doCheckout,
            child: Container(
              height: 48.0,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15.0),
                gradient: const LinearGradient(
                  colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                ),
              ),
              alignment: Alignment.center,
              child: _busy
                  ? const SizedBox(
                      height: 18.0,
                      child: DotsLoadingView(color: WahanaColors.white),
                    )
                  : Text(
                      'Checkout dari ${prev.customerName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.white,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 8.0),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: const Text(
              'Nanti saja',
              style: TextStyle(
                fontSize: 12.5,
                color: WahanaColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Smooth animated bottom sheet pilihan Order Fisik vs Order Deposit setelah Check-in.
class _ChooseOrderTypeSheet extends StatefulWidget {
  final String customerName;
  final String preferredChannel;

  const _ChooseOrderTypeSheet({
    required this.customerName,
    this.preferredChannel = 'FISIK',
  });

  @override
  State<_ChooseOrderTypeSheet> createState() => _ChooseOrderTypeSheetState();
}

class _ChooseOrderTypeSheetState extends State<_ChooseOrderTypeSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final Animation<double> _fade1;
  late final Animation<Offset> _slide1;
  late final Animation<double> _fade2;
  late final Animation<Offset> _slide2;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _fade1 = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOutCubic),
    );
    _slide1 = Tween<Offset>(
      begin: const Offset(0.0, 0.14),
      end: Offset.zero,
    ).animate(_fade1);

    _fade2 = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.18, 1.0, curve: Curves.easeOutCubic),
    );
    _slide2 = Tween<Offset>(
      begin: const Offset(0.0, 0.14),
      end: Offset.zero,
    ).animate(_fade2);

    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool preferDeposit =
        widget.preferredChannel.toUpperCase() == 'DEPOSIT';

    return Container(
      decoration: const BoxDecoration(
        color: WahanaColors.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.0)),
      ),
      padding: EdgeInsets.fromLTRB(
        18.0,
        12.0,
        18.0,
        MediaQuery.of(context).padding.bottom + 18.0,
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
          const SizedBox(height: 16.0),
          const Text(
            'Pilih Jenis Order',
            style: TextStyle(
              fontSize: 17.5,
              fontWeight: FontWeight.w800,
              color: WahanaColors.ink,
            ),
          ),
          const SizedBox(height: 3.0),
          Text(
            widget.customerName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.0,
              color: WahanaColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16.0),

          // Kartu 1: Order Fisik
          FadeTransition(
            opacity: _fade1,
            child: SlideTransition(
              position: _slide1,
              child: _optionTile(
                title: 'Order Fisik (SO)',
                subtitle: 'SA, Voucher Fisik, & Produk Kanvas Gudang',
                icon: Icons.shopping_bag_rounded,
                accent: WahanaColors.maroon,
                isPreferred: !preferDeposit,
                onTap: () => Navigator.of(context).pop('FISIK'),
              ),
            ),
          ),
          const SizedBox(height: 12.0),

          // Kartu 2: Order Deposit
          FadeTransition(
            opacity: _fade2,
            child: SlideTransition(
              position: _slide2,
              child: _optionTile(
                title: 'Order Deposit (LA & FINPAY)',
                subtitle: 'Input saldo LinkAja (DLA) atau FINPAY (DFP)',
                icon: Icons.account_balance_wallet_rounded,
                accent: const Color(0xFF0284C7),
                isPreferred: preferDeposit,
                onTap: () => Navigator.of(context).pop('DEPOSIT'),
              ),
            ),
          ),
          const SizedBox(height: 10.0),

          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'Batal',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: WahanaColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _optionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required bool isPreferred,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20.0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20.0),
        child: Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20.0),
            border: Border.all(
              color: isPreferred
                  ? accent.withOpacity(0.55)
                  : const Color(0xFFE2E8F0),
              width: isPreferred ? 1.6 : 1.0,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0D0F172A),
                blurRadius: 12.0,
                offset: Offset(0.0, 4.0),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48.0,
                height: 48.0,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14.0),
                ),
                child: Icon(icon, color: accent, size: 24.0),
              ),
              const SizedBox(width: 14.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: WahanaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3.0),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: accent,
                size: 24.0,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
