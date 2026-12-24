import 'package:alwady_app/widgets/loyalty_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_fixture.dart';
import 'widget_test.dart' show host;

void main() {
  Future<void> show(WidgetTester tester, double? pointValue) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    await tester.pumpWidget(host(app,
        Scaffold(body: LoyaltyCard(balance: 250, pointValue: pointValue))));
    expect(tester.takeException(), isNull);
  }

  testWidgets('points are valued in riyals at the dashboard rate',
      (tester) async {
    await show(tester, 0.01);
    expect(find.text('تعادل 2.50 \u20C1'), findsOneWidget);
  });

  testWidgets('no value is shown until the rate is known', (tester) async {
    await show(tester, null);
    expect(find.textContaining('تعادل'), findsNothing);
  });
}
