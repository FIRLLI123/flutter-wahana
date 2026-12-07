import 'package:flutter/material.dart';

import '../theme/wahana_colors.dart';
import 'wahana_icons.dart';

/// Renderer Ikon Menu Dinamis (3 Mode tanpa perlu update APK):
/// 1) PRESET     -> Nama preset (atau resolved_svg_path dari backend bila preset baru ditambahkan di server)
/// 2) SVG_PATH   -> String path atribut d="..." viewport 24x24 yang digambar langsung ke Canvas Flutter
/// 3) IMAGE_URL  -> Gambar ikon dari jaringan (http/https) dengan fallback aman.
class DynamicMenuIcon extends StatelessWidget {
  final String iconType;
  final String iconValue;
  final String? resolvedSvgPath;
  final double size;
  final Color color;
  final bool illustrated;

  const DynamicMenuIcon({
    super.key,
    required this.iconType,
    required this.iconValue,
    this.resolvedSvgPath,
    this.size = 24.0,
    this.color = WahanaColors.primary,
    this.illustrated = false,
  });

  static const Map<String, String> _localPresetPaths = {
    'cart': 'M3,4 H5 L7.5,15 H18 L20.5,7 H6 M9,19 h0.1 M17,19 h0.1',
    'package': 'M4,8 L12,4 L20,8 V16 L12,20 L4,16 Z M4,8 L12,12 L20,8 M12,12 V20',
    'pnl': 'M4,5 V19 H20 M7,14 L11,10 L14,13 L19,7 M16,7 H19 V10',
    'history': 'M5,8 C6.5,5.5 9,4 12,4 C16.4,4 20,7.6 20,12 S16.4,20 12,20 C8,20 4.8,17 4.1,13.5 M5,4 V8 H9 M12,8 V12 L15,14',
    'outlet': 'M4,9 L5.5,4 H18.5 L20,9 M4,9 C4,10.6 5.3,12 7,12 C8.7,12 10,10.6 10,9 C10,10.6 11.3,12 13,12 C14.7,12 16,10.6 16,9 C16,10.6 17.3,12 19,12 C19.4,12 19.7,11.9 20,11.7 M5,12 V20 H19 V12 M10,20 V15 H14 V20',
    'perdana': 'M6,3 H14 L18,7 V21 H6 Z M9,12 H15 V18 H9 Z',
    'voucher': 'M3,7 H21 V10 C18.5,10 18.5,14 21,14 V17 H3 V14 C5.5,14 5.5,10 3,10 Z M14,9 V15',
    'orbit': 'M5,14 H19 V20 H5 Z M8,14 V6 M16,14 V6 M8,17 h0.1',
    'receipt': 'M5,3 H19 V21 L16,19 L14,21 L12,19 L10,21 L8,19 L5,21 Z M9,8 H15 M9,12 H15',
    'wallet': 'M4,7 H19 C20.1,7 21,7.9 21,9 V18 C21,19.1 20.1,20 19,20 H5 C3.9,20 3,19.1 3,18 V7 C3,5.3 4.3,4 6,4 H18 M17,13.5 h0.1',
    'truck': 'M3,6 H14 V16 H3 Z M14,9 H18 L21,12 V16 H14 Z M7,18 a2,2 0 1 1 0,0.01 M17,18 a2,2 0 1 1 0,0.01',
    'qr_code': 'M4,4 H9 V9 H4 Z M15,4 H20 V9 H15 Z M4,15 H9 V20 H4 Z M15,15 H17 V17 H15 Z M18,18 H20 V20 H18 Z M15,20 H17 M20,15 V17',
    'map_pin': 'M12,21 C12,21 19,15.2 19,10 C19,6.1 15.9,3 12,3 S5,6.1 5,10 C5,15.2 12,21 12,21 Z M12,7.5 a2.5,2.5 0 1 1 0,5 a2.5,2.5 0 1 1 0,-5 Z',
    'users': 'M9,5 a3.5,3.5 0 1 1 0,7 a3.5,3.5 0 1 1 0,-7 Z M3,19 C3,16 5.7,14.5 9,14.5 S15,16 15,19 M16,6 a3,3 0 0 1 0,6 M17,14.8 C19.3,15.3 21,16.7 21,19',
    'tag': 'M3,12 V4 H11 L20,13 L13,20 Z M7.5,7.5 h0.1',
    'calendar': 'M4,6 H20 V20 H4 Z M8,3 V7 M16,3 V7 M4,10 H20',
    'refresh': 'M20,11 C19.5,6.8 16,4 12,4 C8.5,4 5.5,6.2 4.4,9.5 M4,5 V9.5 H8.5 M4,13 C4.5,17.2 8,20 12,20 C15.5,20 18.5,17.8 19.6,14.5 M20,19 V14.5 H15.5',
    'check_circle': 'M12,3 a9,9 0 1 1 0,18 a9,9 0 1 1 0,-18 Z M8.5,12.5 L11,15 L16,9.5',
    'file_text': 'M6,3 H14 L19,8 V21 H6 Z M14,3 V8 H19 M9,13 H15 M9,17 H13',
    'sparkles': 'M12,3 L14,8.5 L19.5,10.5 L14,12.5 L12,18 L10,12.5 L4.5,10.5 L10,8.5 Z M19,16 L19.8,18.2 L22,19 L19.8,19.8 L19,22 L18.2,19.8 L16,19 L18.2,18.2 Z',
  };

