import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../services/thermal_printer_service.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/neu_box.dart';
import '../widgets/printer_settings_sheet.dart';

class DepositReceiptPreviewScreen extends StatefulWidget {
  final DepositSubmitResult receipt;

  const DepositReceiptPreviewScreen({
    super.key,
    required this.receipt,
  });

  @override
  State<DepositReceiptPreviewScreen> createState() =>
      _DepositReceiptPreviewScreenState();
}

class _DepositReceiptPreviewScreenState
    extends State<DepositReceiptPreviewScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey _paperBoundaryKey = GlobalKey();

  SavedPrinterConfig _printer = const SavedPrinterConfig(
    name: '',
    macAddress: '',
  );
  SalesProfile? _cachedProfile;

  bool _printing = false;
  bool _sharing = false;

  late final AnimationController _enterCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  bool get _canPrintDeposit => widget.receipt.printConfig.depositEnabled;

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
      begin: const Offset(0.0, 22.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _enterCtrl, curve: curve));

    _enterCtrl.forward();
    _loadLocalPrinterAndProfile();
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLocalPrinterAndProfile() async {
    final printer = await SessionManager.getSavedPrinter();
    final prof = await SessionManager.getCachedProfile();
    if (!mounted) return;
    setState(() {
      _printer = printer;
      _cachedProfile = prof;
    });
  }

  String get _effectiveSalesName {
    if (widget.receipt.salesName != '-' &&
        widget.receipt.salesName.trim().isNotEmpty) {
      return widget.receipt.salesName;
    }
    return _cachedProfile?.salesName ?? '-';
  }

  String get _effectiveSalesCode {
    if (widget.receipt.salesCode != '-' &&
        widget.receipt.salesCode.trim().isNotEmpty) {
      return widget.receipt.salesCode;
    }
    return _cachedProfile?.salesCode ?? '-';
  }

  static String _formatRp(int amount) {
    final digits = amount.abs().toString();
    final sb = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) sb.write('.');
      sb.write(digits[i]);
    }
    return 'Rp ${amount < 0 ? '-' : ''}$sb';
  }

  Future<void> _openPrinterSetup() async {
    final updated = await PrinterSettingsSheet.show(
      context,
      salesName: _effectiveSalesName,
    );
    if (!mounted) return;
    final latest = updated ?? await SessionManager.getSavedPrinter();
    if (!mounted) return;
    setState(() => _printer = latest);
  }

  Future<void> _handlePrintPressed() async {
    if (!_canPrintDeposit || _printing || _sharing) return;

    if (!_printer.isConfigured) {
      await _openPrinterSetup();
      if (!mounted || !_printer.isConfigured) return;
    }

    setState(() => _printing = true);
    HapticFeedback.selectionClick();

    try {
      final bytes = ThermalPrinterService.buildDepositReceiptEscPosBytes(
        widget.receipt,
        paperWidthMm: _printer.paperWidthMm,
        fallbackSalesName: _effectiveSalesName,
        fallbackSalesCode: _effectiveSalesCode,
      );

      final res = await ThermalPrinterService.printRawEscPos(
        macAddress: _printer.macAddress,
        bytes: bytes,
      );

      if (!mounted) return;
      setState(() => _printing = false);
      _showToast(res.message, success: res.success);
    } catch (e) {
      if (!mounted) return;
      setState(() => _printing = false);
      _showToast('Gagal mencetak struk: $e');
    }
  }

  Future<void> _handleSharePressed() async {
    if (_sharing || _printing) return;
    setState(() => _sharing = true);
    HapticFeedback.selectionClick();

    try {
      final String text =
          ThermalPrinterService.formatShareableDepositReceiptText(
        widget.receipt,
        fallbackSalesName: _effectiveSalesName,
        fallbackSalesCode: _effectiveSalesCode,
      );

      Uint8List? pngBytes;
      final RenderRepaintBoundary? boundary = _paperBoundaryKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null) {
        final ui.Image img = await boundary.toImage(pixelRatio: 2.5);
        final ByteData? byteData =
            await img.toByteData(format: ui.ImageByteFormat.png);
        pngBytes = byteData?.buffer.asUint8List();
      }

      final safeNo = widget.receipt.depositNumber
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      await ThermalPrinterService.shareReceipt(
        text: text,
        subject: 'Bukti Deposit ${widget.receipt.depositNumber}',
        fileName: 'Struk_Deposit_$safeNo.png',
        pngBytes: pngBytes,
      );
    } catch (e) {
      if (mounted) _showToast('Gagal membagikan struk: $e');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  void _showToast(String msg, {bool success = false}) {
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
              success ? WahanaColors.success : WahanaColors.cardDark,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(24.0, 0.0, 24.0, 16.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.0),
          ),
          duration: const Duration(milliseconds: 2400),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.receipt;
    final String upperType = r.depositType.toUpperCase();
    final bool isFinpaySt = upperType.contains('ST');
    final bool isFinpay = upperType.startsWith('FINPAY');
    final Color accentColor = isFinpaySt
        ? const Color(0xFFC026D3)
        : (isFinpay ? const Color(0xFF7C3AED) : const Color(0xFF0284C7));
    final bool hasPrinter = _printer.isConfigured;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 6.0),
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bukti Order Deposit ${r.depositType}',
                          style: const TextStyle(
                            fontSize: 16.0,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          r.depositNumber,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Receipt Paper Preview
            Expanded(
              child: AnimatedBuilder(
                animation: _enterCtrl,
                builder: (_, child) => FadeTransition(
                  opacity: _fadeAnim,
                  child: Transform.translate(
                    offset: _slideAnim.value,
                    child: child,
                  ),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18.0, 10.0, 18.0, 20.0),
                  child: RepaintBoundary(
                    key: _paperBoundaryKey,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22.0),
                        border: Border.all(
                          color: const Color(0xFFE2E8F0),
                          width: 1.2,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x140F172A),
                            blurRadius: 18.0,
                            offset: Offset(0.0, 8.0),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Success Icon & Badge
                          Center(
                            child: Container(
                              width: 54.0,
                              height: 54.0,
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_circle_rounded,
                                color: accentColor,
                                size: 32.0,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10.0),
                          Text(
                            r.receiptMeta.companyName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: WahanaColors.ink,
                            ),
                          ),
                          Text(
                            '${r.receiptMeta.companySubtitle} • ${r.receiptMeta.branchLabel}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11.0,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12.0),
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12.0,
                                vertical: 5.0,
                              ),
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(20.0),
                                border: Border.all(
                                  color: accentColor.withOpacity(0.35),
                                ),
                              ),
                              child: Text(
                                'DEPOSIT ${r.depositType}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: accentColor,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16.0),
                          const Divider(color: Color(0xFFE2E8F0)),
                          const SizedBox(height: 10.0),

                          _infoRow('No. Deposit', r.depositNumber, boldVal: true),
                          _infoRow('No. Faktur AR', r.arNumber, boldVal: true),
                          _infoRow('Tanggal', '${r.depositDate} • ${r.depositTime}'),
                          _infoRow('Jatuh Tempo AR', r.dueDate),
                          _infoRow('Sales', '$_effectiveSalesName ($_effectiveSalesCode)'),
                          const SizedBox(height: 8.0),
                          const Divider(color: Color(0xFFE2E8F0)),
                          const SizedBox(height: 8.0),

                          _infoRow('Outlet', r.customerName, boldVal: true),
                          _infoRow('Kode Outlet', r.customerCode),
                          if (r.customerNomorRs != null &&
                              r.customerNomorRs!.trim().isNotEmpty)
                            _infoRow('Nomor RS', r.customerNomorRs!),
                          if (r.customerDigiposId != null &&
                              r.customerDigiposId!.trim().isNotEmpty)
                            _infoRow('ID Digipos', r.customerDigiposId!),
                          if (r.notes != null && r.notes!.trim().isNotEmpty)
                            _infoRow('Catatan', r.notes!),

                          const SizedBox(height: 12.0),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14.0,
                              vertical: 14.0,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(14.0),
                              border: Border.all(
                                color: accentColor.withOpacity(0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'NILAI DEPOSIT',
                                  style: TextStyle(
                                    fontSize: 12.0,
                                    fontWeight: FontWeight.w700,
                                    color: WahanaColors.ink,
                                  ),
                                ),
                                Text(
                                  _formatRp(r.amount),
                                  style: TextStyle(
                                    fontSize: 18.0,
                                    fontWeight: FontWeight.w800,
                                    color: accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14.0),
                          Text(
                            r.receiptMeta.footerNote,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: WahanaColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Bottom Actions (Remote-controlled Thermal Print!)
            Container(
              padding: const EdgeInsets.fromLTRB(14.0, 10.0, 14.0, 14.0),
              decoration: const BoxDecoration(
                color: WahanaColors.bg,
                border: Border(
                  top: BorderSide(color: Color(0xFFDCE1EE), width: 1.0),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_canPrintDeposit) ...[
                    GestureDetector(
                      onTap: _openPrinterSetup,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12.0,
                          vertical: 9.0,
                        ),
                        margin: const EdgeInsets.only(bottom: 10.0),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12.0),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              hasPrinter
                                  ? Icons.bluetooth_connected_rounded
                                  : Icons.print_disabled_rounded,
                              size: 16.5,
                              color: hasPrinter
                                  ? WahanaColors.success
                                  : accentColor,
                            ),
                            const SizedBox(width: 8.0),
                            Expanded(
                              child: Text(
                                hasPrinter
                                    ? 'Printer: ${_printer.name} (${_printer.paperWidthMm}mm)'
                                    : 'Printer thermal belum dipilih',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w600,
                                  color: WahanaColors.ink,
                                ),
                              ),
                            ),
                            Text(
                              hasPrinter ? 'Ganti' : 'Pilih Printer',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: accentColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: NeuBox(
                          style: NeuStyle.raised,
                          radius: 16.0,
                          height: 50.0,
                          margin: const EdgeInsets.only(right: 6.0),
                          interactive: !_sharing && !_printing,
                          alignment: Alignment.center,
                          onTap: (_sharing || _printing)
                              ? null
                              : _handleSharePressed,
                          child: _sharing
                              ? const SizedBox(
                                  height: 18.0,
                                  child: DotsLoadingView(
                                    color: WahanaColors.maroon,
                                  ),
                                )
                              : const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.share_rounded,
                                      size: 17.5,
                                      color: WahanaColors.ink,
                                    ),
                                    SizedBox(width: 7.0),
                                    Text(
                                      'Bagikan',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: WahanaColors.ink,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      Expanded(
                        flex: 6,
                        child: _canPrintDeposit
                            ? GestureDetector(
                                onTap: (_printing || _sharing)
                                    ? null
                                    : _handlePrintPressed,
                                child: Container(
                                  height: 50.0,
                                  margin: const EdgeInsets.only(left: 6.0),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16.0),
                                    color: accentColor,
                                    boxShadow: [
                                      BoxShadow(
                                        color: accentColor.withOpacity(0.32),
                                        blurRadius: 12.0,
                                        offset: const Offset(0.0, 4.0),
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: _printing
                                      ? const SizedBox(
                                          height: 18.0,
                                          child: DotsLoadingView(
                                            color: WahanaColors.white,
                                          ),
                                        )
                                      : Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.print_rounded,
                                              size: 18.5,
                                              color: WahanaColors.white,
                                            ),
                                            const SizedBox(width: 7.0),
                                            Text(
                                              hasPrinter
                                                  ? 'Print Struk'
                                                  : 'Atur & Print',
                                              style: const TextStyle(
                                                fontSize: 14.0,
                                                fontWeight: FontWeight.w700,
                                                color: WahanaColors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              )
                            : GestureDetector(
                                onTap: () => Navigator.of(context).pop(true),
                                child: Container(
                                  height: 50.0,
                                  margin: const EdgeInsets.only(left: 6.0),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16.0),
                                    color: accentColor,
                                    boxShadow: [
                                      BoxShadow(
                                        color: accentColor.withOpacity(0.28),
                                        blurRadius: 10.0,
                                        offset: const Offset(0.0, 4.0),
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_rounded,
                                        size: 18.5,
                                        color: WahanaColors.white,
                                      ),
                                      SizedBox(width: 6.0),
                                      Text(
                                        'Selesai',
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
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool boldVal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112.0,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: WahanaColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.0,
                fontWeight: boldVal ? FontWeight.w700 : FontWeight.w500,
                color: WahanaColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
