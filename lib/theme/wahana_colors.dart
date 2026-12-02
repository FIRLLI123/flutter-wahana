import 'package:flutter/material.dart';

/// Token warna & teks persis dari res/values/colors.xml dan strings.xml WAHANA POS.
class WahanaColors {
  WahanaColors._();

  static const Color bg = Color(0xFFECEFF6);
  static const Color shadowLight = Color(0xFFFFFFFF);
  static const Color shadowDark = Color(0xFFC8D0DF);
  static const Color ink = Color(0xFF23252E);
  static const Color textSecondary = Color(0xFF585E70);
  static const Color maroon = Color(0xFFA0243C);
  static const Color maroonPressed = Color(0xFF821D31);
  static const Color accentEnd = Color(0xFFD62B38);
  static const Color cardDark = Color(0xFF2D303B);
  static const Color cardDarkCaption = Color(0xFFD6D8E0);
  static const Color skeleton = Color(0xFFE3E7F0);
  static const Color success = Color(0xFF1F6B45);
  static const Color white = Color(0xFFFFFFFF);
  static const Color chartLine = Color(0xFFFF7A90);
  static const Color pillStart = Color(0xFFA0243C);
  static const Color pillEnd = Color(0xFFEE3124);
  static const Color pillGlow = Color(0x61DE2A30);
}

class WahanaStrings {
  WahanaStrings._();

  static const String appName = 'WAHANA POS';
  static const String tagline = 'PT Wahana Putra Yudha';
  static const String splashTitle = 'WAHANA POS';
  static const String splashTagline = 'PT Wahana Putra Yudha';
  static const String splashLoading = 'Menyiapkan outlet…';

  static const String tabHome = 'Beranda';
  static const String tabStats = 'Statistik';
  static const String tabNotif = 'Notifikasi';
  static const String tabProfile = 'Profil';

  static const String loginTitle = 'Masuk ke kasir';
  static const String loginSub = 'Gunakan akun sales kamu.';
  static const String hintUser = 'Email';
  static const String hintPin = 'Password';
  static const String btnLogin = 'Masuk';
  static const String showPin = 'Tampilkan atau sembunyikan password';
  static const String errorUser = 'Isi email terlebih dahulu.';
  static const String errorEmailFormat = 'Format email tidak valid.';
  static const String errorPin = 'Isi password terlebih dahulu.';

  static const String salesToday = 'Penjualan hari ini';
  static const String targetToday = 'Target hari ini';
  static const String targetReached = 'Target tercapai';
  static const String menuTitle = 'Menu';
  static const String logout = 'Keluar';
  static const String loading = 'Memuat';
}
