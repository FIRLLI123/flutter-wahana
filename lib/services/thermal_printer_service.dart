import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/order_flow_models.dart';

class PairedBluetoothDevice {
  final String name;
  final String address;
  final bool isPrinter;

  const PairedBluetoothDevice({
    required this.name,
    required this.address,
    this.isPrinter = false,
  });

  factory PairedBluetoothDevice.fromMap(Map<dynamic, dynamic> map) {
    return PairedBluetoothDevice(
      name: (map['name'] ?? 'Perangkat Bluetooth').toString().trim(),
      address: (map['address'] ?? '').toString().trim(),
      isPrinter: map['isPrinter'] == true,
    );
  }
}

class PairedPrintersScanResult {
  final bool supported;
  final bool enabled;
  final bool permissionGranted;
  final List<PairedBluetoothDevice> devices;

  const PairedPrintersScanResult({
    this.supported = true,
    this.enabled = false,
    this.permissionGranted = false,
    this.devices = const [],
  });
}

/// Service komunikasi Printer Thermal Bluetooth ESC/POS (58mm / 80mm) & Share Struk Native.
class ThermalPrinterService {
  ThermalPrinterService._();

  static const MethodChannel _channel = MethodChannel('wahana_pos/printer');

  static Future<PairedPrintersScanResult> getPairedPrinters() async {
    try {
      final Map<dynamic, dynamic>? res = await _channel
          .invokeMapMethod<dynamic, dynamic>('getPairedPrinters')
          .timeout(const Duration(seconds: 10));

      if (res == null) {
        return const PairedPrintersScanResult();
      }

      final rawList = res['devices'];
      final devices = rawList is List
          ? rawList
              .whereType<Map>()
              .map(PairedBluetoothDevice.fromMap)
              .where((d) => d.address.isNotEmpty)
              .toList()
          : const <PairedBluetoothDevice>[];

      return PairedPrintersScanResult(
        supported: res['supported'] != false,
        enabled: res['enabled'] == true,
        permissionGranted: res['granted'] != false,
        devices: devices,
      );
    } on MissingPluginException {
      return const PairedPrintersScanResult(supported: false);
    } catch (_) {
      return const PairedPrintersScanResult();
    }
  }

  static Future<void> openBluetoothSettings() async {
    try {
      await _channel.invokeMethod<bool>('openBluetoothSettings');
    } catch (_) {}
  }

  static Future<({bool success, String message})> testConnection(
    String macAddress,
  ) async {
    try {
      final Map<dynamic, dynamic>? res = await _channel
          .invokeMapMethod<dynamic, dynamic>('testConnection', {
            'address': macAddress.trim(),
          })
          .timeout(const Duration(seconds: 12));

      if (res == null) {
        return (success: false, message: 'Tidak ada respons dari modul Bluetooth.');
      }
      return (
        success: res['success'] == true,
        message: (res['message'] ?? '').toString(),
      );
    } on TimeoutException {
      return (
        success: false,
        message: 'Waktu tunggu koneksi habis. Pastikan printer menyala.',
      );
    } on MissingPluginException {
      return (
        success: false,
        message: 'Fitur Bluetooth native hanya tersedia di perangkat Android.',
      );
    } catch (e) {
      return (success: false, message: 'Gangguan Bluetooth: $e');
    }
  }

  static Future<({bool success, String message})> printRawEscPos({
    required String macAddress,
    required Uint8List bytes,
  }) async {
    try {
      final Map<dynamic, dynamic>? res = await _channel
          .invokeMapMethod<dynamic, dynamic>('printBytes', {
            'address': macAddress.trim(),
            'bytes': bytes,
          })
          .timeout(const Duration(seconds: 18));

      if (res == null) {
        return (success: false, message: 'Tidak ada respons dari printer.');
      }
      return (
        success: res['success'] == true,
        message: (res['message'] ?? '').toString(),
      );
    } on TimeoutException {
      return (
        success: false,
        message: 'Koneksi ke printer timeout. Periksa daya & jarak printer.',
      );
    } on MissingPluginException {
      return (
        success: false,
        message: 'Fitur cetak Bluetooth hanya aktif pada perangkat HP Android.',
      );
    } catch (e) {
      return (success: false, message: 'Gagal mencetak struk: $e');
    }
  }

