import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../services/thermal_printer_service.dart';
import '../theme/wahana_colors.dart';
import 'printer_settings_sheet.dart';

/// Bottom Sheet Pratinjau, Cetak Thermal & Share Struk Gabungan Outlet (Barang Fisik + Deposit LA/Finpay)
/// agar outlet langsung tahu total yang harus dibayar dalam 1 struk.
class OutletCombinedReceiptSheet extends StatefulWidget {
  final OutletCombinedReceiptData receipt;

  const OutletCombinedReceiptSheet({
    super.key,
    required this.receipt,
  });

  static Future<void> show(
    BuildContext context, {
    required OutletCombinedReceiptData receipt,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OutletCombinedReceiptSheet(receipt: receipt),
    );
  }

  @override
  State<OutletCombinedReceiptSheet> createState() =>
      _OutletCombinedReceiptSheetState();
}

class _OutletCombinedReceiptSheetState
    extends State<OutletCombinedReceiptSheet> {
  final GlobalKey _receiptPaperKey = GlobalKey();
  SavedPrinterConfig _printer = const SavedPrinterConfig(
    name: '',
    macAddress: '',
  );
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

  String _rp(int amount) {
    final neg = amount < 0;
    final digits = amount.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final left = digits.length - i;
      buf.write(digits[i]);
      if (left > 1 && left % 3 == 1) buf.write('.');
    }
    return '${neg ? '-Rp ' : 'Rp '}${buf.toString()}';
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 12.5)),
        backgroundColor: error ? const Color(0xFF991B1B) : WahanaColors.ink,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _printThermal() async {
    if (_printing) return;
    if (!_printer.isConfigured) {
      await PrinterSettingsSheet.show(
        context,
        salesName: widget.receipt.salesName,
      );
      await _loadPrinter();
      if (!_printer.isConfigured) return;
    }

    setState(() => _printing = true);
    try {
      final bytes = ThermalPrinterService.buildOutletCombinedEscPosBytes(
        widget.receipt,
        paperWidthMm: _printer.paperWidthMm,
      );
      final res = await ThermalPrinterService.printRawEscPos(
        macAddress: _printer.macAddress,
        bytes: bytes,
      );
      if (!mounted) return;
      _toast(
        res.success
            ? 'Struk outlet berhasil dicetak ke ${_printer.name}.'
            : res.message,
        error: !res.success,
      );
    } catch (e) {
      _toast('Gagal mencetak: $e', error: true);
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<Uint8List?> _captureReceiptPng() async {
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _receiptPaperKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final ui.Image image = await boundary.toImage(pixelRatio: 2.6);
      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _shareReceipt() async {
    if (_sharing) return;
    final String? mode = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: WahanaColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD5DBE8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Bagikan Struk Outlet',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: WahanaColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(
                  Icons.image_outlined,
                  color: WahanaColors.maroon,
                ),
                title: const Text(
                  'Gambar Struk + Teks (WhatsApp)',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Kirim tampilan struk lengkap beserta total bayar',
                  style: TextStyle(fontSize: 11.5),
                ),
                onTap: () => Navigator.of(ctx).pop('image'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.text_snippet_outlined,
                  color: Color(0xFF0F766E),
                ),
                title: const Text(
                  'Teks Ringkas Saja',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Hemat kuota & cepat dikirim via chat',
                  style: TextStyle(fontSize: 11.5),
                ),
                onTap: () => Navigator.of(ctx).pop('text'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || mode == null) return;

    setState(() => _sharing = true);
    try {
      final text = ThermalPrinterService.buildOutletCombinedShareText(
        widget.receipt,
      );
      Uint8List? png;
      if (mode == 'image') {
        png = await _captureReceiptPng();
      }
      final ok = await ThermalPrinterService.shareReceipt(
        text: text,
        subject:
            'Struk Tagihan ${widget.receipt.customerName} (${widget.receipt.dateLabel})',
        pngBytes: png,
        fileName:
            'struk_${widget.receipt.customerCode}_${widget.receipt.dateRaw}.png',
      );
      if (!mounted) return;
      if (!ok) {
        _toast('Gagal membuka menu bagikan.', error: true);
      }
    } catch (e) {
      _toast('Gagal membagikan struk: $e', error: true);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.receipt;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: WahanaColors.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.receipt_long_rounded,
                    color: WahanaColors.maroon,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Struk Tagihan Outlet',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: WahanaColors.ink,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await PrinterSettingsSheet.show(
                        context,
                        salesName: d.salesName,
                      );
                      await _loadPrinter();
                    },
                    icon: const Icon(Icons.bluetooth_rounded, size: 15),
                    label: Text(
                      _printer.isConfigured ? _printer.name : 'Atur Printer',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                child: RepaintBoundary(
                  key: _receiptPaperKey,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x120F172A),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'PT WAHANA PUTRA YUDHA',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'STRUK TAGIHAN OUTLET${d.tapName != '-' ? ' • TAP ${d.tapName}' : ''}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const Divider(height: 18, thickness: 1.2),
                        _metaRow('Tanggal', d.dateLabel),
                        _metaRow(
                          'Outlet',
                          '${d.customerName} (${d.customerCode})',
                        ),
                        _metaRow('Sales', '${d.salesName} (${d.salesCode})'),

                        if (d.physicalItems.isNotEmpty) ...[
                          const Divider(height: 18),
                          const Text(
                            'BARANG FISIK',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final it in d.physicalItems)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    it.name,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${it.quantity} ${it.uom} x ${_rp(it.unitPrice)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                      Text(
                                        _rp(it.subtotal),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 2),
                          _summaryRow(
                            'Subtotal Fisik (${d.totalPhysicalQty} pcs)',
                            _rp(d.physicalTotal),
                          ),
                        ],

                        if (d.deposits.isNotEmpty) ...[
                          const Divider(height: 18),
                          const Text(
                            'DEPOSIT (LA / FINPAY)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0369A1),
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final dep in d.deposits)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Deposit ${dep.depositType}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      Text(
                                        _rp(dep.amount),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    dep.nomorRs.isNotEmpty
                                        ? 'No. RS: ${dep.nomorRs} • ${dep.docNumber}'
                                        : (dep.digiposId.isNotEmpty
                                              ? 'Digipos: ${dep.digiposId} • ${dep.docNumber}'
                                              : dep.docNumber),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 2),
                          _summaryRow(
                            'Subtotal Deposit',
                            _rp(d.depositTotal),
                          ),
                        ],

                        const Divider(height: 20, thickness: 1.4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'TOTAL BAYAR OUTLET',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              _rp(d.grandTotal),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                                color: WahanaColors.maroon,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Simpan struk ini sebagai bukti transaksi sah.\nVelo Force • PT. Wahana Putra Yudha',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFF64748B),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _sharing ? null : _shareReceipt,
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: Text(_sharing ? 'Menyiapkan...' : 'Bagikan'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: WahanaColors.maroon,
                        side: const BorderSide(color: WahanaColors.maroon),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: _printing ? null : _printThermal,
                      icon: _printing
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.print_rounded, size: 18),
                      label: Text(
                        _printing ? 'Mencetak...' : 'Cetak Thermal',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: WahanaColors.maroon,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 68,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Text(': ', style: TextStyle(fontSize: 11)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}
