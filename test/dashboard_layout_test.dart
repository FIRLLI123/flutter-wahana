import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:demo_erp4/api/session_manager.dart';
import 'package:demo_erp4/models/dashboard_summary.dart';
import 'package:demo_erp4/models/mobile_menu.dart';
import 'package:demo_erp4/screens/dashboard_screen.dart';
import 'package:demo_erp4/widgets/dashboard_home_components.dart';
import 'package:demo_erp4/widgets/glass_tab_bar.dart';

void main() {
  testWidgets('DashboardScreen lays out vertically without overlap or overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final Map<String, dynamic> mockPrefs = <String, dynamic>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('wahana_pos/prefs'),
            (MethodCall call) async {
      if (call.method == 'getAll') return mockPrefs;
      if (call.method == 'saveAll' && call.arguments is Map) {
        mockPrefs.addAll(Map<String, dynamic>.from(call.arguments as Map));
        return null;
      }
      if (call.method == 'clear') {
        mockPrefs.clear();
        return null;
      }
      return null;
    });

    const profile = SalesProfile(
      userId: 10,
      userName: 'Sales Cileungsi',
      userEmail: 'sales@wahana.local',
      salesId: 4,
      salesCode: 'SLS-004',
      salesName: 'Sales Cileungsi',
      tapName: 'TAP Cileungsi',
      clusterName: 'Cluster Bogor',
    );

    final menus = <MobileMenuHeader>[
      const MobileMenuHeader(id: 1, code: 'ORDER', title: 'Order', iconType: 'PRESET', iconValue: 'cart'),
      const MobileMenuHeader(id: 2, code: 'STOK', title: 'Stok Sales', iconType: 'PRESET', iconValue: 'package'),
      const MobileMenuHeader(id: 3, code: 'PNL', title: 'PNL', iconType: 'PRESET', iconValue: 'pnl'),
      const MobileMenuHeader(id: 4, code: 'RIWAYAT', title: 'Riwayat Penjualan', iconType: 'PRESET', iconValue: 'history'),
      const MobileMenuHeader(id: 5, code: 'OUTLET', title: 'Daftar Outlet', iconType: 'PRESET', iconValue: 'outlet'),
      const MobileMenuHeader(id: 6, code: 'KONSINYASI', title: 'Konsinyasi', iconType: 'PRESET', iconValue: 'consignment'),
      const MobileMenuHeader(id: 7, code: 'KUNJUNGAN', title: 'Kunjungan', iconType: 'PRESET', iconValue: 'truck'),
      const MobileMenuHeader(id: 8, code: 'MUTASI', title: 'Mutasi Stok', iconType: 'PRESET', iconValue: 'mutation'),
    ];

    final summary = DashboardSummary(
      companyName: 'PT Wahana Putra Yudha',
      salesName: 'Sales Cileungsi',
      salesCode: 'SLS-004',
      clusterName: 'Cluster Bogor',
      salesTodayAmount: 1246318,
      salesTodayQty: 49,
      dailyTargetAmount: 1500000,
      sales7d: const [
        SalesDayPoint(date: '2026-12-01', label: 'Sel', amount: 650000),
        SalesDayPoint(date: '2026-12-02', label: 'Rab', amount: 820000),
        SalesDayPoint(date: '2026-12-03', label: 'Kam', amount: 980000),
        SalesDayPoint(date: '2026-12-04', label: 'Jum', amount: 1320000),
        SalesDayPoint(date: '2026-12-05', label: 'Sab', amount: 1120000),
        SalesDayPoint(date: '2026-12-06', label: 'Min', amount: 890000),
        SalesDayPoint(date: '2026-12-07', label: 'Sen', amount: 1246318),
      ],
      lowStock: const [
        LowStockItem(type: 'Perdana', qty: 5, min: 5),
      ],
      recentTransactions: const [
        RecentTransactionItem(
          id: 1,
          firstItem: 'Perdana internet',
          extraCount: 0,
          qty: 2,
          paymentMethod: 'Tunai',
          time: '14.10',
          amount: 50000,
        ),
      ],
      unreadNotifCount: 3,
    );

    await SessionManager.saveLoginSession('1|testtoken', profile, menus: menus);
    await SessionManager.updateProfile(profile, menus: menus, dashboard: summary);

    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 900));

    expect(tester.takeException(), isNull);

    final Rect headerRect = tester.getRect(find.byType(DashboardMaroonHeader));
    final Rect heroRect = tester.getRect(find.byType(DashboardHeroSalesCard));
    final Rect targetRect = tester.getRect(find.byType(DashboardTargetCard));
    final Rect bannerRect = tester.getRect(find.byType(DashboardLowStockBanner));
    final Rect menuTitleRect = tester.getRect(find.text('Menu'));
    final Rect txTitleRect = tester.getRect(find.text('Transaksi terakhir'));

    expect(heroRect.top, greaterThanOrEqualTo(headerRect.bottom));
    expect(targetRect.top, greaterThan(heroRect.bottom));
    expect(bannerRect.top, greaterThan(targetRect.bottom));
    expect(menuTitleRect.top, greaterThan(bannerRect.bottom));
    expect(txTitleRect.top, greaterThan(menuTitleRect.bottom + 150.0));

    // Pastikan slide pertama ("Stok perdana menipis") muncul, lalu bergeser ke slide ke-2 setelah 3.5 detik
    expect(find.text('Stok perdana menipis'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 3600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.text('Info program & promo aktif'), findsOneWidget);

    // Verifikasi badge notifikasi: awal 3 -> buka tab Notifikasi hilang (0) -> balik Beranda tetap 0
    GlassTabBar tabBar = tester.widget<GlassTabBar>(find.byType(GlassTabBar));
    expect(tabBar.unreadNotifCount, 3);

    await tester.tap(find.bySemanticsLabel('Notifikasi, 3 belum dibaca'));
    await tester.pump(const Duration(milliseconds: 350));
    tabBar = tester.widget<GlassTabBar>(find.byType(GlassTabBar));
    expect(tabBar.unreadNotifCount, 0);
    expect(await SessionManager.getNotifSeenCountToday(), 3);

    // Kembali ke Beranda -> badge tetap 0
    await tester.tap(find.bySemanticsLabel('Beranda'));
    await tester.pump(const Duration(milliseconds: 350));
    tabBar = tester.widget<GlassTabBar>(find.byType(GlassTabBar));
    expect(tabBar.unreadNotifCount, 0);

    // Unmount widget & flush pending timers cleanly
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 15));
  });
}
