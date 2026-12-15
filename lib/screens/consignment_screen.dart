import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/consignment_models.dart';
import '../services/camera_service.dart';
import '../services/thermal_printer_service.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/neu_box.dart';
import '../widgets/printer_settings_sheet.dart';
import 'login_screen.dart';
import 'so_receipt_preview_screen.dart';

// Identitas visual khusus Konsinyasi: Deep Teal + Warm Amber (berbeda tegas dari Maroon SO & Biru Deposit)
const Color _kTealPrimary = Color(0xFF0F766E);
const Color _kTealDark = Color(0xFF134E4A);
const Color _kTealSoft = Color(0xFFCCFBF1);
const Color _kTealBorder = Color(0xFF99F6E4);
const Color _kAmber = Color(0xFFD97706);
const Color _kAmberSoft = Color(0xFFFEF3C7);

String _fmtRp(int amount) {
  final neg = amount < 0;
  final s = amount.abs().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final rev = s.length - i;
    buf.write(s[i]);
    if (rev > 1 && rev % 3 == 1) buf.write('.');
  }
  return '${neg ? '-Rp ' : 'Rp '}${buf.toString()}';
}

// =============================================================================
// 1. LAYAR UTAMA KONSINYASI (DAFTAR AKTIF / RIWAYAT + MONITORING SPV/BM/GM)
// =============================================================================
class ConsignmentScreen extends StatefulWidget {
  const ConsignmentScreen({super.key});

  @override
  State<ConsignmentScreen> createState() => _ConsignmentScreenState();
}

