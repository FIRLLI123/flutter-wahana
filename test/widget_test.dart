import 'package:demo_erp4/api/session_manager.dart';
import 'package:demo_erp4/main.dart';
import 'package:demo_erp4/models/mobile_menu.dart';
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

  testWidgets('Dashboard screen renders sales identity and full profile tab',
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
        phone: '081711023281',
        bakulkuPhone: '081417903846',
        ngrsType: 'Digipos',
        salesType: 'SF',
        salesLevel: 'SALES',
        salesLimit: 20000000,
        sisaLimit: 15000000,
        status: 'ACTIVE',
        tapCode: 'TAP-CBN',
        tapName: 'TAP Cibinong',
        clusterCode: 'CLS-BGR',
        clusterName: 'Cluster Bogor',
        warehouseCode: 'WH-CIBINONG-SLS',
        warehouseName: 'Gudang Kanvas Sales Cibinong',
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

    // Pindah ke Tab Profil
    await tester.tap(find.bySemanticsLabel('Profil'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('AKUN & KONTAK'), findsOneWidget);
    expect(find.text('WILAYAH & GUDANG'), findsOneWidget);
    expect(find.text('#4 • Sales #2'), findsOneWidget);
    expect(find.text('sales@wahanapos.com'), findsOneWidget);
    expect(find.text('081711023281'), findsOneWidget);
    expect(find.text('TAP Cibinong'), findsOneWidget);
    expect(find.text('Gudang Kanvas Sales Cibinong'), findsOneWidget);
    expect(find.text('WH-CIBINONG-SLS'), findsOneWidget);

    // Buka sheet Ubah password & uji validasi real-time
    await tester.ensureVisible(find.text('Ubah password'));
    await tester.pump();
    await tester.tap(find.text('Ubah password'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3));

    // Jika ketik password baru sebelum isi password lama -> info muncul langsung
    await tester.enterText(fields.at(1), 'baru1234');
    await tester.pump();
    expect(
      find.text('Masukkan password lama terlebih dahulu.'),
      findsOneWidget,
    );

    // Isi password lama, lalu isi konfirmasi berbeda -> info tidak sama muncul langsung
    await tester.enterText(fields.at(0), 'lama1234');
    await tester.enterText(fields.at(2), 'beda9999');
    await tester.pump();
    expect(
      find.text('Ulangi password baru belum sama dengan password baru.'),
      findsOneWidget,
    );

    // Samakan konfirmasi -> info cocok muncul langsung
    await tester.enterText(fields.at(2), 'baru1234');
    await tester.pump();
    expect(
      find.text('Konfirmasi password baru sudah cocok.'),
      findsOneWidget,
    );
  });

  testWidgets('Slime swipe refresh works on Beranda and Notifikasi tabs',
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
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pump(const Duration(milliseconds: 400));

    // Tarik turun di Beranda
    await tester.drag(find.text('Sales Cibinong').first, const Offset(0, 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Menyegarkan data…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 3000));
    await tester.pump(const Duration(milliseconds: 1500));

    // Pindah ke tab Notifikasi (konten pendek) lalu tarik turun
    await tester.tap(find.bySemanticsLabel('Notifikasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.drag(find.text('Stok voucher diterima'), const Offset(0, 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Menyegarkan data…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 3000));
    await tester.pump(const Duration(milliseconds: 1500));
  });

  testWidgets('Dynamic header & detail menus with custom SVG path work on Beranda',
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
      menus: const [
        MobileMenuHeader(
          id: 1,
          code: 'HDR_ORDER',
          title: 'Order Kanvas',
          subtitle: 'Pilih jenis transaksi order',
          iconType: 'SVG_PATH',
          iconValue: 'M3,4 H5 L7.5,15 H18 L20.5,7 H6 M9,19 h0.1 M17,19 h0.1',
          badgeText: 'BARU',
          details: [
            MobileMenuDetail(
              id: 10,
              headerId: 1,
              code: 'DTL_SO_BARU',
              title: 'Buat Sales Order',
              subtitle: 'Input pesanan toko reguler',
              iconType: 'PRESET',
              iconValue: 'cart',
            ),
            MobileMenuDetail(
              id: 11,
              headerId: 1,
              code: 'DTL_RETUR',
              title: 'Retur Penjualan',
              subtitle: 'Tukar fisik barang rusak',
              iconType: 'PRESET',
              iconValue: 'refresh',
            ),
          ],
        ),
        MobileMenuHeader(
          id: 2,
          code: 'HDR_OUTLET',
          title: 'Kunjungan PJP',
          iconType: 'PRESET',
          iconValue: 'map_pin',
        ),
      ],
    );

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pump(const Duration(milliseconds: 400));

    // Pastikan menu yang tampil di Beranda mengikuti daftar dari backend (2 item)
    expect(find.text('Order Kanvas'), findsOneWidget);
    expect(find.text('BARU'), findsOneWidget);
    expect(find.text('Kunjungan PJP'), findsOneWidget);
    expect(find.text('PNL'), findsNothing); // tidak ada karena tidak dikirim backend

    // Klik Header yang punya Detail -> muncul Bottom Sheet Sub-Menu Detail
    await tester.ensureVisible(find.text('Order Kanvas'));
    await tester.pump();
    await tester.tap(find.text('Order Kanvas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Pilih jenis transaksi order'), findsOneWidget);
    expect(find.text('Buat Sales Order'), findsOneWidget);
    expect(find.text('Retur Penjualan'), findsOneWidget);
  });
}

