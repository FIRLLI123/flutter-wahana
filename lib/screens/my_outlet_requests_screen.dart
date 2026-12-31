import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/neu_box.dart';
import '../widgets/skeleton_view.dart';
import '../widgets/slime_refresh_view.dart';
import 'create_outlet_request_screen.dart';
import 'login_screen.dart';

/// Halaman Status Pengajuan Outlet Baru milik SALES yang login.
class MyOutletRequestsScreen extends StatefulWidget {
  const MyOutletRequestsScreen({super.key});

  @override
  State<MyOutletRequestsScreen> createState() => _MyOutletRequestsScreenState();
}

class _MyOutletRequestsScreenState extends State<MyOutletRequestsScreen> {
  final ScrollController _scrollController = ScrollController();

  MyOutletRequestsData? _data;
  bool _loading = true;
  String? _errorMsg;
  String _statusFilter = 'ALL'; // ALL | PENDING | APPROVED | REJECTED

  @override
  void initState() {
    super.initState();
    _loadData(initial: true);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<bool> _loadData({bool initial = false}) async {
    if (initial) {
      setState(() {
        _loading = true;
        _errorMsg = null;
      });
    }

    final token = await SessionManager.getToken();
    if (!mounted) return false;
    if (token == null) {
      _goLogin();
      return false;
    }

    try {
      final res = await ApiClient.fetchMyOutletRequests(token: token);
      if (!mounted) return false;
      setState(() {
        _data = res;
        _loading = false;
        _errorMsg = null;
      });
      return true;
    } on ApiFailure catch (err) {
      if (!mounted) return false;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (mounted) _goLogin();
        return false;
      }
      setState(() {
        _loading = false;
        _errorMsg = err.message;
      });
      return false;
    } catch (_) {
      if (!mounted) return false;
      setState(() {
        _loading = false;
        _errorMsg = 'Gagal memuat status pengajuan outlet.';
      });
      return false;
    }
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const CreateOutletRequestScreen(),
      ),
    );
    if (created == true && mounted) {
      await _loadData(initial: false);
    }
  }

  void _goLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  List<OutletRequestRecord> get _filteredList {
    final list = _data?.requests ?? const <OutletRequestRecord>[];
    if (_statusFilter == 'ALL') return list;
    return list.where((e) => e.status == _statusFilter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(14.0, 12.0, 14.0, 8.0),
              child: Row(
                children: [
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 14.0,
                    width: 42.0,
                    height: 42.0,
                    margin: EdgeInsets.zero,
                    interactive: true,
                    alignment: Alignment.center,
                    onTap: () => Navigator.of(context).pop(),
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
                          'Pengajuan Outlet Saya',
                          style: TextStyle(
                            fontSize: 17.0,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          'Pantau status persetujuan outlet baru Anda',
                          style: TextStyle(
                            fontSize: 11.2,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 13.0,
                    margin: EdgeInsets.zero,
                    interactive: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11.0,
                      vertical: 8.5,
                    ),
                    onTap: _openCreateForm,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_business_rounded,
                          size: 16.0,
                          color: WahanaColors.maroon,
                        ),
                        SizedBox(width: 4.0),
                        Text(
                          'Baru',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.maroon,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Filter Status Chips
            if (!_loading && data != null)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(14.0, 2.0, 14.0, 10.0),
                child: Row(
                  children: [
                    _chip('Semua (${data.requests.length})', 'ALL'),
                    const SizedBox(width: 7.0),
                    _chip('Pending (${data.pendingCount})', 'PENDING'),
                    const SizedBox(width: 7.0),
                    _chip('Disetujui (${data.approvedCount})', 'APPROVED'),
                    const SizedBox(width: 7.0),
                    _chip('Ditolak (${data.rejectedCount})', 'REJECTED'),
                  ],
                ),
              ),

            // List Pengajuan
            Expanded(
              child: SlimeRefreshView(
                enabled: !_loading,
                scrollController: _scrollController,
                onRefresh: () => _loadData(initial: false),
                padding: const EdgeInsets.fromLTRB(12.0, 2.0, 12.0, 20.0),
                child: _loading
                    ? const SkeletonView()
                    : (_errorMsg != null && data == null)
                        ? _buildError(_errorMsg!)
                        : _filteredList.isEmpty
                            ? _buildEmpty()
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children:
                                    _filteredList.map(_buildCard).toList(),
                              ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, String key) {
    final active = _statusFilter == key;
    return GestureDetector(
      onTap: () => setState(() => _statusFilter = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.5),
        decoration: BoxDecoration(
          color: active ? WahanaColors.maroon : WahanaColors.card,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(
            color: active ? WahanaColors.maroon : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? WahanaColors.white : WahanaColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildCard(OutletRequestRecord r) {
    Color badgeBg = const Color(0xFFFEF3C7);
    Color badgeFg = const Color(0xFFB45309);
    String badgeText = 'PENDING';
    if (r.status == 'APPROVED') {
      badgeBg = const Color(0xFFDCFCE7);
      badgeFg = const Color(0xFF15803D);
      badgeText = 'DISETUJUI';
    } else if (r.status == 'REJECTED') {
      badgeBg = const Color(0xFFFFE4E6);
      badgeFg = const Color(0xFFBE123C);
      badgeText = 'DITOLAK';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 16.0,
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(13.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.requestCode,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: WahanaColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2.0),
                      Text(
                        r.name,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: WahanaColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.5,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w800,
                      color: badgeFg,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6.0),
            Text(
              'PIC: ${r.customerPic} • ${r.phone}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: WahanaColors.textPrimary,
              ),
            ),
            const SizedBox(height: 3.0),
            Text(
              'Kec. ${r.kecamatanName}, ${r.kotaName}, ${r.provinsiName}',
              style: const TextStyle(
                fontSize: 11.0,
                color: WahanaColors.textSecondary,
              ),
            ),
            Text(
              r.address,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.0,
                color: WahanaColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6.0),
            Wrap(
              spacing: 5.0,
              runSpacing: 4.0,
              children: [
                if (r.isDigipos)
                  _tag(
                    'DigiPOS: ${r.digiposId}',
                    const Color(0xFFFFE4E6),
                    const Color(0xFFBE123C),
                  )
                else
                  _tag(
                    'Non-DigiPOS',
                    const Color(0xFFF1F5F9),
                    const Color(0xFF64748B),
                  ),
                if (r.nomorRs.isNotEmpty)
                  _tag(
                    'RS: ${r.nomorRs}',
                    const Color(0xFFFEF3C7),
                    const Color(0xFFB45309),
                  ),
                if (r.hariPjp.isNotEmpty)
                  _tag(
                    'Usulan PJP: ${r.hariPjp}',
                    const Color(0xFFE0E7FF),
                    const Color(0xFF3730A3),
                  ),
                _tag(
                  'Diajukan: ${r.createdAtLabel}',
                  const Color(0xFFF8FAFC),
                  const Color(0xFF64748B),
                ),
              ],
            ),
            if (r.status == 'APPROVED') ...[
              const SizedBox(height: 8.0),
              Container(
                padding: const EdgeInsets.all(9.0),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10.0),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Text(
                  'Disetujui oleh ${r.reviewedByName.isNotEmpty ? r.reviewedByName : 'Admin'} • Kode Resmi: ${r.approvedCustomerCode.isNotEmpty ? r.approvedCustomerCode : '-'}${r.approvedHariPjp.isNotEmpty ? ' • PJP: ${r.approvedHariPjp}' : ''}',
                  style: const TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF065F46),
                  ),
                ),
              ),
            ],
            if (r.status == 'REJECTED' && r.rejectionReason.isNotEmpty) ...[
              const SizedBox(height: 8.0),
              Container(
                padding: const EdgeInsets.all(9.0),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(10.0),
                  border: Border.all(color: const Color(0xFFFECDD3)),
                ),
                child: Text(
                  'Alasan ditolak: ${r.rejectionReason}',
                  style: const TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF9F1239),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tag(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6.0),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.0,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42.0, horizontal: 14.0),
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 20.0,
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Icon(
              Icons.add_business_outlined,
              size: 42.0,
              color: WahanaColors.textSecondary,
            ),
            const SizedBox(height: 12.0),
            const Text(
              'Belum Ada Pengajuan Outlet',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: WahanaColors.ink,
              ),
            ),
            const SizedBox(height: 6.0),
            const Text(
              'Tekan tombol "+ Baru" di kanan atas untuk mengajukan outlet baru.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.0,
                color: WahanaColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14.0),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: WahanaColors.maroon,
                foregroundColor: WahanaColors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.0),
                ),
              ),
              onPressed: _openCreateForm,
              icon: const Icon(Icons.add_rounded, size: 17.0),
              label: const Text(
                'Ajukan Outlet Baru',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(String msg) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42.0, horizontal: 14.0),
      child: NeuBox(
        style: NeuStyle.raised,
        radius: 20.0,
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 38.0, color: WahanaColors.textSecondary),
            const SizedBox(height: 10.0),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: WahanaColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12.0),
            TextButton(
              onPressed: () => _loadData(initial: true),
              child: const Text(
                'Coba Lagi',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.maroon,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
