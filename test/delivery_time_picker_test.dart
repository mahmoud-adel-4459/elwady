import 'package:alwady_app/models/delivery_slot.dart';
import 'package:alwady_app/widgets/delivery_time_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_fixture.dart';
import 'widget_test.dart' show host;

void main() {
  testWidgets('closed periods are crossed out and cannot be chosen',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final chosen = <String>[];
    const slots = [
      DeliverySlot(
          id: 'closed', startsAt: '09:00', endsAt: '12:00', isAvailable: false),
      DeliverySlot(id: 'open', startsAt: '15:00', endsAt: '18:00'),
    ];
    await tester.pumpWidget(host(
        app,
        Scaffold(
            body: DeliveryTimePicker(
                days: [tomorrow],
                date: tomorrow,
                slot: null,
                slots: Future.value(slots),
                error: null,
                onDate: (_) {},
                onSlot: (slot) => chosen.add(slot.id),
                onCalendar: () {},
                onRetry: () {}))));
    await tester.pumpAndSettle();

    TextDecoration? decoration(String text) =>
        tester.widget<Text>(find.text(text)).style?.decoration;
    expect(decoration('من 09:00 ص'), TextDecoration.lineThrough);
    expect(decoration('إلى 12:00 م'), TextDecoration.lineThrough);
    expect(decoration('من 03:00 م'), isNull);

    await tester.tap(find.text('من 09:00 ص'));
    await tester.tap(find.text('من 03:00 م'));
    expect(chosen, ['open']);
  });
}
