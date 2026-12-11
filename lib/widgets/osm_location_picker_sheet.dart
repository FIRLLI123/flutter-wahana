import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../services/location_service.dart';
import '../theme/wahana_colors.dart';

/// Picker Lokasi Interaktif berbasis OpenStreetMap (100% gratis, pure Dart,
/// tanpa API key dan tanpa paket eksternal).
/// Geser peta untuk memposisikan pin merah tepat di lokasi toko.
class OsmLocationPickerSheet extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;

  const OsmLocationPickerSheet({
    super.key,
    this.initialLat,
    this.initialLng,
  });

  static Future<({double latitude, double longitude})?> show(
    BuildContext context, {
    double? initialLat,
    double? initialLng,
  }) {
    return Navigator.of(context).push<({double latitude, double longitude})>(
      MaterialPageRoute<({double latitude, double longitude})>(
        fullscreenDialog: true,
        builder: (_) => OsmLocationPickerSheet(
          initialLat: initialLat,
          initialLng: initialLng,
        ),
      ),
    );
  }

  @override
  State<OsmLocationPickerSheet> createState() => _OsmLocationPickerSheetState();
}

class _OsmLocationPickerSheetState extends State<OsmLocationPickerSheet> {
  // Default fallback: Bogor, Jawa Barat
  static const double _defaultLat = -6.597147;
  static const double _defaultLng = 106.806039;
  static const double _tileSize = 256.0;

  late double _lat;
  late double _lng;
  int _zoom = 17;
  bool _locatingGps = false;
  String? _gpsInfo;

