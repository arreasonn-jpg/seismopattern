import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:mobile_app/main.dart';
import 'package:mobile_app/navigation/app_navigation.dart';
import 'package:mobile_app/providers/app_provider.dart';

/// Uygulama iskeletinin responsive navigasyonunu test eder.
/// Backend olmadan calismasi icin AppProvider ag cagrisi yapmaz (yuklenmez).
void main() {
  Future<void> pumpApp(WidgetTester tester, {double width = 1280}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AppProvider()),
          ChangeNotifierProvider(create: (_) => NavigationState()),
        ],
        child: const SeismoPatternApp(),
      ),
    );
    await tester.pump();
  }

  testWidgets('desktop mode renders navigation rail', (tester) async {
    await pumpApp(tester);

    // Masaustu modunda NavigationRail kullanilir (NavigationBar degil).
    expect(find.byType(NavigationRail), findsOneWidget);
    // Ana Sayfa baslik gorunur.
    expect(find.text('Ana Sayfa'), findsWidgets);
  });

  testWidgets('navigation items are present', (tester) async {
    await pumpApp(tester);

    for (final label in ['Bölgeler', 'Harita', 'Canlı', 'Ayarlar']) {
      expect(find.text(label), findsOneWidget,
          reason: '$label nav ogesi gorunur olmali');
    }
  });

  testWidgets('mobile mode opens drawer via menu button', (tester) async {
    await pumpApp(tester, width: 400);

    // Mobil genislikte menü butonu drawer'i acar.
    final menu = find.byIcon(Icons.menu);
    expect(menu, findsOneWidget);

    await tester.tap(menu);
    // pumpAndSettle yerine sabit pump: surekli animasyon (yukleme vb.)
    // varsa pumpAndSettle timeout verir.
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(Drawer), findsOneWidget);
  });
}
