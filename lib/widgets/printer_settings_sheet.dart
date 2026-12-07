import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/session_manager.dart';
import '../services/thermal_printer_service.dart';
import '../theme/wahana_colors.dart';
import 'dots_loading_view.dart';
import 'neu_box.dart';

/// Bottom Sheet Pengaturan Printer Thermal Bluetooth:
/// Dipakai baik dari Tab Profil maupun langsung dari halaman Preview Struk SO.
class PrinterSettingsSheet extends StatefulWidget {
  final String salesName;

  const PrinterSettingsSheet({
    super.key,
    this.salesName = 'Sales WAHANA POS',
  });

  static Future<SavedPrinterConfig?> show(
    BuildContext context, {
    String salesName = 'Sales WAHANA POS',
  }) {
    return showModalBottomSheet<SavedPrinterConfig>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x66171923),
      builder: (_) => PrinterSettingsSheet(salesName: salesName),
    );
  }

  @override
  State<PrinterSettingsSheet> createState() => _PrinterSettingsSheetState();
}

class _PrinterSettingsSheetState extends State<PrinterSettingsSheet> {
  SavedPrinterConfig _saved = const SavedPrinterConfig(name: '', macAddress: '');
  PairedPrintersScanResult _scan = const PairedPrintersScanResult();

  bool _scanning = true;
  String? _connectingMac;
  bool _testingPrint = false;
  String? _statusMessage;
  bool _statusIsSuccess = true;

  @override
  void initState() {
    super.initState();
    _initSheet();
  }

  Future<void> _initSheet() async {
    final saved = await SessionManager.getSavedPrinter();
    if (!mounted) return;
    setState(() => _saved = saved);
    await _refreshPairedDevices();
  }

  Future<void> _refreshPairedDevices() async {
    setState(() {
      _scanning = true;
      _statusMessage = null;
    });
    final scan = await ThermalPrinterService.getPairedPrinters();
    if (!mounted) return;
    setState(() {
      _scan = scan;
      _scanning = false;
    });
  }

  Future<void> _changePaperWidth(int mm) async {
    HapticFeedback.selectionClick();
    final updated = SavedPrinterConfig(
      name: _saved.name,
      macAddress: _saved.macAddress,
      paperWidthMm: mm,
    );
    await SessionManager.savePrinter(updated);
    if (!mounted) return;
    setState(() => _saved = updated);
  }

  Future<void> _selectAndVerifyDevice(PairedBluetoothDevice dev) async {
    if (_connectingMac != null || _testingPrint) return;
    setState(() {
      _connectingMac = dev.address;
      _statusMessage = 'Menghubungkan ke ${dev.name}…';
      _statusIsSuccess = true;
    });

    final test = await ThermalPrinterService.testConnection(dev.address);
    if (!mounted) return;

    // Simpan perangkat pilihan (meskipun printer sedang standby/mati tetap bisa disimpan,
    // namun beri info jelas apakah koneksi aktif atau perlu menyalakan printer)
    final updated = SavedPrinterConfig(
      name: dev.name,
      macAddress: dev.address,
      paperWidthMm: _saved.paperWidthMm,
    );
    await SessionManager.savePrinter(updated);
    if (!mounted) return;

    HapticFeedback.lightImpact();
    setState(() {
      _saved = updated;
      _connectingMac = null;
      _statusIsSuccess = test.success;
      _statusMessage = test.success
          ? '${dev.name} terhubung & disimpan sebagai printer utama!'
          : '${dev.name} disimpan, namun saat ini belum merespons (${test.message})';
    });
  }

  Future<void> _runTestPrint() async {
    if (!_saved.isConfigured || _testingPrint || _connectingMac != null) return;
    setState(() {
      _testingPrint = true;
      _statusMessage = 'Mengirim struk tes ke ${_saved.name}…';
      _statusIsSuccess = true;
    });

    final bytes = ThermalPrinterService.buildTestPrintBytes(
      printerName: _saved.name,
      salesName: widget.salesName,
      paperWidthMm: _saved.paperWidthMm,
    );
    final res = await ThermalPrinterService.printRawEscPos(
      macAddress: _saved.macAddress,
      bytes: bytes,
    );

    if (!mounted) return;
    setState(() {
      _testingPrint = false;
      _statusIsSuccess = res.success;
      _statusMessage = res.message;
    });
  }

