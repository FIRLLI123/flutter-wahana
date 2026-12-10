import 'package:flutter/material.dart';

import 'dynamic_menu_icon.dart';

/// Definisi satu layer path (fill atau stroke) pada viewport 48 x 48 sesuai PRD Ikon Menu Ubin Gradien.
class GradientTileVectorLayer {
  final String pathData;
  final Color? fillColor;
  final Color? strokeColor;
  final double strokeWidth;
  final StrokeCap strokeCap;
  final StrokeJoin strokeJoin;

  const GradientTileVectorLayer({
    required this.pathData,
    this.fillColor,
    this.strokeColor,
    this.strokeWidth = 0.0,
    this.strokeCap = StrokeCap.butt,
    this.strokeJoin = StrokeJoin.miter,
  });
}

class GradientTileSpec {
  final String id;
  final Color startColor;
  final Color endColor;
  final List<GradientTileVectorLayer> layers;

  const GradientTileSpec({
    required this.id,
    required this.startColor,
    required this.endColor,
    required this.layers,
  });
}

/// Katalog 8 Ikon Menu Ubin Gradien (Bagian 3 & Bagian 4 PRD) — path 48 x 48 persis dari PRD.
class GradientTileCatalog {
  GradientTileCatalog._();

  // --- Token Warna Ubin (Bagian 3 PRD) ---
  static const Color tileOrderStart = Color(0xFF8A1538);
  static const Color tileOrderEnd = Color(0xFFE0527A);

  static const Color tileStokStart = Color(0xFFE58A00);
  static const Color tileStokEnd = Color(0xFFFFC24D);

  static const Color tilePnlStart = Color(0xFF139A83);
  static const Color tilePnlEnd = Color(0xFF55D6AE);

  static const Color tileRiwayatStart = Color(0xFF6B3FA0);
  static const Color tileRiwayatEnd = Color(0xFFB07CE0);

  static const Color tileOutletStart = Color(0xFFC2185B);
  static const Color tileOutletEnd = Color(0xFFF06A91);

  static const Color tileKonsinyasiStart = Color(0xFF2563C9);
  static const Color tileKonsinyasiEnd = Color(0xFF6EA2F5);

  static const Color tileKunjunganStart = Color(0xFF0E8F9B);
  static const Color tileKunjunganEnd = Color(0xFF4FD0D8);

  static const Color tileMutasiStart = Color(0xFFD9541E);
  static const Color tileMutasiEnd = Color(0xFFFF9A5C);

