import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/neu_box.dart';
import 'login_screen.dart';

class SpvStockApprovalScreen extends StatefulWidget {
  const SpvStockApprovalScreen({super.key});

  @override
  State<SpvStockApprovalScreen> createState() => _SpvStockApprovalScreenState();
}

class _SpvStockApprovalScreenState extends State<SpvStockApprovalScreen> {
  String _tab = 'pending'; // pending | history
  bool _loading = true;
  bool _processing = false;
  String? _error;
  SpvStockRequestsData? _data;

  @override
  void initState() {
    super.initState();
    _loadList();
  }

  Future<void> _loadList() async {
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
      final res = await ApiClient.fetchSpvStockRequests(
        token: token,
        tab: _tab,
      );
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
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
        _error = 'Gagal memuat daftar Approval Stok: $e';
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

  Future<void> _handleApprove(StockRequestRecord rec) async {
    if (_processing) return;
    final notesCtrl = TextEditingController();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
        ),
        title: const Text(
          'Setujui Request Stok?',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Setujui ${rec.docNumber} dari ${rec.salesName} (${rec.totalItems} item, ${rec.totalQty} pcs) agar masuk antrean kirim Admin Inventory?',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12.0),
            TextField(
              controller: notesCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Catatan SPV (Opsional)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.0),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Accept'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await _submitAction(rec.id, 'APPROVE', notesCtrl.text.trim());
  }

  Future<void> _handleReject(StockRequestRecord rec) async {
    if (_processing) return;
    final reasonCtrl = TextEditingController();
    final String? reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
        ),
        title: const Text(
          'Tolak Request Stok?',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFFBE123C),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Masukkan alasan penolakan untuk ${rec.salesName} (${rec.docNumber}) agar sales bisa melakukan revisi:',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10.0),
            TextField(
              controller: reasonCtrl,
              autofocus: true,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Contoh: Qty terlalu banyak, kurangi jadi 30 pcs...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.0),
                ),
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
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final text = reasonCtrl.text.trim();
              if (text.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Alasan penolakan wajib diisi!')),
                );
                return;
              }
              Navigator.of(ctx).pop(text);
            },
            child: const Text('Ya, Tolak'),
          ),
        ],
      ),
    );

    if (reason == null || reason.isEmpty || !mounted) return;
    await _submitAction(rec.id, 'REJECT', reason);
  }

  Future<void> _submitAction(int id, String action, String notes) async {
    final token = await SessionManager.getToken();
    if (!mounted || token == null) {
      _navigateToLogin();
      return;
    }

    setState(() => _processing = true);
    HapticFeedback.mediumImpact();

    try {
      final res = await ApiClient.spvActionStockRequest(
        token: token,
        requestId: id,
        action: action,
        notes: notes,
      );
      if (!mounted) return;
      setState(() => _processing = false);
      _showToast(res.message, isSuccess: true);
      await _loadList();
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _processing = false);
      _showToast(err.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      _showToast('Gagal memproses approval: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount = _data?.pendingCount ?? 0;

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
                    onTap: () => Navigator.of(context).pop(true),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20.0,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Approval Stok Sales',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          'Setujui atau tolak permintaan stok tim sales Anda',
                          style: TextStyle(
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

            // Switcher Perlu ACC vs Riwayat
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
                      child: _tabPill(
                        'pending',
                        'Perlu ACC ($pendingCount)',
                      ),
                    ),
                    Expanded(
                      child: _tabPill('history', 'Riwayat Approval'),
                    ),
                  ],
                ),
              ),
            ),

            // Body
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
                                  onPressed: _loadList,
                                  child: const Text('Coba Lagi'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _buildList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabPill(String tabKey, String label) {
    final active = _tab == tabKey;
    return GestureDetector(
      onTap: () {
        if (_tab == tabKey) return;
        HapticFeedback.selectionClick();
        setState(() => _tab = tabKey);
        _loadList();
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
            color: active ? Colors.white : WahanaColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildList() {
    final list = _data?.requests ?? const <StockRequestRecord>[];
    return RefreshIndicator(
      color: WahanaColors.maroon,
      onRefresh: _loadList,
      child: list.isEmpty
          ? ListView(
              children: [
                const SizedBox(height: 80.0),
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 48.0,
                  color: Color(0xFF94A3B8),
                ),
                const SizedBox(height: 10.0),
                Text(
                  _tab == 'pending'
                      ? 'Tidak ada Request Stok yang menunggu persetujuan.'
                      : 'Belum ada riwayat approval stok.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.0,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 28.0),
              itemCount: list.length,
              itemBuilder: (_, idx) => _buildSpvCard(list[idx]),
            ),
    );
  }

  Widget _buildSpvCard(StockRequestRecord rec) {
    final bool isPending =
        rec.status == 'PENDING_SPV' || rec.status == 'RESUBMITTED';
    final bool isResub = rec.status == 'RESUBMITTED' || rec.isResubmitted;

    return Container(
      margin: const EdgeInsets.only(bottom: 12.0),
      padding: const EdgeInsets.all(15.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(
          color: isResub && isPending
              ? const Color(0xFFF59E0B)
              : const Color(0xFFE2E8F0),
          width: isResub && isPending ? 1.6 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Sales & Status Badge
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rec.salesName,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: WahanaColors.ink,
                      ),
                    ),
                    Text(
                      '${rec.docNumber} • ${rec.destWarehouseName}',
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
                  vertical: 4.0,
                ),
                decoration: BoxDecoration(
                  color: _badgeColor(rec.status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20.0),
                ),
                child: Text(
                  rec.status == 'RESUBMITTED'
                      ? 'PENGAJUAN ULANG'
                      : rec.statusLabel,
                  style: TextStyle(
                    fontSize: 10.0,
                    fontWeight: FontWeight.w800,
                    color: _badgeColor(rec.status),
                  ),
                ),
              ),
            ],
          ),

          if (isResub) ...[
            const SizedBox(height: 6.0),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(6.0),
              ),
              child: Text(
                'Revisi ke-${rec.resubmitCount} • Pernah ditolak sebelumnya',
                style: const TextStyle(
                  fontSize: 10.0,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
          ],

          const SizedBox(height: 10.0),
          const Divider(height: 1.0, color: Color(0xFFE2E8F0)),
          const SizedBox(height: 8.0),

          // Daftar Item
          for (final it in rec.items) _buildItemRow(it),

          if (rec.notes != null && rec.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 8.0),
            Text(
              'Catatan Sales: "${rec.notes}"',
              style: const TextStyle(
                fontSize: 11.0,
                fontStyle: FontStyle.italic,
                color: WahanaColors.textSecondary,
              ),
            ),
          ],

          if (rec.rejectionReason != null &&
              rec.rejectionReason!.trim().isNotEmpty &&
              !isPending) ...[
            const SizedBox(height: 8.0),
            Text(
              'Alasan Tolak (${rec.rejectedBy ?? '-'}): ${rec.rejectionReason}',
              style: const TextStyle(
                fontSize: 11.0,
                fontWeight: FontWeight.w600,
                color: Color(0xFFBE123C),
              ),
            ),
          ],

          if (rec.smNumber != null) ...[
            const SizedBox(height: 6.0),
            Text(
              'Terkirim via ${rec.smNumber} (${rec.sourceWarehouseName ?? '-'})',
              style: const TextStyle(
                fontSize: 11.0,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0369A1),
              ),
            ),
          ],

          if (isPending) ...[
            const SizedBox(height: 14.0),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                    ),
                    onPressed: _processing ? null : () => _handleReject(rec),
                    icon: const Icon(Icons.close_rounded, size: 18.0),
                    label: const Text(
                      'Tolak',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                    ),
                    onPressed: _processing ? null : () => _handleApprove(rec),
                    icon: const Icon(Icons.check_rounded, size: 18.0),
                    label: const Text(
                      'Accept',
                      style: TextStyle(fontWeight: FontWeight.w800),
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

  Widget _buildItemRow(StockRequestItemLine it) {
    final totalTap = it.tapTotalStock;
    final isSufficient = totalTap != null && totalTap >= it.quantity;
    final pillBg = isSufficient
        ? const Color(0xFFECFDF5)
        : const Color(0xFFFFF1F2);
    final pillBorder = isSufficient
        ? const Color(0xFFA7F3D0)
        : const Color(0xFFFECDD3);
    final pillFg = isSufficient
        ? const Color(0xFF047857)
        : const Color(0xFFBE123C);

    Widget stockPill(String label, {Color? bg, Color? border, Color? fg}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.0),
        decoration: BoxDecoration(
          color: bg ?? pillBg,
          borderRadius: BorderRadius.circular(5.0),
          border: Border.all(color: border ?? pillBorder, width: 0.8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.0,
            fontWeight: FontWeight.w700,
            color: fg ?? pillFg,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  it.productName,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: WahanaColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8.0),
              Text(
                '${it.quantity} ${it.uom}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: WahanaColors.ink,
                ),
              ),
            ],
          ),
          if (totalTap != null) ...[
            const SizedBox(height: 3.5),
            Wrap(
              spacing: 5.0,
              runSpacing: 4.0,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (it.hasMainWh) stockPill('MAIN: ${it.tapMainStock ?? 0}'),
                if (it.hasInvWh) stockPill('INV: ${it.tapInvStock ?? 0}'),
                if (!it.hasMainWh && !it.hasInvWh) stockPill('Gudang TAP: 0'),
                if (!isSufficient)
                  stockPill(
                    'Stok kurang',
                    bg: const Color(0xFFFEF3C7),
                    border: const Color(0xFFFDE68A),
                    fg: const Color(0xFFB45309),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Color _badgeColor(String status) {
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
