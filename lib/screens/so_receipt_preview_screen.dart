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

/// Halaman Pratinjau Struk Thermal Sales Order:
/// - Menampilkan pratinjau visual kertas struk thermal yang rapi & profesional.
/// - Bisa dibagikan (gambar struk PNG + teks) ke WhatsApp, Telegram, Pesan/SMS, Email, dll.
/// - Bisa langsung cetak ke Printer Thermal Bluetooth jika sudah terhubung,
///   atau langsung membuka Pengaturan Printer dari halaman ini bila belum diatur.
class SoReceiptPreviewScreen extends StatefulWidget {
  final SoSubmitResult receipt;

  const SoReceiptPreviewScreen({
    super.key,
    required this.receipt,
  });

  @override
  State<SoReceiptPreviewScreen> createState() => _SoReceiptPreviewScreenState();
}

class _SoReceiptPreviewScreenState extends State<SoReceiptPreviewScreen>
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

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    const curve = Cubic(0.16, 1.0, 0.3, 1.0);
    _fadeAnim = CurvedAnimation(parent: _enterCtrl, curve: curve);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0.0, 24.0),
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
    if (_printing || _sharing) return;

    // Jika belum ada printer tersimpan, buka sheet pengaturan printer langsung di sini!
    if (!_printer.isConfigured) {
      await _openPrinterSetup();
      if (!mounted || !_printer.isConfigured) return;
    }

    setState(() => _printing = true);
    HapticFeedback.selectionClick();

    try {
      final bytes = ThermalPrinterService.buildSoReceiptEscPosBytes(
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

  Future<void> _handleSharePressed({required bool imageWithText}) async {
    if (_sharing || _printing) return;
    setState(() => _sharing = true);
    HapticFeedback.selectionClick();

    try {
      final String formattedText =
          ThermalPrinterService.formatShareableReceiptText(
        widget.receipt,
        fallbackSalesName: _effectiveSalesName,
        fallbackSalesCode: _effectiveSalesCode,
      );

      Uint8List? pngBytes;
      if (imageWithText) {
        final RenderRepaintBoundary? boundary = _paperBoundaryKey.currentContext
            ?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary != null) {
          final ui.Image img = await boundary.toImage(pixelRatio: 2.8);
          final ByteData? byteData =
              await img.toByteData(format: ui.ImageByteFormat.png);
          if (byteData != null) {
            pngBytes = byteData.buffer.asUint8List();
          }
        }
      }

      final String safeSo =
          widget.receipt.soNumber.replaceAll(RegExp(r'[^A-Za-z0-9]'), '_');
      final bool launched = await ThermalPrinterService.shareReceipt(
        text: formattedText,
        subject: 'Struk ${widget.receipt.soNumber} - ${widget.receipt.customerName}',
        fileName: 'Struk_$safeSo.png',
        pngBytes: pngBytes,
      );

      if (!mounted) return;
      setState(() => _sharing = false);

      if (!launched) {
        await Clipboard.setData(ClipboardData(text: formattedText));
        if (!mounted) return;
        _showToast('Teks struk disalin ke papan klip.', success: true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _sharing = false);
      _showToast('Gagal menyiapkan struk untuk dibagikan.');
    }
  }

  void _showShareModeSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66171923),
      builder: (ctx) => Container(
        margin: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 14.0),
        padding: const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 18.0),
        decoration: BoxDecoration(
          color: WahanaColors.bg,
          borderRadius: BorderRadius.circular(24.0),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40.0,
                height: 4.0,
                decoration: BoxDecoration(
                  color: WahanaColors.shadowDark,
                  borderRadius: BorderRadius.circular(2.0),
                ),
              ),
            ),
            const SizedBox(height: 12.0),
            const Text(
              'Bagikan Struk Transaksi',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: WahanaColors.ink,
              ),
            ),
            const SizedBox(height: 4.0),
            const Text(
              'Pilih format pengiriman ke WhatsApp, Telegram, Pesan, dll.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                color: WahanaColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12.0),
            NeuBox(
              style: NeuStyle.raised,
              radius: 16.0,
              interactive: true,
              padding: const EdgeInsets.all(14.0),
              onTap: () {
                Navigator.of(ctx).pop();
                _handleSharePressed(imageWithText: true);
              },
              child: Row(
                children: const [
                  Icon(
                    Icons.receipt_long_rounded,
                    size: 22.0,
                    color: WahanaColors.maroon,
                  ),
                  SizedBox(width: 12.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gambar Struk + Ringkasan Teks',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          'Cocok untuk WhatsApp, Telegram, & Email',
                          style: TextStyle(
                            fontSize: 11.2,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: WahanaColors.textSecondary,
                  ),
                ],
              ),
            ),
            NeuBox(
              style: NeuStyle.raised,
              radius: 16.0,
              interactive: true,
              padding: const EdgeInsets.all(14.0),
              onTap: () {
                Navigator.of(ctx).pop();
                _handleSharePressed(imageWithText: false);
              },
              child: Row(
                children: const [
                  Icon(
                    Icons.sms_outlined,
                    size: 22.0,
                    color: WahanaColors.ink,
                  ),
                  SizedBox(width: 12.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Teks Struk Rapi Saja',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          'Cocok untuk SMS / Pesan biasa atau Salin Teks',
                          style: TextStyle(
                            fontSize: 11.2,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: WahanaColors.textSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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
        duration: const Duration(milliseconds: 2300),
      ),
    );
  }

  static String _rp(int amount) {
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
    final data = widget.receipt;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Top App Bar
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
                        const Text(
                          'Pratinjau & Cetak Struk',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          '${data.soNumber} • Format Thermal ${_printer.paperWidthMm} mm',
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
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 16.0,
                    width: 48.0,
                    height: 48.0,
                    interactive: true,
                    alignment: Alignment.center,
                    onTap: _openPrinterSetup,
                    child: const Icon(
                      Icons.tune_rounded,
                      size: 20.0,
                      color: WahanaColors.maroon,
                    ),
                  ),
                ],
              ),
            ),

            // 2. Area Kertas Struk Thermal Realistis
            Expanded(
              child: AnimatedBuilder(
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
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18.0, 8.0, 18.0, 18.0),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380.0),
                      child: RepaintBoundary(
                        key: _paperBoundaryKey,
                        child: _buildThermalPaperWidget(data),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 3. Bar Status Printer + Tombol Share & Print di Bawah
            _buildBottomPrintAndShareBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildThermalPaperWidget(SoSubmitResult data) {
    final meta = data.receiptMeta;
    final String salesLabel = _effectiveSalesName;
    final String salesCode = _effectiveSalesCode;
    final String dateTime =
        (data.orderTime != '-' && data.orderTime.isNotEmpty)
            ? '${data.orderDate}, ${data.orderTime}'
            : data.orderDate;

    // Kelompokkan item per Tipe Item (Perdana, Voucher, Modem, dst.)
    final Map<String, List<SoSubmitReceiptItem>> grouped = {};
    final Map<String, String> labels = {};
    for (final it in data.items) {
      grouped.putIfAbsent(it.typeKey, () => []).add(it);
      labels[it.typeKey] = it.typeLabel;
    }

    return Container(
      decoration: const BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Color(0x1F1E2330),
            blurRadius: 18.0,
            offset: Offset(0.0, 8.0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Gerigi Kertas Sobekan Atas
          const SizedBox(
            height: 8.0,
            child: CustomPaint(
              painter: _ThermalTearEdgePainter(isTop: true),
            ),
          ),

          // Badan Kertas Putih Struk Thermal
          Container(
            color: const Color(0xFFFFFEFC),
            padding: const EdgeInsets.fromLTRB(18.0, 14.0, 18.0, 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Kop Struk Dinamis
                Text(
                  meta.companyName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: Color(0xFF1A1C22),
                  ),
                ),
                if (meta.companySubtitle.isNotEmpty) ...[
                  const SizedBox(height: 2.0),
                  Text(
                    meta.companySubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      color: Color(0xFF525866),
                    ),
                  ),
                ],
                const SizedBox(height: 2.0),
                Text(
                  meta.branchLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2D313D),
                  ),
                ),

                _buildDashedPaperDivider(doubleLine: true),

                // Blok Informasi Dokumen SO -> GD -> AR
                _buildReceiptMetaRow('No. SO', data.soNumber, boldVal: true),
                _buildReceiptMetaRow('No. GD', data.gdNumber),
                _buildReceiptMetaRow('No. AR', data.arNumber),
                _buildReceiptMetaRow('Tanggal', dateTime),
                _buildReceiptMetaRow(
                  'Sales',
                  salesCode != '-' ? '$salesLabel ($salesCode)' : salesLabel,
                ),

                _buildDashedPaperDivider(),

                // Blok Informasi Outlet Tujuan
                Text(
                  'OUTLET : ${data.customerName}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1A1C22),
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  'Kode   : ${data.customerCode}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.0,
                    color: Color(0xFF474D5C),
                  ),
                ),
                if (data.programName != null &&
                    data.programName!.trim().isNotEmpty) ...[
                  const SizedBox(height: 2.0),
                  Text(
                    'Promo  : ${data.programName}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.0,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.maroon,
                    ),
                  ),
                ],

                _buildDashedPaperDivider(doubleLine: true),

                // Daftar Item Terkelompok Rapi per Tipe Item
                for (int g = 0; g < grouped.entries.length; g++) ...[
                  if (g > 0) _buildDashedPaperDivider(),
                  Builder(
                    builder: (_) {
                      final entry = grouped.entries.elementAt(g);
                      final String groupName =
                          (labels[entry.key] ?? entry.key).toUpperCase();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '[ $groupName ]',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.2,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1A1C22),
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          for (final item in entry.value)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    item.name,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1F222A),
                                    ),
                                  ),
                                  const SizedBox(height: 1.5),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '  ${item.quantity} x ${_rp(item.unitPrice)}${item.isPromo ? " (Promo)" : ""}',
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 10.8,
                                            color: Color(0xFF525866),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _rp(item.subtotal),
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 11.2,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF1A1C22),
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
                  ),
                ],

                _buildDashedPaperDivider(doubleLine: true),

                // Blok Ringkasan Total
                _buildReceiptTwoCol(
                  'Total Qty',
                  '${data.totalItems} item (${data.totalQty} pcs)',
                ),
                if (data.promoSaving > 0) ...[
                  const SizedBox(height: 3.0),
                  _buildReceiptTwoCol(
                    'Subtotal Normal',
                    _rp(data.normalSubtotal),
                  ),
                  const SizedBox(height: 3.0),
                  _buildReceiptTwoCol(
                    'Potongan Program',
                    '-${_rp(data.promoSaving)}',
                    highlightColor: WahanaColors.success,
                  ),
                ],
                const SizedBox(height: 5.0),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'TOTAL TAGIHAN',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13.0,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1A1C22),
                        ),
                      ),
                    ),
                    Text(
                      _rp(data.grandTotal),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 14.0,
                        fontWeight: FontWeight.w800,
                        color: WahanaColors.maroon,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4.0),
                _buildReceiptTwoCol('Jatuh Tempo AR', data.dueDate),

                if (data.notes != null && data.notes!.trim().isNotEmpty) ...[
                  _buildDashedPaperDivider(),
                  Text(
                    'Catatan: ${data.notes}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      color: Color(0xFF525866),
                    ),
                  ),
                ],

                _buildDashedPaperDivider(),

                // Kolom Tanda Tangan
                const SizedBox(height: 4.0),
                Row(
                  children: const [
                    Expanded(
                      child: Text(
                        'Diserahkan,',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          color: Color(0xFF525866),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Diterima,',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          color: Color(0xFF525866),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28.0),
                Row(
                  children: const [
                    Expanded(
                      child: Text(
                        '( Sales Kanvas )',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          color: Color(0xFF2D313D),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '( Pihak Outlet )',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          color: Color(0xFF2D313D),
                        ),
                      ),
                    ),
                  ],
                ),

                _buildDashedPaperDivider(),

                Text(
                  meta.footerNote,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.0,
                    height: 1.4,
                    color: Color(0xFF687082),
                  ),
                ),
              ],
            ),
          ),

          // Gerigi Kertas Sobekan Bawah
          const SizedBox(
            height: 8.0,
            child: CustomPaint(
              painter: _ThermalTearEdgePainter(isTop: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptMetaRow(
    String label,
    String value, {
    bool boldVal = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 68.0,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.0,
                color: Color(0xFF525866),
              ),
            ),
          ),
          const Text(
            ': ',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.0,
              color: Color(0xFF525866),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.0,
                fontWeight: boldVal ? FontWeight.w800 : FontWeight.w600,
                color: const Color(0xFF1A1C22),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptTwoCol(
    String left,
    String right, {
    Color? highlightColor,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            left,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.0,
              color: Color(0xFF525866),
            ),
          ),
        ),
        Text(
          right,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 11.2,
            fontWeight: FontWeight.w700,
            color: highlightColor ?? const Color(0xFF1A1C22),
          ),
        ),
      ],
    );
  }

  Widget _buildDashedPaperDivider({bool doubleLine = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: CustomPaint(
        size: Size(double.infinity, doubleLine ? 4.0 : 1.5),
        painter: _ReceiptDashedLinePainter(doubleLine: doubleLine),
      ),
    );
  }

  Widget _buildBottomPrintAndShareBar() {
    final bool hasPrinter = _printer.isConfigured;

    return Container(
      padding: const EdgeInsets.fromLTRB(12.0, 10.0, 12.0, 12.0),
      decoration: const BoxDecoration(
        color: WahanaColors.bg,
        border: Border(
          top: BorderSide(color: Color(0xFFDCE1EE), width: 1.0),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.receipt.printConfig.fisikEnabled) ...[
          // Bar Info Printer Terhubung + Tombol Pengaturan Cepat
          GestureDetector(
            onTap: _openPrinterSetup,
            child: Container(
              margin: const EdgeInsets.only(bottom: 10.0),
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 8.5,
              ),
              decoration: BoxDecoration(
                color: WahanaColors.skeleton,
                borderRadius: BorderRadius.circular(13.0),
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
                        : WahanaColors.maroon,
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
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.maroon,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ],

          // Tombol Bagikan (WA/Tele/SMS) & Print Thermal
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
                  onTap: (_sharing || _printing) ? null : _showShareModeSheet,
                  child: _sharing
                      ? const SizedBox(
                          height: 18.0,
                          child: DotsLoadingView(color: WahanaColors.maroon),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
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
              if (widget.receipt.printConfig.fisikEnabled)
              Expanded(
                flex: 6,
                child: GestureDetector(
                  onTap: (_printing || _sharing) ? null : _handlePrintPressed,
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
                    child: _printing
                        ? const SizedBox(
                            height: 18.0,
                            child: DotsLoadingView(color: WahanaColors.white),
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
                                hasPrinter ? 'Print Struk' : 'Atur & Print',
                                style: const TextStyle(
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
    );
  }
}

/// Menggambar gerigi sobekan kertas struk thermal pada bagian atas & bawah.
class _ThermalTearEdgePainter extends CustomPainter {
  final bool isTop;

  const _ThermalTearEdgePainter({required this.isTop});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFFFFEFC);

    const double toothWidth = 10.0;
    final int count = (size.width / toothWidth).ceil();
    final double step = size.width / count;

    final Path path = Path();
    if (isTop) {
      path.moveTo(0.0, size.height);
      for (int i = 0; i < count; i++) {
        final double xMid = (i + 0.5) * step;
        final double xNext = (i + 1.0) * step;
        path.lineTo(xMid, 0.0);
        path.lineTo(xNext, size.height);
      }
      path.close();
    } else {
      path.moveTo(0.0, 0.0);
      for (int i = 0; i < count; i++) {
        final double xMid = (i + 0.5) * step;
        final double xNext = (i + 1.0) * step;
        path.lineTo(xMid, size.height);
        path.lineTo(xNext, 0.0);
      }
      path.close();
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ThermalTearEdgePainter oldDelegate) {
    return oldDelegate.isTop != isTop;
  }
}

class _ReceiptDashedLinePainter extends CustomPainter {
  final bool doubleLine;

  const _ReceiptDashedLinePainter({this.doubleLine = false});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = const Color(0xFFB9C0D0)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const double dashW = 4.5;
    const double gapW = 3.0;

    void drawRow(double y) {
      double x = 0.0;
      while (x < size.width) {
        final double end = (x + dashW).clamp(0.0, size.width);
        canvas.drawLine(Offset(x, y), Offset(end, y), paint);
        x += dashW + gapW;
      }
    }

    if (doubleLine) {
      drawRow(0.5);
      drawRow(3.2);
    } else {
      drawRow(size.height * 0.5);
    }
  }

  @override
  bool shouldRepaint(covariant _ReceiptDashedLinePainter oldDelegate) {
    return oldDelegate.doubleLine != doubleLine;
  }
}
