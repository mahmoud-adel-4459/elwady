// Customer journey on a real device against a real API.
//
// Run against a local or staging backend only — this places an order:
//   flutter test integration_test/customer_journey_test.dart -d <device> \
//     --dart-define=API_BASE_URL=http://<host>:8000/api/v1/ \
//     --dart-define=E2E_PHONE=511111111 --dart-define=E2E_OTP=1234
import 'dart:ui' show Tristate;

import 'package:alwady_app/main.dart' as app;
import 'package:alwady_app/models/product.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/screens/cart_screen.dart';
import 'package:alwady_app/screens/checkout_screen.dart';
import 'package:alwady_app/screens/product_details_screen.dart';
import 'package:alwady_app/screens/thank_you_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

const phone = String.fromEnvironment('E2E_PHONE');
const otp = String.fromEnvironment('E2E_OTP');

Future<void> pumpUntil(WidgetTester tester, Finder finder,
    {Duration timeout = const Duration(seconds: 40)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out waiting for $finder');
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  // Centre the target so headers or bottom bars can't cover it.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

SizeOption? defaultSize(Product product) {
  final sizes = product.sizeOptions;
  return sizes.where((s) => s.isDefault && s.available).firstOrNull ??
      sizes.where((s) => s.available).firstOrNull;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('customer logs in, edits the cart and places an order',
      (tester) async {
    expect(phone, isNotEmpty, reason: 'Pass --dart-define=E2E_PHONE');
    await app.main();

    // Splash → onboarding → login.
    await pumpUntil(
        tester,
        find.byWidgetPredicate((w) =>
            w is Text && (w.data == 'تخطي' || w.data == 'تسجيل الدخول')));
    final provider =
        tester.element(find.byType(MaterialApp)).read<AppProvider>();
    if (find.text('تخطي').evaluate().isNotEmpty) {
      await tester.tap(find.text('تخطي'));
    }
    await pumpUntil(tester, find.text('تسجيل الدخول'));
    await tester.enterText(find.byType(TextField), phone);
    await tester.tap(find.text('التالي'));

    // OTP auto-submits when every digit is entered.
    await pumpUntil(tester, find.text('أدخل رمز التحقق'));
    final digits = find.byType(TextField);
    for (var i = 0; i < otp.length; i++) {
      await tester.enterText(digits.at(i), otp[i]);
      await tester.pump();
    }
    // The location screen appears only the first time on a device.
    await pumpUntil(
        tester,
        find.byWidgetPredicate((w) =>
            (w is Text && w.data == 'لاحقًا') ||
            w.runtimeType.toString() == 'MainNavigationScreen'));
    expect(provider.authenticated, isTrue);
    if (find.text('لاحقًا').evaluate().isNotEmpty) {
      await tester.tap(find.text('لاحقًا'));
    }
    await tester.pumpAndSettle();
    expect(provider.currentFlow, AppFlow.main);
    await pumpUntil(tester, find.byType(Scrollable));
    expect(provider.addresses, isNotEmpty,
        reason: 'The E2E account needs a saved address');

    // Clear any cart left by a previous run.
    while (provider.cartItems.isNotEmpty) {
      await provider.changeCartQuantity(0, 0);
    }

    // Open an available product from the catalog listing.
    final deadline = DateTime.now().add(const Duration(seconds: 40));
    while (provider.catalogLoading && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    final product = provider.products.firstWhere(
        (p) => p.fromCatalogApi && defaultSize(p) != null,
        orElse: () => throw TestFailure('No orderable product in catalog'));
    // Home search results list the product; open it from there.
    provider.setSearch(product.title);
    await tester.pumpAndSettle();
    final productTitle = find.text(product.title).last;
    await pumpUntil(tester, productTitle);
    await tapVisible(tester, productTitle);
    await pumpUntil(tester, find.byType(ProductDetailsScreen));
    provider.setSearch('');

    // Required options: tapping add first must show the validation errors.
    final add = find.widgetWithText(FilledButton, 'أضف للسلة');
    await tapVisible(tester, add);
    final size = defaultSize(product);
    final cut = product.cuttingOptions
        .where((c) => c.allowsPortion(size?.portion))
        .firstOrNull;
    if (cut != null) {
      expect(find.text('الرجاء اختيار التقطيع'), findsOneWidget);
      await tapVisible(tester, find.text(cut.name).first);
    }
    if (product.packagingOptions.isNotEmpty) {
      await tapVisible(
          tester, find.text(product.packagingOptions.first.name).first);
    }
    final notes = find.byType(TextField).last;
    await tester.ensureVisible(notes);
    await tester.enterText(notes, 'اختبار آلي');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tapVisible(tester, add);
    for (var i = 0; i < 80 && provider.cartItems.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailsScreen), findsNothing);
    expect(provider.cartItems, hasLength(1));
    expect(provider.cartItems.single.notes, 'اختبار آلي');
    final serverId = provider.cartItems.single.serverId;

    // Cart: edit the line (quantity 1 → 2) and keep its server id.
    provider.setTab(2);
    await pumpUntil(tester, find.byType(CartScreen));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byTooltip('تعديل المنتج'));
    await pumpUntil(tester, find.text('حفظ التعديلات'));
    await tester.tap(find.byTooltip('زيادة'));
    await tester.pump();
    await tester.tap(find.text('حفظ التعديلات'));
    await pumpUntil(tester, find.byType(CartScreen).hitTestable());
    for (var i = 0; i < 80 && provider.cartItems.single.quantity != 2; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(provider.cartItems.single.quantity, 2);
    expect(provider.cartItems.single.serverId, serverId);

    // Delivery method, day and slot.
    if (provider.deliveryMethods.isNotEmpty) {
      await tapVisible(
          tester, find.text(provider.deliveryMethods.first.name).first);
      for (var i = 0; i < 40 && provider.cartBusy; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }
    await tapVisible(tester, find.byKey(const ValueKey('delivery-day-1')));
    final slot = find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key as ValueKey<String>).value.startsWith('delivery-period-'));
    await pumpUntil(tester, slot);
    // Keys survive rebuilds; widget instances don't.
    final openSlotKey = slot
        .evaluate()
        .map((e) => e.widget.key!)
        .where((key) => find
            .descendant(of: find.byKey(key), matching: find.byType(InkWell))
            .evaluate()
            .any((e) => (e.widget as InkWell).onTap != null))
        .firstOrNull;
    expect(openSlotKey, isNotNull,
        reason: 'No available delivery slot tomorrow');
    await tapVisible(tester, find.byKey(openSlotKey!));
    expect(
        tester
            .getSemantics(find
                .descendant(
                    of: find.byKey(openSlotKey),
                    matching: find.byType(Semantics))
                .first)
            .flagsCollection
            .isSelected,
        Tristate.isTrue);

    // Checkout: points wallet visible per admin setting, then pay cash.
    await tapVisible(tester, find.text('أكمل الطلب'));
    await pumpUntil(tester, find.byType(CheckoutScreen));
    await tester.pumpAndSettle();
    final needed = provider.pointsNeededFor(provider.cartTotal);
    if (needed != null) {
      expect(find.textContaining('الدفع بالنقاط'), findsOneWidget);
      if (provider.serverLoyaltyBalance < needed) {
        expect(find.textContaining('رصيدك لا يكفي'), findsOneWidget);
      }
    }
    final ordersBefore = provider.orders.length;
    await tapVisible(tester, find.textContaining('تأكيد الطلب الآن'));
    await pumpUntil(tester, find.byType(ThankYouScreen));
    for (var i = 0; i < 40 && provider.orders.length == ordersBefore; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(provider.cartItems, isEmpty);
    expect(provider.orders.length, greaterThan(ordersBefore));
  });
}
