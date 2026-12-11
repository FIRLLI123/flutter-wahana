/// Sumber tunggal (Single Source of Truth) untuk Versi & Environment Velo Force.
///
/// Cukup ubah 3 nilai di bawah ini setiap kali akan merilis versi baru:
/// - [version]     : nomor versi aplikasi, misal '1.0.0', '1.0.1', '1.1.0'
/// - [buildNumber] : angka bulat yang selalu naik tiap rilis (1, 2, 3, ...)
/// - [env]         : 'staging' atau 'prod'
///
/// Perubahan di file ini otomatis dibaca oleh:
/// 1. Teks versi di Splash Screen, Halaman Login, dan Tab Profil
/// 2. Android versionName & versionCode di Gradle
/// 3. Nama file APK otomatis saat `flutter build apk`:
///    `velo-force-<env>-v<version>.apk` (misal: `velo-force-staging-v1.0.0.apk`)
class AppVersion {
  AppVersion._();

  static const String version = '1.0.0';
  static const int buildNumber = 1;
  static const String env = 'staging'; // ubah ke 'prod' saat rilis produksi

  /// Contoh: 'v1.0.0-staging' atau 'v1.0.0' (jika prod)
  static String get shortLabel =>
      (env.isEmpty || env == 'prod') ? 'v$version' : 'v$version-$env';

  /// Contoh: 'Velo Force v1.0.0 (staging)' atau 'Velo Force v1.0.0'
  static String get fullLabel =>
      (env.isEmpty || env == 'prod')
          ? 'Velo Force v$version'
          : 'Velo Force v$version ($env)';
}