class _ConsignmentScreenState extends State<ConsignmentScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  bool _loading = true;
  String? _error;
  String _tab = 'open'; // open | history
  String _submittedQuery = '';
  int? _selectedSalesId;
  bool _searchCooldown = false;

  ConsignmentListResponse _data = const ConsignmentListResponse();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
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

  Future<void> _loadData() async {
    final token = await _requireToken();
    if (token == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.fetchConsignments(
        token: token,
        tab: _tab,
        query: _submittedQuery,
        salesId: _selectedSalesId,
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
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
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
        _error = 'Gagal memuat konsinyasi: $e';
      });
    }
  }

  Future<void> _submitSearch() async {
    if (_loading || _searchCooldown) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    setState(() {
      _submittedQuery = _searchCtrl.text.trim();
      _searchCooldown = true;
    });
    await _loadData();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (mounted) setState(() => _searchCooldown = false);
  }

  void _showScopeInfoSheet() {
    HapticFeedback.selectionClick();
    final level = _data.salesLevel;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: const BoxDecoration(
            color: WahanaColors.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Cakupan Konsinyasi per Jabatan',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              _scopeRow('SALES', 'Buat titip (KN), selesaikan SO / Retur (RK) pribadi.', level == 'SALES'),
              _scopeRow('SPV', 'Pantau konsinyasi tim sales binaan (1 TAP).', level == 'SPV'),
              _scopeRow('BM', 'Pantau seluruh konsinyasi dalam 1 TAP.', level == 'BM'),
              _scopeRow('GM', 'Pantau seluruh konsinyasi dalam 1 Cluster.', level == 'GM'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scopeRow(String role, String desc, bool active) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: active ? _kTealSoft.withValues(alpha: 0.65) : WahanaColors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: active ? _kTealPrimary : const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              role,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: active ? _kTealDark : WahanaColors.ink,
              ),
            ),
          ),
          Expanded(
            child: Text(
              desc,
              style: const TextStyle(fontSize: 11.5, color: WahanaColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCreate() async {
    HapticFeedback.selectionClick();
    final created = await Navigator.of(context).push<ConsignmentRecord>(
      MaterialPageRoute(builder: (_) => const ConsignmentCreateScreen()),
    );
    if (!mounted) return;
    if (created != null) {
      await _loadData();
      if (!mounted) return;
      ConsignmentReceiptSheet.show(context, created);
    }
  }

  Future<void> _openSettle(ConsignmentRecord rec) async {
    HapticFeedback.selectionClick();
    final settled = await Navigator.of(context).push<ConsignmentSettleResult>(
      MaterialPageRoute(
        builder: (_) => ConsignmentSettleScreen(consignmentId: rec.id),
      ),
    );
    if (!mounted) return;
    if (settled != null) {
      await _loadData();
      if (!mounted) return;
      if (settled.soReceipt != null) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => SoReceiptPreviewScreen(receipt: settled.soReceipt!),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(settled.message),
            backgroundColor: _kTealPrimary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sum = _data.summary;
    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const NeuBox(
                      style: NeuStyle.raised,
                      radius: 12,
                      padding: EdgeInsets.all(9),
                      child: Icon(Icons.arrow_back_ios_new_rounded,
                          size: 16, color: WahanaColors.ink),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Konsinyasi',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: WahanaColors.ink,
                          ),
                        ),
                        if (_data.scopeLabel.isNotEmpty)
                          Text(
                            _data.scopeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.8,
                              fontWeight: FontWeight.w600,
                              color: _kTealPrimary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _showScopeInfoSheet,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _kTealSoft.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _kTealBorder),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(Icons.info_outline_rounded,
                          size: 18, color: _kTealDark),
                    ),
                  ),
                  if (_data.canCreate) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _openCreate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [_kTealPrimary, _kTealDark],
                          ),
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: [
                            BoxShadow(
                              color: _kTealPrimary.withValues(alpha: 0.28),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded,
                                size: 16, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              'Titip',
                              style: TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Teal Hero Summary Card
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_kTealPrimary, _kTealDark],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: _kTealDark.withValues(alpha: 0.22),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'STOK TITIPAN AKTIF',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: Color(0xFF99F6E4),
                          ),
                        ),
                        if (sum.expiredCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDC2626),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '${sum.expiredCount} Expired',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${sum.openQty} pcs',
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '• ${sum.openCount} Outlet',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFCCFBF1),
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _fmtRp(sum.openEstimatedTotal),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFDE68A),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Tab Switcher + Sales Filter (for SPV/BM/GM)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(3.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          _tabBtn('open', 'Aktif (${sum.openCount})'),
                          _tabBtn('history', 'Riwayat'),
                        ],
                      ),
                    ),
                  ),
                  if (_data.salesOptions.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _openSalesFilterSheet,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 9),
                        decoration: BoxDecoration(
                          color: _selectedSalesId != null
                              ? _kTealSoft
                              : WahanaColors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _selectedSalesId != null
                                ? _kTealPrimary
                                : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Icon(
                          Icons.filter_list_rounded,
                          size: 18,
                          color: _selectedSalesId != null
                              ? _kTealDark
                              : WahanaColors.ink,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Search Bar (Manual Cari)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        color: WahanaColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFDDE3EE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded,
                              size: 17, color: WahanaColors.textSecondary),
                          const SizedBox(width: 7),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              textInputAction: TextInputAction.search,
                              onSubmitted: (_) => _submitSearch(),
                              style: const TextStyle(
                                  fontSize: 12.2, color: WahanaColors.ink),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                isDense: true,
                                hintText: 'Cari outlet, no KN / RK...',
                                hintStyle: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          if (_searchCtrl.text.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _searchCtrl.clear();
                                if (_submittedQuery.isNotEmpty) {
                                  setState(() => _submittedQuery = '');
                                  _loadData();
                                }
                              },
                              child: const Icon(Icons.close_rounded,
                                  size: 16, color: WahanaColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  GestureDetector(
                    onTap: _submitSearch,
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: _kTealPrimary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'Cari',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // List Content
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: _kTealPrimary),
                    )
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: WahanaColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _kTealPrimary,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: _loadData,
                                  child: const Text('Coba Lagi'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _data.items.isEmpty
                          ? Center(
                              child: Text(
                                _tab == 'open'
                                    ? 'Belum ada konsinyasi aktif'
                                    : 'Belum ada riwayat konsinyasi',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: WahanaColors.textSecondary,
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              color: _kTealPrimary,
                              onRefresh: _loadData,
                              child: ListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 2, 14, 20),
                                itemCount: _data.items.length,
                                itemBuilder: (_, i) =>
                                    _buildCard(_data.items[i]),
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabBtn(String key, String label) {
    final active = _tab == key;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_tab == key) return;
          HapticFeedback.selectionClick();
          setState(() => _tab = key);
          _loadData();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? _kTealPrimary : Colors.transparent,
            borderRadius: BorderRadius.circular(9.5),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : WahanaColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  void _openSalesFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          decoration: const BoxDecoration(
            color: WahanaColors.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Filter Sales',
                style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: WahanaColors.ink),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _salesChip(ctx, null, 'Semua Sales'),
                  for (final s in _data.salesOptions)
                    _salesChip(ctx, s.id, s.name),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _salesChip(BuildContext ctx, int? id, String label) {
    final selected = _selectedSalesId == id;
    return GestureDetector(
      onTap: () {
        Navigator.of(ctx).pop();
        setState(() => _selectedSalesId = id);
        _loadData();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? _kTealPrimary : WahanaColors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: selected ? _kTealPrimary : const Color(0xFFCBD5E1)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.8,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : WahanaColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _buildCard(ConsignmentRecord rec) {
    Color statusBg;
    Color statusFg;
    if (rec.status == 'OPEN') {
      statusBg = rec.isExpired ? const Color(0xFFFEE2E2) : _kTealSoft;
      statusFg = rec.isExpired ? const Color(0xFFB91C1C) : _kTealDark;
    } else if (rec.status == 'SOLD') {
      statusBg = const Color(0xFFDCFCE7);
      statusFg = const Color(0xFF15803D);
    } else if (rec.status == 'PARTIAL_RETURNED') {
      statusBg = const Color(0xFFE0F2FE);
      statusFg = const Color(0xFF0369A1);
    } else {
      statusBg = _kAmberSoft;
      statusFg = const Color(0xFFB45309);
    }

    String expBadgeText;
    if (!rec.isOpen) {
      expBadgeText = 'Exp ${rec.expiredDateLabel}';
    } else if (rec.isExpired) {
      expBadgeText = 'Lewat ${rec.daysLeft.abs()} hari';
    } else if (rec.daysLeft == 0) {
      expBadgeText = 'Exp Hari Ini';
    } else {
      expBadgeText = 'Exp ${rec.expiredDateLabel} (${rec.daysLeft}h)';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: WahanaColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: rec.isExpired
              ? const Color(0xFFFCA5A5)
              : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  rec.statusLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: statusFg,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  rec.docNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.textSecondary,
                  ),
                ),
              ),
              Text(
                expBadgeText,
                style: TextStyle(
                  fontSize: 10.2,
                  fontWeight: FontWeight.w700,
                  color: rec.isExpired
                      ? const Color(0xFFDC2626)
                      : (rec.isOpen && rec.daysLeft <= 2
                          ? _kAmber
                          : WahanaColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            rec.customerName,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: WahanaColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${rec.consignmentDateLabel} ${rec.consignmentTime}'
            '${_data.salesLevel != 'SALES' ? ' • ${rec.salesName}' : ''}',
            style: const TextStyle(
                fontSize: 11, color: WahanaColors.textSecondary),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 7),

          // Daftar item ringkas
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
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (rec.isOpen)
                    Text(
                      '${it.qtyConsigned} ${it.uom}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _kTealDark,
                      ),
                    )
                  else
                    Text(
                      'Laku ${it.qtySold} • Retur ${it.qtyReturned}',
                      style: const TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),

          if (!rec.isOpen &&
              (rec.soNumber != null || rec.returnDocNumber != null)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: [
                if (rec.soNumber != null)
                  _docChip(
                    '${rec.soNumber} (${_fmtRp(rec.soGrandTotal ?? 0)})',
                    const Color(0xFFDCFCE7),
                    const Color(0xFF15803D),
                  ),
                if (rec.returnDocNumber != null)
                  _docChip(
                    '${rec.returnDocNumber} (${rec.returnedQty} pcs)',
                    _kAmberSoft,
                    const Color(0xFFB45309),
                  ),
              ],
            ),
          ],

          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _kTealDark,
                  side: const BorderSide(color: _kTealBorder),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => ConsignmentReceiptSheet.show(context, rec),
                icon: const Icon(Icons.print_rounded, size: 15),
                label: const Text(
                  'Bukti Titip',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
              if (rec.photoUrl != null) ...[
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: WahanaColors.ink,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _openPhotoDialog(rec),
                  icon: const Icon(Icons.photo_camera_outlined, size: 15),
                  label: const Text(
                    'Foto',
                    style:
                        TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
              const Spacer(),
              if (rec.isOpen && _data.canCreate)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kTealPrimary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _openSettle(rec),
                  child: const Text(
                    'SO / Retur',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _openPhotoDialog(ConsignmentRecord rec) {
    if (rec.photoUrl == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Bukti Foto • ${rec.docNumber}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(18)),
              child: InteractiveViewer(
                child: Image.network(
                  rec.photoUrl!,
                  fit: BoxFit.contain,
                  loadingBuilder: (_, child, progress) => progress == null
                      ? child
                      : const SizedBox(
                          height: 240,
                          child: Center(
                            child: CircularProgressIndicator(
                                color: Colors.white),
                          ),
                        ),
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 180,
                    child: Center(
                      child: Text(
                        'Foto tidak dapat dimuat',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _docChip(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(7)),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.2, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

// =============================================================================
// 2. LAYAR BUAT KONSINYASI BARU (KHUSUS SALES — 2 STEP RINGKAS)
// =============================================================================
class ConsignmentCreateScreen extends StatefulWidget {
  const ConsignmentCreateScreen({super.key});

  @override
  State<ConsignmentCreateScreen> createState() =>
      _ConsignmentCreateScreenState();
}

class _ConsignmentCreateScreenState extends State<ConsignmentCreateScreen> {
  final TextEditingController _outletSearchCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  int _step = 0; // 0: Pilih Outlet & Expired | 1: Pilih Item Konsinyasi
  bool _loading = true;
  bool _submitting = false;
  int _processingStage = 0;
  Timer? _processingTimer;
  String? _error;

  ConsignmentCreateInitResponse? _init;
  ConsignmentOutletOption? _selectedOutlet;
  DateTime _expiredDate = DateTime.now().add(const Duration(days: 7));
  String _selectedTypeKey = 'ALL';
  final Map<int, int> _cartQty = {};
  String? _photoBase64;
  Uint8List? _photoBytes;
  bool _capturingPhoto = false;

  @override
  void initState() {
    super.initState();
    _loadInit();
  }

  @override
  void dispose() {
    _processingTimer?.cancel();
    _outletSearchCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInit({String query = ''}) async {
    final token = await SessionManager.getToken();
    if (!mounted || token == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.fetchConsignmentCreateInit(
        token: token,
        query: query,
      );
      if (!mounted) return;
      setState(() {
        _init = res;
        final parsedDef = DateTime.tryParse(res.defaultExpiredDate);
        if (parsedDef != null && _selectedOutlet == null) {
          _expiredDate = parsedDef;
        }
        _loading = false;
      });
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat data: $e';
      });
    }
  }

  String _isoDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _humanDate(DateTime d) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    return '${d.day} ${months[d.month]} ${d.year}';
  }

  Future<void> _pickExpiredDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiredDate.isBefore(today) ? today : _expiredDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 180)),
    );
    if (picked != null && mounted) {
      setState(() => _expiredDate = picked);
    }
  }

  int get _totalQty => _cartQty.values.fold(0, (a, b) => a + b);

  int get _totalEstimated {
    final prods = _init?.products ?? const [];
    int total = 0;
    for (final p in prods) {
      final q = _cartQty[p.id] ?? 0;
      if (q > 0) total += q * p.unitPrice;
    }
    return total;
  }

  Future<void> _captureProofPhoto() async {
    if (_capturingPhoto) return;
    setState(() => _capturingPhoto = true);
    final res = await CameraService.capturePhoto();
    if (!mounted) return;
    setState(() {
      _capturingPhoto = false;
      if (res.success && res.base64 != null && res.bytes != null) {
        _photoBase64 = res.base64;
        _photoBytes = res.bytes;
      }
    });
    if (!res.success && !res.cancelled && res.message.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (_submitting || _selectedOutlet == null || _totalQty <= 0) return;
    if (_photoBase64 == null || _photoBase64!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Ambil foto bukti penitipan dari kamera terlebih dahulu.'),
          backgroundColor: _kAmber,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Kunci SECARA SINKRON sebelum async agar tidak bisa double-klik!
    setState(() {
      _submitting = true;
      _processingStage = 0;
    });

    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      setState(() => _submitting = false);
      return;
    }

    _processingTimer?.cancel();
    _processingTimer = Timer.periodic(
      const Duration(milliseconds: 420),
      (t) {
        if (!mounted || !_submitting) {
          t.cancel();
          return;
        }
        if (_processingStage < 2) {
          setState(() => _processingStage++);
        }
      },
    );

    final Stopwatch minWatch = Stopwatch()..start();

    try {
      final items = _cartQty.entries
          .where((e) => e.value > 0)
          .map((e) => {'product_id': e.key, 'quantity': e.value})
          .toList();

      final res = await ApiClient.submitConsignment(
        token: token,
        customerId: _selectedOutlet!.id,
        expiredDate: _isoDate(_expiredDate),
        items: items,
        photoBase64: _photoBase64!,
        notes: _notesCtrl.text,
      );

      final int remainMs = 750 - minWatch.elapsedMilliseconds;
      if (remainMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: remainMs));
      }
      _processingTimer?.cancel();
      if (!mounted) return;
      Navigator.of(context).pop(res.consignment);
    } on ApiFailure catch (e) {
      _processingTimer?.cancel();
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      _processingTimer?.cancel();
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan: $e'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _init;
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        backgroundColor: WahanaColors.bg,
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 14, 8),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: _submitting
                              ? null
                              : () {
                                  if (_step == 1) {
                                    setState(() => _step = 0);
                                  } else {
                                    Navigator.of(context).pop();
                                  }
                                },
                          child: const NeuBox(
                            style: NeuStyle.raised,
                            radius: 12,
                            padding: EdgeInsets.all(9),
                            child: Icon(Icons.arrow_back_ios_new_rounded,
                                size: 16, color: WahanaColors.ink),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _step == 0
                                    ? 'Titip Konsinyasi • Pilih Outlet'
                                    : _selectedOutlet?.name ?? 'Pilih Item',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: WahanaColors.ink,
                                ),
                              ),
                              Text(
                                _step == 0
                                    ? 'Langkah 1 dari 2'
                                    : 'Exp ${_humanDate(_expiredDate)} • Langkah 2 dari 2',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _kTealPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (_loading)
                    const Expanded(
                      child: Center(
                          child:
                              CircularProgressIndicator(color: _kTealPrimary)),
                    )
                  else if (_error != null)
                    Expanded(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    color: WahanaColors.textSecondary)),
                            const SizedBox(height: 10),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: _kTealPrimary,
                                  foregroundColor: Colors.white),
                              onPressed: () => _loadInit(),
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (_step == 0)
                    Expanded(child: _buildStepOutlet(data!))
                  else
                    Expanded(child: _buildStepProducts(data!)),
                ],
              ),
            ),
            if (_submitting)
              _buildConsignmentProcessingOverlay(
                title: 'Menyimpan Konsinyasi',
                stages: const [
                  'Mengunggah foto bukti penitipan…',
                  'Memotong saldo stok gudang sales…',
                  'Menerbitkan dokumen konsinyasi (KN)…',
                ],
                stageIndex: _processingStage,
                accentColor: _kTealPrimary,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepOutlet(ConsignmentCreateInitResponse data) {
    return Column(
      children: [
        // Expired Date Picker Card
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
          child: GestureDetector(
            onTap: _pickExpiredDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                color: _kTealSoft.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _kTealBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_available_rounded,
                      size: 19, color: _kTealDark),
                  const SizedBox(width: 9),
                  const Text(
                    'Tanggal Expired Konsi',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _kTealDark),
                  ),
                  const Spacer(),
                  Text(
                    _humanDate(_expiredDate),
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _kTealDark),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.edit_calendar_rounded,
                      size: 15, color: _kTealDark),
                ],
              ),
            ),
          ),
        ),

        // Search Outlet
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    color: WahanaColors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFDDE3EE)),
                  ),
                  child: TextField(
                    controller: _outletSearchCtrl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (v) => _loadInit(query: v.trim()),
                    style: const TextStyle(fontSize: 12.2),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      hintText: 'Cari nama outlet / RS / Digipos...',
                      hintStyle: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              GestureDetector(
                onTap: () {
                  FocusScope.of(context).unfocus();
                  _loadInit(query: _outletSearchCtrl.text.trim());
                },
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: _kTealPrimary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const Text('Cari',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // List Outlet
        Expanded(
          child: data.outlets.isEmpty
              ? const Center(
                  child: Text('Outlet tidak ditemukan',
                      style: TextStyle(
                          fontSize: 12.5, color: WahanaColors.textSecondary)))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 18),
                  itemCount: data.outlets.length,
                  itemBuilder: (_, i) {
                    final o = data.outlets[i];
                    final blocked = o.hasOpenConsignment;
                    return GestureDetector(
                      onTap: blocked
                          ? () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      '${o.name} masih punya konsinyasi aktif (${o.openConsignmentNumber ?? '-'}).'),
                                  backgroundColor: _kAmber,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          : () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _selectedOutlet = o;
                                _step = 1;
                              });
                            },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: blocked
                              ? const Color(0xFFF8FAFC)
                              : WahanaColors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: blocked
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFFDDE3EE),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    o.name,
                                    style: TextStyle(
                                      fontSize: 13.2,
                                      fontWeight: FontWeight.w800,
                                      color: blocked
                                          ? WahanaColors.textSecondary
                                          : WahanaColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${o.code}${o.nomorRs != null ? ' • RS ${o.nomorRs}' : ''}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: WahanaColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (blocked)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _kAmberSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Aktif',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFB45309),
                                  ),
                                ),
                              )
                            else
                              const Icon(Icons.chevron_right_rounded,
                                  color: _kTealPrimary),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildStepProducts(ConsignmentCreateInitResponse data) {
    final filtered = data.products.where((p) {
      if (_selectedTypeKey != 'ALL' && p.typeKey != _selectedTypeKey) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        if (data.productTypes.length > 1)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                _typeChip('ALL', 'Semua'),
                for (final t in data.productTypes) _typeChip(t.key, t.label),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Tidak ada item konsinyasi yang tersedia di stok Anda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12.5, color: WahanaColors.textSecondary),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
                  itemCount: filtered.length + 1,
                  itemBuilder: (_, i) {
                    if (i == filtered.length) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 6),
                          // Kartu Foto Bukti Kamera (Wajib)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: WahanaColors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _photoBytes != null
                                    ? _kTealPrimary
                                    : const Color(0xFFFDE68A),
                                width: 1.2,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.photo_camera_rounded,
                                      size: 17,
                                      color: _photoBytes != null
                                          ? _kTealPrimary
                                          : _kAmber,
                                    ),
                                    const SizedBox(width: 7),
                                    const Expanded(
                                      child: Text(
                                        'Foto Bukti Penitipan (Wajib)',
                                        style: TextStyle(
                                          fontSize: 12.2,
                                          fontWeight: FontWeight.w800,
                                          color: WahanaColors.ink,
                                        ),
                                      ),
                                    ),
                                    if (_photoBytes != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: _kTealSoft,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                        child: const Text(
                                          'Siap',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: _kTealDark,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 9),
                                if (_photoBytes != null) ...[
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(11),
                                    child: Image.memory(
                                      _photoBytes!,
                                      height: 150,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _kTealDark,
                                      backgroundColor:
                                          _kTealSoft.withValues(alpha: 0.45),
                                      side:
                                          const BorderSide(color: _kTealBorder),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                    ),
                                    onPressed: _capturingPhoto
                                        ? null
                                        : _captureProofPhoto,
                                    icon: _capturingPhoto
                                        ? const SizedBox(
                                            width: 15,
                                            height: 15,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: _kTealDark,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.camera_alt_rounded,
                                            size: 17,
                                          ),
                                    label: Text(
                                      _photoBytes != null
                                          ? 'Ambil Foto Ulang'
                                          : 'Buka Kamera',
                                      style: const TextStyle(
                                        fontSize: 12.2,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _notesCtrl,
                            style: const TextStyle(fontSize: 12.2),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: WahanaColors.white,
                              hintText: 'Catatan penitipan (opsional)...',
                              hintStyle: const TextStyle(fontSize: 12),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: Color(0xFFDDE3EE)),
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    final p = filtered[i];
                    final qty = _cartQty[p.id] ?? 0;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: WahanaColors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: qty > 0
                              ? _kTealPrimary
                              : const Color(0xFFE2E8F0),
                          width: qty > 0 ? 1.4 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  style: const TextStyle(
                                    fontSize: 12.8,
                                    fontWeight: FontWeight.w700,
                                    color: WahanaColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Stok: ${p.stock} ${p.uom} • ${_fmtRp(p.unitPrice)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: WahanaColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _stepBtn(
                                Icons.remove_rounded,
                                qty > 0
                                    ? () => setState(() => _cartQty[p.id] = qty - 1)
                                    : null,
                              ),
                              GestureDetector(
                                onTap: () => _showQtyInputDialog(
                                  title: p.name,
                                  currentQty: qty,
                                  maxQty: p.stock,
                                  uom: p.uom,
                                  onChanged: (val) =>
                                      setState(() => _cartQty[p.id] = val),
                                ),
                                child: Container(
                                  constraints: const BoxConstraints(minWidth: 42),
                                  margin: const EdgeInsets.symmetric(horizontal: 4),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: qty > 0
                                        ? _kTealSoft
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: qty > 0
                                          ? _kTealPrimary.withValues(alpha: 0.45)
                                          : const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  child: Text(
                                    '$qty',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: qty > 0
                                          ? _kTealDark
                                          : WahanaColors.ink,
                                    ),
                                  ),
                                ),
                              ),
                              _stepBtn(
                                Icons.add_rounded,
                                qty < p.stock
                                    ? () => setState(() => _cartQty[p.id] = qty + 1)
                                    : null,
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),

        // Sticky Bottom Bar
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          decoration: const BoxDecoration(
            color: WahanaColors.white,
            border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_totalQty pcs dititipkan',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: WahanaColors.ink,
                      ),
                    ),
                    Text(
                      'Est. ${_fmtRp(_totalEstimated)}',
                      style: const TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                        color: _kTealPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kTealPrimary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: (_totalQty > 0 && !_submitting) ? _submit : null,
                child: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text(
                        'Simpan Konsinyasi',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _typeChip(String key, String label) {
    final active = _selectedTypeKey == key;
    return GestureDetector(
      onTap: () => setState(() => _selectedTypeKey = key),
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _kTealPrimary : WahanaColors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
              color: active ? _kTealPrimary : const Color(0xFFCBD5E1)),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.2,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : WahanaColors.ink,
          ),
        ),
      ),
    );
  }

  Future<void> _showQtyInputDialog({
    required String title,
    required int currentQty,
    required int maxQty,
    required String uom,
    String maxLabel = 'Maks',
    required ValueChanged<int> onChanged,
  }) =>
      _showConsignmentQtyDialog(
        context: context,
        title: title,
        currentQty: currentQty,
        maxQty: maxQty,
        uom: uom,
        maxLabel: maxLabel,
        onChanged: onChanged,
      );

  Widget _stepBtn(IconData icon, VoidCallback? onTap) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: enabled ? _kTealSoft : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 16,
          color: enabled ? _kTealDark : const Color(0xFFCBD5E1),
        ),
      ),
    );
  }
}

