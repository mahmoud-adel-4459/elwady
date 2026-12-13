import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alwady_app/models/delivery_address.dart';
import 'package:alwady_app/models/order_record.dart';
import 'package:alwady_app/models/order_summary.dart';
import 'package:alwady_app/providers/loyalty_provider.dart';

OrderRecord order(int n, double subtotal, {int redeemed = 0}) => OrderRecord(
    number: n,
    items: const [],
    paymentMethod: 'cash',
    createdAt: DateTime(2026),
    summary: OrderSummary(
        subtotal: subtotal,
        deliveryFee: 25,
        date: DateTime(2026),
        slot: 's',
        address: const DeliveryAddress(id: 'a', label: 'l', address: 'x'),
        pointsRedeemed: redeemed));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('earns 1 point per 10, once per order, delivery excluded', () async {
    final p = LoyaltyProvider();
    await p.restore();
    p.earn(order(1, 1000));
    p.earn(order(1, 1000));
    expect(p.balance, 100);
  });

  test('redeem rules and discount-adjusted earning', () async {
    final p = LoyaltyProvider();
    await p.restore();
    expect(p.maxRedeemable(500), 0);
    p.earn(order(1, 1255));
    expect(p.balance, 125);
    expect(p.maxRedeemable(500), 120);
    expect(p.maxRedeemable(5), 50);
    p.redeem(120, 2);
    expect(p.balance, 5);
    p.earn(order(2, 300, redeemed: 120)); // paid 288 -> 28 pts
    expect(p.balance, 33);
  });

  test('persists across restore', () async {
    final p = LoyaltyProvider();
    await p.restore();
    p.earn(order(1, 500));
    await Future<void>.delayed(Duration.zero);
    final q = LoyaltyProvider();
    await q.restore();
    expect(q.balance, 50);
  });
}
