import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/stock_movement_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/neu_box.dart';
import 'login_screen.dart';

class SalesStockMovementScreen extends StatefulWidget {
  /// 0 = Stok Masuk (Approval & History), 1 = Kirim Stok, 2 = Riwayat Kirim
  final int initialTab;

  const SalesStockMovementScreen({
    super.key,
    this.initialTab = 1,
  });

  @override
  State<SalesStockMovementScreen> createState() =>
      _SalesStockMovementScreenState();
}

class _SalesStockMovementScreenState extends State<SalesStockMovementScreen> {
  late int _activeTab;
  bool _loading = true;
  bool _submitting = false;
  String? _errorMessage;

  StockMovementInitResponse _initData = const StockMovementInitResponse();
  StockMovementListResponse _listData = const StockMovementListResponse();

  // Form Kirim Stok
  PeerSalesOption? _selectedPeer;
  final Map<int, int> _selectedQtyByProductId = {};
  final TextEditingController _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 2);
    _loadAll();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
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

  Future<void> _loadAll() async {
    final token = await _requireToken();
    if (token == null) return;

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        ApiClient.fetchStockMovementInit(token: token),
        ApiClient.fetchStockMovements(token: token),
      ]);
      if (!mounted) return;
      final initRes = results[0] as StockMovementInitResponse;
      final listRes = results[1] as StockMovementListResponse;

      setState(() {
        _initData = initRes;
        _listData = listRes;
        // Bersihkan pilihan item yang stoknya sudah 0
        final validIds = initRes.products.map((e) => e.productId).toSet();
        _selectedQtyByProductId.removeWhere((k, _) => !validIds.contains(k));
        _loading = false;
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
        _errorMessage = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Gagal memuat data movement stok: $e';
      });
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 12.2)),
        backgroundColor:
            isError ? WahanaColors.maroon : WahanaColors.logoGreenDark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _submitSend() async {
    if (_submitting) return;
    if (_selectedPeer == null) {
      _showSnack('Pilih Sales tujuan terlebih dahulu.', isError: true);
      return;
    }
    final itemsPayload = _selectedQtyByProductId.entries
        .where((e) => e.value > 0)
        .map((e) => {'product_id': e.key, 'quantity': e.value})
        .toList();
    if (itemsPayload.isEmpty) {
      _showSnack('Pilih minimal 1 item untuk dikirim.', isError: true);
      return;
    }

    final token = await _requireToken();
    if (token == null) return;

    setState(() => _submitting = true);
    try {
      final msg = await ApiClient.sendStockMovement(
        token: token,
        targetSalesId: _selectedPeer!.salesId,
        items: itemsPayload,
        notes: _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _selectedPeer = null;
        _selectedQtyByProductId.clear();
        _notesCtrl.clear();
        _activeTab = 2; // Pindah ke Riwayat Kirim
      });
      _showSnack(msg);
      await _loadAll();
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(err.message, isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack('Gagal mengirim stok: $e', isError: true);
    }
  }

  Future<void> _handleApprove(StockMovementRecord rec) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Terima Stok Masuk?',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: Text(
          '${rec.docNumber} (${rec.totalQty} pcs) dari ${rec.senderLabel} akan langsung masuk ke gudang Anda.',
          style: const TextStyle(fontSize: 12.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: WahanaColors.logoGreenDark,
              foregroundColor: WahanaColors.white,
            ),
            child: const Text('Terima'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final token = await _requireToken();
    if (token == null) return;

    setState(() => _submitting = true);
    try {
      final msg = await ApiClient.approveStockMovement(
        token: token,
        movementId: rec.id,
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(msg);
      await _loadAll();
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(err.message, isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack('Gagal menyetujui stok masuk: $e', isError: true);
    }
  }

  Future<void> _handleReject(StockMovementRecord rec) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Tolak Stok Masuk',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Stok ${rec.docNumber} (${rec.totalQty} pcs) akan dikembalikan ke pengirim.',
              style: const TextStyle(
                fontSize: 12.0,
                color: WahanaColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              autofocus: true,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Tulis alasan penolakan...',
                hintStyle: const TextStyle(fontSize: 12.0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.all(10),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              final r = reasonCtrl.text.trim();
              if (r.isEmpty) return;
              Navigator.of(ctx).pop(r);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: WahanaColors.maroon,
              foregroundColor: WahanaColors.white,
            ),
            child: const Text('Tolak'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (reason == null || reason.trim().isEmpty) return;

    final token = await _requireToken();
    if (token == null) return;

    setState(() => _submitting = true);
    try {
      final msg = await ApiClient.rejectStockMovement(
        token: token,
        movementId: rec.id,
        reason: reason.trim(),
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(msg);
      await _loadAll();
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(err.message, isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack('Gagal menolak stok masuk: $e', isError: true);
    }
  }

  Future<void> _handleCancel(StockMovementRecord rec) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Batalkan Kiriman Stok?',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: Text(
          '${rec.docNumber} (${rec.totalQty} pcs) ke ${rec.receiverLabel} akan dibatalkan dan stok kembali ke gudang Anda.',
          style: const TextStyle(fontSize: 12.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Tutup'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: WahanaColors.maroon,
              foregroundColor: WahanaColors.white,
            ),
            child: const Text('Batalkan Kiriman'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final token = await _requireToken();
    if (token == null) return;

    setState(() => _submitting = true);
    try {
      final msg = await ApiClient.cancelStockMovement(
        token: token,
        movementId: rec.id,
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(msg);
      await _loadAll();
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(err.message, isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack('Gagal membatalkan kiriman: $e', isError: true);
    }
  }

  void _openPeerSalesPicker() {
    HapticFeedback.selectionClick();
    String q = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = _initData.peerSales.where((p) {
            if (q.trim().isEmpty) return true;
            final hay = '${p.salesCode} ${p.salesName}'.toLowerCase();
            return hay.contains(q.trim().toLowerCase());
          }).toList();

          return SafeArea(
            top: false,
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.72,
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              decoration: const BoxDecoration(
                color: WahanaColors.bg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD2E1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pilih Sales Tujuan (${_initData.tapName})',
                          style: const TextStyle(
                            fontSize: 15.0,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: WahanaColors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFDDE2EE)),
                          ),
                          child: TextField(
                            onChanged: (v) => setSheetState(() => q = v),
                            style: const TextStyle(fontSize: 12.5),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              icon: Icon(Icons.search_rounded, size: 18),
                              hintText: 'Cari nama atau kode sales...',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: filtered.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Tidak ada rekan sales aktif lain di TAP ini.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: WahanaColors.textSecondary,
                              ),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: filtered.length,
                            itemBuilder: (_, idx) {
                              final peer = filtered[idx];
                              final selected =
                                  _selectedPeer?.salesId == peer.salesId;
                              return GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedPeer = peer);
                                  Navigator.of(sheetCtx).pop();
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 7),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? WahanaColors.logoGreenSoft
                                        : WahanaColors.white,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(
                                      color: selected
                                          ? WahanaColors.logoGreen
                                          : const Color(0xFFE2E6F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              peer.salesName,
                                              style: const TextStyle(
                                                fontSize: 13.0,
                                                fontWeight: FontWeight.w700,
                                                color: WahanaColors.ink,
                                              ),
                                            ),
                                            Text(
                                              '${peer.salesCode} • ${peer.warehouseName}',
                                              style: const TextStyle(
                                                fontSize: 10.8,
                                                color:
                                                    WahanaColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (selected)
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          color: WahanaColors.logoGreenDark,
                                          size: 20,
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
      ),
    );
  }

  void _openProductPicker() {
    HapticFeedback.selectionClick();
    String q = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = _initData.products.where((p) {
            if (q.trim().isEmpty) return true;
            final hay = '${p.sku} ${p.name} ${p.typeLabel}'.toLowerCase();
            return hay.contains(q.trim().toLowerCase());
          }).toList();

          return SafeArea(
            top: false,
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.78,
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              decoration: const BoxDecoration(
                color: WahanaColors.bg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD2E1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pilih Item untuk Dikirim',
                          style: TextStyle(
                            fontSize: 15.0,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: WahanaColors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFDDE2EE)),
                          ),
                          child: TextField(
                            onChanged: (v) => setSheetState(() => q = v),
                            style: const TextStyle(fontSize: 12.5),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              icon: Icon(Icons.search_rounded, size: 18),
                              hintText: 'Cari nama produk atau SKU...',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: filtered.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Tidak ada produk berstok tersedia.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: WahanaColors.textSecondary,
                              ),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: filtered.length,
                            itemBuilder: (_, idx) {
                              final prod = filtered[idx];
                              final curQty =
                                  _selectedQtyByProductId[prod.productId] ?? 0;
                              return GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    if (curQty <= 0) {
                                      _selectedQtyByProductId[prod.productId] =
                                          1;
                                    }
                                  });
                                  Navigator.of(sheetCtx).pop();
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 7),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: curQty > 0
                                        ? WahanaColors.logoGreenSoft
                                        : WahanaColors.white,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(
                                      color: curQty > 0
                                          ? WahanaColors.logoGreen
                                          : const Color(0xFFE2E6F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              prod.name,
                                              style: const TextStyle(
                                                fontSize: 12.8,
                                                fontWeight: FontWeight.w700,
                                                color: WahanaColors.ink,
                                              ),
                                            ),
                                            Text(
                                              '${prod.sku} • ${prod.typeLabel}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                color:
                                                    WahanaColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        'Stok ${prod.availableQty}',
                                        style: const TextStyle(
                                          fontSize: 11.8,
                                          fontWeight: FontWeight.w800,
                                          color: WahanaColors.logoGreenDark,
                                        ),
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingCnt = _listData.pendingIncomingCount;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Row(
                children: [
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 15,
                    width: 44,
                    height: 44,
                    interactive: true,
                    alignment: Alignment.center,
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Movement Stok',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          _initData.ownWarehouseName.isNotEmpty
                              ? '${_initData.ownWarehouseName} • ${_initData.tapName}'
                              : 'Transfer Stok Antar Sales (1 TAP)',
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
                ],
              ),
            ),

            // 3 Tab Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: NeuBox(
                style: NeuStyle.inset,
                radius: 15,
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    _buildTabBtn(
                      0,
                      'Stok Masuk',
                      badge: pendingCnt > 0 ? pendingCnt : null,
                    ),
                    _buildTabBtn(1, 'Kirim Stok'),
                    _buildTabBtn(2, 'Riwayat Kirim'),
                  ],
                ),
              ),
            ),

            if (_submitting)
              const LinearProgressIndicator(
                minHeight: 2.5,
                color: WahanaColors.logoGreenDark,
              ),

            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: WahanaColors.maroon,
                      ),
                    )
                  : _errorMessage != null
                      ? _buildErrorState(_errorMessage!)
                      : RefreshIndicator(
                          color: WahanaColors.maroon,
                          onRefresh: _loadAll,
                          child: _activeTab == 0
                              ? _buildIncomingList()
                              : _activeTab == 1
                                  ? _buildSendForm()
                                  : _buildOutgoingList(),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBtn(int idx, String label, {int? badge}) {
    final active = _activeTab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _activeTab = idx);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8.5, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            gradient: active
                ? const LinearGradient(
                    colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                  )
                : null,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color:
                        active ? WahanaColors.white : WahanaColors.textSecondary,
                  ),
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: active ? WahanaColors.white : WahanaColors.maroon,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '$badge',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: active ? WahanaColors.maroon : WahanaColors.white,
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

  // ==================== TAB 0: STOK MASUK (APPROVAL & HISTORY) ====================
  Widget _buildIncomingList() {
    if (_listData.incoming.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 64),
          Icon(Icons.inbox_outlined, size: 46, color: Color(0xFFB7C0D1)),
          SizedBox(height: 10),
          Text(
            'Belum ada stok masuk.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: WahanaColors.textSecondary),
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      itemCount: _listData.incoming.length,
      itemBuilder: (_, idx) => _buildMovementCard(_listData.incoming[idx]),
    );
  }

  // ==================== TAB 1: KIRIM STOK (ANTAR SALES 1 TAP) ====================
  Widget _buildSendForm() {
    final selectedProducts = _initData.products
        .where((p) => (_selectedQtyByProductId[p.productId] ?? 0) > 0)
        .toList();
    final totalPcs = _selectedQtyByProductId.values
        .fold<int>(0, (sum, q) => sum + (q > 0 ? q : 0));

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
      children: [
        // 1. Pilih Sales Tujuan
        NeuBox(
          style: NeuStyle.raised,
          radius: 16,
          interactive: true,
          onTap: _openPeerSalesPicker,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: WahanaColors.logoGreenSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: WahanaColors.logoGreenDark,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sales Tujuan (1 TAP)',
                      style: TextStyle(
                        fontSize: 10.8,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _selectedPeer != null
                          ? '${_selectedPeer!.salesName} (${_selectedPeer!.salesCode})'
                          : 'Pilih rekan sales tujuan...',
                      style: TextStyle(
                        fontSize: 13.2,
                        fontWeight: FontWeight.w700,
                        color: _selectedPeer != null
                            ? WahanaColors.ink
                            : WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: WahanaColors.textSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 11),

        // 2. Daftar Item yang Dikirim
        NeuBox(
          style: NeuStyle.raised,
          radius: 16,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Item Dikirim (${selectedProducts.length} SKU • $totalPcs pcs)',
                      style: const TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.ink,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _openProductPicker,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5.5,
                      ),
                      decoration: BoxDecoration(
                        color: WahanaColors.logoGreenDark,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_rounded,
                              size: 15, color: WahanaColors.white),
                          SizedBox(width: 3),
                          Text(
                            'Tambah Item',
                            style: TextStyle(
                              fontSize: 11.0,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (selectedProducts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Belum ada item dipilih.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.0,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                )
              else
                for (final prod in selectedProducts)
                  _buildSelectedItemRow(prod),
            ],
          ),
        ),
        const SizedBox(height: 11),

        // 3. Catatan Opsional
        NeuBox(
          style: NeuStyle.inset,
          radius: 15,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: TextField(
            controller: _notesCtrl,
            maxLines: 2,
            minLines: 1,
            style: const TextStyle(fontSize: 12.5, color: WahanaColors.ink),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: 'Catatan pengiriman (opsional)...',
              hintStyle: TextStyle(
                fontSize: 12.0,
                color: WahanaColors.textSecondary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.admin_panel_settings_outlined,
                size: 17,
                color: Color(0xFFB45309),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Transfer stok antar Sales wajib disetujui Admin di Dashboard sebelum stok masuk ke penerima.',
                  style: TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Tombol Kirim
        GestureDetector(
          onTap: _submitting ? null : _submitSend,
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: const LinearGradient(
                colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
              ),
              boxShadow: const [
                BoxShadow(
                  color: WahanaColors.pillGlow,
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              _submitting
                  ? 'Mengirim...'
                  : 'Kirim Stok${totalPcs > 0 ? ' ($totalPcs pcs)' : ''}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: WahanaColors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedItemRow(MovableProductOption prod) {
    final qty = _selectedQtyByProductId[prod.productId] ?? 1;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prod.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink,
                  ),
                ),
                Text(
                  'Maks: ${prod.availableQty} ${prod.uom}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildQtyBtn(Icons.remove_rounded, () {
                setState(() {
                  if (qty <= 1) {
                    _selectedQtyByProductId.remove(prod.productId);
                  } else {
                    _selectedQtyByProductId[prod.productId] = qty - 1;
                  }
                });
              }),
              GestureDetector(
                onTap: () => _openDirectQtyDialog(prod, qty),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    '$qty',
                    style: const TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.ink,
                    ),
                  ),
                ),
              ),
              _buildQtyBtn(Icons.add_rounded, () {
                if (qty >= prod.availableQty) {
                  _showSnack('Maksimal stok tersedia ${prod.availableQty}.',
                      isError: true);
                  return;
                }
                setState(() => _selectedQtyByProductId[prod.productId] = qty + 1);
              }),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openDirectQtyDialog(
      MovableProductOption prod, int current) async {
    final ctrl = TextEditingController(text: '$current');
    final val = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(prod.name, style: const TextStyle(fontSize: 14.0)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Qty (maks ${prod.availableQty})',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              final n = int.tryParse(ctrl.text.trim()) ?? current;
              Navigator.of(ctx).pop(n.clamp(0, prod.availableQty));
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: WahanaColors.ink,
              foregroundColor: WahanaColors.white,
            ),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (val == null) return;
    setState(() {
      if (val <= 0) {
        _selectedQtyByProductId.remove(prod.productId);
      } else {
        _selectedQtyByProductId[prod.productId] = val;
      }
    });
  }

  Widget _buildQtyBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: WahanaColors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 16, color: WahanaColors.ink),
      ),
    );
  }

  // ==================== TAB 2: RIWAYAT KIRIM ====================
  Widget _buildOutgoingList() {
    if (_listData.outgoing.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 64),
          Icon(Icons.outbox_outlined, size: 46, color: Color(0xFFB7C0D1)),
          SizedBox(height: 10),
          Text(
            'Belum ada riwayat kirim stok.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: WahanaColors.textSecondary),
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      itemCount: _listData.outgoing.length,
      itemBuilder: (_, idx) => _buildMovementCard(_listData.outgoing[idx]),
    );
  }

  Widget _buildMovementCard(StockMovementRecord rec) {
    final badge = _statusStyle(
      rec.status,
      requiresAdminApproval: rec.requiresAdminApproval,
    );
    final isIncoming = rec.direction == 'INCOMING';

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 16,
        padding: const EdgeInsets.all(13.5),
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
                        rec.docNumber,
                        style: const TextStyle(
                          fontSize: 12.8,
                          fontWeight: FontWeight.w800,
                          color: WahanaColors.ink,
                        ),
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        isIncoming
                            ? 'Dari: ${rec.senderLabel}'
                            : 'Ke: ${rec.receiverLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: badge.bg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge.label,
                    style: TextStyle(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w800,
                      color: badge.fg,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  for (final it in rec.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              it.productName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: WahanaColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${it.quantity} ${it.uom}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: WahanaColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '${rec.movementDate}${rec.time.isNotEmpty ? ' • ${rec.time}' : ''}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: WahanaColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Text(
                  'Total ${rec.totalQty} pcs',
                  style: const TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink,
                  ),
                ),
              ],
            ),
            if (rec.notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                rec.notes,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontStyle: FontStyle.italic,
                  color: WahanaColors.textSecondary,
                ),
              ),
            ],
            if (isIncoming && rec.isPending) ...[
              const SizedBox(height: 10),
              if (rec.requiresAdminApproval || !rec.canApprove)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 8.5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 16,
                        color: Color(0xFFB45309),
                      ),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Menunggu approval Admin di Dashboard Web sebelum stok masuk.',
                          style: TextStyle(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            _submitting ? null : () => _handleReject(rec),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: WahanaColors.maroon,
                          side: const BorderSide(color: WahanaColors.maroon),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: const Text(
                          'Tolak',
                          style: TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: ElevatedButton(
                        onPressed:
                            _submitting ? null : () => _handleApprove(rec),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: WahanaColors.logoGreenDark,
                          foregroundColor: WahanaColors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: const Text(
                          'Terima',
                          style: TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ] else if (!isIncoming && rec.isPending) ...[
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _submitting ? null : () => _handleCancel(rec),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: WahanaColors.maroon,
                    side: const BorderSide(color: WahanaColors.maroon),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: const Text(
                    'Batalkan Kiriman',
                    style: TextStyle(
                      fontSize: 12.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  ({String label, Color bg, Color fg}) _statusStyle(
    String status, {
    bool requiresAdminApproval = false,
  }) {
    switch (status) {
      case 'COMPLETED':
        return (
          label: 'DITERIMA',
          bg: WahanaColors.logoGreenSoft,
          fg: WahanaColors.logoGreenDark,
        );
      case 'REJECTED':
        return (
          label: 'DITOLAK',
          bg: const Color(0xFFFEE2E2),
          fg: const Color(0xFFB91C1C),
        );
      case 'CANCELLED':
        return (
          label: 'DIBATALKAN',
          bg: const Color(0xFFF1F5F9),
          fg: const Color(0xFF475569),
        );
      default:
        return (
          label: requiresAdminApproval ? 'TUNGGU ADMIN' : 'PENDING',
          bg: const Color(0xFFFEF3C7),
          fg: const Color(0xFFB45309),
        );
    }
  }

  Widget _buildErrorState(String msg) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 42, color: WahanaColors.maroon),
            const SizedBox(height: 10),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: WahanaColors.ink),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadAll,
              style: ElevatedButton.styleFrom(
                backgroundColor: WahanaColors.maroon,
                foregroundColor: WahanaColors.white,
              ),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
