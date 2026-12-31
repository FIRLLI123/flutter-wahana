import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/neu_box.dart';
import '../widgets/outlet_combined_receipt_sheet.dart';
import 'deposit_receipt_preview_screen.dart';
import 'login_screen.dart';

/// Layar Order Deposit Gabungan (LA & FINPAY):
/// - Sales cukup mengisi nominal LA dan/atau FINPAY di 1 layar yang bersih.
/// - Jika keduanya diisi, backend otomatis menerbitkan 2 dokumen terpisah (DLA & DFP)
///   + 2 AR terpisah dalam 1 kali simpan, lalu langsung tampil struk siap Print / Share.
class CreateDepositScreen extends StatefulWidget {
  final CustomerDetailInfo customer;
  final ActiveCheckinInfo checkin;

  const CreateDepositScreen({
    super.key,
    required this.customer,
    required this.checkin,
  });

  @override
  State<CreateDepositScreen> createState() => _CreateDepositScreenState();
}

class _CreateDepositScreenState extends State<CreateDepositScreen> {
  final TextEditingController _laCtrl = TextEditingController();
  final TextEditingController _finpayRegCtrl = TextEditingController();
  final TextEditingController _finpayStCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  String? _errorMsg;
  DepositInitData? _initData;

  int _laAmount = 0;
  int _finpayRegAmount = 0;
  int _finpayStAmount = 0;

  static const List<int> _quickAmounts = [100000, 250000, 500000, 1000000];

  @override
  void initState() {
    super.initState();
    _loadInit();
  }

