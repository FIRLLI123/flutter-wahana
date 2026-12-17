import 'dart:io';

import 'package:flutter/material.dart';

import '../config/app_version.dart';
import '../services/app_update_service.dart';

/// Dialog In-App Force / Optional Update APK Velo Force (Opsi A).
/// Mendukung download langsung dengan progress bar 0%-100% + auto buka Android Package Installer.
class ForceUpdateDialog extends StatefulWidget {
  final AppReleaseInfo release;

  const ForceUpdateDialog({
    super.key,
    required this.release,
  });

  /// Tampilkan dialog update bila belum sedang tampil.
  /// Mengembalikan `true` jika user boleh lanjut (hanya pada mode opsional).
  static Future<bool> showIfNeeded(
    BuildContext context, {
    bool respectOptionalDismiss = false,
  }) async {
    if (AppUpdateService.isDialogShowing) return true;
    final release = await AppUpdateService.checkForUpdate(
      respectOptionalDismiss: respectOptionalDismiss,
    );
    if (release == null || !context.mounted) return true;

    AppUpdateService.setDialogShowing(true);
    try {
      final bool? canContinue = await showDialog<bool>(
        context: context,
        barrierDismissible: !release.isForceUpdate,
        builder: (_) => ForceUpdateDialog(release: release),
      );
      if (!release.isForceUpdate && canContinue == true) {
        AppUpdateService.markOptionalDismissed();
        return true;
      }
      return !release.isForceUpdate;
    } finally {
      AppUpdateService.setDialogShowing(false);
    }
  }

  /// Dipanggil otomatis oleh ApiClient saat server membalas HTTP 426 (Force Update di tengah jam kerja).
  static void showFromGlobalInterceptor(AppReleaseInfo release) {
    if (AppUpdateService.isDialogShowing) return;
    final ctx = AppUpdateService.navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;

    AppUpdateService.setDialogShowing(true);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final liveCtx = AppUpdateService.navigatorKey.currentContext;
      if (liveCtx == null || !liveCtx.mounted) {
        AppUpdateService.setDialogShowing(false);
        return;
      }
      try {
        await showDialog<bool>(
          context: liveCtx,
          barrierDismissible: !release.isForceUpdate,
          builder: (_) => ForceUpdateDialog(release: release),
        );
      } finally {
        AppUpdateService.setDialogShowing(false);
      }
    });
  }

  @override
  State<ForceUpdateDialog> createState() => _ForceUpdateDialogState();
}

class _ForceUpdateDialogState extends State<ForceUpdateDialog> {
  bool _downloading = false;
  double _progress = 0.0;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedPath;
  String? _statusMessage;
  bool _needsInstallPermission = false;

  String _formatMb(int bytes) {
    if (bytes <= 0) return '0 MB';
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }

  Future<void> _startDownloadOrInstall() async {
    if (_downloading) return;

    // Jika file APK sudah selesai diunduh sebelumnya (misal habis buka izin Install Unknown Apps)
    if (_downloadedPath != null && await File(_downloadedPath!).exists()) {
      await _launchInstaller(_downloadedPath!);
      return;
    }

    setState(() {
      _downloading = true;
      _progress = 0.0;
      _receivedBytes = 0;
      _totalBytes = widget.release.fileSize;
      _statusMessage = null;
      _needsInstallPermission = false;
    });

    try {
      final path = await AppUpdateService.downloadApk(
        widget.release,
        onProgress: (pct, received, total) {
          if (!mounted) return;
          setState(() {
            _progress = pct;
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _downloading = false;
        _progress = 1.0;
        _downloadedPath = path;
      });

      await _launchInstaller(path);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _statusMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _launchInstaller(String apkPath) async {
    final bool canInstall = await AppUpdateService.canInstallPackages();
    if (!canInstall) {
      if (!mounted) return;
      setState(() {
        _needsInstallPermission = true;
        _statusMessage =
            'Aktifkan izin "Izinkan dari sumber ini" untuk Velo Force, lalu kembali dan tekan Install Sekarang.';
      });
      await AppUpdateService.openInstallPermissionSettings();
      return;
    }

    try {
      await AppUpdateService.triggerApkInstall(apkPath);
      if (!mounted) return;
      setState(() {
        _needsInstallPermission = false;
        _statusMessage =
            'Installer Android dibuka. Silakan tekan Install / Perbarui.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Gagal membuka installer: ${e.toString().replaceFirst('Exception: ', '')}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final rel = widget.release;
    final bool hasFile = _downloadedPath != null;
    final int pctInt = (_progress * 100).round().clamp(0, 100);

    return PopScope(
      canPop: !rel.isForceUpdate && !_downloading,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECDD6)),
              ),
              child: const Icon(
                Icons.system_update_rounded,
                color: Color(0xFF9E193E),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rel.isForceUpdate
                        ? 'Pembaruan Wajib Tersedia'
                        : 'Pembaruan Aplikasi Tersedia',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'v${AppVersion.version}  →  v${rel.versionName}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF9E193E),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rel.isForceUpdate
                  ? 'Silakan perbarui Velo Force ke versi terbaru untuk melanjutkan penggunaan aplikasi.'
                  : 'Versi terbaru Velo Force sudah tersedia untuk diunduh.',
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: Color(0xFF475569),
              ),
            ),
            if (rel.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Catatan Pembaruan:',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      rel.releaseNotes,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_downloading || hasFile) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: _downloading ? (_totalBytes > 0 ? _progress : null) : 1.0,
                  minHeight: 8,
                  backgroundColor: const Color(0xFFE2E8F0),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Color(0xFF9E193E)),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _downloading
                        ? 'Mengunduh... $pctInt%'
                        : 'Unduhan selesai (100%)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  if (_totalBytes > 0)
                    Text(
                      '${_formatMb(_receivedBytes)} / ${_formatMb(_totalBytes)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                ],
              ),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _needsInstallPermission
                      ? const Color(0xFFFFFBEB)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _needsInstallPermission
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFFCBD5E1),
                  ),
                ),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                    color: _needsInstallPermission
                        ? const Color(0xFF92400E)
                        : const Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (!rel.isForceUpdate && !_downloading)
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF64748B),
              ),
              child: const Text(
                'Nanti',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          SizedBox(
            width: rel.isForceUpdate ? double.infinity : null,
            child: ElevatedButton.icon(
              onPressed: _downloading ? null : _startDownloadOrInstall,
              icon: Icon(
                hasFile ? Icons.install_mobile_rounded : Icons.download_rounded,
                size: 18,
              ),
              label: Text(
                _downloading
                    ? 'Mengunduh...'
                    : (hasFile ? 'Install Sekarang' : 'Update Sekarang'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF9E193E),
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFCBD5E1),
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