  Future<void> _disconnectPrinter() async {
    await SessionManager.clearSavedPrinter();
    if (!mounted) return;
    setState(() {
      _saved = SavedPrinterConfig(
        name: '',
        macAddress: '',
        paperWidthMm: _saved.paperWidthMm,
      );
      _statusIsSuccess = true;
      _statusMessage = 'Printer yang tersimpan telah dilepas.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.84,
      ),
      margin: const EdgeInsets.fromLTRB(10.0, 0.0, 10.0, 12.0),
      padding: const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 18.0),
      decoration: BoxDecoration(
        color: WahanaColors.bg,
        borderRadius: BorderRadius.circular(26.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 42.0,
              height: 4.5,
              decoration: BoxDecoration(
                color: WahanaColors.shadowDark,
                borderRadius: BorderRadius.circular(3.0),
              ),
            ),
          ),
          const SizedBox(height: 12.0),

          // Header Sheet
          Row(
            children: [
              NeuBox(
                style: NeuStyle.inset,
                radius: 14.0,
                width: 42.0,
                height: 42.0,
                margin: EdgeInsets.zero,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.print_rounded,
                  size: 21.0,
                  color: WahanaColors.maroon,
                ),
              ),
              const SizedBox(width: 11.0),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Printer Thermal Bluetooth',
                      style: TextStyle(
                        fontSize: 16.0,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.ink,
                      ),
                    ),
                    Text(
                      'Pilih perangkat printer kasir milikmu',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: WahanaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(_saved),
                icon: const Icon(
                  Icons.close_rounded,
                  color: WahanaColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10.0),

          // Ukuran Kertas (58mm vs 80mm)
          NeuBox(
            style: NeuStyle.inset,
            radius: 15.0,
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.all(4.5),
            child: Row(
              children: [
                _buildPaperOption(58, '58 mm (Kanvas)'),
                _buildPaperOption(80, '80 mm (Lebar)'),
              ],
            ),
          ),
          const SizedBox(height: 10.0),

          // Kartu Printer Tersimpan Saat Ini
          if (_saved.isConfigured)
            NeuBox(
              style: NeuStyle.dark,
              radius: 18.0,
              margin: const EdgeInsets.only(bottom: 10.0),
              padding: const EdgeInsets.all(13.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8.5,
                        height: 8.5,
                        decoration: const BoxDecoration(
                          color: Color(0xFF4ADE80),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7.0),
                      const Expanded(
                        child: Text(
                          'PRINTER AKTIF TERSIMPAN',
                          style: TextStyle(
                            fontSize: 10.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: Color(0xFF6EE7B7),
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _disconnectPrinter,
                        child: const Text(
                          'Lepas',
                          style: TextStyle(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w600,
                            color: WahanaColors.chartLine,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5.0),
                  Text(
                    _saved.name,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: WahanaColors.white,
                    ),
                  ),
                  Text(
                    'MAC: ${_saved.macAddress} • Kertas ${_saved.paperWidthMm} mm',
                    style: const TextStyle(
                      fontSize: 11.0,
                      color: WahanaColors.cardDarkCaption,
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _testingPrint ? null : _runTestPrint,
                          child: Container(
                            height: 36.0,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(11.0),
                              color: const Color(0x24FFFFFF),
                              border: Border.all(
                                color: const Color(0x38FFFFFF),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: _testingPrint
                                ? const SizedBox(
                                    height: 14.0,
                                    child: DotsLoadingView(
                                      color: WahanaColors.white,
                                    ),
                                  )
                                : const Text(
                                    'Tes Print Struk',
                                    style: TextStyle(
                                      fontSize: 12.0,
                                      fontWeight: FontWeight.w600,
                                      color: WahanaColors.white,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).pop(_saved),
                          child: Container(
                            height: 36.0,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(11.0),
                              gradient: const LinearGradient(
                                colors: [
                                  WahanaColors.pillStart,
                                  WahanaColors.pillEnd,
                                ],
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'Pakai Printer Ini',
                              style: TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w700,
                                color: WahanaColors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // Pesan Status Koneksi / Tes Print
          if (_statusMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 10.0),
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 8.5,
              ),
              decoration: BoxDecoration(
                color: _statusIsSuccess
                    ? const Color(0x181F6B45)
                    : const Color(0x18A0243C),
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Text(
                _statusMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _statusIsSuccess
                      ? WahanaColors.success
                      : WahanaColors.maroon,
                ),
              ),
            ),

          // Bar Judul Daftar Perangkat Bluetooth Ter-pairing
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Perangkat Bluetooth Ter-pairing',
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.ink,
                  ),
                ),
              ),
              GestureDetector(
                onTap: _scanning ? null : _refreshPairedDevices,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6.0, vertical: 4.0),
                  child: Text(
                    'Refresh',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: WahanaColors.maroon,
                    ),
                  ),
                ),
              ),
              const Text('•', style: TextStyle(color: WahanaColors.shadowDark)),
              GestureDetector(
                onTap: ThermalPrinterService.openBluetoothSettings,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6.0, vertical: 4.0),
                  child: Text(
                    'Pairing Baru',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: WahanaColors.maroon,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6.0),

          // Daftar Perangkat
          Flexible(
            child: _scanning
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28.0),
                    child: Center(
                      child: SizedBox(
                        height: 20.0,
                        child: DotsLoadingView(color: WahanaColors.maroon),
                      ),
                    ),
                  )
                : !_scan.permissionGranted
                    ? _buildInfoBox(
                        'Izin Bluetooth belum diberikan. Izinkan akses perangkat terdekat agar daftar printer muncul.',
                      )
                    : !_scan.enabled
                        ? _buildInfoBox(
                            'Bluetooth HP sedang non-aktif. Nyalakan Bluetooth lalu tekan Refresh.',
                          )
                        : _scan.devices.isEmpty
                            ? _buildInfoBox(
                                'Belum ada printer yang di-pairing di HP ini. Tekan "Pairing Baru" untuk menyambungkan printer thermal pertama kali.',
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: _scan.devices.length,
                                itemBuilder: (context, index) {
                                  final dev = _scan.devices[index];
                                  final bool isSelected =
                                      dev.address == _saved.macAddress;
                                  final bool isConnecting =
                                      _connectingMac == dev.address;

                                  return NeuBox(
                                    style: NeuStyle.raised,
                                    radius: 15.0,
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 5.0,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13.0,
                                      vertical: 11.0,
                                    ),
                                    interactive: true,
                                    onTap: () => _selectAndVerifyDevice(dev),
                                    child: Row(
                                      children: [
                                        Icon(
                                          dev.isPrinter
                                              ? Icons.print_rounded
                                              : Icons.bluetooth_rounded,
                                          size: 20.0,
                                          color: isSelected
                                              ? WahanaColors.success
                                              : WahanaColors.maroon,
                                        ),
                                        const SizedBox(width: 11.0),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                dev.name,
                                                style: const TextStyle(
                                                  fontSize: 13.0,
                                                  fontWeight: FontWeight.w600,
                                                  color: WahanaColors.ink,
                                                ),
                                              ),
                                              Text(
                                                dev.address,
                                                style: const TextStyle(
                                                  fontSize: 11.0,
                                                  color: WahanaColors
                                                      .textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isConnecting)
                                          const SizedBox(
                                            width: 44.0,
                                            height: 16.0,
                                            child: DotsLoadingView(
                                              color: WahanaColors.maroon,
                                            ),
                                          )
                                        else if (isSelected)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8.0,
                                              vertical: 3.0,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0x1E1F6B45),
                                              borderRadius:
                                                  BorderRadius.circular(8.0),
                                            ),
                                            child: const Text(
                                              'Dipilih',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: WahanaColors.success,
                                              ),
                                            ),
                                          )
                                        else
                                          const Text(
                                            'Pilih',
                                            style: TextStyle(
                                              fontSize: 12.0,
                                              fontWeight: FontWeight.w600,
                                              color: WahanaColors.maroon,
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaperOption(int mm, String label) {
    final bool selected = _saved.paperWidthMm == mm;
    return Expanded(
      child: GestureDetector(
        onTap: () => _changePaperWidth(mm),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11.0),
            gradient: selected
                ? const LinearGradient(
                    colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                  )
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? WahanaColors.white : WahanaColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoBox(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18.0),
      child: NeuBox(
        style: NeuStyle.inset,
        radius: 16.0,
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(16.0),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12.0,
            height: 1.45,
            color: WahanaColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