  static Future<bool> shareReceipt({
    required String text,
    required String subject,
    required String fileName,
    Uint8List? pngBytes,
  }) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('shareReceipt', {
        'text': text,
        'subject': subject,
        'fileName': fileName,
        'pngBytes': pngBytes,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  // ===========================================================================
  // GENERATOR BYTE STREAM ESC/POS (58mm = 32 kolom, 80mm = 48 kolom)
  // ===========================================================================

  static Uint8List buildTestPrintBytes({
    required String printerName,
    required String salesName,
    int paperWidthMm = 58,
  }) {
    final int cols = paperWidthMm == 80 ? 48 : 32;
    final _EscPosWriter w = _EscPosWriter(cols);

    w.init();
    w.alignCenter();
    w.bold(true);
    w.doubleHeight(true);
    w.writeln('WAHANA POS');
    w.doubleHeight(false);
    w.bold(false);
    w.writeln('TES KONEKSI PRINTER THERMAL');
    w.divider('=');
    w.alignLeft();
    w.keyValue('Printer', printerName);
    w.keyValue('Ukuran Kertas', '$paperWidthMm mm ($cols kol)');
    w.keyValue('Sales', salesName);
    w.divider('-');
    w.alignCenter();
    w.writeln('Printer siap digunakan untuk');
    w.writeln('mencetak struk Sales Order!');
    w.feed(4);

    return w.toBytes();
  }

  static Uint8List buildSoReceiptEscPosBytes(
    SoSubmitResult data, {
    int paperWidthMm = 58,
    String fallbackSalesName = '-',
    String fallbackSalesCode = '-',
  }) {
    final int cols = paperWidthMm == 80 ? 48 : 32;
    final _EscPosWriter w = _EscPosWriter(cols);
    final meta = data.receiptMeta;

    final String salesLabel =
        (data.salesName != '-' && data.salesName.trim().isNotEmpty)
            ? data.salesName
            : fallbackSalesName;
    final String salesCode =
        (data.salesCode != '-' && data.salesCode.trim().isNotEmpty)
            ? data.salesCode
            : fallbackSalesCode;
    final String dateTimeStr =
        (data.orderTime != '-' && data.orderTime.isNotEmpty)
            ? '${data.orderDate} ${data.orderTime}'
            : data.orderDate;

    // 1. Kop Struk Dinamis
    w.init();
    w.alignCenter();
    w.bold(true);
    w.writeln(_sanitizeAscii(meta.companyName));
    w.bold(false);
    if (meta.companySubtitle.isNotEmpty) {
      w.writeln(_sanitizeAscii(meta.companySubtitle));
    }
    if (meta.branchLabel.isNotEmpty) {
      w.writeln(_sanitizeAscii(meta.branchLabel));
    }
    w.divider('=');

    // 2. Informasi Dokumen & Outlet
    w.alignLeft();
    w.keyValue('No. SO', data.soNumber);
    w.keyValue('No. GD', data.gdNumber);
    w.keyValue('No. AR', data.arNumber);
    w.keyValue('Tanggal', dateTimeStr);
    w.keyValue(
      'Sales',
      salesCode != '-' ? '$salesLabel ($salesCode)' : salesLabel,
    );
    w.divider('-');
    w.bold(true);
    w.writeln('OUTLET: ${_sanitizeAscii(data.customerName)}');
    w.bold(false);
    w.writeln('Kode  : ${_sanitizeAscii(data.customerCode)}');
    if (data.programName != null && data.programName!.trim().isNotEmpty) {
      w.writeln('Promo : ${_sanitizeAscii(data.programName!)}');
    }
    w.divider('=');

    // 3. Daftar Item Rapi Dipisahkan per Tipe Item
    final Map<String, List<SoSubmitReceiptItem>> grouped = {};
    final Map<String, String> labels = {};
    for (final it in data.items) {
      grouped.putIfAbsent(it.typeKey, () => []).add(it);
      labels[it.typeKey] = it.typeLabel;
    }

    int idxGroup = 0;
    for (final entry in grouped.entries) {
      if (idxGroup > 0) {
        w.divider('-');
      }
      idxGroup++;
      final String groupTitle =
          '[ ${(labels[entry.key] ?? entry.key).toUpperCase()} ]';
      w.bold(true);
      w.writeln(_sanitizeAscii(groupTitle));
      w.bold(false);

      for (final item in entry.value) {
        w.writeln(_sanitizeAscii(item.name));
        final String leftSpec =
            '  ${item.quantity} x ${_rpPlain(item.unitPrice)}${item.isPromo ? " (P)" : ""}';
        final String rightSub = _rpPlain(item.subtotal);
        w.twoColumns(leftSpec, rightSub);
      }
    }

    w.divider('=');

    // 4. Ringkasan Total & Jatuh Tempo
    w.twoColumns('Total Qty', '${data.totalItems} item / ${data.totalQty} pcs');
    if (data.promoSaving > 0) {
      w.twoColumns('Subtotal Normal', _rp(data.normalSubtotal));
      w.twoColumns('Hemat Program', '-${_rp(data.promoSaving)}');
    }
    w.bold(true);
    w.twoColumns('TOTAL TAGIHAN', _rp(data.grandTotal));
    w.bold(false);
    w.twoColumns('Jatuh Tempo AR', data.dueDate);
    if (data.notes != null && data.notes!.trim().isNotEmpty) {
      w.divider('-');
      w.writeln('Catatan: ${_sanitizeAscii(data.notes!)}');
    }
    w.divider('-');

    // 5. Kolom Tanda Tangan Ringkas & Catatan Kaki
    w.twoColumns('   Diserahkan,', 'Diterima,   ');
    w.writeln('');
    w.writeln('');
    w.twoColumns(' ( Sales Kanvas )', '( Outlet ) ');
    w.divider('-');

    w.alignCenter();
    for (final line in meta.footerNote.split('\n')) {
      final clean = line.trim();
      if (clean.isNotEmpty) {
        w.writeln(_sanitizeAscii(clean));
      }
    }
    w.feed(4);

    return w.toBytes();
  }

  /// Format teks struk yang rapi untuk dibagikan ke WhatsApp, Telegram, Pesan/SMS, dll.
  static String formatShareableReceiptText(
    SoSubmitResult data, {
    String fallbackSalesName = '-',
    String fallbackSalesCode = '-',
  }) {
    final meta = data.receiptMeta;
    final String salesLabel =
        (data.salesName != '-' && data.salesName.trim().isNotEmpty)
            ? data.salesName
            : fallbackSalesName;
    final String salesCode =
        (data.salesCode != '-' && data.salesCode.trim().isNotEmpty)
            ? data.salesCode
            : fallbackSalesCode;
    final String dateTimeStr =
        (data.orderTime != '-' && data.orderTime.isNotEmpty)
            ? '${data.orderDate}, ${data.orderTime}'
            : data.orderDate;

    final StringBuffer sb = StringBuffer();
    sb.writeln('*${meta.companyName}*');
    sb.writeln(meta.branchLabel);
    sb.writeln('--------------------------------');
    sb.writeln('No. SO : ${data.soNumber}');
    sb.writeln('No. GD : ${data.gdNumber}');
    sb.writeln('No. AR : ${data.arNumber}');
    sb.writeln('Waktu  : $dateTimeStr');
    sb.writeln('Sales  : $salesLabel ($salesCode)');
    sb.writeln('Outlet : *${data.customerName}* (${data.customerCode})');
    if (data.programName != null && data.programName!.trim().isNotEmpty) {
      sb.writeln('Program: ${data.programName}');
    }
    sb.writeln('--------------------------------');

    final Map<String, List<SoSubmitReceiptItem>> grouped = {};
    final Map<String, String> labels = {};
    for (final it in data.items) {
      grouped.putIfAbsent(it.typeKey, () => []).add(it);
      labels[it.typeKey] = it.typeLabel;
    }

    for (final entry in grouped.entries) {
      sb.writeln('*[${(labels[entry.key] ?? entry.key).toUpperCase()}]*');
      for (final item in entry.value) {
        sb.writeln(
          '• ${item.name}\n  ${item.quantity} x ${_rp(item.unitPrice)} = *${_rp(item.subtotal)}*',
        );
      }
    }

    sb.writeln('--------------------------------');
    sb.writeln('Total Item : ${data.totalItems} jenis (${data.totalQty} pcs)');
    if (data.promoSaving > 0) {
      sb.writeln('Subtotal   : ${_rp(data.normalSubtotal)}');
      sb.writeln('Potongan   : -${_rp(data.promoSaving)}');
    }
    sb.writeln('*TOTAL TAGIHAN : ${_rp(data.grandTotal)}*');
    sb.writeln('Jatuh Tempo: ${data.dueDate}');
    sb.writeln('--------------------------------');
    sb.writeln(meta.footerNote);

    return sb.toString().trim();
  }

  static String _rpPlain(int amount) {
    final String digits = amount.abs().toString();
    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        sb.write('.');
      }
      sb.write(digits[i]);
    }
    return '${amount < 0 ? '-' : ''}$sb';
  }

