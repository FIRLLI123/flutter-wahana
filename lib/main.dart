import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/splash_screen.dart';
import 'services/app_update_service.dart';
import 'theme/wahana_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Kunci selalu orientasi Portrait (tegak) di seluruh layar aplikasi
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const WahanaPosApp());
}

class WahanaPosApp extends StatelessWidget {
  const WahanaPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: AppUpdateService.navigatorKey,
      title: WahanaStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: WahanaColors.bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: WahanaColors.maroon,
          brightness: Brightness.light,
          surface: WahanaColors.bg,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