// =============================================================================
// 3. LAYAR PENYELESAIAN KONSINYASI (SO + AUTO-RETUR RK + PROGRAM EVENT)
// =============================================================================
class ConsignmentSettleScreen extends StatefulWidget {
  final int consignmentId;
  const ConsignmentSettleScreen({super.key, required this.consignmentId});

  @override
  State<ConsignmentSettleScreen> createState() =>
      _ConsignmentSettleScreenState();
}

class _ConsignmentSettleScreenState extends State<ConsignmentSettleScreen> {
  final TextEditingController _notesCtrl = TextEditingController();

  bool _loading = true;
  bool _confirmDialogOpen = false;
  bool _submitting = false;
  int _processingStage = 0;
  Timer? _processingTimer;
  String? _error;

  ConsignmentSettleInitResponse? _data;
  final Map<int, int> _soldQty = {};
  ConsignmentProgramOption? _selectedProgram;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _processingTimer?.cancel();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = await SessionManager.getToken();
    if (!mounted || token == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.fetchConsignmentSettleInit(
        token: token,
        consignmentId: widget.consignmentId,
      );
      if (!mounted) return;
      setState(() {
        _data = res;
        _soldQty.clear();
        for (final it in res.consignment.items) {
          _soldQty[it.productId] = 0;
        }
        _loading = false;
      });
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat detail: $e';
      });
    }
  }

  int _effectivePrice(ConsignmentItemLine it) {
    final progPrice = _selectedProgram?.itemPrices[it.productId];
    if (progPrice != null && progPrice > 0) return progPrice;
    return it.unitPrice;
  }

  int get _totalSoldQty {
    final items = _data?.consignment.items ?? const [];
    return items.fold(0, (s, it) => s + (_soldQty[it.productId] ?? 0));
  }

  int get _totalReturnQty {
    final items = _data?.consignment.items ?? const [];
    return items.fold(
      0,
      (s, it) => s + (it.qtyConsigned - (_soldQty[it.productId] ?? 0)),
    );
  }

  int get _totalSoAmount {
    final items = _data?.consignment.items ?? const [];
    int sum = 0;
    for (final it in items) {
      final q = _soldQty[it.productId] ?? 0;
      if (q > 0) sum += q * _effectivePrice(it);
    }
    return sum;
  }

  Future<void> _confirmAndSubmit() async {
    if (_submitting || _confirmDialogOpen || _data == null) return;
    _confirmDialogOpen = true;
    final sold = _totalSoldQty;
    final ret = _totalReturnQty;

    final String summaryMsg = sold > 0 && ret > 0
        ? 'Masuk SO: $sold pcs (${_fmtRp(_totalSoAmount)})\nOtomatis Retur (RK): $ret pcs ke gudang Anda.'
        : (sold > 0
            ? 'Semua item ($sold pcs • ${_fmtRp(_totalSoAmount)}) akan diterbitkan menjadi SO.'
            : 'Semua item ($ret pcs) akan diretur (RK) kembali ke gudang Anda.');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          sold > 0 ? 'Konfirmasi Penyelesaian' : 'Konfirmasi Retur Semua',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
        ),
        content: Text(summaryMsg, style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: sold > 0 ? _kTealPrimary : _kAmber,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Proses'),
          ),
        ],
      ),
    );
    _confirmDialogOpen = false;
    if (ok != true || !mounted) return;

    // Kunci SECARA SINKRON sebelum async agar tidak bisa double-klik!
    setState(() {
      _submitting = true;
      _processingStage = 0;
    });

    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      setState(() => _submitting = false);
      return;
    }

    _processingTimer?.cancel();
    _processingTimer = Timer.periodic(
      const Duration(milliseconds: 420),
      (t) {
        if (!mounted || !_submitting) {
          t.cancel();
          return;
        }
        if (_processingStage < 2) {
          setState(() => _processingStage++);
        }
      },
    );

    final Stopwatch minWatch = Stopwatch()..start();

    try {
      final soldItems = _data!.consignment.items
          .map((it) => {
                'product_id': it.productId,
                'qty_sold': _soldQty[it.productId] ?? 0,
              })
          .toList();

      final result = await ApiClient.settleConsignment(
        token: token,
        consignmentId: widget.consignmentId,
        soldItems: soldItems,
        programId: sold > 0 ? _selectedProgram?.id : null,
        notes: _notesCtrl.text,
      );

      final int remainMs = 750 - minWatch.elapsedMilliseconds;
      if (remainMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: remainMs));
      }
      _processingTimer?.cancel();
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ApiFailure catch (e) {
      _processingTimer?.cancel();
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      _processingTimer?.cancel();
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memproses: $e'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rec = _data?.consignment;
    final programs = _data?.programs ?? const <ConsignmentProgramOption>[];
    final sold = _totalSoldQty;
    final ret = _totalReturnQty;

    String btnLabel;
    if (sold > 0 && ret > 0) {
      btnLabel = 'SO & Retur Sisa';
    } else if (sold > 0) {
      btnLabel = 'Terbitkan SO';
    } else {
      btnLabel = 'Retur Semua (RK)';
    }

    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        backgroundColor: WahanaColors.bg,
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 14, 8),
                    child: Row(
                      children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const NeuBox(
                      style: NeuStyle.raised,
                      radius: 12,
                      padding: EdgeInsets.all(9),
                      child: Icon(Icons.arrow_back_ios_new_rounded,
                          size: 16, color: WahanaColors.ink),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rec?.customerName ?? 'Selesaikan Konsinyasi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: WahanaColors.ink,
                          ),
                        ),
                        if (rec != null)
                          Text(
                            '${rec.docNumber} • Exp ${rec.expiredDateLabel}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: rec.isExpired
                                  ? const Color(0xFFDC2626)
                                  : _kTealPrimary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (_loading)
              const Expanded(
                child: Center(
                    child: CircularProgressIndicator(color: _kTealPrimary)),
              )
            else if (_error != null || rec == null)
              Expanded(
                child: Center(
                  child: Text(_error ?? 'Data tidak tersedia',
                      style: const TextStyle(
                          fontSize: 12.5, color: WahanaColors.textSecondary)),
                ),
              )
            else ...[
              // Quick Action Pills: Laku Semua | Retur Semua
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            for (final it in rec.items) {
                              _soldQty[it.productId] = it.qtyConsigned;
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _kTealSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _kTealBorder),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Laku Semua',
                            style: TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w800,
                              color: _kTealDark,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            for (final it in rec.items) {
                              _soldQty[it.productId] = 0;
                            }
                            _selectedProgram = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _kAmberSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Retur Semua (0 Laku)',
                            style: TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Program Event Banner (jika ada program aktif & ada item laku)
              if (programs.isNotEmpty && sold > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  child: GestureDetector(
                    onTap: () => _openProgramPicker(programs),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: _selectedProgram != null
                            ? const Color(0xFFECFDF5)
                            : WahanaColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _selectedProgram != null
                              ? const Color(0xFF10B981)
                              : const Color(0xFFDDE3EE),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.local_offer_rounded,
                            size: 17,
                            color: _selectedProgram != null
                                ? const Color(0xFF047857)
                                : _kTealPrimary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedProgram != null
                                  ? 'Program: ${_selectedProgram!.name}'
                                  : 'Pilih Program Event (${programs.length} aktif)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _selectedProgram != null
                                    ? const Color(0xFF047857)
                                    : WahanaColors.ink,
                              ),
                            ),
                          ),
                          const Icon(Icons.keyboard_arrow_down_rounded,
                              size: 18, color: WahanaColors.textSecondary),
                        ],
                      ),
                    ),
                  ),
                ),

              // Daftar Item dengan Input Qty Laku + Preview Auto-Retur
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  itemCount: rec.items.length + 1,
                  itemBuilder: (_, i) {
                    if (i == rec.items.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: TextField(
                          controller: _notesCtrl,
                          style: const TextStyle(fontSize: 12.2),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: WahanaColors.white,
                            hintText: 'Catatan penyelesaian (opsional)...',
                            hintStyle: const TextStyle(fontSize: 12),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: Color(0xFFDDE3EE)),
                            ),
                          ),
                        ),
                      );
                    }

                    final it = rec.items[i];
                    final qSold = _soldQty[it.productId] ?? 0;
                    final qRet = it.qtyConsigned - qSold;
                    final price = _effectivePrice(it);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: WahanaColors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: qSold > 0
                              ? _kTealPrimary
                              : const Color(0xFFE2E8F0),
                        ),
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
                                      it.productName,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: WahanaColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Titip: ${it.qtyConsigned} ${it.uom} • ${_fmtRp(price)}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: WahanaColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _qtyBtn(
                                    Icons.remove_rounded,
                                    qSold > 0
                                        ? () => setState(
                                            () => _soldQty[it.productId] = qSold - 1)
                                        : null,
                                  ),
                                  GestureDetector(
                                    onTap: () => _showQtyInputDialog(
                                      title: it.productName,
                                      currentQty: qSold,
                                      maxQty: it.qtyConsigned,
                                      uom: it.uom,
                                      maxLabel: 'Semua',
                                      onChanged: (val) => setState(
                                          () => _soldQty[it.productId] = val),
                                    ),
                                    child: Container(
                                      constraints:
                                          const BoxConstraints(minWidth: 42),
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: qSold > 0
                                            ? _kTealSoft
                                            : const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: qSold > 0
                                              ? _kTealPrimary.withValues(
                                                  alpha: 0.45)
                                              : const Color(0xFFCBD5E1),
                                        ),
                                      ),
                                      child: Text(
                                        '$qSold',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: qSold > 0
                                              ? _kTealDark
                                              : WahanaColors.ink,
                                        ),
                                      ),
                                    ),
                                  ),
                                  _qtyBtn(
                                    Icons.add_rounded,
                                    qSold < it.qtyConsigned
                                        ? () => setState(
                                            () => _soldQty[it.productId] = qSold + 1)
                                        : null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: qSold > 0
                                      ? _kTealSoft
                                      : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Laku: $qSold',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: qSold > 0
                                        ? _kTealDark
                                        : WahanaColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: qRet > 0
                                      ? _kAmberSoft
                                      : const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  qRet > 0 ? 'Auto Retur: $qRet' : 'Habis Terjual',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: qRet > 0
                                        ? const Color(0xFFB45309)
                                        : const Color(0xFF15803D),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (qSold > 0)
                                Text(
                                  _fmtRp(qSold * price),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: _kTealDark,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Sticky Bottom Summary
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                decoration: const BoxDecoration(
                  color: WahanaColors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sold > 0
                                ? 'SO: $sold pcs • ${_fmtRp(_totalSoAmount)}'
                                : 'SO: 0 pcs',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: WahanaColors.ink,
                            ),
                          ),
                          Text(
                            'Auto Retur (RK): $ret pcs',
                            style: const TextStyle(
                              fontSize: 11.2,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: sold > 0 ? _kTealPrimary : _kAmber,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _submitting ? null : _confirmAndSubmit,
                      child: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              btnLabel,
                              style: const TextStyle(
                                  fontSize: 12.2, fontWeight: FontWeight.w800),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
            if (_submitting)
              _buildConsignmentProcessingOverlay(
                title: sold > 0
                    ? 'Memproses SO Konsinyasi'
                    : 'Memproses Retur Konsinyasi',
                stages: sold > 0
                    ? const [
                        'Memvalidasi item terjual & harga…',
                        'Menerbitkan dokumen SO → GD → AR…',
                        'Mengembalikan sisa retur (RK) ke gudang…',
                      ]
                    : const [
                        'Memvalidasi sisa item konsinyasi…',
                        'Menerbitkan dokumen retur (RK)…',
                        'Mengembalikan stok ke gudang sales…',
                      ],
                stageIndex: _processingStage,
                accentColor: sold > 0 ? _kTealPrimary : _kAmber,
              ),
          ],
        ),
      ),
    );
  }

  void _openProgramPicker(List<ConsignmentProgramOption> programs) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          decoration: const BoxDecoration(
            color: WahanaColors.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih Program Event',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: WahanaColors.ink),
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Harga Normal (Tanpa Program)',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                trailing: _selectedProgram == null
                    ? const Icon(Icons.check_circle_rounded,
                        color: _kTealPrimary)
                    : null,
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _selectedProgram = null);
                },
              ),
              for (final p in programs)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(p.name,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  subtitle: p.endDateLabel != null
                      ? Text('s/d ${p.endDateLabel}',
                          style: const TextStyle(fontSize: 11))
                      : null,
                  trailing: _selectedProgram?.id == p.id
                      ? const Icon(Icons.check_circle_rounded,
                          color: _kTealPrimary)
                      : null,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() => _selectedProgram = p);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showQtyInputDialog({
    required String title,
    required int currentQty,
    required int maxQty,
    required String uom,
    String maxLabel = 'Maks',
    required ValueChanged<int> onChanged,
  }) =>
      _showConsignmentQtyDialog(
        context: context,
        title: title,
        currentQty: currentQty,
        maxQty: maxQty,
        uom: uom,
        maxLabel: maxLabel,
        onChanged: onChanged,
      );

  Widget _qtyBtn(IconData icon, VoidCallback? onTap) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: enabled ? _kTealSoft : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 16,
          color: enabled ? _kTealDark : const Color(0xFFCBD5E1),
        ),
      ),
    );
  }
}