  static String _rp(int amount) => 'Rp ${_rpPlain(amount)}';

  static String _sanitizeAscii(String input) {
    return input
        .replaceAll('•', '-')
        .replaceAll('→', '->')
        .replaceAll('×', 'x')
        .replaceAll('…', '...')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '');
  }
}

class _EscPosWriter {
  final int columns;
  final List<int> _buf = [];

  _EscPosWriter(this.columns);

  void init() {
    _buf.addAll(const [0x1B, 0x40]); // ESC @
  }

  void alignLeft() => _buf.addAll(const [0x1B, 0x61, 0x00]);
  void alignCenter() => _buf.addAll(const [0x1B, 0x61, 0x01]);

  void bold(bool on) => _buf.addAll([0x1B, 0x45, on ? 0x01 : 0x00]);

  void doubleHeight(bool on) => _buf.addAll([0x1D, 0x21, on ? 0x01 : 0x00]);

  void writeln(String text) {
    if (text.isEmpty) {
      _buf.add(0x0A);
      return;
    }
    for (final chunk in _wrapText(text, columns)) {
      _buf.addAll(ascii.encode(chunk));
      _buf.add(0x0A);
    }
  }

  void divider([String ch = '-']) {
    writeln(ch * columns);
  }

  void keyValue(String key, String value) {
    final String cleanKey = ThermalPrinterService._sanitizeAscii(key);
    final String cleanVal = ThermalPrinterService._sanitizeAscii(value);
    final String prefix = '${cleanKey.padRight(9)}: ';
    final int avail = columns - prefix.length;
    if (avail <= 6 || cleanVal.length <= avail) {
      writeln('$prefix$cleanVal');
    } else {
      writeln('$prefix${cleanVal.substring(0, avail)}');
      final String rest = cleanVal.substring(avail).trim();
      if (rest.isNotEmpty) {
        writeln('${' ' * prefix.length}$rest');
      }
    }
  }

  void twoColumns(String left, String right) {
    final String l = ThermalPrinterService._sanitizeAscii(left);
    final String r = ThermalPrinterService._sanitizeAscii(right);
    final int space = columns - l.length - r.length;
    if (space >= 1) {
      writeln('$l${' ' * space}$r');
    } else {
      final int maxLeft = columns - r.length - 1;
      if (maxLeft > 4) {
        writeln('${l.substring(0, maxLeft)} $r');
      } else {
        writeln(l);
        writeln(r.padLeft(columns));
      }
    }
  }

  void feed(int lines) {
    _buf.addAll([0x1B, 0x64, lines.clamp(1, 10)]);
  }

  List<String> _wrapText(String text, int width) {
    if (text.length <= width) return [text];
    final List<String> lines = [];
    String remaining = text;
    while (remaining.length > width) {
      int splitAt = remaining.lastIndexOf(' ', width);
      if (splitAt <= 0) splitAt = width;
      lines.add(remaining.substring(0, splitAt));
      remaining = remaining.substring(splitAt).trimLeft();
    }
    if (remaining.isNotEmpty) {
      lines.add(remaining);
    }
    return lines;
  }

  Uint8List toBytes() => Uint8List.fromList(_buf);
}
