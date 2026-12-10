import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/neu_box.dart';
import 'deposit_receipt_preview_screen.dart';
import 'login_screen.dart';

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
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  String? _errorMsg;
  DepositInitData? _initData;

  String? _selectedDepositType; // 'LA' | 'FINPAY' (WAJIB dipilih dulu)
  int _amountValue = 0;

  @override
  void initState() {
    super.initState();
    _loadInit();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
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

  void _setAmountValue(int val) {
    final safeVal = val < 0 ? 0 : val;
    final formatted = _formatNumberDots(safeVal);
    setState(() {
      _amountValue = safeVal;
    });
    _amountCtrl.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  void _onAmountChanged(String raw) {
    final digitsOnly = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final parsed = int.tryParse(digitsOnly) ?? 0;
    final formatted = _formatNumberDots(parsed);
    setState(() {
      _amountValue = parsed;
    });
    if (raw != formatted) {
      _amountCtrl.value = TextEditingValue(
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
          duration: const Duration(milliseconds: 2400),
        ),
      );
  }

  Future<void> _handleSubmit() async {
    final init = _initData;
    if (init == null || _submitting) return;

    if (!init.cutoff.isOpen) {
      _showToast('Jam order ditutup: ${init.cutoff.reason}');
      return;
    }

    if (_selectedDepositType == null) {
      _showToast('Pilih tipe Deposit (LA atau FINPAY) terlebih dahulu!');
      return;
    }

    if (_amountValue < 1000) {
      _showToast('Masukkan nominal deposit minimal Rp 1.000.');
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final bool isFinpay = _selectedDepositType == 'FINPAY';
        final Color accent =
            isFinpay ? const Color(0xFF7C3AED) : const Color(0xFF0284C7);
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.0),
          ),
          title: Text(
            'Konfirmasi Order Deposit $_selectedDepositType',
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: WahanaColors.ink,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Outlet: ${init.customerName} (${init.customerCode})',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: WahanaColors.ink,
                ),
              ),
              if (init.nomorRs != null && init.nomorRs!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3.0),
                  child: Text(
                    'Nomor RS: ${init.nomorRs}',
                    style: const TextStyle(
                      fontSize: 12.0,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ),
              if (init.digiposId != null && init.digiposId!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3.0),
                  child: Text(
                    'ID Digipos: ${init.digiposId}',
                    style: const TextStyle(
                      fontSize: 12.0,
                      color: WahanaColors.textSecondary,
                    ),
                  ),
                ),
              const SizedBox(height: 12.0),
              Container(
                padding: const EdgeInsets.all(12.0),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12.0),
                ),
                child: Column(
                  children: [
                    Text(
                      'Nilai Deposit $_selectedDepositType',
                      style: const TextStyle(
                        fontSize: 11.0,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4.0),
                    Text(
                      _formatRupiah(_amountValue),
                      style: TextStyle(
                        fontSize: 18.0,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ],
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
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.0),
                ),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Ya, Proses Deposit'),
            ),
          ],
        );
      },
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
      final res = await ApiClient.submitDeposit(
        token: token,
        customerId: widget.customer.id,
        depositType: _selectedDepositType!,
        amount: _amountValue,
        checkinId: widget.checkin.id,
        notes: _notesCtrl.text.trim(),
      );

      if (!mounted) return;
      setState(() => _submitting = false);

      await Navigator.of(context).pushReplacement<bool, bool>(
        MaterialPageRoute<bool>(
          builder: (_) => DepositReceiptPreviewScreen(receipt: res),
        ),
      );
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
      _showToast('Gagal menyimpan deposit: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final init = _initData;
    final bool isOpen = init?.cutoff.isOpen ?? true;
    final bool hasType = _selectedDepositType != null;
    final bool isFinpay = _selectedDepositType == 'FINPAY';
    final Color activeAccent = hasType
        ? (isFinpay ? const Color(0xFF7C3AED) : const Color(0xFF0284C7))
        : WahanaColors.maroon;

    final bool canSubmit =
        !_loading && !_submitting && isOpen && hasType && _amountValue >= 1000;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar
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
                    onTap: () => Navigator.of(context).pop(false),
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
                        const Text(
                          'Order Deposit',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          widget.customer.name,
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

            // Body
            Expanded(
              child: _loading
                  ? const Center(
                      child: DotsLoadingView(color: WahanaColors.maroon),
                    )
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
                                    fontSize: 13.0,
                                    color: WahanaColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 12.0),
                                ElevatedButton(
                                  onPressed: _loadInit,
                                  child: const Text('Coba Lagi'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          padding:
                              const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 24.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Banner Cutoff jika tutup
                              if (!isOpen) ...[
                                Container(
                                  padding: const EdgeInsets.all(14.0),
                                  margin: const EdgeInsets.only(bottom: 14.0),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFF1F2),
                                    borderRadius: BorderRadius.circular(16.0),
                                    border: Border.all(
                                      color: const Color(0xFFFECDD3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.lock_clock_rounded,
                                        color: WahanaColors.maroon,
                                      ),
                                      const SizedBox(width: 10.0),
                                      Expanded(
                                        child: Text(
                                          'Jam Close Order Aktif: ${init!.cutoff.reason}',
                                          style: const TextStyle(
                                            fontSize: 12.0,
                                            fontWeight: FontWeight.w600,
                                            color: WahanaColors.maroon,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              // 1. Kartu Info Outlet / RS / Digipos
                              NeuBox(
                                style: NeuStyle.raised,
                                radius: 18.0,
                                padding: const EdgeInsets.all(15.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 38.0,
                                          height: 38.0,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFE0F2FE),
                                            borderRadius:
                                                BorderRadius.circular(12.0),
                                          ),
                                          child: const Icon(
                                            Icons.storefront_rounded,
                                            color: Color(0xFF0284C7),
                                            size: 20.0,
                                          ),
                                        ),
                                        const SizedBox(width: 10.0),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                init!.customerName,
                                                style: const TextStyle(
                                                  fontSize: 14.0,
                                                  fontWeight: FontWeight.w700,
                                                  color: WahanaColors.ink,
                                                ),
                                              ),
                                              Text(
                                                'Kode: ${init.customerCode}',
                                                style: const TextStyle(
                                                  fontSize: 11.0,
                                                  color: WahanaColors
                                                      .textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10.0),
                                    Wrap(
                                      spacing: 8.0,
                                      runSpacing: 6.0,
                                      children: [
                                        _chipBadge(
                                          'No. RS: ${init.nomorRs ?? '-'}',
                                          const Color(0xFF0369A1),
                                        ),
                                        _chipBadge(
                                          'Digipos: ${init.digiposId ?? '-'}',
                                          const Color(0xFF6D28D9),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 18.0),

                              // 2. Step 1: Pilih Tipe Deposit (WAJIB)
                              const Text(
                                '1. Pilih Tipe Deposit (Wajib)',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: WahanaColors.ink,
                                ),
                              ),
                              const SizedBox(height: 8.0),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildTypeCard(
                                      typeKey: 'LA',
                                      title: 'Deposit LA',
                                      subtitle: 'LinkAja • DLA',
                                      icon: Icons.account_balance_wallet_rounded,
                                      accent: const Color(0xFF0284C7),
                                    ),
                                  ),
                                  const SizedBox(width: 12.0),
                                  Expanded(
                                    child: _buildTypeCard(
                                      typeKey: 'FINPAY',
                                      title: 'Deposit FINPAY',
                                      subtitle: 'Finpay • DFP',
                                      icon: Icons.payments_rounded,
                                      accent: const Color(0xFF7C3AED),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 20.0),

                              // 3. Step 2: Input Nominal Rupiah (Aktif setelah pilih LA/FINPAY)
                              AnimatedOpacity(
                                duration: const Duration(milliseconds: 220),
                                opacity: hasType ? 1.0 : 0.45,
                                child: IgnorePointer(
                                  ignoring: !hasType || !isOpen,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            '2. Masukkan Nominal Deposit',
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: WahanaColors.ink,
                                            ),
                                          ),
                                          if (_amountValue > 0)
                                            GestureDetector(
                                              onTap: () => _setAmountValue(0),
                                              child: const Text(
                                                'Reset',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: WahanaColors.maroon,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 8.0),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14.0,
                                          vertical: 6.0,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(16.0),
                                          border: Border.all(
                                            color: hasType
                                                ? activeAccent.withOpacity(0.5)
                                                : const Color(0xFFCBD5E1),
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Text(
                                              'Rp',
                                              style: TextStyle(
                                                fontSize: 20.0,
                                                fontWeight: FontWeight.w800,
                                                color: activeAccent,
                                              ),
                                            ),
                                            const SizedBox(width: 10.0),
                                            Expanded(
                                              child: TextField(
                                                controller: _amountCtrl,
                                                keyboardType:
                                                    TextInputType.number,
                                                inputFormatters: [
                                                  FilteringTextInputFormatter
                                                      .digitsOnly,
                                                ],
                                                onChanged: _onAmountChanged,
                                                style: const TextStyle(
                                                  fontSize: 22.0,
                                                  fontWeight: FontWeight.w800,
                                                  color: WahanaColors.ink,
                                                ),
                                                decoration: const InputDecoration(
                                                  hintText: '0',
                                                  border: InputBorder.none,
                                                  hintStyle: TextStyle(
                                                    color: Color(0xFFCBD5E1),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 10.0),

                                      // Quick Nominal Chips
                                      Wrap(
                                        spacing: 8.0,
                                        runSpacing: 8.0,
                                        children: [
                                          _quickAmountChip(
                                            '+100 rb',
                                            100000,
                                            activeAccent,
                                          ),
                                          _quickAmountChip(
                                            '+250 rb',
                                            250000,
                                            activeAccent,
                                          ),
                                          _quickAmountChip(
                                            '+500 rb',
                                            500000,
                                            activeAccent,
                                          ),
                                          _quickAmountChip(
                                            '+1 jt',
                                            1000000,
                                            activeAccent,
                                          ),
                                        ],
                                      ),

                                      const SizedBox(height: 18.0),
                                      const Text(
                                        'Catatan (Opsional)',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: WahanaColors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 6.0),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12.0,
                                          vertical: 4.0,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(14.0),
                                          border: Border.all(
                                            color: const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        child: TextField(
                                          controller: _notesCtrl,
                                          maxLines: 2,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: WahanaColors.ink,
                                          ),
                                          decoration: const InputDecoration(
                                            hintText:
                                                'Tambahkan keterangan deposit jika perlu...',
                                            border: InputBorder.none,
                                            hintStyle: TextStyle(
                                              fontSize: 12.0,
                                              color: Color(0xFF94A3B8),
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
            ),

            // Sticky Submit Bar
            Container(
              padding: const EdgeInsets.fromLTRB(14.0, 10.0, 14.0, 14.0),
              decoration: const BoxDecoration(
                color: WahanaColors.bg,
                border: Border(
                  top: BorderSide(color: Color(0xFFDCE1EE), width: 1.0),
                ),
              ),
              child: GestureDetector(
                onTap: canSubmit ? _handleSubmit : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 52.0,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16.0),
                    color: canSubmit ? activeAccent : const Color(0xFFCBD5E1),
                    boxShadow: canSubmit
                        ? [
                            BoxShadow(
                              color: activeAccent.withOpacity(0.32),
                              blurRadius: 12.0,
                              offset: const Offset(0.0, 4.0),
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: _submitting
                      ? const SizedBox(
                          height: 18.0,
                          child: DotsLoadingView(color: WahanaColors.white),
                        )
                      : Text(
                          !hasType
                              ? 'Pilih Tipe LA / FINPAY Terlebih Dahulu'
                              : (_amountValue < 1000
                                  ? 'Masukkan Nominal Deposit'
                                  : 'Proses Deposit $_selectedDepositType • ${_formatRupiah(_amountValue)}'),
                          style: const TextStyle(
                            fontSize: 13.5,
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
    );
  }

  Widget _buildTypeCard({
    required String typeKey,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
  }) {
    final bool selected = _selectedDepositType == typeKey;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedDepositType = typeKey);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14.0),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.white,
          borderRadius: BorderRadius.circular(18.0),
          border: Border.all(
            color: selected ? accent : const Color(0xFFE2E8F0),
            width: selected ? 2.0 : 1.2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withOpacity(0.28),
                    blurRadius: 14.0,
                    offset: const Offset(0.0, 5.0),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  icon,
                  size: 24.0,
                  color: selected ? Colors.white : accent,
                ),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20.0,
                  color: selected ? Colors.white : const Color(0xFFCBD5E1),
                ),
              ],
            ),
            const SizedBox(height: 10.0),
            Text(
              title,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : WahanaColors.ink,
              ),
            ),
            const SizedBox(height: 2.0),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 10.5,
                color: selected
                    ? Colors.white.withOpacity(0.85)
                    : WahanaColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickAmountChip(String label, int addValue, Color accent) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        _setAmountValue(_amountValue + addValue);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 7.0),
        decoration: BoxDecoration(
          color: accent.withOpacity(0.09),
          borderRadius: BorderRadius.circular(20.0),
          border: Border.all(color: accent.withOpacity(0.25)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: accent,
          ),
        ),
      ),
    );
  }

  Widget _chipBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