// =============================================================================
// 4. BOTTOM SHEET BUKTI TITIP KONSINYASI (KN) + CETAK THERMAL
// =============================================================================
class ConsignmentReceiptSheet extends StatefulWidget {
  final ConsignmentRecord record;
  const ConsignmentReceiptSheet({super.key, required this.record});

  static Future<void> show(BuildContext context, ConsignmentRecord record) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ConsignmentReceiptSheet(record: record),
    );
  }

  @override
  State<ConsignmentReceiptSheet> createState() =>
      _ConsignmentReceiptSheetState();
}

class _ConsignmentReceiptSheetState extends State<ConsignmentReceiptSheet> {
  final GlobalKey _receiptBoundaryKey = GlobalKey();
  SavedPrinterConfig _printer =
      const SavedPrinterConfig(name: '', macAddress: '');
  bool _printing = false;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _loadPrinter();
  }

  Future<void> _loadPrinter() async {
    final p = await SessionManager.getSavedPrinter();
    if (mounted) setState(() => _printer = p);
  }

  String _formatShareableText(ConsignmentRecord rec) {
    final buf = StringBuffer();
    buf.writeln('*BUKTI TITIP KONSINYASI*');
    buf.writeln('PT. WAHANA PUTRA YUDHA');
    buf.writeln('No. Dok : ${rec.docNumber}');
    buf.writeln('Tanggal : ${rec.consignmentDateLabel} ${rec.consignmentTime}');
    buf.writeln('Expired : ${rec.expiredDateLabel}');
    buf.writeln('Outlet  : ${rec.customerName} (${rec.customerCode})');
    buf.writeln('Sales   : ${rec.salesName} (${rec.salesCode})');
    buf.writeln('----------------------------');
    for (final it in rec.items) {
      buf.writeln('- ${it.productName} : ${it.qtyConsigned} ${it.uom}');
    }
    buf.writeln('----------------------------');
    buf.writeln('Total Titip : ${rec.totalQty} pcs');
    buf.writeln('Estimasi    : ${_fmtRp(rec.estimatedTotal)}');
    if (rec.notes != null && rec.notes!.trim().isNotEmpty) {
      buf.writeln('Catatan     : ${rec.notes!.trim()}');
    }
    buf.writeln('\n_Dikirim via Velo Force Mobile_');
    return buf.toString();
  }

  Future<void> _showShareModeSheet() async {
    if (_sharing || _printing) return;
    final mode = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          decoration: const BoxDecoration(
            color: WahanaColors.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Bagikan Bukti Titip Konsinyasi',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                tileColor: WahanaColors.white,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _kTealSoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.image_rounded, color: _kTealPrimary),
                ),
                title: const Text(
                  'Bagikan Gambar + Teks',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                subtitle: const Text(
                  'Kirim gambar struk bukti titip beserta ringkasan',
                  style: TextStyle(fontSize: 11.5),
                ),
                onTap: () => Navigator.of(ctx).pop('image'),
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                tileColor: WahanaColors.white,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.text_snippet_rounded,
                      color: Color(0xFF1D4ED8)),
                ),
                title: const Text(
                  'Bagikan Teks Saja',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                subtitle: const Text(
                  'Kirim ringkasan teks rapi ke WhatsApp / lainnya',
                  style: TextStyle(fontSize: 11.5),
                ),
                onTap: () => Navigator.of(ctx).pop('text'),
              ),
            ],
          ),
        ),
      ),
    );
    if (mode == null || !mounted) return;
    await _handleSharePressed(imageWithText: mode == 'image');
  }

  Future<void> _handleSharePressed({required bool imageWithText}) async {
    if (_sharing || _printing) return;
    setState(() => _sharing = true);
    HapticFeedback.selectionClick();

    try {
      final rec = widget.record;
      final formattedText = _formatShareableText(rec);
      Uint8List? pngBytes;

      if (imageWithText) {
        final boundary = _receiptBoundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
        if (boundary != null) {
          final ui.Image img = await boundary.toImage(pixelRatio: 2.8);
          final ByteData? byteData =
              await img.toByteData(format: ui.ImageByteFormat.png);
          if (byteData != null) {
            pngBytes = byteData.buffer.asUint8List();
          }
        }
      }

      final safeDoc = rec.docNumber.replaceAll(RegExp(r'[^A-Za-z0-9]'), '_');
      final launched = await ThermalPrinterService.shareReceipt(
        text: formattedText,
        subject: 'Bukti Titip ${rec.docNumber} - ${rec.customerName}',
        fileName: 'Konsinyasi_$safeDoc.png',
        pngBytes: pngBytes,
      );

      if (!mounted) return;
      setState(() => _sharing = false);
      if (!launched) {
        await Clipboard.setData(ClipboardData(text: formattedText));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Teks Bukti Titip disalin ke clipboard.'),
            backgroundColor: _kTealPrimary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _sharing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membagikan bukti titip: $e'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _printThermal() async {
    if (_printing) return;
    if (_printer.macAddress.trim().isEmpty) {
      final updated = await PrinterSettingsSheet.show(
        context,
        salesName: widget.record.salesName,
      );
      if (!mounted) return;
      final latest = updated ?? await SessionManager.getSavedPrinter();
      if (!mounted) return;
      setState(() => _printer = latest);
      if (_printer.macAddress.trim().isEmpty) return;
    }

    setState(() => _printing = true);
    final bytes = ThermalPrinterService.buildConsignmentReceiptBytes(
      widget.record,
      paperMm: _printer.paperWidthMm,
    );
    final res = await ThermalPrinterService.printRawEscPos(
      macAddress: _printer.macAddress,
      bytes: bytes,
    );
    if (!mounted) return;
    setState(() => _printing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.success ? 'Bukti Titip berhasil dicetak!' : res.message,
        ),
        backgroundColor: res.success ? _kTealPrimary : const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rec = widget.record;
    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        decoration: const BoxDecoration(
          color: WahanaColors.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Bukti Titip Konsinyasi',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: WahanaColors.ink,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: RepaintBoundary(
                  key: _receiptBoundaryKey,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: WahanaColors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Column(
                          children: [
                            const Text(
                              'PT. WAHANA PUTRA YUDHA',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: WahanaColors.ink,
                              ),
                            ),
                            Text(
                              rec.docNumber,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: _kTealPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 18),
                      _kv('Tanggal',
                          '${rec.consignmentDateLabel} ${rec.consignmentTime}'),
                      _kv('Expired', rec.expiredDateLabel),
                      _kv('Outlet', '${rec.customerName} (${rec.customerCode})'),
                      _kv('Sales', '${rec.salesName} (${rec.salesCode})'),
                      const Divider(height: 18),
                      for (final it in rec.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2.5),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  it.productName,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              Text(
                                '${it.qtyConsigned} ${it.uom}',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      const Divider(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Titip',
                              style: TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w800)),
                          Text('${rec.totalQty} pcs • ${_fmtRp(rec.estimatedTotal)}',
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: _kTealDark)),
                        ],
                      ),
                    ],
                  ),
                ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: WahanaColors.ink,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: (_printing || _sharing)
                      ? null
                      : () async {
                          final updated = await PrinterSettingsSheet.show(
                            context,
                            salesName: rec.salesName,
                          );
                          if (updated != null && mounted) {
                            setState(() => _printer = updated);
                          }
                        },
                  child: const Icon(Icons.settings_bluetooth_rounded, size: 18),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _kTealDark,
                    backgroundColor: _kTealSoft.withValues(alpha: 0.45),
                    side: const BorderSide(color: _kTealBorder),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: (_printing || _sharing) ? null : _showShareModeSheet,
                  icon: _sharing
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: _kTealPrimary),
                        )
                      : const Icon(Icons.share_rounded, size: 17),
                  label: const Text(
                    'Bagikan',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kTealPrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: (_printing || _sharing) ? null : _printThermal,
                    icon: _printing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.print_rounded, size: 18),
                    label: const Text(
                      'Cetak Thermal',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 68,
            child: Text(k,
                style: const TextStyle(
                    fontSize: 11.5, color: WahanaColors.textSecondary)),
          ),
          Expanded(
            child: Text(v,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink)),
          ),
        ],
      ),
    );
  }
}