  @override
  Widget build(BuildContext context) {
    final String normalizedType = iconType.trim().toUpperCase();

    if (normalizedType == 'IMAGE_URL' && iconValue.trim().isNotEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: Image.network(
          iconValue.trim(),
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => WahanaIcon(
            WahanaIconType.packageBox,
            size: size,
            color: color,
          ),
        ),
      );
    }

    String svgPath = '';
    if (normalizedType == 'SVG_PATH') {
      svgPath = iconValue.trim();
    } else if (resolvedSvgPath != null && resolvedSvgPath!.trim().isNotEmpty) {
      svgPath = resolvedSvgPath!.trim();
    } else {
      final String key = iconValue.trim().toLowerCase();
      svgPath = _localPresetPaths[key] ?? _localPresetPaths['package']!;
    }

    if (illustrated) {
      return _IllustratedMenuBadge(
        presetKey: iconValue.trim().toLowerCase(),
        svgPath: svgPath,
        size: size,
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SvgStrokeIconPainter(
          pathData: svgPath,
          color: color,
        ),
      ),
    );
  }
}

/// Lencana ikon bergambar multi-warna (duotone/ilustrasi lembut) untuk preset menu Dashboard.
class _IllustratedMenuBadge extends StatelessWidget {
  final String presetKey;
  final String svgPath;
  final double size;

  const _IllustratedMenuBadge({
    required this.presetKey,
    required this.svgPath,
    required this.size,
  });

