import 'dart:async';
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
import '../widgets/skeleton_view.dart';
import '../widgets/so_cart_fx.dart';
import 'login_screen.dart';
import 'so_receipt_preview_screen.dart';

enum _SoScreenStep {
  catalog,
  review,
  successOnboard,
}

class CreateSoScreen extends StatefulWidget {
  final CustomerDetailInfo customer;
  final ActiveCheckinInfo checkin;

  const CreateSoScreen({
    super.key,
    required this.customer,
    required this.checkin,
  });

  @override
  State<CreateSoScreen> createState() => _CreateSoScreenState();
}

class _CreateSoScreenState extends State<CreateSoScreen>
    with TickerProviderStateMixin {
  final SoFlightController _flightController = SoFlightController();
  final GlobalKey _cartKey = GlobalKey();
  final Map<int, GlobalKey> _productTileKeys = {};

  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  _SoScreenStep _step = _SoScreenStep.catalog;
  bool _loadingCatalog = true;
  String? _loadError;

  SoCatalogResponse? _catalog;
  int? _selectedProgramId;
  int? _selectedSoDescriptionId;
  String _selectedTypeFilter = 'ALL'; // ALL | PERDANA | VOUCHER | MODEM
  String _searchQuery = '';

  /// productId -> quantity
  final Map<int, int> _cartQty = {};
  int _cartBumpSignal = 0;

  // State loading proses submit SO -> GD -> AR
  bool _submittingOrder = false;
  int _processingStageIndex = 0;
  Timer? _processingStageTimer;
  SoSubmitResult? _submitResult;
  bool _checkingOutAfterSuccess = false;

  late final AnimationController _onboardAnimCtrl;

  @override
  void initState() {
    super.initState();
    _onboardAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    _fetchCatalog();
  }

  @override
  void dispose() {
    _processingStageTimer?.cancel();
    _searchCtrl.dispose();
    _notesCtrl.dispose();
    _onboardAnimCtrl.dispose();
    super.dispose();
  }

  GlobalKey _tileKeyFor(int productId) {
    return _productTileKeys.putIfAbsent(productId, () => GlobalKey());
  }

  SoDescriptionOption? get _selectedSoDescription {
    final cat = _catalog;
    final did = _selectedSoDescriptionId;
    if (cat == null || did == null) return null;
    for (final d in cat.soDescriptions) {
      if (d.id == did) return d;
    }
    return null;
  }

  Future<void> _openSoDescriptionPicker(List<SoDescriptionOption> options) async {
    if (options.isEmpty) {
      _showToast('Master Deskripsi SO belum tersedia untuk cluster Anda.');
      return;
    }
    String query = '';
    final chosen = await showModalBottomSheet<SoDescriptionOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final q = query.trim().toLowerCase();
            final filtered = q.isEmpty
                ? options
                : options
                      .where(
                        (d) =>
                            d.name.toLowerCase().contains(q) ||
                            d.code.toLowerCase().contains(q),
                      )
                      .toList();
            return SafeArea(
              child: Container(
                height: MediaQuery.of(ctx).size.height * 0.68,
                decoration: const BoxDecoration(
                  color: WahanaColors.bg,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 10.0),
                    Container(
                      width: 40.0,
                      height: 4.0,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(999.0),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Pilih Deskripsi SO *',
                              style: TextStyle(
                                fontSize: 15.0,
                                fontWeight: FontWeight.w800,
                                color: WahanaColors.ink,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close_rounded, size: 20.0),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: NeuBox(
                        style: NeuStyle.inset,
                        radius: 14.0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12.0,
                          vertical: 2.0,
                        ),
                        child: TextField(
                          autofocus: true,
                          onChanged: (val) => setModalState(() => query = val),
                          style: const TextStyle(
                            fontSize: 13.0,
                            color: WahanaColors.ink,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            icon: Icon(
                              Icons.search_rounded,
                              size: 18.0,
                              color: WahanaColors.textSecondary,
                            ),
                            hintText: 'Ketik untuk cari deskripsi SO…',
                            hintStyle: TextStyle(
                              fontSize: 12.5,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10.0),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text(
                                'Deskripsi SO tidak ditemukan.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 20.0),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8.0),
                              itemBuilder: (_, idx) {
                                final item = filtered[idx];
                                final isSelected = item.id == _selectedSoDescriptionId;
                                return GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(item),
                                  child: NeuBox(
                                    style: isSelected ? NeuStyle.inset : NeuStyle.raised,
                                    radius: 14.0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14.0,
                                      vertical: 12.0,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.name,
                                                style: TextStyle(
                                                  fontSize: 13.0,
                                                  fontWeight: FontWeight.w700,
                                                  color: isSelected
                                                      ? WahanaColors.maroon
                                                      : WahanaColors.ink,
                                                ),
                                              ),
                                              if (item.code.isNotEmpty)
                                                Text(
                                                  item.code,
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    color: WahanaColors.textSecondary,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (isSelected)
                                          const Icon(
                                            Icons.check_circle_rounded,
                                            size: 20.0,
                                            color: WahanaColors.maroon,
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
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
    if (chosen != null && mounted) {
      setState(() => _selectedSoDescriptionId = chosen.id);
    }
  }

  SoProgramEvent? get _selectedProgram {
    final cat = _catalog;
    final pid = _selectedProgramId;
    if (cat == null || pid == null) return null;
    for (final p in cat.programs) {
      if (p.id == pid) return p;
    }
    return null;
  }

  /// Semua Program Event aktif yang mencakup produk tertentu.
  List<SoProgramEvent> _programsForProduct(int productId) {
    final cat = _catalog;
    if (cat == null || cat.programs.isEmpty) return const [];
    return cat.programs
        .where((p) => p.rulesByProductId.containsKey(productId))
        .toList();
  }

  /// Program Event aktif yang minimal punya 1 item cocok dengan isi keranjang saat ini.
  List<SoProgramEvent> get _matchingCartPrograms {
    final cat = _catalog;
    if (cat == null || cat.programs.isEmpty || _cartQty.isEmpty) {
      return const [];
    }
    final activeIds = _cartQty.entries
        .where((e) => e.value > 0)
        .map((e) => e.key)
        .toSet();
    if (activeIds.isEmpty) return const [];
    return cat.programs
        .where((p) => activeIds.any(p.rulesByProductId.containsKey))
        .toList();
  }

  /// Jika item promo dihapus dari keranjang sehingga program aktif tidak lagi relevan,
  /// otomatis reset kembali ke Harga Normal.
  void _syncSelectedProgramWithCart() {
    if (_selectedProgramId == null) return;
    final stillRelevant =
        _matchingCartPrograms.any((p) => p.id == _selectedProgramId);
    if (!stillRelevant) {
      _selectedProgramId = null;
    }
  }

  /// Menghitung harga satuan terkunci (Master Normal vs Program Event Promo).
  ({int unitPrice, bool isPromo, int minQty, bool hasProgramRule})
      _resolveProductPricing(SoProductItem item, {int? forQty}) {
    final prog = _selectedProgram;
    if (prog == null) {
      return (
        unitPrice: item.normalPrice,
        isPromo: false,
        minQty: 1,
        hasProgramRule: false,
      );
    }

    final rule = prog.rulesByProductId[item.id];
    if (rule == null) {
      return (
        unitPrice: item.normalPrice,
        isPromo: false,
        minQty: 1,
        hasProgramRule: false,
      );
    }

    final int effectiveQty = forQty ?? (_cartQty[item.id] ?? 0);
    // Saat belum masuk keranjang (qty 0) dan minQty == 1, tampilkan harga promo langsung;
    // jika sudah di keranjang, harga promo aktif ketika qty >= minQty.
    final bool qualifies = effectiveQty == 0
        ? rule.minQty <= 1
        : effectiveQty >= rule.minQty;

    return (
      unitPrice: qualifies ? rule.promoUnitPrice : item.normalPrice,
      isPromo: qualifies,
      minQty: rule.minQty,
      hasProgramRule: true,
    );
  }

  int get _totalCartTypes => _cartQty.entries.where((e) => e.value > 0).length;

  int get _totalCartPcs =>
      _cartQty.values.fold<int>(0, (sum, q) => sum + (q > 0 ? q : 0));

  int get _cartGrandTotal {
    final cat = _catalog;
    if (cat == null) return 0;
    int sum = 0;
    for (final p in cat.products) {
      final int q = _cartQty[p.id] ?? 0;
      if (q <= 0) continue;
      final pricing = _resolveProductPricing(p, forQty: q);
      sum += q * pricing.unitPrice;
    }
    return sum;
  }

  int get _cartNormalTotal {
    final cat = _catalog;
    if (cat == null) return 0;
    int sum = 0;
    for (final p in cat.products) {
      final int q = _cartQty[p.id] ?? 0;
      if (q <= 0) continue;
      sum += q * p.normalPrice;
    }
    return sum;
  }

  Future<void> _fetchCatalog() async {
    setState(() {
      _loadingCatalog = true;
      _loadError = null;
    });

    final String? token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _navigateToLogin();
      return;
    }

    try {
      final res = await ApiClient.fetchOrderCatalog(
        token: token,
        customerId: widget.customer.id,
      );
      if (!mounted) return;
      setState(() {
        _catalog = res;
        _loadingCatalog = false;
        _loadError = null;
      });
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
        return;
      }
      setState(() {
        _loadingCatalog = false;
        _loadError = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingCatalog = false;
        _loadError = 'Gagal memuat katalog gudang sales: $e';
      });
    }
  }

  void _addProductWithFlight(
    SoProductItem item, {
    int deltaQty = 1,
    Offset tapGlobal = Offset.zero,
  }) {
    if (item.isExpired) {
      _showToast('Produk ${item.name} sudah expired dan tidak dapat dipesan.');
      return;
    }
    final int current = _cartQty[item.id] ?? 0;
    final int nextQty = current + deltaQty;

    if (nextQty > item.availableQty) {
      _showToast(
        'Stok ${item.name} hanya tersedia ${item.availableQty} ${item.uom}.',
      );
      return;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _cartQty[item.id] = nextQty;
    });

    // Luncurkan animasi ubin produk terbang melengkung menuju ikon keranjang
    final RenderBox? tileBox =
        _tileKeyFor(item.id).currentContext?.findRenderObject() as RenderBox?;
    final RenderBox? cartBox =
        _cartKey.currentContext?.findRenderObject() as RenderBox?;

    if (tileBox != null &&
        tileBox.hasSize &&
        cartBox != null &&
        cartBox.hasSize) {
      final Offset startGlobal =
          tileBox.localToGlobal(tileBox.size.center(Offset.zero));
      final Offset endGlobal =
          cartBox.localToGlobal(cartBox.size.center(Offset.zero));

      _flightController.launch(
        typeKey: item.typeKey,
        startGlobal: startGlobal,
        endGlobal: endGlobal,
        tapGlobal: tapGlobal,
        onArrive: () {
          if (mounted) {
            setState(() => _cartBumpSignal++);
          }
        },
      );
    } else {
      setState(() => _cartBumpSignal++);
    }
  }

  void _setExactQty(SoProductItem item, int newQty) {
    if (item.isExpired) return;
    final int clamped = newQty.clamp(0, item.availableQty);
    final int prev = _cartQty[item.id] ?? 0;
    setState(() {
      if (clamped <= 0) {
        _cartQty.remove(item.id);
      } else {
        _cartQty[item.id] = clamped;
      }
      _syncSelectedProgramWithCart();
      if (clamped > prev) {
        _cartBumpSignal++;
      }
    });

    // Jika di halaman review keranjang menjadi kosong, kembali ke katalog
    if (_step == _SoScreenStep.review && _totalCartPcs == 0) {
      setState(() => _step = _SoScreenStep.catalog);
    }
  }

  Future<void> _openQuickQtySheet(SoProductItem item) async {
    if (item.isExpired) return;
    final int current = _cartQty[item.id] ?? 0;
    final int? chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66171923),
      builder: (_) => _QuickQtyInputSheet(
        item: item,
        currentQty: current,
        unitPrice: _resolveProductPricing(
          item,
          forQty: math.max(1, current),
        ).unitPrice,
      ),
    );

    if (!mounted || chosen == null) return;
    final int prev = _cartQty[item.id] ?? 0;
    if (chosen > prev && _step == _SoScreenStep.catalog) {
      _setExactQty(item, prev);
      _addProductWithFlight(item, deltaQty: chosen - prev);
    } else {
      _setExactQty(item, chosen);
    }
  }

  void _goToReviewCheckout() {
    if (_totalCartPcs <= 0) {
      _showToast('Keranjang masih kosong. Pilih minimal 1 item terlebih dahulu.');
      return;
    }
    setState(() => _step = _SoScreenStep.review);
  }

  Future<void> _submitOrderNow() async {
    final cat = _catalog;
    if (cat == null || _submittingOrder) return;

    // Cek ulang validasi dasar di sisi aplikasi sebelum kirim ke server
    if (!cat.cutoff.isOpen) {
      _showToast('Pemesanan ditutup: ${cat.cutoff.reason}');
      return;
    }

    final int grandTotal = _cartGrandTotal;
    if (grandTotal <= 0 || _totalCartPcs <= 0) {
      _showToast('Keranjang masih kosong.');
      return;
    }

    if (grandTotal > cat.credit.remainingLimit) {
      _showToast(
        'Total SO (${_formatRupiah(grandTotal)}) melebihi sisa plafon kredit toko (${_formatRupiah(cat.credit.remainingLimit)}).',
      );
      return;
    }

    if (cat.soDescriptions.isNotEmpty && _selectedSoDescriptionId == null) {
      _showToast('Deskripsi SO wajib dipilih terlebih dahulu.');
      await _openSoDescriptionPicker(cat.soDescriptions);
      return;
    }

    final List<({int productId, int quantity})> payloadItems = [];
    for (final p in cat.products) {
      final int q = _cartQty[p.id] ?? 0;
      if (q > 0) {
        if (q > p.availableQty) {
          _showToast('Qty ${p.name} melebihi stok tersedia (${p.availableQty}).');
          return;
        }
        payloadItems.add((productId: p.id, quantity: q));
      }
    }

    // Kunci state SECARA SINKRON sebelum operasi async agar tidak pernah bisa double-klik!
    setState(() {
      _submittingOrder = true;
      _processingStageIndex = 0;
    });

    final String? token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      setState(() => _submittingOrder = false);
      _navigateToLogin();
      return;
    }

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    _processingStageTimer?.cancel();
    if (!disableAnimations) {
      _processingStageTimer = Timer.periodic(
        const Duration(milliseconds: 520),
        (t) {
          if (!mounted || !_submittingOrder) {
            t.cancel();
            return;
          }
          if (_processingStageIndex < 2) {
            setState(() => _processingStageIndex++);
          }
        },
      );
    }

    final Stopwatch minWatch = Stopwatch()..start();

    try {
      final result = await ApiClient.submitSalesOrder(
        token: token,
        customerId: widget.customer.id,
        checkinId: widget.checkin.id,
        programId: _selectedProgramId,
        soDescriptionId: _selectedSoDescriptionId,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        items: payloadItems,
      );

      // Pastikan transisi tahapan loading terlihat mulus minimal 1.150 ms
      if (!disableAnimations) {
        final int rem = 1150 - minWatch.elapsedMilliseconds;
        if (rem > 0) {
          await Future<void>.delayed(Duration(milliseconds: rem));
        }
      }

      if (!mounted) return;
      _processingStageTimer?.cancel();
      HapticFeedback.mediumImpact();

      setState(() {
        _submittingOrder = false;
        _submitResult = result;
        _cartQty.clear();
        _step = _SoScreenStep.successOnboard;
      });

      if (disableAnimations) {
        _onboardAnimCtrl.value = 1.0;
      } else {
        _onboardAnimCtrl.forward(from: 0.0);
      }
    } on ApiFailure catch (err) {
      _processingStageTimer?.cancel();
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
        return;
      }
      setState(() => _submittingOrder = false);
      _showToast(err.message);
    } catch (e) {
      _processingStageTimer?.cancel();
      if (!mounted) return;
      setState(() => _submittingOrder = false);
      _showToast('Gagal memproses transaksi SO: $e');
    }
  }

  Future<void> _openReceiptPreview(SoSubmitResult res) async {
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => SoReceiptPreviewScreen(receipt: res),
        transitionsBuilder: (_, anim, __, child) {
          final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.0, 0.05),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  Future<void> _checkoutAndExitFromSuccess() async {
    if (_checkingOutAfterSuccess) return;
    setState(() => _checkingOutAfterSuccess = true);

    try {
      final String? token = await SessionManager.getToken();
      if (!mounted || token == null) return;

      final loc = await LocationService.captureCurrentLocation();
      if (!mounted) return;

      final res = await ApiClient.checkOutCustomer(
        token: token,
        checkinId: widget.checkin.id,
        latitude: loc.latitude,
        longitude: loc.longitude,
        accuracy: loc.accuracy,
      );

      if (!mounted) return;
      _showToast(res.message, success: true);
      Navigator.of(context).pop(true);
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _checkingOutAfterSuccess = false);
      _showToast(err.message);
    } catch (_) {
      if (mounted) {
        setState(() => _checkingOutAfterSuccess = false);
      }
    }
  }

  void _showToast(String msg, {bool success = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          msg,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.8, color: WahanaColors.white),
        ),
        backgroundColor: success ? WahanaColors.success : WahanaColors.cardDark,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(24.0, 0.0, 24.0, 16.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.0),
        ),
        duration: const Duration(milliseconds: 2200),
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

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submittingOrder && _step == _SoScreenStep.catalog,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _submittingOrder) return;
        if (_step == _SoScreenStep.review) {
          setState(() => _step = _SoScreenStep.catalog);
        } else if (_step == _SoScreenStep.successOnboard) {
          Navigator.of(context).pop(true);
        }
      },
      child: Scaffold(
        backgroundColor: WahanaColors.bg,
        body: SoFlightOverlayStage(
          controller: _flightController,
          child: Stack(
            children: [
              SafeArea(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _step == _SoScreenStep.successOnboard &&
                          _submitResult != null
                      ? _buildSuccessOnboardingView(_submitResult!)
                      : _step == _SoScreenStep.review && _catalog != null
                          ? _buildReviewCheckoutView(_catalog!)
                          : _buildCatalogSelectionView(),
                ),
              ),

              // Overlay Animasi Loading Proses Transaksi SO -> GD -> AR
              if (_submittingOrder) _buildSubmittingOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAHAP 1: PILIH ITEM DARI GUDANG SALES + PROGRAM EVENT + KERANJANG TERBANG
  // ===========================================================================
  Widget _buildCatalogSelectionView() {
    final cat = _catalog;

    return Column(
      key: const ValueKey<String>('step_catalog'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Bar + Animated Cart Button (kanan atas)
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
                onTap: () => Navigator.of(context).pop(false),
                child: const Icon(
                  Icons.arrow_back_rounded,
                  size: 20.0,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(width: 6.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.customer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.ink,
                      ),
                    ),
                    Text(
                      cat != null
                          ? 'Gudang: ${cat.warehouse.name}'
                          : 'Memuat stok gudang sales…',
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
              const SizedBox(width: 8.0),
              Padding(
                padding: const EdgeInsets.only(right: 4.0),
                child: SoAnimatedCartButton(
                  key: _cartKey,
                  totalCount: _totalCartPcs,
                  bumpSignal: _cartBumpSignal,
                  onTap: _goToReviewCheckout,
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: _loadingCatalog
              ? const SingleChildScrollView(
                  padding: EdgeInsets.all(8.0),
                  child: SkeletonView(),
                )
              : _loadError != null
                  ? _buildLoadError(_loadError!)
                  : cat != null
                      ? _buildCatalogContent(cat)
                      : const SizedBox.shrink(),
        ),

        // Bottom Floating Summary Bar menuju Review Checkout
        if (!_loadingCatalog && cat != null && _totalCartPcs > 0)
          _buildCatalogBottomBar(cat),
      ],
    );
  }

  Widget _buildLoadError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: NeuBox(
          style: NeuStyle.raised,
          radius: 20.0,
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 40.0,
                color: WahanaColors.textSecondary,
              ),
              const SizedBox(height: 12.0),
              Text(
                message,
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
                onTap: _fetchCatalog,
                child: const Text(
                  'Muat Ulang',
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
      ),
    );
  }

  Widget _buildCatalogContent(SoCatalogResponse cat) {
    // Pisahkan item aktif vs item expired
    final List<SoProductItem> activeProducts =
        cat.products.where((p) => !p.isExpired).toList();
    final List<SoProductItem> expiredProducts =
        cat.products.where((p) => p.isExpired).toList();

    // Filter daftar produk berdasarkan tipe / tab Expired & kata kunci pencarian
    final String q = _searchQuery.trim().toLowerCase();
    final List<SoProductItem> sourceList =
        _selectedTypeFilter == 'EXPIRED' ? expiredProducts : activeProducts;
    final List<SoProductItem> filtered = sourceList.where((p) {
      if (_selectedTypeFilter != 'ALL' &&
          _selectedTypeFilter != 'EXPIRED' &&
          p.typeKey != _selectedTypeFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        return p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q) ||
            p.typeLabel.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    // Daftar tab dinamis dari Master Tipe Produk (/master/products) + Tab Expired di akhir
    final List<({String key, String label, bool isExpiredTab})> typeTabs = [
      (
        key: 'ALL',
        label: 'Semua (${activeProducts.length})',
        isExpiredTab: false,
      ),
    ];
    final Set<String> seenKeys = {};
    if (cat.productTypes.isNotEmpty) {
      for (final t in cat.productTypes) {
        if (seenKeys.add(t.key)) {
          final int cnt =
              activeProducts.where((x) => x.typeKey == t.key).length;
          typeTabs.add((
            key: t.key,
            label: '${t.label} ($cnt)',
            isExpiredTab: false,
          ));
        }
      }
    }
    // Fallback jika ada item aktif dengan typeKey belum masuk productTypes
    for (final p in activeProducts) {
      if (seenKeys.add(p.typeKey)) {
        final int cnt =
            activeProducts.where((x) => x.typeKey == p.typeKey).length;
        typeTabs.add((
          key: p.typeKey,
          label: '${p.typeLabel} ($cnt)',
          isExpiredTab: false,
        ));
      }
    }
    // Tab khusus Expired di paling kanan
    typeTabs.add((
      key: 'EXPIRED',
      label: 'Expired (${expiredProducts.length})',
      isExpiredTab: true,
    ));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Peringatan bila Cutoff Cluster tutup
        if (!cat.cutoff.isOpen)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: NeuBox(
              style: NeuStyle.raised,
              radius: 16.0,
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_clock_rounded,
                    size: 18.0,
                    color: WahanaColors.maroon,
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: Text(
                      cat.cutoff.reason,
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
          ),

        // Info Plafon Kredit Toko Ringkas
        Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 2.0, 16.0, 4.0),
          child: Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                size: 14.0,
                color: WahanaColors.textSecondary,
              ),
              const SizedBox(width: 5.0),
              const Text(
                'Sisa Plafon Toko:',
                style: TextStyle(
                  fontSize: 11.5,
                  color: WahanaColors.textSecondary,
                ),
              ),
              const SizedBox(width: 5.0),
              Text(
                _formatRupiah(cat.credit.remainingLimit),
                style: TextStyle(
                  fontSize: 12.0,
                  fontWeight: FontWeight.w700,
                  color: _cartGrandTotal > cat.credit.remainingLimit
                      ? WahanaColors.maroon
                      : WahanaColors.ink,
                ),
              ),
            ],
          ),
        ),

        // Tombol Program Event muncul otomatis saat keranjang berisi item yang terdaftar event
        if (_matchingCartPrograms.isNotEmpty)
          _buildContextualProgramBanner(_matchingCartPrograms),

        // Kotak Cari Item di Gudang Sales
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0),
          child: NeuBox(
            style: NeuStyle.inset,
            radius: 16.0,
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 1.0),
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
                    onChanged: (v) => setState(() => _searchQuery = v),
                    style: const TextStyle(
                      fontSize: 13.0,
                      color: WahanaColors.ink,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 10.0),
                      hintText: 'Cari nama item atau SKU di gudangmu…',
                      hintStyle: TextStyle(
                        fontSize: 12.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _searchCtrl.clear();
                      setState(() => _searchQuery = '');
                    },
                    child: const Icon(
                      Icons.close_rounded,
                      size: 17.0,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Filter Tab Tipe Item Dinamis (dari Master Tipe Produk + Expired)
        SizedBox(
          height: 40.0,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
            itemCount: typeTabs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8.0),
            itemBuilder: (context, idx) {
              final tab = typeTabs[idx];
              final bool active = _selectedTypeFilter == tab.key;
              final bool isExpTab = tab.isExpiredTab;
              return GestureDetector(
                onTap: () => setState(() => _selectedTypeFilter = tab.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13.0,
                    vertical: 5.0,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12.0),
                    gradient: active && !isExpTab
                        ? const LinearGradient(
                            colors: [
                              WahanaColors.pillStart,
                              WahanaColors.pillEnd,
                            ],
                          )
                        : null,
                    color: active
                        ? (isExpTab ? const Color(0xFF6B7280) : null)
                        : (isExpTab
                            ? const Color(0xFFE5E7EB)
                            : WahanaColors.skeleton),
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isExpTab) ...[
                        Icon(
                          Icons.event_busy_rounded,
                          size: 13.0,
                          color: active
                              ? WahanaColors.white
                              : const Color(0xFF6B7280),
                        ),
                        const SizedBox(width: 4.0),
                      ],
                      Text(
                        tab.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: active
                              ? WahanaColors.white
                              : (isExpTab
                                  ? const Color(0xFF4B5563)
                                  : WahanaColors.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Info banner saat tab Expired dibuka
        if (_selectedTypeFilter == 'EXPIRED' && expiredProducts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 2.0, 12.0, 4.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 8.0),
              decoration: BoxDecoration(
                color: const Color(0xFFECEFF4),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: const Color(0xFFD1D5DB)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 15.0,
                    color: Color(0xFF6B7280),
                  ),
                  SizedBox(width: 7.0),
                  Expanded(
                    child: Text(
                      'Item di bawah ini sudah melewati masa berlaku (expired) sehingga tidak dapat dimasukkan ke keranjang SO.',
                      style: TextStyle(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Daftar Produk di Gudang Sales
        Expanded(
          child: cat.products.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          size: 42.0,
                          color: Color(0xFF939CB2),
                        ),
                        const SizedBox(height: 10.0),
                        Text(
                          'Stok gudang ${cat.warehouse.name} saat ini kosong.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.0,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'Item tidak ditemukan pada filter ini.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8.0, 2.0, 8.0, 16.0),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        return _buildProductCatalogCard(
                          filtered[index],
                          canOrder: cat.cutoff.isOpen,
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildContextualProgramBanner(
    List<SoProgramEvent> matchingPrograms, {
    double horizontalPadding = 8.0,
  }) {
    final selectedProg = _selectedProgram;
    final bool isActive = selectedProg != null &&
        matchingPrograms.any((p) => p.id == selectedProg.id);

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 4.0, horizontalPadding, 4.0),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          _openProgramPickerSheet(matchingPrograms);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13.0, vertical: 11.0),
          decoration: BoxDecoration(
            color: isActive
                ? const Color(0xFFFDF2F4)
                : WahanaColors.logoGreenSoft,
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(
              color: isActive
                  ? WahanaColors.maroon.withValues(alpha: 0.35)
                  : WahanaColors.logoGreen.withValues(alpha: 0.55),
              width: 1.1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x10171923),
                blurRadius: 8.0,
                offset: Offset(0.0, 2.0),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 34.0,
                height: 34.0,
                decoration: BoxDecoration(
                  color: isActive
                      ? WahanaColors.maroon
                      : WahanaColors.logoGreenDark,
                  borderRadius: BorderRadius.circular(11.0),
                ),
                alignment: Alignment.center,
                child: Icon(
                  isActive
                      ? Icons.local_offer_rounded
                      : Icons.auto_awesome_rounded,
                  size: 17.5,
                  color: WahanaColors.white,
                ),
              ),
              const SizedBox(width: 10.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isActive
                          ? 'Program Event: ${selectedProg.name}'
                          : 'Tersedia ${matchingPrograms.length} Program Event',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: isActive
                            ? WahanaColors.maroon
                            : WahanaColors.logoGreenDark,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      isActive
                          ? '${selectedProg.code}${selectedProg.endDate != null && selectedProg.endDate!.isNotEmpty ? ' • s/d ${selectedProg.endDate}' : ''}'
                          : 'Ketuk untuk pakai harga event atau tetap harga normal',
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
              const SizedBox(width: 8.0),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11.0, vertical: 6.5),
                decoration: BoxDecoration(
                  color: isActive
                      ? WahanaColors.maroon
                      : WahanaColors.logoGreenDark,
                  borderRadius: BorderRadius.circular(11.0),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isActive ? 'Ubah' : 'Pilih Event',
                      style: const TextStyle(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.white,
                      ),
                    ),
                    const SizedBox(width: 2.0),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15.0,
                      color: WahanaColors.white,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openProgramPickerSheet(
    List<SoProgramEvent> matchingPrograms,
  ) async {
    final cat = _catalog;
    if (cat == null) return;

    final cartProductsById = <int, SoProductItem>{
      for (final p in cat.products)
        if ((_cartQty[p.id] ?? 0) > 0) p.id: p,
    };

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66171923),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.78,
            ),
            decoration: const BoxDecoration(
              color: WahanaColors.bg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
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
                  padding: const EdgeInsets.fromLTRB(18.0, 14.0, 18.0, 10.0),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pilih Program Event',
                              style: TextStyle(
                                fontSize: 16.0,
                                fontWeight: FontWeight.w700,
                                color: WahanaColors.ink,
                              ),
                            ),
                            SizedBox(height: 2.0),
                            Text(
                              'Harga item di keranjang akan otomatis menyesuaikan.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: WahanaColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(sheetCtx).pop(),
                        child: Container(
                          width: 32.0,
                          height: 32.0,
                          decoration: BoxDecoration(
                            color: WahanaColors.skeleton,
                            borderRadius: BorderRadius.circular(10.0),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.close_rounded,
                            size: 18.0,
                            color: WahanaColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1.0, color: Color(0xFFE2E6F0)),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Opsi 1: Harga Normal (Tanpa Program)
                        _buildProgramOptionTile(
                          title: 'Harga Normal (Tanpa Program)',
                          subtitle:
                              'Gunakan harga standar outlet tanpa promo event.',
                          trailingLabel: _formatRupiah(_cartNormalTotal),
                          selected: _selectedProgramId == null,
                          accentColor: WahanaColors.ink,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedProgramId = null);
                            Navigator.of(sheetCtx).pop();
                          },
                        ),
                        const SizedBox(height: 10.0),

                        // Opsi 2..N: Program Event yang cocok dengan item di keranjang
                        for (final prog in matchingPrograms) ...[
                          Builder(
                            builder: (_) {
                              final matchedPreviews = <String>[];
                              for (final entry in cartProductsById.entries) {
                                final rule = prog.rulesByProductId[entry.key];
                                if (rule != null) {
                                  final minInfo = rule.minQty > 1
                                      ? ' (min ${rule.minQty})'
                                      : '';
                                  matchedPreviews.add(
                                    '${entry.value.name}: ${_formatRupiah(rule.promoUnitPrice)}$minInfo',
                                  );
                                }
                              }
                              final descParts = <String>[
                                prog.code,
                                if (prog.endDate != null &&
                                    prog.endDate!.isNotEmpty)
                                  's/d ${prog.endDate}',
                                if (prog.description.trim().isNotEmpty)
                                  prog.description.trim(),
                              ];
                              return _buildProgramOptionTile(
                                title: prog.name,
                                subtitle: descParts.join(' • '),
                                previewLines: matchedPreviews,
                                selected: _selectedProgramId == prog.id,
                                accentColor: WahanaColors.maroon,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedProgramId = prog.id);
                                  Navigator.of(sheetCtx).pop();
                                },
                              );
                            },
                          ),
                          const SizedBox(height: 10.0),
                        ],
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

  Widget _buildProgramOptionTile({
    required String title,
    required String subtitle,
    String? trailingLabel,
    List<String> previewLines = const [],
    required bool selected,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(13.5),
        decoration: BoxDecoration(
          color: selected ? WahanaColors.white : const Color(0xFFF8FAFD),
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(
            color: selected ? accentColor : const Color(0xFFDDE2EE),
            width: selected ? 1.6 : 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.12),
                    blurRadius: 10.0,
                    offset: const Offset(0.0, 3.0),
                  ),
                ]
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22.0,
              height: 22.0,
              margin: const EdgeInsets.only(top: 1.0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? accentColor : Colors.transparent,
                border: Border.all(
                  color: selected ? accentColor : const Color(0xFFB5BECE),
                  width: 1.6,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 14.0,
                      color: WahanaColors.white,
                    )
                  : null,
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
                          title,
                          style: TextStyle(
                            fontSize: 13.2,
                            fontWeight: FontWeight.w700,
                            color: selected ? accentColor : WahanaColors.ink,
                          ),
                        ),
                      ),
                      if (trailingLabel != null)
                        Text(
                          trailingLabel,
                          style: const TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2.5),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.2,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                  if (previewLines.isNotEmpty) ...[
                    const SizedBox(height: 7.0),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9.0,
                        vertical: 6.0,
                      ),
                      decoration: BoxDecoration(
                        color: WahanaColors.logoGreenSoft,
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in previewLines)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 1.0),
                              child: Text(
                                '• $line',
                                style: const TextStyle(
                                  fontSize: 10.8,
                                  fontWeight: FontWeight.w600,
                                  color: WahanaColors.logoGreenDark,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductCatalogCard(
    SoProductItem item, {
    required bool canOrder,
  }) {
    final bool expired = item.isExpired;
    final int inCart = expired ? 0 : (_cartQty[item.id] ?? 0);
    final pricing = _resolveProductPricing(item);
    final prog = _selectedProgram;
    final rule = expired ? null : prog?.rulesByProductId[item.id];
    final List<SoProgramEvent> itemEvents =
        expired ? const [] : _programsForProduct(item.id);

    return Opacity(
      opacity: expired ? 0.72 : 1.0,
      child: NeuBox(
        style: expired ? NeuStyle.inset : NeuStyle.raised,
        radius: 18.0,
        padding: const EdgeInsets.all(13.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Ubin Foto/Ikon Produk yang akan terbang ke keranjang saat klik Tambah
            SoProductTileBadge(
              key: _tileKeyFor(item.id),
              typeKey: item.typeKey,
              size: 56.0,
              isExpired: expired,
            ),
            const SizedBox(width: 12.0),

            // Informasi Nama, Tipe, Stok, & Harga Terkunci
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: expired
                          ? const Color(0xFF6B7280)
                          : WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3.0),
                  Wrap(
                    spacing: 5.0,
                    runSpacing: 4.0,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildSmallTag(
                        text: item.typeLabel,
                        bg: expired
                            ? const Color(0xFFE5E7EB)
                            : WahanaColors.skeleton,
                        fg: expired
                            ? const Color(0xFF6B7280)
                            : WahanaColors.ink,
                      ),
                      if (!expired && itemEvents.isNotEmpty)
                        _buildSmallTag(
                          text: 'EVENT',
                          bg: WahanaColors.logoGreenSoft,
                          fg: WahanaColors.logoGreenDark,
                        ),
                      if (expired)
                        _buildSmallTag(
                          text: item.expiredDate != null &&
                                  item.expiredDate!.isNotEmpty
                              ? 'EXPIRED ${item.expiredDate}'
                              : 'EXPIRED',
                          bg: const Color(0xFFE5E7EB),
                          fg: const Color(0xFF4B5563),
                        ),
                      Text(
                        'Stok: ${item.availableQty} ${item.uom}',
                        style: const TextStyle(
                          fontSize: 11.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5.0),

                  // Harga terkunci (Master Normal vs Promo Program Event)
                  if (expired) ...[
                    Text(
                      _formatRupiah(item.normalPrice),
                      style: const TextStyle(
                        fontSize: 13.0,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF9CA3AF),
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  ] else if (rule != null && pricing.isPromo) ...[
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _formatRupiah(pricing.unitPrice),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.maroon,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6.0),
                        if (pricing.unitPrice != item.normalPrice)
                          Text(
                            _formatRupiah(item.normalPrice),
                            style: const TextStyle(
                              fontSize: 10.5,
                              decoration: TextDecoration.lineThrough,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                        const SizedBox(width: 5.0),
                        _buildSmallTag(
                          text: 'PROMO',
                          bg: const Color(0x1EA0243C),
                          fg: WahanaColors.maroon,
                        ),
                      ],
                    ),
                  ] else ...[
                    Text(
                      _formatRupiah(item.normalPrice),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.ink,
                      ),
                    ),
                    if (rule != null && rule.minQty > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 2.0),
                        child: Text(
                          'Promo ${_formatRupiah(rule.promoUnitPrice)} min. ${rule.minQty} pcs',
                          style: const TextStyle(
                            fontSize: 10.2,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.maroon,
                          ),
                        ),
                      )
                    else if (prog == null && itemEvents.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2.0),
                        child: Text(
                          itemEvents.length == 1
                              ? 'Event: ${itemEvents.first.name}'
                              : 'Ada ${itemEvents.length} Program Event',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.2,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.logoGreenDark,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8.0),

            // Item Expired: badge abu-abu nonaktif (tidak bisa masuk keranjang)
            if (expired)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9.0,
                  vertical: 6.0,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE5E7EB),
                  borderRadius: BorderRadius.circular(12.0),
                  border: Border.all(color: const Color(0xFFD1D5DB)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.block_rounded,
                      size: 13.0,
                      color: Color(0xFF6B7280),
                    ),
                    SizedBox(width: 4.0),
                    Text(
                      'Expired',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              )
            // Tombol Add Berpegas (jika belum di keranjang) atau Stepper - [Qty] +
            else if (inCart <= 0)
              SoSpringAddButton(
                enabled: canOrder && item.availableQty > 0,
                onAddTap: (tapGlobal) => _addProductWithFlight(
                  item,
                  deltaQty: 1,
                  tapGlobal: tapGlobal,
                ),
              )
            else
              _buildCompactStepper(item, inCart),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactStepper(SoProductItem item, int qty) {
    final bool canInc = qty < item.availableQty;

    return Container(
      height: 36.0,
      decoration: BoxDecoration(
        color: WahanaColors.skeleton,
        borderRadius: BorderRadius.circular(18.0),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 3.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => _setExactQty(item, qty - 1),
            child: Container(
              width: 28.0,
              height: 28.0,
              decoration: const BoxDecoration(
                color: WahanaColors.white,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.remove_rounded,
                size: 16.0,
                color: WahanaColors.ink,
              ),
            ),
          ),
          GestureDetector(
            onTap: () => _openQuickQtySheet(item),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9.0),
              child: Text(
                '$qty',
                style: const TextStyle(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.ink,
                ),
              ),
            ),
          ),
          Builder(
            builder: (btnCtx) => GestureDetector(
              onTap: canInc
                  ? () {
                      Offset tapPos = Offset.zero;
                      final rb =
                          btnCtx.findRenderObject() as RenderBox?;
                      if (rb != null && rb.hasSize) {
                        tapPos = rb.localToGlobal(rb.size.center(Offset.zero));
                      }
                      _addProductWithFlight(
                        item,
                        deltaQty: 1,
                        tapGlobal: tapPos,
                      );
                    }
                  : () => _showToast(
                        'Maksimal stok tersedia ${item.availableQty} ${item.uom}.',
                      ),
              child: Container(
                width: 28.0,
                height: 28.0,
                decoration: BoxDecoration(
                  gradient: canInc
                      ? const LinearGradient(
                          colors: [
                            WahanaColors.pillStart,
                            WahanaColors.pillEnd,
                          ],
                        )
                      : null,
                  color: canInc ? null : const Color(0xFFBFC6D6),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.add_rounded,
                  size: 16.0,
                  color: WahanaColors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogBottomBar(SoCatalogResponse cat) {
    final int grandTotal = _cartGrandTotal;
    final bool overLimit = grandTotal > cat.credit.remainingLimit;

    return Container(
      padding: const EdgeInsets.fromLTRB(14.0, 10.0, 14.0, 12.0),
      decoration: const BoxDecoration(
        color: WahanaColors.bg,
        border: Border(
          top: BorderSide(color: Color(0xFFDCE1EE), width: 1.0),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$_totalCartTypes Item • $_totalCartPcs Pcs',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WahanaColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 1.0),
                Text(
                  _formatRupiah(grandTotal),
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: overLimit ? WahanaColors.maroon : WahanaColors.ink,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _goToReviewCheckout,
            child: Container(
              height: 48.0,
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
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
                  Text(
                    'Lihat Checkout',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.white,
                    ),
                  ),
                  SizedBox(width: 6.0),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 17.0,
                    color: WahanaColors.white,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAHAP 2: REVIEW DAFTAR CHECKOUT DIPISAHKAN RAPI PER TIPE ITEM
  // ===========================================================================
  Widget _buildReviewCheckoutView(SoCatalogResponse cat) {
    // Kumpulkan item di keranjang lalu pisahkan per Tipe (Perdana, Voucher, Modem, dst.)
    final List<SoProductItem> cartProducts = cat.products
        .where((p) => (_cartQty[p.id] ?? 0) > 0)
        .toList()
      ..sort((a, b) {
        final int cmp = a.typeOrder.compareTo(b.typeOrder);
        return cmp != 0 ? cmp : a.name.compareTo(b.name);
      });

    final Map<String, List<SoProductItem>> grouped = {};
    final Map<String, String> groupLabels = {};
    for (final item in cartProducts) {
      grouped.putIfAbsent(item.typeKey, () => []).add(item);
      groupLabels[item.typeKey] = item.typeLabel;
    }

    final int grandTotal = _cartGrandTotal;
    final int normalTotal = _cartNormalTotal;
    final int promoSaved = math.max(0, normalTotal - grandTotal);
    final bool overCredit = grandTotal > cat.credit.remainingLimit;
    final bool canSubmit =
        cat.cutoff.isOpen && !overCredit && grandTotal > 0 && !_submittingOrder;
    final selectedProg = _selectedProgram;

    return Column(
      key: const ValueKey<String>('step_review'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Bar Review Checkout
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
                onTap: () => setState(() => _step = _SoScreenStep.catalog),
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
                      'Ringkasan Checkout SO',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.ink,
                      ),
                    ),
                    Text(
                      '${widget.customer.name} • $_totalCartTypes Item ($_totalCartPcs Pcs)',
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

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8.0, 4.0, 8.0, 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Info Outlet, Gudang, & Program Event
                NeuBox(
                  style: NeuStyle.dark,
                  radius: 20.0,
                  padding: const EdgeInsets.all(15.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.customer.name,
                        style: const TextStyle(
                          fontSize: 15.0,
                          fontWeight: FontWeight.w600,
                          color: WahanaColors.white,
                        ),
                      ),
                      const SizedBox(height: 3.0),
                      Text(
                        '${widget.customer.code} • Gudang: ${cat.warehouse.name}',
                        style: const TextStyle(
                          fontSize: 11.2,
                          color: WahanaColors.cardDarkCaption,
                        ),
                      ),
                      const SizedBox(height: 6.0),
                      Row(
                        children: [
                          const Icon(
                            Icons.local_offer_outlined,
                            size: 13.5,
                            color: WahanaColors.chartLine,
                          ),
                          const SizedBox(width: 5.0),
                          Expanded(
                            child: Text(
                              selectedProg != null
                                  ? 'Program Event: ${selectedProg.name} (${selectedProg.code})'
                                  : 'Skema Harga: Master Harga Normal',
                              style: const TextStyle(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w600,
                                color: WahanaColors.chartLine,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 1b. Pemilih Program Event di Checkout Review (muncul jika ada item event di keranjang)
                if (_matchingCartPrograms.isNotEmpty) ...[
                  const SizedBox(height: 6.0),
                  _buildContextualProgramBanner(
                    _matchingCartPrograms,
                    horizontalPadding: 0.0,
                  ),
                ],

                // 2. Daftar Item Checkout Dipisahkan Rapi per Tipe Item
                for (final entry in grouped.entries)
                  _buildGroupedCheckoutSection(
                    typeKey: entry.key,
                    typeLabel: groupLabels[entry.key] ?? entry.key,
                    items: entry.value,
                  ),

                // 2b. Pilihan WAJIB Deskripsi SO (Searchable Bottom Sheet)
                GestureDetector(
                  onTap: () => _openSoDescriptionPicker(cat.soDescriptions),
                  child: NeuBox(
                    style: NeuStyle.raised,
                    radius: 16.0,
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
                            color: _selectedSoDescription != null
                                ? WahanaColors.maroon.withValues(alpha: 0.12)
                                : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(10.0),
                          ),
                          child: Icon(
                            Icons.label_important_outline_rounded,
                            size: 18.0,
                            color: _selectedSoDescription != null
                                ? WahanaColors.maroon
                                : const Color(0xFFB45309),
                          ),
                        ),
                        const SizedBox(width: 10.0),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Deskripsi SO *',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                _selectedSoDescription?.name ??
                                    'Ketuk untuk cari & pilih Deskripsi SO…',
                                style: TextStyle(
                                  fontSize: 13.0,
                                  fontWeight: _selectedSoDescription != null
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: _selectedSoDescription != null
                                      ? WahanaColors.ink
                                      : WahanaColors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20.0,
                          color: WahanaColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),

                // 3. Catatan Tambahan (Opsional)
                NeuBox(
                  style: NeuStyle.inset,
                  radius: 16.0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14.0,
                    vertical: 4.0,
                  ),
                  child: TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    minLines: 1,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: WahanaColors.ink,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Catatan order opsional…',
                      hintStyle: TextStyle(
                        fontSize: 12.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ),
                ),

                // 4. Kartu Validasi Akhir & Rincian Total
                NeuBox(
                  style: NeuStyle.raised,
                  radius: 18.0,
                  padding: const EdgeInsets.all(15.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'VALIDASI TRANSAKSI',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: WahanaColors.maroon,
                        ),
                      ),
                      const SizedBox(height: 8.0),
                      _buildValidationCheckRow(
                        label: 'Stok Gudang Kanvas Sales',
                        statusText: 'Tersedia ($_totalCartPcs Pcs)',
                        ok: true,
                      ),
                      const SizedBox(height: 6.0),
                      _buildValidationCheckRow(
                        label:
                            'Sisa Plafon Toko (${_formatRupiah(cat.credit.remainingLimit)})',
                        statusText:
                            overCredit ? 'Melebihi Plafon' : 'Mencukupi',
                        ok: !overCredit,
                      ),
                      const SizedBox(height: 6.0),
                      _buildValidationCheckRow(
                        label: 'Deskripsi SO (Wajib)',
                        statusText: _selectedSoDescription?.name ??
                            (cat.soDescriptions.isEmpty ? 'Belum diset' : 'Belum dipilih'),
                        ok: _selectedSoDescription != null || cat.soDescriptions.isEmpty,
                      ),
                      const SizedBox(height: 6.0),
                      _buildValidationCheckRow(
                        label: 'Alur Dokumen Otomatis',
                        statusText: 'SO → GD → AR',
                        ok: true,
                      ),
                      Container(
                        height: 1.0,
                        margin: const EdgeInsets.symmetric(vertical: 10.0),
                        color: const Color(0xFFDCE1EE),
                      ),
                      if (promoSaved > 0) ...[
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Subtotal Harga Normal',
                                style: TextStyle(
                                  fontSize: 12.0,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                            ),
                            Text(
                              _formatRupiah(normalTotal),
                              style: const TextStyle(
                                fontSize: 12.0,
                                decoration: TextDecoration.lineThrough,
                                color: WahanaColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4.0),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Potongan Program Event',
                                style: TextStyle(
                                  fontSize: 12.0,
                                  color: WahanaColors.success,
                                ),
                              ),
                            ),
                            Text(
                              '- ${_formatRupiah(promoSaved)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: WahanaColors.success,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6.0),
                      ],
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Total Bayar / Tagihan SO',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: WahanaColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            _formatRupiah(grandTotal),
                            style: const TextStyle(
                              fontSize: 18.0,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.maroon,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Tombol Eksekusi Transaksi SO
        Container(
          padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 12.0),
          decoration: const BoxDecoration(
            color: WahanaColors.bg,
            border: Border(
              top: BorderSide(color: Color(0xFFDCE1EE), width: 1.0),
            ),
          ),
          child: GestureDetector(
            onTap: canSubmit ? _submitOrderNow : null,
            child: Opacity(
              opacity: canSubmit ? 1.0 : 0.5,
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
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 19.0,
                      color: WahanaColors.white,
                    ),
                    SizedBox(width: 8.0),
                    Text(
                      'Proses Transaksi SO',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGroupedCheckoutSection({
    required String typeKey,
    required String typeLabel,
    required List<SoProductItem> items,
  }) {
    int groupPcs = 0;
    int groupSubtotal = 0;
    for (final it in items) {
      final int q = _cartQty[it.id] ?? 0;
      final pricing = _resolveProductPricing(it, forQty: q);
      groupPcs += q;
      groupSubtotal += q * pricing.unitPrice;
    }

    return NeuBox(
      style: NeuStyle.raised,
      radius: 18.0,
      padding: const EdgeInsets.all(14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Kelompok Tipe Item (Perdana / Voucher / Modem)
          Row(
            children: [
              Container(
                width: 30.0,
                height: 30.0,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9.0),
                  gradient: LinearGradient(
                    colors: SoProductTileBadge.colorsForType(typeKey),
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  SoProductTileBadge.iconForType(typeKey),
                  size: 16.0,
                  color: WahanaColors.white,
                ),
              ),
              const SizedBox(width: 9.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      typeLabel.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: WahanaColors.ink,
                      ),
                    ),
                    Text(
                      '${items.length} jenis • $groupPcs pcs',
                      style: const TextStyle(
                        fontSize: 10.8,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _formatRupiah(groupSubtotal),
                style: const TextStyle(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.maroon,
                ),
              ),
            ],
          ),
          Container(
            height: 1.0,
            margin: const EdgeInsets.symmetric(vertical: 10.0),
            color: const Color(0xFFDCE1EE),
          ),

          // Daftar baris item rapi di dalam grup tipe tersebut
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0)
              Container(
                height: 1.0,
                margin: const EdgeInsets.symmetric(vertical: 9.0),
                color: const Color(0xFFE5E9F3),
              ),
            Builder(
              builder: (_) {
                final it = items[i];
                final int q = _cartQty[it.id] ?? 0;
                final pricing = _resolveProductPricing(it, forQty: q);
                final int sub = q * pricing.unitPrice;

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            it.name,
                            style: const TextStyle(
                              fontSize: 13.0,
                              fontWeight: FontWeight.w600,
                              color: WahanaColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3.0),
                          Wrap(
                            spacing: 5.0,
                            runSpacing: 3.0,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _buildSmallTag(
                                text: it.typeLabel,
                                bg: WahanaColors.skeleton,
                                fg: WahanaColors.textSecondary,
                              ),
                              Text(
                                '${_formatRupiah(pricing.unitPrice)} / ${it.uom}',
                                style: const TextStyle(
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w500,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                              if (pricing.isPromo)
                                _buildSmallTag(
                                  text: 'HARGA PROGRAM',
                                  bg: const Color(0x1EA0243C),
                                  fg: WahanaColors.maroon,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8.0),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatRupiah(sub),
                          style: const TextStyle(
                            fontSize: 13.0,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        const SizedBox(height: 5.0),
                        _buildCompactStepper(it, q),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildValidationCheckRow({
    required String label,
    required String statusText,
    required bool ok,
  }) {
    return Row(
      children: [
        Icon(
          ok ? Icons.check_circle_rounded : Icons.error_rounded,
          size: 15.0,
          color: ok ? WahanaColors.success : WahanaColors.maroon,
        ),
        const SizedBox(width: 6.0),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: WahanaColors.textSecondary,
            ),
          ),
        ),
        Text(
          statusText,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: ok ? WahanaColors.success : WahanaColors.maroon,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // OVERLAY ANIMASI LOADING PROSES TRANSAKSI SO -> GD -> AR
  // ===========================================================================
  Widget _buildSubmittingOverlay() {
    const List<String> stageTitles = [
      'Memvalidasi stok gudang & limit kredit…',
      'Menerbitkan dokumen SO → GD → AR…',
      'Memotong saldo stok kanvas sales…',
    ];

    return AbsorbPointer(
      absorbing: true,
      child: Container(
        color: const Color(0x99171923),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 28.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 26.0),
          decoration: BoxDecoration(
            color: WahanaColors.bg,
            borderRadius: BorderRadius.circular(26.0),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              NeuBox(
                style: NeuStyle.inset,
                radius: 34.0,
                width: 68.0,
                height: 68.0,
                margin: EdgeInsets.zero,
                alignment: Alignment.center,
                child: const SizedBox(
                  height: 20.0,
                  child: DotsLoadingView(color: WahanaColors.maroon),
                ),
              ),
              const SizedBox(height: 16.0),
              const Text(
                'Memproses Sales Order',
                style: TextStyle(
                  fontSize: 16.0,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 6.0),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Text(
                  stageTitles[_processingStageIndex.clamp(0, 2)],
                  key: ValueKey<int>(_processingStageIndex),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.2,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 16.0),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List<Widget>.generate(3, (idx) {
                  final bool done = idx <= _processingStageIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4.0),
                    width: done ? 22.0 : 8.0,
                    height: 6.0,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3.0),
                      color: done
                          ? WahanaColors.maroon
                          : const Color(0xFFCDD4E4),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAHAP 3: ONBOARDING SUKSES TRANSAKSI (SO -> GD -> AR TERBENTUK OTOMATIS)
  // ===========================================================================
  Widget _buildSuccessOnboardingView(SoSubmitResult res) {
    // Kelompokkan item struk berdasarkan Tipe Item
    final Map<String, List<SoSubmitReceiptItem>> grouped = {};
    final Map<String, String> labels = {};
    for (final it in res.items) {
      grouped.putIfAbsent(it.typeKey, () => []).add(it);
      labels[it.typeKey] = it.typeLabel;
    }

    return AnimatedBuilder(
      key: const ValueKey<String>('step_success_onboard'),
      animation: _onboardAnimCtrl,
      builder: (context, child) {
        final double t = _onboardAnimCtrl.value.clamp(0.0, 1.0);
        final double badgeScale = SoCheckoutMath.back(
          SoCheckoutMath.seg(t, 0.0, 0.55),
        );
        final double contentFade =
            SoCheckoutMath.easeOut(SoCheckoutMath.seg(t, 0.18, 1.0));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(10.0, 18.0, 10.0, 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Hero Badge Onboarding Sukses
                    Center(
                      child: Transform.scale(
                        scale: badgeScale,
                        child: Container(
                          width: 84.0,
                          height: 84.0,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF288959),
                                WahanaColors.success,
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: WahanaColors.success
                                    .withValues(alpha: 0.35),
                                blurRadius: 20.0,
                                offset: const Offset(0.0, 8.0),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.check_rounded,
                            size: 44.0,
                            color: WahanaColors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16.0),
                    Opacity(
                      opacity: contentFade,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Sales Order Berhasil Terbentuk!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 19.0,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.ink,
                            ),
                          ),
                          const SizedBox(height: 5.0),
                          Text(
                            'Dokumen SO, Surat Jalan (GD), dan Faktur Piutang (AR) untuk ${res.customerName} telah otomatis terbit & stok gudang telah dipotong.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.0,
                              height: 1.45,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14.0),

                          // 2. Kartu Rantai Dokumen Otomatis SO -> GD -> AR
                          NeuBox(
                            style: NeuStyle.dark,
                            radius: 22.0,
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'RANTAI DOKUMEN TERBIT OTOMATIS',
                                  style: TextStyle(
                                    fontSize: 10.2,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.9,
                                    color: WahanaColors.chartLine,
                                  ),
                                ),
                                const SizedBox(height: 12.0),
                                _buildDocChainRow(
                                  badge: 'SO',
                                  docNumber: res.soNumber,
                                  caption: 'Sales Order (${res.orderDate})',
                                ),
                                _buildDocChainConnector(),
                                _buildDocChainRow(
                                  badge: 'GD',
                                  docNumber: res.gdNumber,
                                  caption:
                                      'Good Delivery • Stok ${res.warehouseName} dipotong',
                                ),
                                _buildDocChainConnector(),
                                _buildDocChainRow(
                                  badge: 'AR',
                                  docNumber: res.arNumber,
                                  caption:
                                      'Faktur Piutang • Jatuh tempo ${res.dueDate}',
                                ),
                                Container(
                                  height: 1.0,
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 12.0,
                                  ),
                                  color: const Color(0x24FFFFFF),
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${res.totalItems} Jenis • ${res.totalQty} Pcs',
                                        style: const TextStyle(
                                          fontSize: 12.0,
                                          color: WahanaColors.cardDarkCaption,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _formatRupiah(res.grandTotal),
                                      style: const TextStyle(
                                        fontSize: 18.5,
                                        fontWeight: FontWeight.w700,
                                        color: WahanaColors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // 3. Ringkasan Item yang Terbentuk (Per Tipe)
                          for (final entry in grouped.entries)
                            NeuBox(
                              style: NeuStyle.raised,
                              radius: 18.0,
                              padding: const EdgeInsets.all(14.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (labels[entry.key] ?? entry.key)
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 11.0,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.7,
                                      color: WahanaColors.maroon,
                                    ),
                                  ),
                                  const SizedBox(height: 8.0),
                                  for (final item in entry.value)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4.0,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.name,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: WahanaColors.ink,
                                                  ),
                                                ),
                                                Text(
                                                  '${item.quantity} × ${_formatRupiah(item.unitPrice)} • Sisa stok: ${item.stockAfter}',
                                                  style: const TextStyle(
                                                    fontSize: 11.0,
                                                    color: WahanaColors
                                                        .textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            _formatRupiah(item.subtotal),
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: WahanaColors.ink,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Tombol Aksi Bawah pada Layar Onboard Sukses
            Container(
              padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 12.0),
              decoration: const BoxDecoration(
                color: WahanaColors.bg,
                border: Border(
                  top: BorderSide(color: Color(0xFFDCE1EE), width: 1.0),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GestureDetector(
                    onTap: () => _openReceiptPreview(res),
                    child: Container(
                      height: 50.0,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16.0),
                        gradient: const LinearGradient(
                          colors: [
                            WahanaColors.pillStart,
                            WahanaColors.pillEnd,
                          ],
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
                            Icons.print_rounded,
                            size: 18.5,
                            color: WahanaColors.white,
                          ),
                          SizedBox(width: 8.0),
                          Text(
                            'Print / Bagikan Struk',
                            style: TextStyle(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  Row(
                    children: [
                      Expanded(
                        child: NeuBox(
                          style: NeuStyle.raised,
                          radius: 15.0,
                          height: 44.0,
                          margin: const EdgeInsets.only(right: 5.0),
                          interactive: !_checkingOutAfterSuccess,
                          alignment: Alignment.center,
                          onTap: _checkingOutAfterSuccess
                              ? null
                              : () => Navigator.of(context).pop(true),
                          child: const Text(
                            'Ke Dashboard Toko',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: WahanaColors.ink,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: NeuBox(
                          style: NeuStyle.raised,
                          radius: 15.0,
                          height: 44.0,
                          margin: const EdgeInsets.only(left: 5.0),
                          interactive: !_checkingOutAfterSuccess,
                          alignment: Alignment.center,
                          onTap: _checkingOutAfterSuccess
                              ? null
                              : _checkoutAndExitFromSuccess,
                          child: _checkingOutAfterSuccess
                              ? const SizedBox(
                                  height: 16.0,
                                  child: DotsLoadingView(
                                    color: WahanaColors.maroon,
                                  ),
                                )
                              : const Text(
                                  'Selesai & Checkout',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: WahanaColors.maroon,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDocChainRow({
    required String badge,
    required String docNumber,
    required String caption,
  }) {
    return Row(
      children: [
        Container(
          width: 34.0,
          height: 34.0,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10.0),
            color: const Color(0x26FFFFFF),
            border: Border.all(color: const Color(0x38FFFFFF)),
          ),
          alignment: Alignment.center,
          child: Text(
            badge,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: WahanaColors.white,
            ),
          ),
        ),
        const SizedBox(width: 10.0),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                docNumber,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.white,
                ),
              ),
              Text(
                caption,
                style: const TextStyle(
                  fontSize: 10.8,
                  color: WahanaColors.cardDarkCaption,
                ),
              ),
            ],
          ),
        ),
        const Icon(
          Icons.check_circle_rounded,
          size: 18.0,
          color: Color(0xFF6EE7B7),
        ),
      ],
    );
  }

  Widget _buildDocChainConnector() {
    return Padding(
      padding: const EdgeInsets.only(left: 16.0, top: 3.0, bottom: 3.0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 2.0,
          height: 12.0,
          color: const Color(0x38FFFFFF),
        ),
      ),
    );
  }

  Widget _buildSmallTag({
    required String text,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6.0),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

/// Bottom sheet input kuantitas cepat (memudahkan sales saat order puluhan/ratusan pcs).
class _QuickQtyInputSheet extends StatefulWidget {
  final SoProductItem item;
  final int currentQty;
  final int unitPrice;

  const _QuickQtyInputSheet({
    required this.item,
    required this.currentQty,
    required this.unitPrice,
  });

  @override
  State<_QuickQtyInputSheet> createState() => _QuickQtyInputSheetState();
}

class _QuickQtyInputSheetState extends State<_QuickQtyInputSheet> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.currentQty}');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _applyPreset(int val) {
    final int clamped = val.clamp(0, widget.item.availableQty);
    _ctrl.text = '$clamped';
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final int parsed =
        (int.tryParse(_ctrl.text.trim()) ?? 0).clamp(0, widget.item.availableQty);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        margin: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 14.0),
        padding: const EdgeInsets.fromLTRB(20.0, 14.0, 20.0, 20.0),
        decoration: BoxDecoration(
          color: WahanaColors.bg,
          borderRadius: BorderRadius.circular(24.0),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.item.name,
              style: const TextStyle(
                fontSize: 15.0,
                fontWeight: FontWeight.w600,
                color: WahanaColors.ink,
              ),
            ),
            const SizedBox(height: 3.0),
            Text(
              'Maksimal stok gudang: ${widget.item.availableQty} ${widget.item.uom}',
              style: const TextStyle(
                fontSize: 11.5,
                color: WahanaColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12.0),
            NeuBox(
              style: NeuStyle.inset,
              radius: 14.0,
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.symmetric(horizontal: 14.0),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                style: const TextStyle(
                  fontSize: 16.0,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.ink,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Masukkan jumlah pcs',
                ),
              ),
            ),
            const SizedBox(height: 10.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              children: [
                for (final int preset in [5, 10, 25, 50, widget.item.availableQty])
                  if (preset <= widget.item.availableQty && preset > 0)
                    GestureDetector(
                      onTap: () => _applyPreset(preset),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12.0,
                          vertical: 6.5,
                        ),
                        decoration: BoxDecoration(
                          color: WahanaColors.skeleton,
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                        child: Text(
                          preset == widget.item.availableQty
                              ? 'Maks ($preset)'
                              : '$preset pcs',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.ink,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 16.0),
            GestureDetector(
              onTap: () => Navigator.of(context).pop(parsed),
              child: Container(
                height: 46.0,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14.0),
                  gradient: const LinearGradient(
                    colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  parsed <= 0 ? 'Hapus dari Keranjang' : 'Terapkan $parsed Pcs',
                  style: const TextStyle(
                    fontSize: 13.5,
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
}