Future<void> _showConsignmentQtyDialog({
  required BuildContext context,
  required String title,
  required int currentQty,
  required int maxQty,
  required String uom,
  String maxLabel = 'Maks',
  required ValueChanged<int> onChanged,
}) async {
  final ctrl = TextEditingController(
    text: currentQty > 0 ? '$currentQty' : '',
  );
  if (ctrl.text.isNotEmpty) {
    ctrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: ctrl.text.length,
    );
  }
  String? errorText;

  final result = await showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        void submit() {
          final raw = ctrl.text.trim();
          final parsed = raw.isEmpty ? 0 : int.tryParse(raw);
          if (parsed == null || parsed < 0) {
            setLocal(() => errorText = 'Masukkan angka yang valid');
            return;
          }
          if (parsed > maxQty) {
            setLocal(
              () => errorText = 'Maksimal $maxQty $uom',
            );
            return;
          }
          Navigator.of(ctx).pop(parsed);
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          titlePadding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
          contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
          actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Input Qty',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: WahanaColors.textSecondary,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) {
                  if (errorText != null) setLocal(() => errorText = null);
                },
                onSubmitted: (_) => submit(),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: WahanaColors.ink,
                ),
                decoration: InputDecoration(
                  hintText: '0',
                  suffixText: uom,
                  errorText: errorText,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(11),
                    borderSide: const BorderSide(
                      color: _kTealPrimary,
                      width: 1.6,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Tersedia: $maxQty $uom',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          ctrl.text = '0';
                          setLocal(() => errorText = null);
                        },
                        child: const Text(
                          '0',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: _kTealPrimary,
                        ),
                        onPressed: () {
                          ctrl.text = '$maxQty';
                          setLocal(() => errorText = null);
                        },
                        child: Text(
                          '$maxLabel ($maxQty)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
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
                backgroundColor: _kTealPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: submit,
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    ),
  );

  ctrl.dispose();
  if (result != null) {
    onChanged(result);
  }
}

Widget _buildConsignmentProcessingOverlay({
  required String title,
  required List<String> stages,
  required int stageIndex,
  required Color accentColor,
}) {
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
              child: SizedBox(
                height: 20.0,
                child: DotsLoadingView(color: accentColor),
              ),
            ),
            const SizedBox(height: 16.0),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16.0,
                fontWeight: FontWeight.w700,
                color: WahanaColors.ink,
              ),
            ),
            const SizedBox(height: 6.0),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                stages[stageIndex.clamp(0, stages.length - 1)],
                key: ValueKey<int>(stageIndex),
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
              children: List<Widget>.generate(stages.length, (idx) {
                final bool done = idx <= stageIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 4.0),
                  width: done ? 22.0 : 8.0,
                  height: 6.0,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3.0),
                    color: done ? accentColor : const Color(0xFFCDD4E4),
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
