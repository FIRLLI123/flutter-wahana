import 'package:flutter/material.dart';

/// Token warna & teks WAHANA POS (palet baru konsisten di seluruh aplikasi).
/// Token lama tetap dipertahankan namanya agar layar lain otomatis mengikuti palet baru
/// tanpa mengubah struktur NeuBox maupun animasi motion-nya.
class WahanaColors {
  WahanaColors._();

  // --- Token Palet Baru (PRD Dashboard WAHANA POS) ---
  static const Color primary = Color(0xFF8A1538);
  static const Color primaryDark = Color(0xFF650D2B);
  static const Color logoGreen = Color(0xFF6CB33F);
  static const Color logoGreenDark = Color(0xFF4E9A2A);
  static const Color logoGreenBright = Color(0xFF82D153);
  static const Color logoGreenSoft = Color(0xFFECF7E4);
  static const Color background = Color(0xFFF3F5FA);
  static const Color card = Color(0xFFFFFFFF);
  static const Color accent = Color(0xFFF06A91);
  static const Color textPrimary = Color(0xFF252938);
  static const Color textSecondary = Color(0xFF687386);

  // --- Token Turunan Dashboard ---
  static const Color heroStart = Color(0xFF781132);
  static const Color bannerBg = Color(0xFFFDE7ED);
  static const Color ringTrack = Color(0xFFFCDEE7);
  static const Color badge = Color(0xFFD92B45);
  static const Color onHero = Color(0xFFFFFFFF);
  static const Color onHero70 = Color(0xB3FFFFFF);
  static const Color onHero25 = Color(0x40FFFFFF);
  static const Color onHero40 = Color(0x66FFFFFF);
  static const Color cardShadow = Color(0x24252938); // textPrimary alpha 14%

  // --- Alias Token Lama (dipakai layar lain -> otomatis ikut palet baru) ---
  static const Color bg = background;
  static const Color shadowLight = Color(0xFFFFFFFF);
  static const Color shadowDark = Color(0xFFCFD6E4);
  static const Color ink = textPrimary;
  static const Color maroon = primary;
  static const Color maroonPressed = primaryDark;
  static const Color accentEnd = accent;
  static const Color cardDark = Color(0xFF2D2330);
  static const Color cardDarkCaption = Color(0xFFDCE0EA);
  static const Color skeleton = Color(0xFFE4E8F2);
  static const Color success = logoGreenDark;
  static const Color white = card;
  static const Color chartLine = accent;
  static const Color pillStart = primary;
  static const Color pillEnd = primaryDark;
  static const Color pillGlow = Color(0x4D8A1538);
}

class WahanaStrings {
  WahanaStrings._();

  static const String appName = 'Velo Force';
  static const String tagline = 'PT. Wahana Putra Yudha';
  static const String splashTitle = 'Velo Force';
  static const String splashTagline = 'PT. Wahana Putra Yudha';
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
  static const String recentTransactions = 'Transaksi terakhir';
  static const String logout = 'Keluar';
  static const String loading = 'Memuat';
}