  // 4.1 ic_menu_order
  static const GradientTileSpec order = GradientTileSpec(
    id: 'order',
    startColor: tileOrderStart,
    endColor: tileOrderEnd,
    layers: [
      GradientTileVectorLayer(
        pathData: 'M5,8h5l4.5,21h22',
        strokeColor: Color(0xC7FFFFFF),
        strokeWidth: 3.2,
        strokeCap: StrokeCap.round,
        strokeJoin: StrokeJoin.round,
      ),
      GradientTileVectorLayer(
        pathData:
            'M25.6,5H31.4A2.6,2.6 0 0 1 34,7.6V13.4A2.6,2.6 0 0 1 31.4,16H25.6A2.6,2.6 0 0 1 23,13.4V7.6A2.6,2.6 0 0 1 25.6,5Z',
        fillColor: Color(0xFFFFE9A8),
      ),
      GradientTileVectorLayer(
        pathData: 'M12,15h29l-4,14H15.5z',
        fillColor: Color(0xFFFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M22,17.5l0.8,9M29,17.5v9M36,17.5l-0.8,9',
        strokeColor: Color(0x33000000),
        strokeWidth: 2.2,
        strokeCap: StrokeCap.round,
      ),
      GradientTileVectorLayer(
        pathData: 'M15.4,37.5a3.6,3.6 0 1 0 7.2,0a3.6,3.6 0 1 0 -7.2,0Z',
        fillColor: Color(0xC7FFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M30.4,37.5a3.6,3.6 0 1 0 7.2,0a3.6,3.6 0 1 0 -7.2,0Z',
        fillColor: Color(0xC7FFFFFF),
      ),
    ],
  );

  // 4.2 ic_menu_stok
  static const GradientTileSpec stok = GradientTileSpec(
    id: 'stok',
    startColor: tileStokStart,
    endColor: tileStokEnd,
    layers: [
      GradientTileVectorLayer(
        pathData: 'M24,6l18,8l-18,8l-18,-8z',
        fillColor: Color(0x6BFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M6,14l18,8v20L6,34z',
        fillColor: Color(0xFFFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M42,14L24,22v20l18,-8z',
        fillColor: Color(0xC7FFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M17.5,9.2l18,8l-5.5,2.6l-18,-8z',
        fillColor: Color(0xFFFFE9A8),
      ),
    ],
  );

  // 4.3 ic_menu_pnl
  static const GradientTileSpec pnl = GradientTileSpec(
    id: 'pnl',
    startColor: tilePnlStart,
    endColor: tilePnlEnd,
    layers: [
      GradientTileVectorLayer(
        pathData:
            'M9.5,28H13.5A2.5,2.5 0 0 1 16,30.5V38.5A2.5,2.5 0 0 1 13.5,41H9.5A2.5,2.5 0 0 1 7,38.5V30.5A2.5,2.5 0 0 1 9.5,28Z',
        fillColor: Color(0x6BFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData:
            'M22,20H26A2.5,2.5 0 0 1 28.5,22.5V38.5A2.5,2.5 0 0 1 26,41H22A2.5,2.5 0 0 1 19.5,38.5V22.5A2.5,2.5 0 0 1 22,20Z',
        fillColor: Color(0xFFFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData:
            'M34.5,11H38.5A2.5,2.5 0 0 1 41,13.5V38.5A2.5,2.5 0 0 1 38.5,41H34.5A2.5,2.5 0 0 1 32,38.5V13.5A2.5,2.5 0 0 1 34.5,11Z',
        fillColor: Color(0xC7FFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M6,21l12,-8l8,5l15,-12',
        strokeColor: Color(0xFFFFE9A8),
        strokeWidth: 3.6,
        strokeCap: StrokeCap.round,
        strokeJoin: StrokeJoin.round,
      ),
      GradientTileVectorLayer(
        pathData: 'M33,6h9v9',
        strokeColor: Color(0xFFFFE9A8),
        strokeWidth: 3.6,
        strokeCap: StrokeCap.round,
        strokeJoin: StrokeJoin.round,
      ),
    ],
  );

  // 4.4 ic_menu_riwayat
  static const GradientTileSpec riwayat = GradientTileSpec(
    id: 'riwayat',
    startColor: tileRiwayatStart,
    endColor: tileRiwayatEnd,
    layers: [
      GradientTileVectorLayer(
        pathData: 'M13.5,27a13.5,13.5 0 1 0 27,0a13.5,13.5 0 1 0 -27,0Z',
        fillColor: Color(0x6BFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M10,27A17,17 0 1 0 15,15',
        strokeColor: Color(0xFFFFFFFF),
        strokeWidth: 4.0,
        strokeCap: StrokeCap.round,
      ),
      GradientTileVectorLayer(
        pathData: 'M8,20.5l1.5,-10.5l10,5z',
        fillColor: Color(0xFFFFE9A8),
      ),
      GradientTileVectorLayer(
        pathData: 'M27,19v9l6,4',
        strokeColor: Color(0xC7FFFFFF),
        strokeWidth: 3.2,
        strokeCap: StrokeCap.round,
        strokeJoin: StrokeJoin.round,
      ),
    ],
  );

  // 4.5 ic_menu_outlet
  static const GradientTileSpec outlet = GradientTileSpec(
    id: 'outlet',
    startColor: tileOutletStart,
    endColor: tileOutletEnd,
    layers: [
      GradientTileVectorLayer(
        pathData:
            'M11.5,21H36.5A2.5,2.5 0 0 1 39,23.5V38.5A2.5,2.5 0 0 1 36.5,41H11.5A2.5,2.5 0 0 1 9,38.5V23.5A2.5,2.5 0 0 1 11.5,21Z',
        fillColor: Color(0x6BFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M6,11h9L13.5,21H3z',
        fillColor: Color(0xFFFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M15,11h9L24,21H13.5z',
        fillColor: Color(0xC7FFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M24,11h9L34.5,21H24z',
        fillColor: Color(0xFFFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M33,11h9L45,21H34.5z',
        fillColor: Color(0xC7FFFFFF),
      ),
      GradientTileVectorLayer(
        pathData:
            'M22,28H27A2,2 0 0 1 29,30V39A2,2 0 0 1 27,41H22A2,2 0 0 1 20,39V30A2,2 0 0 1 22,28Z',
        fillColor: Color(0xC7FFFFFF),
      ),
      GradientTileVectorLayer(
        pathData:
            'M13.2,26H16.3A1.2,1.2 0 0 1 17.5,27.2V30.8A1.2,1.2 0 0 1 16.3,32H13.2A1.2,1.2 0 0 1 12,30.8V27.2A1.2,1.2 0 0 1 13.2,26Z',
        fillColor: Color(0xFFFFE9A8),
      ),
      GradientTileVectorLayer(
        pathData:
            'M32.7,26H35.8A1.2,1.2 0 0 1 37,27.2V30.8A1.2,1.2 0 0 1 35.8,32H32.7A1.2,1.2 0 0 1 31.5,30.8V27.2A1.2,1.2 0 0 1 32.7,26Z',
        fillColor: Color(0xFFFFE9A8),
      ),
    ],
  );

  // 4.6 ic_menu_konsinyasi
  static const GradientTileSpec konsinyasi = GradientTileSpec(
    id: 'konsinyasi',
    startColor: tileKonsinyasiStart,
    endColor: tileKonsinyasiEnd,
    layers: [
      GradientTileVectorLayer(
        pathData:
            'M8,27H19A3,3 0 0 1 22,30V39A3,3 0 0 1 19,42H8A3,3 0 0 1 5,39V30A3,3 0 0 1 8,27Z',
        fillColor: Color(0xFFFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData:
            'M29,27H40A3,3 0 0 1 43,30V39A3,3 0 0 1 40,42H29A3,3 0 0 1 26,39V30A3,3 0 0 1 29,27Z',
        fillColor: Color(0xC7FFFFFF),
      ),
      GradientTileVectorLayer(
        pathData:
            'M18.5,9H29.5A3,3 0 0 1 32.5,12V21A3,3 0 0 1 29.5,24H18.5A3,3 0 0 1 15.5,21V12A3,3 0 0 1 18.5,9Z',
        fillColor: Color(0x6BFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M9,33h8M30,33h8M19.5,15h9',
        strokeColor: Color(0xFFFFE9A8),
        strokeWidth: 2.6,
        strokeCap: StrokeCap.round,
      ),
    ],
  );

  // 4.7 ic_menu_kunjungan
  static const GradientTileSpec kunjungan = GradientTileSpec(
    id: 'kunjungan',
    startColor: tileKunjunganStart,
    endColor: tileKunjunganEnd,
    layers: [
      GradientTileVectorLayer(
        pathData:
            'M6.5,13H25.5A3.5,3.5 0 0 1 29,16.5V30.5A3.5,3.5 0 0 1 25.5,34H6.5A3.5,3.5 0 0 1 3,30.5V16.5A3.5,3.5 0 0 1 6.5,13Z',
        fillColor: Color(0xFFFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M29,20h8.5l7,8.5V34H29z',
        fillColor: Color(0xC7FFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M32,22.5h4.6l4.2,5.2H32z',
        fillColor: Color(0x6BFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M8,20h15',
        strokeColor: Color(0xFFFFE9A8),
        strokeWidth: 3.0,
        strokeCap: StrokeCap.round,
      ),
      GradientTileVectorLayer(
        pathData: 'M8.4,37a4.6,4.6 0 1 0 9.2,0a4.6,4.6 0 1 0 -9.2,0Z',
        fillColor: Color(0xEBFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M31.4,37a4.6,4.6 0 1 0 9.2,0a4.6,4.6 0 1 0 -9.2,0Z',
        fillColor: Color(0xEBFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M11.2,37a1.8,1.8 0 1 0 3.6,0a1.8,1.8 0 1 0 -3.6,0Z',
        fillColor: Color(0x33000000),
      ),
      GradientTileVectorLayer(
        pathData: 'M34.2,37a1.8,1.8 0 1 0 3.6,0a1.8,1.8 0 1 0 -3.6,0Z',
        fillColor: Color(0x33000000),
      ),
    ],
  );

  // 4.8 ic_menu_mutasi
  static const GradientTileSpec mutasi = GradientTileSpec(
    id: 'mutasi',
    startColor: tileMutasiStart,
    endColor: tileMutasiEnd,
    layers: [
      GradientTileVectorLayer(
        pathData: 'M7,16h25',
        strokeColor: Color(0xFFFFFFFF),
        strokeWidth: 5.0,
        strokeCap: StrokeCap.round,
      ),
      GradientTileVectorLayer(
        pathData: 'M30,7l12,9l-12,9z',
        fillColor: Color(0xFFFFFFFF),
      ),
      GradientTileVectorLayer(
        pathData: 'M41,32H16',
        strokeColor: Color(0xFFFFE9A8),
        strokeWidth: 5.0,
        strokeCap: StrokeCap.round,
      ),
      GradientTileVectorLayer(
        pathData: 'M18,23l-12,9l12,9z',
        fillColor: Color(0xFFFFE9A8),
      ),
    ],
  );

  /// Cocokkan preset dari `mobile-menus` web ke salah satu 8 ubin gradien PRD.
  /// Prioritas UTAMA selalu mengikuti `iconValue` yang dipilih admin di web;
  /// fallback ke `menuCode`/`menuTitle` hanya bila `iconValue` kosong.
  static GradientTileSpec? resolve({
    required String iconValue,
    String menuCode = '',
    String menuTitle = '',
  }) {
    final String key = iconValue.trim().toLowerCase();

    if (key.isNotEmpty) {
      switch (key) {
        case 'cart':
        case 'order':
          return order;
        case 'package':
        case 'stok':
          return stok;
        case 'pnl':
        case 'chart':
          return pnl;
        case 'history':
        case 'riwayat':
          return riwayat;
        case 'outlet':
        case 'store':
          return outlet;
        case 'consignment':
        case 'konsinyasi':
          return konsinyasi;
        case 'truck':
        case 'kunjungan':
          return kunjungan;
        case 'mutation':
        case 'mutasi':
          return mutasi;
        default:
          // Preset eksplisit lain (tag, voucher, orbit, wallet, perdana, dll.)
          // tidak boleh di-override oleh menuCode/menuTitle.
          return null;
      }
    }

    final String code = menuCode.trim().toLowerCase();
    final String title = menuTitle.trim().toLowerCase();

    if (code.contains('order') || title.contains('order')) return order;
    if (code.contains('konsinyasi') || code.contains('consign') || title.contains('konsinyasi')) {
      return konsinyasi;
    }
    if (code.contains('mutasi') || title.contains('mutasi')) return mutasi;
    if (code.contains('stok') || code.contains('stock') || title.contains('stok')) return stok;
    if (code.contains('pnl') || title.contains('pnl')) return pnl;
    if (code.contains('riwayat') || code.contains('history') || title.contains('riwayat') || title.contains('history')) {
      return riwayat;
    }
    if (code.contains('outlet') || title.contains('outlet')) return outlet;
    if (code.contains('kunjungan') || code.contains('visit') || title.contains('kunjungan')) {
      return kunjungan;
    }
    return null;
  }

  /// Warna gradien ubin untuk preset tambahan (1:1 sama dengan MobileMenuController::presetIcons di web).
  static (Color, Color) fallbackGradientFor(String iconValue) {
    switch (iconValue.trim().toLowerCase()) {
      case 'perdana':
        return (const Color(0xFFE58A00), const Color(0xFFFFC24D));
      case 'voucher':
        return (const Color(0xFFD97706), const Color(0xFFFBBF24));
      case 'orbit':
        return (const Color(0xFF1D4ED8), const Color(0xFF60A5FA));
      case 'receipt':
        return (const Color(0xFF8A1538), const Color(0xFFE0527A));
      case 'wallet':
        return (const Color(0xFF0F766E), const Color(0xFF34D399));
      case 'qr_code':
        return (const Color(0xFF475569), const Color(0xFF94A3B8));
      case 'map_pin':
        return (const Color(0xFF0E8F9B), const Color(0xFF4FD0D8));
      case 'users':
        return (const Color(0xFF6D28D9), const Color(0xFFA78BFA));
      case 'tag':
        return (const Color(0xFFBE185D), const Color(0xFFF472B6));
      case 'calendar':
        return (const Color(0xFF2563C9), const Color(0xFF6EA2F5));
      case 'refresh':
        return (const Color(0xFFD9541E), const Color(0xFFFF9A5C));
      case 'check_circle':
        return (const Color(0xFF139A83), const Color(0xFF55D6AE));
      case 'file_text':
        return (const Color(0xFF6B3FA0), const Color(0xFFB07CE0));
      case 'sparkles':
        return (const Color(0xFFC2185B), const Color(0xFFF06A91));
      default:
        return (tileOrderStart, tileOrderEnd);
    }
  }
}

/// Widget ubin gradien 44 x 44 dp (radius 13 dp, shadow #38252938, TL->BR) berisi gambar putih 28 x 28 dp.
class GradientTileMenuIcon extends StatelessWidget {
  final String iconType;
  final String iconValue;
  final String? resolvedSvgPath;
  final String menuCode;
  final String menuTitle;
  final double tileSize;
  final double glyphSize;

  const GradientTileMenuIcon({
    super.key,
    required this.iconType,
    required this.iconValue,
    this.resolvedSvgPath,
    this.menuCode = '',
    this.menuTitle = '',
    this.tileSize = 44.0,
    this.glyphSize = 28.0,
  });

  @override
  Widget build(BuildContext context) {
    final String normalizedType = iconType.trim().toUpperCase();

    // Bila admin web memakai IMAGE_URL custom -> tampilkan langsung di dalam ubin rapi
    if (normalizedType == 'IMAGE_URL' && iconValue.trim().isNotEmpty) {
      return ExcludeSemantics(
        child: Container(
          width: tileSize,
          height: tileSize,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13.0),
            color: const Color(0xFFFDE7ED),
            boxShadow: const [
              BoxShadow(
                color: Color(0x38252938),
                blurRadius: 6.0,
                offset: Offset(0.0, 3.0),
              ),
            ],
          ),
          padding: const EdgeInsets.all(6.0),
          child: Image.network(
            iconValue.trim(),
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const _GradientTileBox(
              spec: GradientTileCatalog.order,
              tileSize: 44.0,
              glyphSize: 28.0,
            ),
          ),
        ),
      );
    }

    // Jika cocok dengan 8 ikon PRD (Order, Stok, PNL, Riwayat, Outlet, Konsinyasi, Kunjungan, Mutasi)
    final GradientTileSpec? spec = normalizedType == 'SVG_PATH'
        ? null
        : GradientTileCatalog.resolve(
            iconValue: iconValue,
            menuCode: menuCode,
            menuTitle: menuTitle,
          );

    if (spec != null) {
      return ExcludeSemantics(
        child: _GradientTileBox(
          spec: spec,
          tileSize: tileSize,
          glyphSize: glyphSize,
        ),
      );
    }

    // Fallback untuk preset lain di web (tag, voucher, orbit, wallet, dll.) -> ubin gradien sesuai preset + ikon putih
    final (Color fbStart, Color fbEnd) =
        GradientTileCatalog.fallbackGradientFor(iconValue);
    return ExcludeSemantics(
      child: Container(
        width: tileSize,
        height: tileSize,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13.0),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [fbStart, fbEnd],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x38252938),
              blurRadius: 6.0,
              offset: Offset(0.0, 3.0),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: DynamicMenuIcon(
          iconType: iconType,
          iconValue: iconValue,
          resolvedSvgPath: resolvedSvgPath,
          size: glyphSize * 0.85,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _GradientTileBox extends StatelessWidget {
  final GradientTileSpec spec;
  final double tileSize;
  final double glyphSize;

  const _GradientTileBox({
    required this.spec,
    required this.tileSize,
    required this.glyphSize,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tileSize,
      height: tileSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13.0),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.startColor, spec.endColor],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x38252938),
            blurRadius: 6.0,
            offset: Offset(0.0, 3.0),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: SizedBox(
        width: glyphSize,
        height: glyphSize,
        child: CustomPaint(
          painter: _PrdVector48Painter(layers: spec.layers),
        ),
      ),
    );
  }
}

class _PrdVector48Painter extends CustomPainter {
  final List<GradientTileVectorLayer> layers;

  const _PrdVector48Painter({required this.layers});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final double sx = size.width / 48.0;
    final double sy = size.height / 48.0;

    canvas.save();
    canvas.scale(sx, sy);
    for (final GradientTileVectorLayer layer in layers) {
      final Path path = SvgPathParser.parse(layer.pathData);
      if (layer.fillColor != null) {
        final Paint fill = Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.fill
          ..color = layer.fillColor!;
        canvas.drawPath(path, fill);
      }
      if (layer.strokeColor != null && layer.strokeWidth > 0) {
        final Paint stroke = Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..color = layer.strokeColor!
          ..strokeWidth = layer.strokeWidth
          ..strokeCap = layer.strokeCap
          ..strokeJoin = layer.strokeJoin;
        canvas.drawPath(path, stroke);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PrdVector48Painter oldDelegate) {
    return oldDelegate.layers != layers;
  }
}

/// Animasi muncul ubin (Bagian 5 PRD):
/// Scale 70% -> 100% dengan Overshoot (300 ms) + fade 150 ms pertama,
/// mulai 120 ms setelah kartu, jeda 45 ms per tombol, hanya berjalan saat pertama tampil.
class GradientTileEntrance extends StatefulWidget {
  final Widget child;
  final int delayMs;
  final bool shouldAnimate;

  const GradientTileEntrance({
    super.key,
    required this.child,
    required this.delayMs,
    this.shouldAnimate = true,
  });

  @override
  State<GradientTileEntrance> createState() => _GradientTileEntranceState();
}

class _GradientTileEntranceState extends State<GradientTileEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _alphaAnim;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    // OvershootInterpolator(2f) ekuivalen kurva back-out lembut
    _scaleAnim = Tween<double>(begin: 0.70, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _alphaAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      final bool disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (disableAnimations || !widget.shouldAnimate) {
        _controller.value = 1.0;
        return;
      }
      if (widget.delayMs <= 0) {
        _controller.forward(from: 0.0);
      } else {
        Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
          if (mounted) _controller.forward(from: 0.0);
        });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _alphaAnim.value.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: _scaleAnim.value,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