  @override
  void dispose() {
    _laCtrl.dispose();
    _finpayRegCtrl.dispose();
    _finpayStCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInit() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });

    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _navigateToLogin();
      return;
    }

    try {
      final res = await ApiClient.fetchDepositInit(
        token: token,
        customerId: widget.customer.id,
      );
      if (!mounted) return;
      setState(() {
        _initData = res;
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
        _errorMsg = err.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMsg = 'Gagal memuat data deposit: $e';
      });
    }
  }

  void _navigateToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  static String _formatNumberDots(int val) {
    if (val <= 0) return '';
    final digits = val.toString();
    final sb = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) sb.write('.');
      sb.write(digits[i]);
    }
    return sb.toString();
  }

  static String _formatRupiah(int val) {
    final formatted = _formatNumberDots(val.abs());
    return 'Rp ${formatted.isEmpty ? '0' : formatted}';
  }

  static String _shortChipLabel(int val) {
    if (val >= 1000000) return '${val ~/ 1000000}jt';
    return '${val ~/ 1000}rb';
  }

  TextEditingController _ctrlFor(String fieldKey) {
    if (fieldKey == 'LA') return _laCtrl;
    if (fieldKey == 'FINPAY_REG') return _finpayRegCtrl;
    return _finpayStCtrl;
  }

  void _setFieldAmount({required String fieldKey, required int val}) {
    final safeVal = val < 0 ? 0 : val;
    final formatted = _formatNumberDots(safeVal);
    final ctrl = _ctrlFor(fieldKey);
    setState(() {
      if (fieldKey == 'LA') {
        _laAmount = safeVal;
      } else if (fieldKey == 'FINPAY_REG') {
        _finpayRegAmount = safeVal;
      } else {
        _finpayStAmount = safeVal;
      }
    });
    ctrl.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  void _onFieldChanged({required String fieldKey, required String raw}) {
    final digitsOnly = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final parsed = int.tryParse(digitsOnly) ?? 0;
    final formatted = _formatNumberDots(parsed);
    final ctrl = _ctrlFor(fieldKey);
    setState(() {
      if (fieldKey == 'LA') {
        _laAmount = parsed;
      } else if (fieldKey == 'FINPAY_REG') {
        _finpayRegAmount = parsed;
      } else {
        _finpayStAmount = parsed;
      }
    });
    if (raw != formatted) {
      ctrl.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  void _showToast(String msg, {bool isError = true}) {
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
          backgroundColor: isError ? WahanaColors.cardDark : WahanaColors.success,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(24.0, 0.0, 24.0, 16.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.0),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  List<String> get _activeLabels {
    final list = <String>[];
    if (_laAmount > 0) list.add('LA');
    if (_finpayRegAmount > 0) list.add('Finpay REG');
    if (_finpayStAmount > 0) list.add('Finpay ST');
    return list;
  }

  int get _docCount => _activeLabels.length;
  int get _totalAmount => _laAmount + _finpayRegAmount + _finpayStAmount;
  bool get _isCutoffClosed => _initData != null && !_initData!.cutoff.isOpen;
  bool _submitLock = false;

  Future<void> _submit() async {
    if (_submitting || _submitLock) return;
    if (_isCutoffClosed) {
      _showToast(_initData!.cutoff.reason ?? 'Jam order cluster sudah ditutup.');
      return;
    }
    if (_laAmount <= 0 && _finpayRegAmount <= 0 && _finpayStAmount <= 0) {
      _showToast('Isi minimal satu nominal Deposit (LA, Finpay REG, atau Finpay ST).');
      return;
    }
    if (_laAmount > 0 && _laAmount < 1000) {
      _showToast('Nominal Deposit LA minimal Rp 1.000.');
      return;
    }
    if (_finpayRegAmount > 0 && _finpayRegAmount < 1000) {
      _showToast('Nominal Deposit Finpay REG minimal Rp 1.000.');
      return;
    }
    if (_finpayStAmount > 0 && _finpayStAmount < 1000) {
      _showToast('Nominal Deposit Finpay ST minimal Rp 1.000.');
      return;
    }

    _submitLock = true;
    HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);

    final sw = Stopwatch()..start();
    final token = await SessionManager.getToken();
    if (!mounted) {
      _submitLock = false;
      return;
    }
    if (token == null) {
      _submitLock = false;
      setState(() => _submitting = false);
      _navigateToLogin();
      return;
    }

    try {
      final result = await ApiClient.submitDeposit(
        token: token,
        customerId: widget.customer.id,
        laAmount: _laAmount,
        finpayRegAmount: _finpayRegAmount,
        finpayStAmount: _finpayStAmount,
        checkinId: widget.checkin.id,
        notes: _notesCtrl.text.trim(),
      );
      // Beri jeda loading minimal 850ms agar transisi terasa smooth seperti SO Fisik
      final remainingMs = 850 - sw.elapsedMilliseconds;
      if (remainingMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: remainingMs));
      }
      if (!mounted) return;
      setState(() => _submitting = false);

      if (result.createdDeposits.length > 1 && result.combinedReceipt != null) {
        _showToast(
          '${result.createdDeposits.length} Dokumen Deposit berhasil diterbitkan!',
          isError: false,
        );
        await OutletCombinedReceiptSheet.show(
          context,
          receipt: result.combinedReceipt!,
        );
        if (mounted) Navigator.of(context).pop(true);
      } else {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<bool>(
            builder: (_) => DepositReceiptPreviewScreen(receipt: result),
          ),
        );
      }
    } on ApiFailure catch (err) {
      if (!mounted) return;
      _submitLock = false;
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
      _submitLock = false;
      setState(() => _submitting = false);
      _showToast('Gagal menyimpan deposit: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cust = widget.customer;
    final activeLabels = _activeLabels;
    final String buttonLabel = _submitting
        ? 'Menyimpan...'
        : (activeLabels.length > 1
              ? 'Simpan ${activeLabels.length} Deposit (${activeLabels.join(' + ')})'
              : (activeLabels.length == 1
                    ? 'Simpan Deposit ${activeLabels.first}'
                    : 'Simpan Deposit'));

    return PopScope(
      canPop: !_submitting,
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: WahanaColors.bg,
        appBar: AppBar(
          backgroundColor: WahanaColors.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 19,
              color: WahanaColors.ink,
            ),
          ),
          title: const Text(
            'Order Deposit',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: WahanaColors.ink,
            ),
          ),
        ),
        body: _loading
            ? const Center(child: DotsLoadingView(color: WahanaColors.maroon))
            : _errorMsg != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _errorMsg!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadInit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: WahanaColors.maroon,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          children: [
                            // 1. Kartu Info Outlet Ringkas
                            NeuBox(
                              style: NeuStyle.raised,
                              radius: 18,
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFDE7ED),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.storefront_rounded,
                                      color: WahanaColors.maroon,
                                      size: 21,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cust.name,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: WahanaColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${cust.code} • RS: ${cust.nomorRs} • Digipos: ${cust.digiposId}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: WahanaColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            if (_isCutoffClosed) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFFECACA),
                                  ),
                                ),
                                child: Text(
                                  _initData!.cutoff.reason ??
                                      'Jam order cluster telah ditutup.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF991B1B),
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 12),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                'Isi salah satu atau beberapa. Masing-masing otomatis terbit dokumen terpisah (DLA / DFPREG / DFPST).',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: WahanaColors.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),

                            // 2. Kartu Input Deposit LA (Biru)
                            _buildDepositInputCard(
                              fieldKey: 'LA',
                              title: 'Deposit LA',
                              subtitle: 'Saldo LinkAja / RS (DLA)',
                              accent: const Color(0xFF0284C7),
                              softBg: const Color(0xFFF0F9FF),
                              softBorder: const Color(0xFFBAE6FD),
                              controller: _laCtrl,
                              currentAmount: _laAmount,
                            ),

                            const SizedBox(height: 12),

                            // 3. Kartu Input Deposit Finpay REG (Ungu)
                            _buildDepositInputCard(
                              fieldKey: 'FINPAY_REG',
                              title: 'Deposit Finpay REG',
                              subtitle: 'Saldo Finpay Reguler (DFPREG)',
                              accent: const Color(0xFF7C3AED),
                              softBg: const Color(0xFFF5F3FF),
                              softBorder: const Color(0xFFDDD6FE),
                              controller: _finpayRegCtrl,
                              currentAmount: _finpayRegAmount,
                            ),

                            const SizedBox(height: 12),

                            // 4. Kartu Input Deposit Finpay ST (Fuchsia)
                            _buildDepositInputCard(
                              fieldKey: 'FINPAY_ST',
                              title: 'Deposit Finpay ST',
                              subtitle: 'Saldo Finpay ST (DFPST)',
                              accent: const Color(0xFFC026D3),
                              softBg: const Color(0xFFFDF4FF),
                              softBorder: const Color(0xFFF5D0FE),
                              controller: _finpayStCtrl,
                              currentAmount: _finpayStAmount,
                            ),

                            const SizedBox(height: 12),

                            // 4. Catatan (Opsional)
                            NeuBox(
                              style: NeuStyle.raised,
                              radius: 16,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: TextField(
                                controller: _notesCtrl,
                                enabled: !_submitting,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: WahanaColors.ink,
                                ),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  hintText: 'Catatan tambahan (opsional)...',
                                  hintStyle: TextStyle(
                                    fontSize: 12.5,
                                    color: WahanaColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Sticky Footer Ringkasan + Tombol Simpan
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        decoration: const BoxDecoration(
                          color: WahanaColors.white,
                          border: Border(
                            top: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: SafeArea(
                          top: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _docCount > 0
                                        ? '$_docCount Dokumen (${activeLabels.join(' + ')})'
                                        : 'Belum ada nominal diisi',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: WahanaColors.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    _formatRupiah(_totalAmount),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: WahanaColors.maroon,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  onPressed:
                                      (_submitting ||
                                          _isCutoffClosed ||
                                          _totalAmount < 1000)
                                      ? null
                                      : _submit,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: WahanaColors.maroon,
                                    foregroundColor: Colors.white,
                                    disabledBackgroundColor: const Color(
                                      0xFFCBD5E1,
                                    ),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: _submitting
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          buttonLabel,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          if (_submitting) _buildSubmittingOverlay(),
        ],
      ),
    );
  }

  Widget _buildSubmittingOverlay() {
    final labels = _activeLabels;
    final String label = labels.length > 1
        ? 'Menerbitkan ${labels.length} Dokumen Deposit (${labels.join(' & ')})...'
        : (labels.isNotEmpty
              ? 'Menerbitkan Dokumen Deposit ${labels.first}...'
              : 'Menerbitkan Dokumen Deposit...');

    return Positioned.fill(
      child: AbsorbPointer(
        absorbing: true,
        child: Container(
          color: const Color(0x99111827),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDE7ED),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: WahanaColors.maroon,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const DotsLoadingView(color: WahanaColors.maroon),
                  const SizedBox(height: 14),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Mohon tunggu sebentar, jangan tutup halaman.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDepositInputCard({
    required String fieldKey,
    required String title,
    required String subtitle,
    required Color accent,
    required Color softBg,
    required Color softBorder,
    required TextEditingController controller,
    required int currentAmount,
  }) {
    final bool active = currentAmount > 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: active ? softBg : WahanaColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: active ? accent : const Color(0xFFE2E8F0),
          width: active ? 1.6 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: active ? accent : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  active ? 'Terisi' : 'Kosong',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: active ? softBorder : const Color(0xFFCBD5E1)),
            ),
            child: Row(
              children: [
                Text(
                  'Rp',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: controller,
                    enabled: !_submitting && !_isCutoffClosed,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (v) => _onFieldChanged(fieldKey: fieldKey, raw: v),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: WahanaColors.ink,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: '0',
                      hintStyle: TextStyle(
                        fontSize: 17,
                        color: Color(0xFFCBD5E1),
                      ),
                    ),
                  ),
                ),
                if (active)
                  IconButton(
                    onPressed: _submitting
                        ? null
                        : () => _setFieldAmount(fieldKey: fieldKey, val: 0),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Color(0xFF94A3B8),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (int i = 0; i < _quickAmounts.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: GestureDetector(
                    onTap: (_submitting || _isCutoffClosed)
                        ? null
                        : () => _setFieldAmount(
                              fieldKey: fieldKey,
                              val: currentAmount + _quickAmounts[i],
                            ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: softBorder),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '+${_shortChipLabel(_quickAmounts[i])}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
