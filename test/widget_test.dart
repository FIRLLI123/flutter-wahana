import 'package:demo_erp4/api/session_manager.dart';
import 'package:demo_erp4/main.dart';
import 'package:demo_erp4/screens/dashboard_screen.dart';
import 'package:demo_erp4/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Map<String, dynamic> mockPrefs = <String, dynamic>{};
  const MethodChannel prefsChannel = MethodChannel('wahana_pos/prefs');

  setUp(() {
    mockPrefs.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(prefsChannel, (MethodCall call) async {
      switch (call.method) {
        case 'getAll':
          return Map<String, dynamic>.from(mockPrefs);
        case 'saveAll':
          final map = call.arguments as Map<dynamic, dynamic>?;
          if (map != null) {
            map.forEach((k, v) => mockPrefs[k.toString()] = v);
          }
          return null;
        case 'clear':
          mockPrefs.clear();
          return null;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(prefsChannel, null);
  });

  testWidgets('Splash screen renders and transitions to Login screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(const WahanaPosApp());
    await tester.pump();

    expect(find.text('PT Wahana Putra Yudha'), findsOneWidget);
    expect(find.text('Menyiapkan outlet…'), findsOneWidget);

    // Selesaikan animasi Splash (4.200 ms) + navigasi Fade (300 ms)
    await tester.pump(const Duration(milliseconds: 4300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Masuk ke kasir'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('Dashboard screen renders sales identity and menus',
      (WidgetTester tester) async {
    await SessionManager.saveLoginSession(
      '1|testtoken',
      const SalesProfile(
        userId: 4,
        userName: 'Sales Cibinong',
        userEmail: 'sales@wahanapos.com',
        salesId: 2,
        salesCode: 'SLS-002',
        salesName: 'Sales Cibinong',
        tapName: 'TAP Cibinong',
        clusterName: 'Cluster Bogor',
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump();

    // Lewati Skeleton shimmer (1.800 ms) + transisi masuk tab (280 ms) + delay TargetRing (300 ms)
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Sales Cibinong'), findsOneWidget);
    expect(find.text('SLS-002'), findsOneWidget);
    expect(find.text('Cluster Bogor'), findsOneWidget);
    expect(find.text('Order'), findsOneWidget);
    expect(find.text('Outlet'), findsOneWidget);
  });
}
