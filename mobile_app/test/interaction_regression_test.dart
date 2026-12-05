import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/theme/index.dart';
import 'package:mobile_app/widgets/metric_card.dart';
import 'package:mobile_app/widgets/responsive_layout.dart';
import 'package:mobile_app/widgets/stat_card.dart';

void main() {
  Future<void> pumpCard(
    WidgetTester tester, {
    required Widget card,
  }) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Center(child: SizedBox(width: 320, child: card)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> hoverAndExit(WidgetTester tester, Finder finder) async {
    final center = tester.getCenter(finder);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: center);
    await mouse.moveTo(center);
    await tester.pumpAndSettle();
    await mouse.moveTo(const Offset(12, 12));
    await tester.pumpAndSettle();
    await mouse.removePointer();
  }

  testWidgets('stat card remains visible after pointer exits', (tester) async {
    await pumpCard(
      tester,
      card: const StatCard.metric(
        label: 'İzlenen Bölge',
        value: '59',
        subtitle: 'Toplam sismik bölge',
      ),
    );

    await hoverAndExit(tester, find.byType(StatCard));

    expect(find.text('İzlenen Bölge'), findsOneWidget);
    final statTransform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(StatCard),
        matching: find.byType(Transform),
      ).first,
    );
    expect(statTransform.child, isNot(isA<FadeTransition>()));
  });

  testWidgets('validated metric card remains visible after pointer exits',
      (tester) async {
    await pumpCard(
      tester,
      card: const MetricCard.validated(
        title: 'Model AUC',
        value: '0.71',
        validationMethod: '5-fold CV',
      ),
    );

    await hoverAndExit(tester, find.byType(MetricCard));

    expect(find.text('Model AUC'), findsOneWidget);
    final metricTransform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(MetricCard),
        matching: find.byType(Transform),
      ).first,
    );
    expect(metricTransform.child, isNot(isA<FadeTransition>()));
  });

  testWidgets('responsive grid respects maximum card width with spacing',
      (tester) async {
    tester.view.physicalSize = const Size(561, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 561,
            child: ResponsiveGridView(
              minItemWidth: 160,
              maxItemWidth: 280,
              childAspectRatio: 1,
              children: List.generate(
                4,
                (index) => Container(
                  key: ValueKey('grid-card-$index'),
                  color: Colors.blue,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final firstCardWidth = tester.getSize(find.byKey(
      const ValueKey('grid-card-0'),
    )).width;
    expect(firstCardWidth, lessThanOrEqualTo(280));
    expect(firstCardWidth, greaterThan(200));
  });
}