  static ({Color bgStart, Color bgEnd, Color fg, Color dot}) _paletteFor(
    String key,
  ) {
    switch (key) {
      case 'cart':
      case 'order':
        return (
          bgStart: const Color(0xFFFFE5EE),
          bgEnd: const Color(0xFFFCD1DF),
          fg: const Color(0xFF8A1538),
          dot: const Color(0xFFF06A91),
        );
      case 'package':
      case 'stok':
      case 'perdana':
        return (
          bgStart: const Color(0xFFFFF1DD),
          bgEnd: const Color(0xFFFDE0B8),
          fg: const Color(0xFFB45309),
          dot: const Color(0xFFF59E0B),
        );
      case 'pnl':
      case 'chart':
        return (
          bgStart: const Color(0xFFE0F7EE),
          bgEnd: const Color(0xFFC2EEDB),
          fg: const Color(0xFF0F766E),
          dot: const Color(0xFF10B981),
        );
      case 'history':
      case 'calendar':
        return (
          bgStart: const Color(0xFFE6EEFF),
          bgEnd: const Color(0xFFCFDEFF),
          fg: const Color(0xFF1D4ED8),
          dot: const Color(0xFF60A5FA),
        );
      case 'outlet':
      case 'store':
        return (
          bgStart: const Color(0xFFF2E8FF),
          bgEnd: const Color(0xFFE2CCFF),
          fg: const Color(0xFF6D28D9),
          dot: const Color(0xFFA78BFA),
        );
      case 'truck':
      case 'map_pin':
        return (
          bgStart: const Color(0xFFE0F2FE),
          bgEnd: const Color(0xFFBAE6FD),
          fg: const Color(0xFF0369A1),
          dot: const Color(0xFF38BDF8),
        );
      case 'refresh':
      case 'swap':
        return (
          bgStart: const Color(0xFFFCE7F3),
          bgEnd: const Color(0xFFFBCFE8),
          fg: const Color(0xFF9D174D),
          dot: const Color(0xFFF472B6),
        );
      case 'wallet':
      case 'voucher':
      case 'receipt':
        return (
          bgStart: const Color(0xFFFEF3C7),
          bgEnd: const Color(0xFFFDE68A),
          fg: const Color(0xFF92400E),
          dot: const Color(0xFFD97706),
        );
      default:
        return (
          bgStart: const Color(0xFFFDE7ED),
          bgEnd: const Color(0xFFFAD0DC),
          fg: WahanaColors.primary,
          dot: WahanaColors.accent,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _paletteFor(presetKey);
    final double boxSize = size + 10.0;
    return Container(
      width: boxSize,
      height: boxSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11.0),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.bgStart, p.bgEnd],
        ),
        border: Border.all(
          color: p.dot.withValues(alpha: 0.28),
          width: 1.0,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 3.0,
            right: 4.0,
            child: Container(
              width: 6.0,
              height: 6.0,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.dot.withValues(alpha: 0.45),
              ),
            ),
          ),
          SizedBox(
            width: size * 0.84,
            height: size * 0.84,
            child: CustomPaint(
              painter: _SvgStrokeIconPainter(
                pathData: svgPath,
                color: p.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SvgStrokeIconPainter extends CustomPainter {
  final String pathData;
  final Color color;

  const _SvgStrokeIconPainter({
    required this.pathData,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || pathData.isEmpty) return;

    final Path path = SvgPathParser.parse(pathData);
    final double sx = size.width / 24.0;
    final double sy = size.height / 24.0;

    final Paint paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.scale(sx, sy);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SvgStrokeIconPainter oldDelegate) {
    return oldDelegate.pathData != pathData || oldDelegate.color != color;
  }
}

/// Parser murni Dart untuk string atribut d="..." SVG (M, L, H, V, C, S, Q, T, A, Z huruf besar & kecil).
class SvgPathParser {
  SvgPathParser._();

  static final RegExp _tokenRegex = RegExp(
    r'([MmLlHhVvCcSsQqTtAaZz])|([+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)',
  );

  static Path parse(String d) {
    final Path path = Path();
    if (d.trim().isEmpty) return path;

    final List<String> tokens = _tokenRegex
        .allMatches(d)
        .map((m) => m.group(0)!)
        .toList(growable: false);

    int idx = 0;
    String cmd = '';
    double cx = 0.0;
    double cy = 0.0;
    double startX = 0.0;
    double startY = 0.0;
    double lastCtrlX = 0.0;
    double lastCtrlY = 0.0;
    String prevCmd = '';

    bool isCommand(String t) {
      final int code = t.codeUnitAt(0);
      return (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
    }

    double nextNum() {
      if (idx >= tokens.length) return 0.0;
      return double.tryParse(tokens[idx++]) ?? 0.0;
    }

    bool hasMoreNumbers() {
      return idx < tokens.length && !isCommand(tokens[idx]);
    }

    while (idx < tokens.length) {
      if (isCommand(tokens[idx])) {
        cmd = tokens[idx++];
      } else if (cmd.isEmpty) {
        idx++;
        continue;
      }

      switch (cmd) {
        case 'M':
          cx = nextNum();
          cy = nextNum();
          startX = cx;
          startY = cy;
          path.moveTo(cx, cy);
          prevCmd = 'M';
          cmd = 'L';
          break;

        case 'm':
          cx += nextNum();
          cy += nextNum();
          startX = cx;
          startY = cy;
          path.moveTo(cx, cy);
          prevCmd = 'm';
          cmd = 'l';
          break;

        case 'L':
          cx = nextNum();
          cy = nextNum();
          path.lineTo(cx, cy);
          prevCmd = 'L';
          break;

        case 'l':
          cx += nextNum();
          cy += nextNum();
          path.lineTo(cx, cy);
          prevCmd = 'l';
          break;

        case 'H':
          cx = nextNum();
          path.lineTo(cx, cy);
          prevCmd = 'H';
          break;

        case 'h':
          cx += nextNum();
          path.lineTo(cx, cy);
          prevCmd = 'h';
          break;

        case 'V':
          cy = nextNum();
          path.lineTo(cx, cy);
          prevCmd = 'V';
          break;

        case 'v':
          cy += nextNum();
          path.lineTo(cx, cy);
          prevCmd = 'v';
          break;

        case 'C':
          final double x1 = nextNum();
          final double y1 = nextNum();
          final double x2 = nextNum();
          final double y2 = nextNum();
          cx = nextNum();
          cy = nextNum();
          path.cubicTo(x1, y1, x2, y2, cx, cy);
          lastCtrlX = x2;
          lastCtrlY = y2;
          prevCmd = 'C';
          break;

        case 'c':
          final double x1 = cx + nextNum();
          final double y1 = cy + nextNum();
          final double x2 = cx + nextNum();
          final double y2 = cy + nextNum();
          cx += nextNum();
          cy += nextNum();
          path.cubicTo(x1, y1, x2, y2, cx, cy);
          lastCtrlX = x2;
          lastCtrlY = y2;
          prevCmd = 'c';
          break;

        case 'S':
        case 's':
          final bool rel = cmd == 's';
          final bool hadCubic = prevCmd == 'C' ||
              prevCmd == 'c' ||
              prevCmd == 'S' ||
              prevCmd == 's';
          final double x1 = hadCubic ? (2.0 * cx - lastCtrlX) : cx;
          final double y1 = hadCubic ? (2.0 * cy - lastCtrlY) : cy;
          final double x2 = (rel ? cx : 0.0) + nextNum();
          final double y2 = (rel ? cy : 0.0) + nextNum();
          cx = (rel ? cx : 0.0) + nextNum();
          cy = (rel ? cy : 0.0) + nextNum();
          path.cubicTo(x1, y1, x2, y2, cx, cy);
          lastCtrlX = x2;
          lastCtrlY = y2;
          prevCmd = cmd;
          break;

        case 'Q':
        case 'q':
          final bool rel = cmd == 'q';
          final double x1 = (rel ? cx : 0.0) + nextNum();
          final double y1 = (rel ? cy : 0.0) + nextNum();
          cx = (rel ? cx : 0.0) + nextNum();
          cy = (rel ? cy : 0.0) + nextNum();
          path.quadraticBezierTo(x1, y1, cx, cy);
          lastCtrlX = x1;
          lastCtrlY = y1;
          prevCmd = cmd;
          break;

        case 'T':
        case 't':
          final bool rel = cmd == 't';
          final bool hadQuad = prevCmd == 'Q' ||
              prevCmd == 'q' ||
              prevCmd == 'T' ||
              prevCmd == 't';
          final double x1 = hadQuad ? (2.0 * cx - lastCtrlX) : cx;
          final double y1 = hadQuad ? (2.0 * cy - lastCtrlY) : cy;
          cx = (rel ? cx : 0.0) + nextNum();
          cy = (rel ? cy : 0.0) + nextNum();
          path.quadraticBezierTo(x1, y1, cx, cy);
          lastCtrlX = x1;
          lastCtrlY = y1;
          prevCmd = cmd;
          break;

        case 'A':
        case 'a':
          final bool rel = cmd == 'a';
          final double rx = nextNum().abs();
          final double ry = nextNum().abs();
          final double xAxisRot = nextNum();
          final double largeArcFlag = nextNum();
          final double sweepFlag = nextNum();
          final double nx = (rel ? cx : 0.0) + nextNum();
          final double ny = (rel ? cy : 0.0) + nextNum();
          if (rx == 0.0 || ry == 0.0) {
            path.lineTo(nx, ny);
          } else {
            path.arcToPoint(
              Offset(nx, ny),
              radius: Radius.elliptical(rx, ry),
              rotation: xAxisRot,
              largeArc: largeArcFlag != 0.0,
              clockwise: sweepFlag != 0.0,
            );
          }
          cx = nx;
          cy = ny;
          prevCmd = cmd;
          break;

        case 'Z':
        case 'z':
          path.close();
          cx = startX;
          cy = startY;
          prevCmd = cmd;
          if (!hasMoreNumbers() && idx < tokens.length) {
            cmd = '';
          }
          break;

        default:
          cmd = '';
          break;
      }
    }

    return path;
  }
}
