import 'package:demo_erp4/api/session_manager.dart';
import 'package:demo_erp4/main.dart';
import 'package:demo_erp4/models/mobile_menu.dart';
import 'package:demo_erp4/models/order_flow_models.dart';
import 'package:demo_erp4/screens/dashboard_screen.dart';
import 'package:demo_erp4/screens/login_screen.dart';
import 'package:demo_erp4/screens/so_receipt_preview_screen.dart';
import 'package:demo_erp4/services/thermal_printer_service.dart';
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
    expect(find.text('Hari Ini'), findsOneWidget);
    expect(find.text('Kemarin'), findsOneWidget);
    expect(find.text('7 Hari'), findsOneWidget);
    await tester.drag(find.text('Hari Ini'), const Offset(0, 300));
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

  testWidgets('Order Fisik opens CustomerSearchScreen with 4-char rule and empty state',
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
          title: 'Buat Order',
          subtitle: 'Pilih jenis order',
          iconType: 'PRESET',
          iconValue: 'cart',
          details: [
            MobileMenuDetail(
              id: 10,
              headerId: 1,
              code: 'DTL_ORDER_FISIK',
              title: 'Fisik',
              subtitle: 'Order perdana & voucher fisik',
              iconType: 'PRESET',
              iconValue: 'package',
              actionType: 'SCREEN',
              targetKey: 'order_fisik',
            ),
            MobileMenuDetail(
              id: 11,
              headerId: 1,
              code: 'DTL_ORDER_DEPOSIT',
              title: 'Deposit',
              subtitle: 'Saldo NGRS Digipos',
              iconType: 'PRESET',
              iconValue: 'wallet',
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pump(const Duration(milliseconds: 400));

    // Buka Buat Order -> klik Fisik
    await tester.ensureVisible(find.text('Buat Order'));
    await tester.pump();
    await tester.tap(find.text('Buat Order'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Fisik'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Awal tampil kosong dengan ilustrasi abu-abu & petunjuk minimal 4 huruf
    expect(find.text('Pilih Customer'), findsOneWidget);
    expect(find.text('Cari Outlet Tujuan'), findsOneWidget);

    // Ketik 3 huruf (< 4 huruf) -> tampilkan petunjuk kurang 1 karakter
    await tester.enterText(find.byType(TextField), 'tok');
    await tester.pump();
    expect(
      find.text('Ketik 1 karakter lagi untuk mulai mencari…'),
      findsOneWidget,
    );
  });

  testWidgets('SO Receipt Preview renders grouped items & ESC/POS bytes cleanly',
      (WidgetTester tester) async {
    const sampleReceipt = SoSubmitResult(
      soId: 101,
      gdId: 201,
      arId: 301,
      soNumber: 'SO/202612/0101',
      gdNumber: 'GD/202612/0201',
      arNumber: 'AR/202612/0301',
      orderDate: '04 Des 2026',
      orderTime: '16:55',
      dueDate: '11 Des 2026',
      salesName: 'Sales Cibinong',
      salesCode: 'SLS-002',
      tapName: 'TAP Cibinong',
      customerName: 'Toko Berkah Cellindo',
      customerCode: 'CUST-001',
      warehouseName: 'Gudang Kanvas Sales Cibinong',
      programName: 'Promo Akhir Tahun',
      totalItems: 2,
      totalQty: 15,
      normalSubtotal: 375000,
      promoSaving: 20000,
      grandTotal: 355000,
      remainingCreditLimit: 4645000,
      items: [
        SoSubmitReceiptItem(
          productId: 1,
          sku: 'SA-10GB',
          name: 'Perdana Internet 10GB',
          typeKey: 'PERDANA',
          typeLabel: 'Perdana',
          quantity: 10,
          normalUnitPrice: 25000,
          unitPrice: 23000,
          subtotal: 230000,
          isPromo: true,
          stockAfter: 40,
        ),
        SoSubmitReceiptItem(
          productId: 2,
          sku: 'VCR-5GB',
          name: 'Voucher Fisik 5GB',
          typeKey: 'VOUCHER',
          typeLabel: 'Voucher',
          quantity: 5,
          normalUnitPrice: 25000,
          unitPrice: 25000,
          subtotal: 125000,
          isPromo: false,
          stockAfter: 35,
        ),
      ],
    );

    final escPosBytes = ThermalPrinterService.buildSoReceiptEscPosBytes(
      sampleReceipt,
      paperWidthMm: 58,
    );
    expect(escPosBytes.isNotEmpty, isTrue);

    final shareText =
        ThermalPrinterService.formatShareableReceiptText(sampleReceipt);
    expect(shareText.contains('SO/202612/0101'), isTrue);
    expect(shareText.contains('*[PERDANA]*'), isTrue);
    expect(shareText.contains('*[VOUCHER]*'), isTrue);

    await tester.pumpWidget(
      const MaterialApp(home: SoReceiptPreviewScreen(receipt: sampleReceipt)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Pratinjau & Cetak Struk'), findsOneWidget);
    expect(find.text('PT WAHANA PUTRA YUDHA'), findsOneWidget);
    expect(find.text('SO/202612/0101'), findsOneWidget);
    expect(find.text('[ PERDANA ]'), findsOneWidget);
    expect(find.text('[ VOUCHER ]'), findsOneWidget);
    expect(find.text('Bagikan'), findsOneWidget);
    expect(find.text('Atur & Print'), findsOneWidget);
  });
}

