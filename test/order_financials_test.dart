import 'package:alwady_app/models/order_financials.dart';
import 'package:alwady_app/models/payment_session.dart';
import 'package:alwady_app/widgets/order_financials_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> financialsJson({
  String refunded = '0.00',
  String pending = '0.00',
  String net = '77.50',
  String? status,
}) =>
    {
      'currency': 'SAR',
      'collected_amount': '77.50',
      'refunded_amount': refunded,
      'refund_pending_amount': pending,
      'net_collected_amount': net,
      'refund_status': status,
      'outstanding_online_amount': '0.00',
      'outstanding_cash_amount': '0.00',
      'refunds': const [],
    };

Future<void> pumpPanel(WidgetTester tester, OrderFinancials? financials) =>
    tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: OrderFinancialsPanel(financials: financials)),
      ),
    ));

void main() {
  test('financials are read from the server payload without recalculation', () {
    final session = PaymentSession.fromJson({
      'order_id': 'order-id',
      'order_status': 'cancelled',
      'payment_status': 'refund_pending',
      'result': 'refunded',
      // Deliberately inconsistent net: the app must show the server value.
      'financials': financialsJson(
          refunded: '10.00',
          pending: '5.00',
          net: '67.40',
          status: 'refund_pending'),
    });
    final financials = session.financials!;
    expect(financials.collected, 77.5);
    expect(financials.refunded, 10);
    expect(financials.refundPending, 5);
    expect(financials.netCollected, 67.4);
    expect(financials.refundStatus, 'refund_pending');
    expect(financials.hasRefund, isTrue);
  });

  test('an older backend without financials parses as null', () {
    expect(OrderFinancials.tryParse(null), isNull);
    final session = PaymentSession.fromJson(
        {'order_id': 'order-id', 'order_status': 'placed', 'result': 'paid'});
    expect(session.financials, isNull);
  });

  testWidgets('a partial refund shows paid, refunded, pending and net amounts',
      (tester) async {
    await pumpPanel(
        tester,
        OrderFinancials.tryParse(financialsJson(
            refunded: '10.00',
            pending: '5.00',
            net: '67.50',
            status: 'refund_pending')));

    expect(find.text('المبلغ المدفوع'), findsOneWidget);
    expect(find.text('77.50 ⃁'), findsOneWidget);
    expect(find.text('المبلغ المسترد'), findsOneWidget);
    expect(find.text('10 ⃁'), findsOneWidget);
    expect(find.text('المبلغ قيد الاسترداد'), findsOneWidget);
    expect(find.text('5 ⃁'), findsOneWidget);
    expect(find.text('صافي المبلغ المدفوع'), findsOneWidget);
    expect(find.text('67.50 ⃁'), findsOneWidget);
    expect(find.text('حالة الاسترداد'), findsOneWidget);
    expect(find.text('بانتظار الاسترداد'), findsOneWidget);
  });

  testWidgets('a full refund hides the empty pending row', (tester) async {
    await pumpPanel(
        tester,
        OrderFinancials.tryParse(financialsJson(
            refunded: '77.50', net: '0.00', status: 'refunded')));

    expect(find.text('المبلغ المسترد'), findsOneWidget);
    expect(find.text('المبلغ قيد الاسترداد'), findsNothing);
    expect(find.text('مسترد'), findsOneWidget);
  });

  testWidgets('nothing is shown when no refund concerns the order',
      (tester) async {
    await pumpPanel(tester, OrderFinancials.tryParse(financialsJson()));

    expect(find.text('المبلغ المدفوع'), findsNothing);
  });
}