  @override
  void initState() {
    super.initState();
    if (widget.initialLat != null && widget.initialLng != null) {
      _lat = widget.initialLat!;
      _lng = widget.initialLng!;
    } else {
      _lat = _defaultLat;
      _lng = _defaultLng;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _locateMyGps(silent: true);
      });
    }
  }

  // Konversi Web Mercator (Lat/Lng -> World Pixel pada zoom z)
  double _lngToWorldX(double lng, int z) {
    final scale = _tileSize * math.pow(2, z);
    return (lng + 180.0) / 360.0 * scale;
  }

  double _latToWorldY(double lat, int z) {
    final clamped = lat.clamp(-85.05112878, 85.05112878);
    final rad = clamped * math.pi / 180.0;
    final sinLat = math.sin(rad);
    final scale = _tileSize * math.pow(2, z);
    return (0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi)) *
        scale;
  }

  double _worldXToLng(double wx, int z) {
    final scale = _tileSize * math.pow(2, z);
    final lng = (wx / scale) * 360.0 - 180.0;
    return lng.clamp(-180.0, 180.0);
  }

  double _worldYToLat(double wy, int z) {
    final scale = _tileSize * math.pow(2, z);
    final n = math.pi - 2.0 * math.pi * (wy / scale);
    final lat = 180.0 / math.pi * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
    return lat.clamp(-85.05112878, 85.05112878);
  }

  void _panByPixels(Offset delta) {
    final wx = _lngToWorldX(_lng, _zoom) - delta.dx;
    final wy = _latToWorldY(_lat, _zoom) - delta.dy;
    setState(() {
      _lng = _worldXToLng(wx, _zoom);
      _lat = _worldYToLat(wy, _zoom);
    });
  }

  void _zoomBy(int delta) {
    final next = (_zoom + delta).clamp(11, 19);
    if (next == _zoom) return;
    setState(() => _zoom = next);
  }

  Future<void> _locateMyGps({bool silent = false}) async {
    if (_locatingGps) return;
    setState(() {
      _locatingGps = true;
      _gpsInfo = null;
    });

    final snap = await LocationService.captureCurrentLocation();
    if (!mounted) return;

    if (snap.hasCoordinates) {
      setState(() {
        _lat = snap.latitude!;
        _lng = snap.longitude!;
        _zoom = 17;
        _locatingGps = false;
        _gpsInfo = snap.accuracy != null
            ? 'Akurasi GPS ±${snap.accuracy!.round()} m'
            : 'Lokasi GPS ditemukan';
      });
    } else {
      setState(() {
        _locatingGps = false;
        if (!silent) {
          _gpsInfo = 'GPS belum aktif. Geser peta secara manual.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WahanaColors.bg,
      appBar: AppBar(
        backgroundColor: WahanaColors.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: WahanaColors.ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Atur Lokasi Outlet',
              style: TextStyle(
                fontSize: 16.0,
                fontWeight: FontWeight.w800,
                color: WahanaColors.ink,
              ),
            ),
            Text(
              'Geser peta agar pin merah tepat di posisi toko',
              style: TextStyle(
                fontSize: 11.0,
                color: WahanaColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;

          final centerWx = _lngToWorldX(_lng, _zoom);
          final centerWy = _latToWorldY(_lat, _zoom);

          final topLeftWx = centerWx - width / 2.0;
          final topLeftWy = centerWy - height / 2.0;

          final startTileX = (topLeftWx / _tileSize).floor();
          final endTileX = ((topLeftWx + width) / _tileSize).floor();
          final startTileY = (topLeftWy / _tileSize).floor();
          final endTileY = ((topLeftWy + height) / _tileSize).floor();
          final maxTile = 1 << _zoom;

          final List<Widget> tiles = <Widget>[];
          for (int tx = startTileX; tx <= endTileX; tx++) {
            for (int ty = startTileY; ty <= endTileY; ty++) {
              if (ty < 0 || ty >= maxTile) continue;
              final wrappedX = ((tx % maxTile) + maxTile) % maxTile;
              final left = tx * _tileSize - topLeftWx;
              final top = ty * _tileSize - topLeftWy;
              final url =
                  'https://tile.openstreetmap.org/$_zoom/$wrappedX/$ty.png';

              tiles.add(
                Positioned(
                  left: left,
                  top: top,
                  width: _tileSize,
                  height: _tileSize,
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    headers: const {
                      'User-Agent': 'WahanaERP-Mobile/1.0 (OpenStreetMap)',
                    },
                    errorBuilder: (_, __, ___) => Container(
                      color: const Color(0xFFE2E8F0),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.map_outlined,
                        size: 20.0,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                ),
              );
            }
          }

          return Stack(
            children: [
              // Canvas Peta OpenStreetMap Interaktif (Geser / Pan)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (details) => _panByPixels(details.delta),
                  child: Container(
                    color: const Color(0xFFE5E7EB),
                    child: Stack(children: tiles),
                  ),
                ),
              ),

              // Pin tetap di tengah layar (ala Gojek / Grab)
              const IgnorePointer(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 36.0),
                    child: Icon(
                      Icons.location_on_rounded,
                      size: 46.0,
                      color: WahanaColors.maroon,
                      shadows: [
                        Shadow(
                          color: Color(0x55000000),
                          blurRadius: 8.0,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Atribusi OpenStreetMap (kiri atas)
              Positioned(
                left: 10.0,
                top: 10.0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 4.0,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.86),
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  child: Text(
                    '© OpenStreetMap • Zoom $_zoom',
                    style: const TextStyle(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w600,
                      color: WahanaColors.textPrimary,
                    ),
                  ),
                ),
              ),

              // Tombol Zoom & GPS Saya
              Positioned(
                right: 14.0,
                bottom: 168.0,
                child: Column(
                  children: [
                    _mapRoundBtn(
                      icon: Icons.add_rounded,
                      tooltip: 'Perbesar',
                      onTap: () => _zoomBy(1),
                    ),
                    const SizedBox(height: 8.0),
                    _mapRoundBtn(
                      icon: Icons.remove_rounded,
                      tooltip: 'Perkecil',
                      onTap: () => _zoomBy(-1),
                    ),
                    const SizedBox(height: 12.0),
                    _mapRoundBtn(
                      icon: _locatingGps
                          ? Icons.hourglass_top_rounded
                          : Icons.my_location_rounded,
                      tooltip: 'Gunakan Lokasi GPS Saya',
                      accent: true,
                      onTap: _locatingGps ? null : () => _locateMyGps(),
                    ),
                  ],
                ),
              ),

              // Panel Bawah: Koordinat & Konfirmasi
              Positioned(
                left: 14.0,
                right: 14.0,
                bottom: MediaQuery.of(context).padding.bottom + 14.0,
                child: Container(
                  padding: const EdgeInsets.all(14.0),
                  decoration: BoxDecoration(
                    color: WahanaColors.white,
                    borderRadius: BorderRadius.circular(20.0),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x28171923),
                        blurRadius: 16.0,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7.0),
                            decoration: BoxDecoration(
                              color: WahanaColors.maroon.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10.0),
                            ),
                            child: const Icon(
                              Icons.pin_drop_rounded,
                              size: 18.0,
                              color: WahanaColors.maroon,
                            ),
                          ),
                          const SizedBox(width: 10.0),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Koordinat Terpilih (OpenStreetMap)',
                                  style: TextStyle(
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.w600,
                                    color: WahanaColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  '${_lat.toStringAsFixed(6)}, ${_lng.toStringAsFixed(6)}',
                                  style: const TextStyle(
                                    fontSize: 13.0,
                                    fontWeight: FontWeight.w800,
                                    color: WahanaColors.ink,
                                  ),
                                ),
                                if (_gpsInfo != null)
                                  Text(
                                    _gpsInfo!,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: WahanaColors.maroon,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12.0),
                      SizedBox(
                        height: 46.0,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: WahanaColors.maroon,
                            foregroundColor: WahanaColors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.0),
                            ),
                          ),
                          onPressed: () => Navigator.of(context).pop(
                            (latitude: _lat, longitude: _lng),
                          ),
                          icon: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 18.0,
                          ),
                          label: const Text(
                            'Gunakan Lokasi Ini',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _mapRoundBtn({
    required IconData icon,
    required String tooltip,
    VoidCallback? onTap,
    bool accent = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: accent ? WahanaColors.maroon : WahanaColors.white,
        elevation: 4.0,
        borderRadius: BorderRadius.circular(13.0),
        child: InkWell(
          borderRadius: BorderRadius.circular(13.0),
          onTap: onTap,
          child: SizedBox(
            width: 44.0,
            height: 44.0,
            child: Icon(
              icon,
              size: 21.0,
              color: accent ? WahanaColors.white : WahanaColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
