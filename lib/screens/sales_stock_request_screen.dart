import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/neu_box.dart';
import 'login_screen.dart';

class SalesStockRequestScreen extends StatefulWidget {
  const SalesStockRequestScreen({super.key});

  @override
  State<SalesStockRequestScreen> createState() =>
      _SalesStockRequestScreenState();
}

class _SalesStockRequestScreenState extends State<SalesStockRequestScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  String? _error;

  StockRequestCatalogData? _catalog;
  MyStockRequestsData? _myData;

  String _activeTab = 'REQUEST'; // REQUEST | HISTORY
  String _selectedTypeKey = 'ALL';
  String _searchQuery = '';

  // Mode edit & ajukan ulang untuk request yang ditolak
  StockRequestRecord? _editingRejectedRecord;

  // Keranjang request: productId -> qty
  final Map<int, int> _cartQty = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _navigateToLogin();
      return;
    }

    try {
      final results = await Future.wait([
        ApiClient.fetchStockRequestProducts(token: token),
        ApiClient.fetchMyStockRequests(token: token),
      ]);
      if (!mounted) return;
      setState(() {
        _catalog = results[0] as StockRequestCatalogData;
        _myData = results[1] as MyStockRequestsData;
        _loading = false;
        _error = null;
        _editingRejectedRecord = null;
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
        _loading = false;
        _error = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat data Request Stok: $e';
      });
    }
  }

  void _navigateToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _showToast(String msg, {bool isSuccess = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            msg,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: WahanaColors.white),
          ),
          backgroundColor:
              isSuccess ? WahanaColors.success : WahanaColors.cardDark,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(24.0, 0.0, 24.0, 16.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.0),
          ),
          duration: const Duration(milliseconds: 2600),
        ),
      );
  }

  int get _totalSelectedItems =>
      _cartQty.values.where((q) => q > 0).length;

  int get _totalSelectedQty =>
      _cartQty.values.fold<int>(0, (sum, q) => sum + (q > 0 ? q : 0));

  void _setProductQty(int productId, int qty) {
    setState(() {
      if (qty <= 0) {
        _cartQty.remove(productId);
      } else {
        _cartQty[productId] = qty;
      }
    });
  }

  void _startEditRejected(StockRequestRecord rec) {
    HapticFeedback.selectionClick();
    setState(() {
      _editingRejectedRecord = rec;
      _cartQty.clear();
      for (final it in rec.items) {
        if (it.quantity > 0) {
          _cartQty[it.productId] = it.quantity;
        }
      }
      _notesCtrl.text = rec.notes ?? '';
      _activeTab = 'REQUEST';
    });
  }

  Future<void> _showQtyInputDialog(StockRequestProduct prod) async {
    final ctrl = TextEditingController(
      text: (_cartQty[prod.id] ?? 0) > 0 ? '${_cartQty[prod.id]}' : '',
    );
    final int? val = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18.0),
        ),
        title: Text(
          prod.name,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Jumlah Request (${prod.uom})',
            hintText: 'Contoh: 50',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.0),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: WahanaColors.maroon,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final parsed = int.tryParse(ctrl.text.trim()) ?? 0;
              Navigator.of(ctx).pop(parsed);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (val != null) {
      _setProductQty(prod.id, val);
    }
  }

  Future<void> _handleSubmitOrResubmit() async {
    if (_submitting || _totalSelectedItems == 0) return;

    final isResubmit = _editingRejectedRecord != null;
    final itemsList = _cartQty.entries
        .where((e) => e.value > 0)
        .map((e) => (productId: e.key, quantity: e.value))
        .toList();

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
        ),
        title: Text(
          isResubmit
              ? 'Konfirmasi Pengajuan Ulang'
              : 'Konfirmasi Request Stok',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: Text(
          isResubmit
              ? 'Ajukan ulang ${_editingRejectedRecord!.docNumber} dengan $_totalSelectedItems item ($_totalSelectedQty pcs) langsung ke Admin Gudang?'
              : 'Kirim pengajuan stok sebanyak $_totalSelectedItems item ($_totalSelectedQty pcs) langsung ke Admin Gudang?',
          style: const TextStyle(fontSize: 13.0),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isResubmit ? const Color(0xFFD97706) : WahanaColors.maroon,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isResubmit ? 'Ya, Ajukan Ulang' : 'Ya, Kirim Request'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final token = await SessionManager.getToken();
    if (!mounted || token == null) {
      _navigateToLogin();
      return;
    }

    setState(() => _submitting = true);
    HapticFeedback.mediumImpact();

    try {
      final res = isResubmit
          ? await ApiClient.resubmitStockRequest(
              token: token,
              requestId: _editingRejectedRecord!.id,
              items: itemsList,
              notes: _notesCtrl.text.trim(),
            )
          : await ApiClient.submitStockRequest(
              token: token,
              items: itemsList,
              notes: _notesCtrl.text.trim(),
            );

      if (!mounted) return;
      _cartQty.clear();
      _notesCtrl.clear();
      _editingRejectedRecord = null;
      setState(() => _submitting = false);
      _showToast(res.message, isSuccess: true);
      await _loadAll();
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _submitting = false);
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (!mounted) return;
        _navigateToLogin();
        return;
      }
      _showToast(err.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showToast('Gagal mengirim request: $e');
    }
  }

  Future<void> _handleCancel(StockRequestRecord rec) async {
    if (_submitting) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
        ),
        title: const Text(
          'Batalkan Request Stok?',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Request ${rec.docNumber} akan dibatalkan secara permanen. Setelah dibatalkan Anda dapat membuat pengajuan baru.',
          style: const TextStyle(fontSize: 13.0),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Kembali'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final token = await SessionManager.getToken();
    if (!mounted || token == null) {
      _navigateToLogin();
      return;
    }

    setState(() => _submitting = true);
    try {
      final msg = await ApiClient.cancelStockRequest(
        token: token,
        requestId: rec.id,
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      _showToast(msg, isSuccess: true);
      await _loadAll();
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showToast(err.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showToast('Gagal membatalkan request: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeReq = _catalog?.activeRequest ?? _myData?.activeRequest;
    final bool showCatalogForm = _activeTab == 'REQUEST' &&
        !_loading &&
        _error == null &&
        (_editingRejectedRecord != null ||
            (activeReq == null && (_catalog?.canCreateNew ?? false)));

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(10.0, 8.0, 12.0, 6.0),
              child: Row(
                children: [
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 16.0,
                    width: 46.0,
                    height: 46.0,
                    interactive: true,
                    alignment: Alignment.center,
                    onTap: () {
                      if (_editingRejectedRecord != null) {
                        setState(() {
                          _editingRejectedRecord = null;
                          _cartQty.clear();
                        });
                      } else {
                        Navigator.of(context).pop();
                      }
                    },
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
                          _editingRejectedRecord != null
                              ? 'Edit & Ajukan Ulang'
                              : 'Request Stok',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          _catalog?.supervisorName != null
                              ? 'SPV: ${_catalog!.supervisorName} • ${_catalog!.warehouseName ?? '-'}'
                              : 'Pengajuan alokasi stok kanvas sales',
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
                ],
              ),
            ),

            // Mode Switcher (Pengajuan vs Riwayat)
            if (_editingRejectedRecord == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12.0, 2.0, 12.0, 8.0),
                child: Container(
                  padding: const EdgeInsets.all(4.0),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6EAF4),
                    borderRadius: BorderRadius.circular(14.0),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _topTabButton(
                          keyName: 'REQUEST',
                          label: activeReq != null
                              ? 'Status Request Aktif'
                              : 'Buat Request',
                        ),
                      ),
                      Expanded(
                        child: _topTabButton(
                          keyName: 'HISTORY',
                          label:
                              'Riwayat (${_myData?.requests.length ?? 0})',
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Content
            Expanded(
              child: _loading
                  ? const Center(
                      child: DotsLoadingView(color: WahanaColors.maroon),
                    )
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 13.0),
                                ),
                                const SizedBox(height: 12.0),
                                ElevatedButton(
                                  onPressed: _loadAll,
                                  child: const Text('Coba Lagi'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _activeTab == 'HISTORY'
                          ? _buildHistoryList()
                          : (showCatalogForm
                              ? _buildCatalogForm()
                              : _buildActiveOrBlockedView(activeReq)),
            ),

            // Sticky Submit Bar saat mengisi item request
            if (showCatalogForm) _buildSubmitBar(),
          ],
        ),
      ),
    );
  }

  Widget _topTabButton({required String keyName, required String label}) {
    final active = _activeTab == keyName;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _activeTab = keyName);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 9.0),
        decoration: BoxDecoration(
          color: active ? WahanaColors.maroon : Colors.transparent,
          borderRadius: BorderRadius.circular(11.0),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.0,
            fontWeight: FontWeight.w700,
            color: active ? WahanaColors.white : WahanaColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveOrBlockedView(StockRequestRecord? activeReq) {
    if (activeReq == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: NeuBox(
            style: NeuStyle.raised,
            radius: 20.0,
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 42.0,
                  color: WahanaColors.maroon,
                ),
                const SizedBox(height: 10.0),
                Text(
                  _catalog?.blockReason ??
                      'Belum dapat membuat Request Stok saat ini.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.0,
                    fontWeight: FontWeight.w600,
                    color: WahanaColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: WahanaColors.maroon,
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 28.0),
        children: [
          Container(
            padding: const EdgeInsets.all(12.0),
            margin: const EdgeInsets.only(bottom: 12.0),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(14.0),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 18.0,
                  color: Color(0xFFB45309),
                ),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Text(
                    activeReq.canEdit
                        ? 'Request Anda ditolak. Silakan Edit & Ajukan Ulang atau Batalkan agar dapat membuat request baru.'
                        : 'Anda masih memiliki 1 request aktif. Request baru baru bisa dibuat setelah selesai dikirim (SM) atau dibatalkan.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF92400E),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildRequestCard(activeReq, showActions: true),
        ],
      ),
    );
  }

  Widget _buildCatalogForm() {
    final catalog = _catalog!;
    final q = _searchQuery.trim().toLowerCase();
    final filteredProducts = catalog.products.where((p) {
      if (_selectedTypeKey != 'ALL' && p.typeKey != _selectedTypeKey) {
        return false;
      }
      if (q.isNotEmpty) {
        return p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Column(
      children: [
        if (_editingRejectedRecord != null)
          Container(
            margin: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 8.0),
            padding: const EdgeInsets.all(11.0),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F2),
              borderRadius: BorderRadius.circular(14.0),
              border: Border.all(color: const Color(0xFFFECDD3)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.edit_note_rounded,
                  color: Color(0xFFBE123C),
                  size: 20.0,
                ),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Text(
                    'Revisi ${_editingRejectedRecord!.docNumber} • Alasan tolak: ${_editingRejectedRecord!.rejectionReason ?? '-'}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF9F1239),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Search Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 8.0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14.0),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v),
              style: const TextStyle(fontSize: 13.0),
              decoration: InputDecoration(
                icon: const Icon(Icons.search_rounded, size: 19.0),
                hintText: 'Cari nama produk atau SKU...',
                border: InputBorder.none,
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18.0),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
            ),
          ),
        ),

        // Category Pills
        SizedBox(
          height: 36.0,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            children: [
              _catPill('ALL', 'Semua'),
              for (final t in catalog.productTypes) _catPill(t.key, t.label),
            ],
          ),
        ),
        const SizedBox(height: 8.0),

        // Product List
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 16.0),
            itemCount: filteredProducts.length + 1,
            itemBuilder: (ctx, idx) {
              if (idx == filteredProducts.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 10.0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12.0,
                      vertical: 4.0,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14.0),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: TextField(
                      controller: _notesCtrl,
                      maxLines: 2,
                      style: const TextStyle(fontSize: 12.5),
                      decoration: const InputDecoration(
                        labelText: 'Catatan untuk Admin Gudang (Opsional)',
                        hintText: 'Contoh: Stok untuk kunjungan pasar besok',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                );
              }

              final prod = filteredProducts[idx];
              final qty = _cartQty[prod.id] ?? 0;

              return Container(
                margin: const EdgeInsets.only(bottom: 8.0),
                padding: const EdgeInsets.all(12.0),
                decoration: BoxDecoration(
                  color: qty > 0 ? const Color(0xFFFFF5F7) : Colors.white,
                  borderRadius: BorderRadius.circular(15.0),
                  border: Border.all(
                    color: qty > 0
                        ? WahanaColors.maroon.withValues(alpha: 0.45)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            prod.name,
                            style: const TextStyle(
                              fontSize: 13.0,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2.0),
                          Text(
                            '${prod.sku} • ${prod.typeLabel}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7.0,
                              vertical: 2.0,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6.0),
                            ),
                            child: Text(
                              'Sisa Stok Saya: ${prod.currentSalesStock} ${prod.uom}',
                              style: const TextStyle(
                                fontSize: 10.0,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8.0),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _qtyBtn(
                          Icons.remove_rounded,
                          qty > 0 ? () => _setProductQty(prod.id, qty - 1) : null,
                        ),
                        GestureDetector(
                          onTap: () => _showQtyInputDialog(prod),
                          child: Container(
                            width: 46.0,
                            padding: const EdgeInsets.symmetric(vertical: 6.0),
                            alignment: Alignment.center,
                            child: Text(
                              '$qty',
                              style: TextStyle(
                                fontSize: 14.0,
                                fontWeight: FontWeight.w800,
                                color: qty > 0
                                    ? WahanaColors.maroon
                                    : WahanaColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        _qtyBtn(
                          Icons.add_rounded,
                          () => _setProductQty(prod.id, qty + 1),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _catPill(String key, String label) {
    final active = _selectedTypeKey == key;
    return GestureDetector(
      onTap: () => setState(() => _selectedTypeKey = key),
      child: Container(
        margin: const EdgeInsets.only(right: 8.0),
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 7.0),
        decoration: BoxDecoration(
          color: active ? WahanaColors.maroon : Colors.white,
          borderRadius: BorderRadius.circular(18.0),
          border: Border.all(
            color: active ? WahanaColors.maroon : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : WahanaColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _qtyBtn(IconData icon, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32.0,
        height: 32.0,
        decoration: BoxDecoration(
          color: onTap != null
              ? WahanaColors.maroon.withValues(alpha: 0.1)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10.0),
        ),
        child: Icon(
          icon,
          size: 18.0,
          color: onTap != null ? WahanaColors.maroon : const Color(0xFFCBD5E1),
        ),
      ),
    );
  }

  Widget _buildSubmitBar() {
    final canSubmit = !_submitting && _totalSelectedItems > 0;
    final isResubmit = _editingRejectedRecord != null;
    final Color btnColor =
        isResubmit ? const Color(0xFFD97706) : WahanaColors.maroon;

    return Container(
      padding: const EdgeInsets.fromLTRB(14.0, 10.0, 14.0, 14.0),
      decoration: const BoxDecoration(
        color: WahanaColors.bg,
        border: Border(top: BorderSide(color: Color(0xFFDCE1EE))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$_totalSelectedItems Item Dipilih',
                  style: const TextStyle(
                    fontSize: 11.0,
                    color: WahanaColors.textSecondary,
                  ),
                ),
                Text(
                  'Total $_totalSelectedQty pcs',
                  style: const TextStyle(
                    fontSize: 15.0,
                    fontWeight: FontWeight.w800,
                    color: WahanaColors.ink,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: canSubmit ? _handleSubmitOrResubmit : null,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 14.0,
              ),
              decoration: BoxDecoration(
                color: canSubmit ? btnColor : const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(14.0),
              ),
              child: _submitting
                  ? const SizedBox(
                      height: 16.0,
                      width: 16.0,
                      child: DotsLoadingView(color: Colors.white),
                    )
                  : Text(
                      isResubmit ? 'Ajukan Ulang' : 'Kirim ke Admin',
                      style: const TextStyle(
                        fontSize: 13.0,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList() {
    final list = _myData?.requests ?? const <StockRequestRecord>[];
    return RefreshIndicator(
      color: WahanaColors.maroon,
      onRefresh: _loadAll,
      child: list.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 80.0),
                Icon(
                  Icons.inventory_2_outlined,
                  size: 46.0,
                  color: Color(0xFF94A3B8),
                ),
                SizedBox(height: 10.0),
                Text(
                  'Belum ada riwayat Request Stok.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.0,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 28.0),
              itemCount: list.length,
              itemBuilder: (_, idx) =>
                  _buildRequestCard(list[idx], showActions: list[idx].canCancel || list[idx].canEdit),
            ),
    );
  }

  Widget _buildRequestCard(
    StockRequestRecord rec, {
    required bool showActions,
  }) {
    final Color statusColor = _statusColor(rec.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12.0),
      padding: const EdgeInsets.all(15.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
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
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: WahanaColors.ink,
                      ),
                    ),
                    Text(
                      '${rec.requestDateLabel} • ${rec.requestTime}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9.0,
                  vertical: 4.0,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20.0),
                ),
                child: Text(
                  rec.statusLabel,
                  style: TextStyle(
                    fontSize: 10.0,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),

          if (rec.isResubmitted) ...[
            const SizedBox(height: 6.0),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(6.0),
              ),
              child: Text(
                'PENGAJUAN ULANG #${rec.resubmitCount}',
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
          ],

          if (rec.rejectionReason != null &&
              rec.rejectionReason!.trim().isNotEmpty) ...[
            const SizedBox(height: 10.0),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10.0),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: const Color(0xFFFECDD3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Alasan Penolakan (${rec.rejectedBy ?? '-'}):',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFBE123C),
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    rec.rejectionReason!,
                    style: const TextStyle(
                      fontSize: 12.0,
                      color: Color(0xFF881337),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if ((rec.status == 'APPROVED_SPV' || rec.status == 'SENT') &&
              (rec.spvActionByName != null && rec.spvActionByName!.trim().isNotEmpty)) ...[
            const SizedBox(height: 8.0),
            Text(
              'ACC SPV: ${rec.spvActionByName ?? rec.supervisorName}'
              '${rec.spvActionAtLabel != null ? ' (${rec.spvActionAtLabel})' : ''}',
              style: const TextStyle(
                fontSize: 11.0,
                fontWeight: FontWeight.w600,
                color: Color(0xFF047857),
              ),
            ),
          ],

          if (rec.smNumber != null) ...[
            const SizedBox(height: 4.0),
            Text(
              'Dikirim via ${rec.smNumber} dari ${rec.sourceWarehouseName ?? '-'}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0369A1),
              ),
            ),
          ],

          const SizedBox(height: 10.0),
          const Divider(height: 1.0, color: Color(0xFFE2E8F0)),
          const SizedBox(height: 8.0),

          for (final it in rec.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      it.productName,
                      style: const TextStyle(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.ink,
                      ),
                    ),
                  ),
                  Text(
                    '${it.quantity} ${it.uom}',
                    style: const TextStyle(
                      fontSize: 12.0,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.ink,
                    ),
                  ),
                ],
              ),
            ),

          if (showActions && (rec.canEdit || rec.canCancel)) ...[
            const SizedBox(height: 12.0),
            Row(
              children: [
                if (rec.canCancel)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                      ),
                      onPressed: _submitting ? null : () => _handleCancel(rec),
                      child: const Text(
                        'Batalkan',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                if (rec.canCancel && rec.canEdit) const SizedBox(width: 10.0),
                if (rec.canEdit)
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                      ),
                      onPressed: _submitting
                          ? null
                          : () => _startEditRejected(rec),
                      child: const Text(
                        'Edit & Ajukan Ulang',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'PENDING_SPV':
        return const Color(0xFFD97706);
      case 'RESUBMITTED':
        return const Color(0xFFEA580C);
      case 'APPROVED_SPV':
        return const Color(0xFF0284C7);
      case 'SENT':
        return const Color(0xFF059669);
      case 'REJECTED_SPV':
      case 'REJECTED_ADMIN':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF64748B);
    }
  }
}
