import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:mobile_app/main.dart';
import 'package:mobile_app/providers/app_provider.dart';
import 'package:mobile_app/navigation/app_navigation.dart';

void main() {
  testWidgets('app shell renders', (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AppProvider()),
          ChangeNotifierProvider(create: (_) => NavigationState()),
        ],
        child: const SeismoPatternApp(),
      ),
    );

    expect(find.text('Ana Sayfa'), findsWidgets);
    expect(find.byType(ResponsiveNavigationScaffold), findsOneWidget);
  });
}
