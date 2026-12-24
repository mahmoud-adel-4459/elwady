import 'dart:async';
import 'dart:io' show SocketException;

import 'package:alwady_app/data/account_api.dart';
import 'package:alwady_app/data/push_notifications.dart';
import 'package:alwady_app/models/cart_item.dart';
import 'package:alwady_app/models/delivery_address.dart';
import 'package:alwady_app/models/order_record.dart';
import 'package:alwady_app/models/order_summary.dart';
import 'package:alwady_app/models/payment_session.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/screens/account_screens.dart';
import 'package:alwady_app/screens/cart_screen.dart';
import 'package:alwady_app/screens/login_screen.dart';
import 'package:alwady_app/screens/checkout_screen.dart';
import 'package:alwady_app/screens/order_invoice_screen.dart';
import 'package:alwady_app/screens/orders_screen.dart';
import 'package:alwady_app/screens/thank_you_screen.dart';
import 'package:alwady_app/widgets/design_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog_fixture.dart';
import 'widget_test.dart' show host;

void main() {
  test('existing customers sign in after verifying the same OTP flow',
      () async {
    final api = StoreApiFixture()..existingAccount = true;
    final app = AppProvider(accountApi: api);
    addTearDown(app.dispose);

    await app.requestPhoneCode('511100098', '+966');
    expect(app.currentFlow, AppFlow.otp);
    expect(app.otpLength, 4);
    await app.verifyPhoneCode('1234');

    expect(app.authenticated, isTrue);
    expect(app.currentFlow, AppFlow.locationPermission);
  });

  test('a balance below the Paylink minimum is collected in cash, not online',
      () {
    final order = OrderRecord(
      number: 0,
      serverId: 'order-id',
      status: 'out_for_delivery',
      paymentMethod: 'online',
      paymentStatus: 'paid',
      balanceDue: 3.5,
      balancePaymentMethod: 'cash',
      cashDueOnDelivery: 3.5,
      createdAt: DateTime(2030),
      items: const [],
      summary: OrderSummary(
          subtotal: 50,
          deliveryFee: 15,
          date: DateTime(2030),
          slot: '',
          address: const DeliveryAddress(id: 'a', label: '', address: ''),
          currency: 'SAR'),
    );
    expect(order.hasBalanceDue, isFalse);
    expect(order.hasCashBalanceDue, isTrue);
    // Same amount as the cash balance line: not repeated.
    expect(order.showCashDueOnDelivery, isFalse);

    final session = PaymentSession.fromJson({
      'order_id': 'order-id',
      'order_status': 'out_for_delivery',
      'result': 'paid',
      'balance_due': '3.50',
      'balance_payment_method': 'cash',
      'cash_due_on_delivery': '3.50',
    });
    expect(session.hasCashBalance, isTrue);
    expect(session.canPay, isFalse);
  });

  test('a refunded payment result keeps the exact refund status', () {
    final session = PaymentSession.fromJson({
      'order_id': 'order-id',
      'order_status': 'cancelled',
      'payment_status': 'refund_pending',
      'result': 'refunded',
    });
    expect(session.result, 'refunded');
    expect(session.paymentStatus, 'refund_pending');
    expect(session.canPay, isFalse);
  });

  group('session persistence', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({'flow': AppFlow.main.index});
    });

    test('login stores the token and a later launch restores it', () async {
      FlutterSecureStorage.setMockInitialValues({});
      const storage = FlutterSecureStorage();
      final api = StoreApiFixture()..existingAccount = true;
      final first = AppProvider(accountApi: api, sessionStorage: storage);
      addTearDown(first.dispose);
      await first.requestPhoneCode('511100098', '+966');
      await first.verifyPhoneCode('1234');
      expect(await storage.read(key: 'session_token'), isNotNull);

      final relaunched =
          AppProvider(accountApi: StoreApiFixture(), sessionStorage: storage);
      addTearDown(relaunched.dispose);
      await relaunched.restore();
      expect(relaunched.authenticated, isTrue);
      expect(relaunched.currentFlow, AppFlow.main);
      await pumpEventQueue();
      expect(relaunched.customerName, 'عميل جديد');

      await relaunched.signOut();
      expect(await storage.read(key: 'session_token'), isNull);
    });

    test('a started online payment is remembered until it is paid', () async {
      FlutterSecureStorage.setMockInitialValues({});
      const storage = FlutterSecureStorage();
      final api = StoreApiFixture()..existingAccount = true;
      final app = AppProvider(accountApi: api, sessionStorage: storage);
      addTearDown(app.dispose);
      await app.restore();
      await app.requestPhoneCode('511100098', '+966');
      await app.verifyPhoneCode('1234');

      final session =
          await app.startOrderPayment('order-id', idempotencyKey: 'pay-key');
      expect(api.paymentIdempotencyKey, 'pay-key');
      expect(session.trustedPaymentUri,
          Uri.parse('https://payment.paylink.sa/pay/info/123'));

      final relaunched =
          AppProvider(accountApi: StoreApiFixture(), sessionStorage: storage);
      addTearDown(relaunched.dispose);
      await relaunched.restore();
      await pumpEventQueue();
      expect(relaunched.pendingPaymentOrderId, 'order-id');

      api.paymentResult = 'paid';
      await app.orderPayment('order-id');
      expect(app.pendingPaymentOrderId, isNull);
    });

    test('an expired stored token returns the customer to login', () async {
      FlutterSecureStorage.setMockInitialValues(
          {'session_token': 'expired-token'});
      const storage = FlutterSecureStorage();
      final app =
          AppProvider(accountApi: StoreApiFixture(), sessionStorage: storage);
      addTearDown(app.dispose);
      await app.restore();
      await pumpEventQueue();
      expect(app.authenticated, isFalse);
      expect(app.currentFlow, AppFlow.login);
      expect(await storage.read(key: 'session_token'), isNull);
    });
  });

  group('pay the whole order with points', () {
    Future<AppProvider> readyForCheckout(StoreApiFixture api) async {
      final app = AppProvider(accountApi: api);
      await app.requestPhoneCode('511100098', '+966');
      await app.verifyPhoneCode('1234');
      await app.saveNewAccount(name: 'عميل جديد', email: '', city: 'الرياض');
      await app.submitCartItem(
          CartItem(
            product: kStoreProducts.first,
            weightLabel: 'كيلو',
            weightMultiplier: 1,
            quantity: 1,
            cut: '',
            packaging: 'تفريغ هواء',
            notes: '',
            totalPrice: 80,
          ),
          weightId: 'weight-id');
      await app.selectDeliveryMethod('express');
      return app;
    }

    OrderSummary order(AppProvider app) => OrderSummary(
        subtotal: 50.25,
        deliveryFee: 15,
        date: DateTime(2030, 1, 1),
        slot: '١٠:١٥',
        scheduledAt: DateTime.utc(2030, 1, 1, 7, 15),
        deliveryMethod: app.deliveryMethod,
        address: app.currentAddress,
        currency: 'SAR');

    Future<void> pumpCheckout(WidgetTester tester, AppProvider app) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(host(app, CheckoutScreen(order: order(app))));
      await tester.pumpAndSettle();
    }

    testWidgets('sends a wallet checkout without partial redemption',
        (tester) async {
      final api = StoreApiFixture()
        ..pointsPayment = true
        ..loyaltyBalance = 10000;
      final app = await readyForCheckout(api);
      addTearDown(app.dispose);
      await pumpCheckout(tester, app);

      await tester.tap(find.textContaining('الدفع بالنقاط'));
      await tester.pumpAndSettle();
      expect(find.textContaining('مدفوع بالنقاط'), findsOneWidget);
      await tester.tap(find.textContaining('تأكيد الطلب الآن'));
      await tester.pumpAndSettle();

      expect(api.walletCheckoutBody?['payment_method'], 'wallet');
      expect(api.walletCheckoutBody?.containsKey('loyalty_points'), isFalse);
      expect(find.byType(ThankYouScreen), findsOneWidget);
      expect(app.orders.first.invoiceAvailable, isTrue);
      final invoice = find.widgetWithText(PrimaryButton, 'عرض الفاتورة');
      await tester.ensureVisible(invoice);
      await tester.tap(invoice);
      await tester.pumpAndSettle();
      expect(find.byType(OrderInvoiceScreen), findsOneWidget);
      expect(find.textContaining('313107759400003'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('is disabled when the balance is too low', (tester) async {
      final api = StoreApiFixture()..pointsPayment = true;
      final app = await readyForCheckout(api);
      addTearDown(app.dispose);
      await pumpCheckout(tester, app);

      expect(find.textContaining('رصيدك لا يكفي'), findsOneWidget);
      await tester.tap(find.textContaining('الدفع بالنقاط'));
      await tester.pumpAndSettle();
      expect(find.textContaining('مدفوع بالنقاط'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    test('editing a cart line patches it instead of adding a new one',
        () async {
      final api = StoreApiFixture();
      final app = await readyForCheckout(api);
      addTearDown(app.dispose);
      final line = app.cartItems.single;
      expect(line.weightId, 'weight-id');

      await app.updateCartItem(
          0,
          CartItem(
            product: line.product,
            weightLabel: line.weightLabel,
            weightMultiplier: 1,
            quantity: 2,
            cut: 'مكعبات',
            packaging: 'تفريغ هواء',
            notes: 'بدون عظم',
            totalPrice: 100.5,
          ),
          weightId: 'weight-id',
          cuttingId: 'cut-2');

      expect(api.cartItemPatch?['cutting_preparation_option_id'], 'cut-2');
      expect(api.cartItemPatch?['quantity'], 2);
      expect(api.cartItemPatch?['notes'], 'بدون عظم');
      expect(app.cartItems, hasLength(1));
      expect(app.cartItems.single.serverId, 'cart-item-id');
      expect(app.cartItems.single.cuttingId, 'cut-2');
      expect(app.cartItems.single.notes, 'بدون عظم');
    });

    testWidgets('is hidden when the admin has not enabled it', (tester) async {
      final app = await readyForCheckout(StoreApiFixture());
      addTearDown(app.dispose);
      await pumpCheckout(tester, app);
      expect(find.textContaining('الدفع بالنقاط'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('server rejection keeps the order unplaced', (tester) async {
      final api = StoreApiFixture()
        ..pointsPayment = true
        ..loyaltyBalance = 10000
        ..rejectWallet = true;
      final app = await readyForCheckout(api);
      addTearDown(app.dispose);
      await pumpCheckout(tester, app);

      await tester.tap(find.textContaining('الدفع بالنقاط'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('تأكيد الطلب الآن'));
      await tester.pumpAndSettle();

      expect(find.text('الدفع بالنقاط غير متاح حاليًا.'), findsOneWidget);
      expect(find.byType(ThankYouScreen), findsNothing);
      expect(find.textContaining('مدفوع بالنقاط'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  test('opening the orders tab reloads the orders', () async {
    final api = StoreApiFixture();
    final app = AppProvider(accountApi: api);
    addTearDown(app.dispose);
    await app.requestPhoneCode('511100098', '+966');
    await app.verifyPhoneCode('1234');
    await app.saveNewAccount(name: 'عميل جديد', email: '', city: 'الرياض');
    expect(app.orders, isEmpty);

    api.showInvoiceOrders = true;
    app.setTab(3);
    await pumpEventQueue();
    expect(app.orders, hasLength(2));
  });

  testWidgets('only orders with an available invoice link to it',
      (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = StoreApiFixture()..showInvoiceOrders = true;
    final app = AppProvider(accountApi: api);
    addTearDown(app.dispose);
    await app.requestPhoneCode('511100098', '+966');
    await app.verifyPhoneCode('1234');
    await app.saveNewAccount(name: 'عميل جديد', email: '', city: 'الرياض');
    await tester.pumpWidget(host(
        app,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: const OrdersScreen(),
          ),
        )));
    await tester.pumpAndSettle();
    final invoice = find.widgetWithText(OutlinedButton, 'عرض الفاتورة');
    await tester.scrollUntilVisible(invoice, 150,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    expect(
        find.textContaining('المبلغ الإضافي المستحق: 12.50'), findsOneWidget);
    expect(find.text('دفع المبلغ الإضافي'), findsOneWidget);
    await tester.tap(invoice);
    await tester.pumpAndSettle();
    expect(find.textContaining('313107759400003'), findsOneWidget);
    expect(find.text('PAID'), findsOneWidget);
    expect(find.textContaining('أكياس فاكيوم'), findsOneWidget);
    expect(find.text('AW-PAID'), findsOneWidget);
    expect(find.textContaining('9 AM - 12 PM'), findsOneWidget);
    expect(find.textContaining('60.00 \u20C1'), findsWidgets);
    expect(find.textContaining('تسوية فرق الوزن'), findsOneWidget);
    expect(find.textContaining('-5.00 \u20C1'), findsOneWidget);
    expect(find.textContaining('55.00 \u20C1'), findsOneWidget);
    expect(find.textContaining('ملغي'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('login accepts Saudi mobile numbers and normalizes the prefix',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = AppProvider(accountApi: StoreApiFixture());
    addTearDown(app.dispose);
    await tester.pumpWidget(host(app, const LoginScreen()));
    expect(find.text('+966'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '+971 50 123 4567');
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.textContaining('رقم جوال سعودي صحيح'), findsOneWidget);
    expect(app.currentFlow, isNot(AppFlow.otp));

    await tester.enterText(find.byType(TextField), '+٩٦٦ ٥١ ١١٠ ٠٠٩٨');
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(app.currentFlow, AppFlow.otp);
    expect(app.phoneForOtp, '+966511100098');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('published app content replaces login copy and resolves the logo',
      (tester) async {
    final app = AppProvider(accountApi: StoreApiFixture());
    await tester.pumpWidget(host(app, const LoginScreen()));
    expect(find.text('تسجيل الدخول'), findsOneWidget);

    await app.refreshAppContent();
    await tester.pumpAndSettle();
    expect(find.text('أهلًا بعودتك'), findsOneWidget);
    expect(app.appLogoUrl, 'http://localhost/storage/logo.png');
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets(
      'profile edit keeps rejected email open and shows saved account data',
      (tester) async {
    final app = AppProvider(accountApi: StoreApiFixture());
    addTearDown(app.dispose);
    await app.requestPhoneCode('511100098', '+966');
    await app.verifyPhoneCode('1234');
    await app.saveNewAccount(name: 'عميل جديد', email: '', city: 'الرياض');
    await tester.pumpWidget(host(app, const PersonalInfoScreen()));

    await tester.tap(find.byTooltip('تعديل البريد الإلكتروني'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'other@example.com');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('البريد غير صالح أو مستخدم في حساب آخر.'), findsOneWidget);
    expect(app.customerEmail, isEmpty);

    await tester.enterText(find.byType(TextFormField), 'updated@example.com');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('updated@example.com'), findsOneWidget);
  });
  group('account deletion', () {
    Future<AppProvider> deleteFromPersonalInfo(
        WidgetTester tester, StoreApiFixture api) async {
      api.existingAccount = true;
      final app = AppProvider(accountApi: api);
      addTearDown(app.dispose);
      await app.requestPhoneCode('511100098', '+966');
      await app.verifyPhoneCode('1234');
      await tester.pumpWidget(host(app, const PersonalInfoScreen()));
      await tester.pumpAndSettle();
      final delete = find.text('حذف الحساب').last;
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.tap(find.text('حذف نهائي'));
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('calls the API and signs out', (tester) async {
      final api = StoreApiFixture();
      final app = await deleteFromPersonalInfo(tester, api);
      expect(api.accountDeleted, isTrue);
      expect(app.authenticated, isFalse);
      expect(app.customerPhone, isEmpty);
      expect(app.currentFlow, AppFlow.login);
    });

    testWidgets(
        'blocked deletion shows the server message and keeps the session',
        (tester) async {
      final api = StoreApiFixture()
        ..deleteError = const AccountApiException(
            409,
            'ACCOUNT_DELETION_BLOCKED',
            'لا يمكن حذف الحساب أثناء وجود طلب قيد التنفيذ.');
      final app = await deleteFromPersonalInfo(tester, api);
      expect(find.text('لا يمكن حذف الحساب أثناء وجود طلب قيد التنفيذ.'),
          findsOneWidget);
      expect(app.authenticated, isTrue);
      expect(app.customerPhone, isNotEmpty);
    });

    testWidgets('a revoked session signs out instead of failing',
        (tester) async {
      final api = StoreApiFixture()
        ..deleteError = const AccountApiException(401, null);
      final app = await deleteFromPersonalInfo(tester, api);
      expect(app.authenticated, isFalse);
      expect(app.currentFlow, AppFlow.login);
      expect(find.textContaining('تعذّر حذف الحساب'), findsNothing);
    });

    testWidgets('network failure keeps the session and local data',
        (tester) async {
      final api = StoreApiFixture()..deleteOffline = true;
      final app = await deleteFromPersonalInfo(tester, api);
      expect(find.text('تعذّر حذف الحساب. تحقق من الاتصال وحاول مرة أخرى.'),
          findsOneWidget);
      expect(app.authenticated, isTrue);
      expect(app.customerPhone, isNotEmpty);
    });
  });
  testWidgets(
      'registration, address, shipping methods and checkout use API data',
      (tester) async {
    final api = StoreApiFixture();
    final app = AppProvider(accountApi: api);
    addTearDown(app.dispose);
    await app.requestPhoneCode('511100098', '+966');
    expect(app.currentFlow, AppFlow.otp);
    expect(app.otpLength, 4);
    await app.verifyPhoneCode('1234');
    expect(app.currentFlow, AppFlow.profileSetup);
    expect(app.authenticated, isFalse);
    await app.saveNewAccount(name: 'عميل جديد', email: '', city: 'الرياض');
    expect(app.authenticated, isTrue);
    await app.toggleWishlist(kStoreProducts.first.id);
    expect(app.wishlist, contains(kStoreProducts.first.id));
    await app.toggleWishlist(kStoreProducts.first.id);
    expect(app.wishlist, isEmpty);
    expect(app.currentAddress.id, 'address-id');
    await app.saveDeliveryAddress(const DeliveryAddress(
        id: 'new',
        label: 'العمل',
        address: 'شارع العليا',
        city: 'الرياض',
        latitude: 24.7136,
        longitude: 46.6753));
    expect(api.savedAddress?['latitude'], 24.7136);
    expect(api.savedAddress?['longitude'], 46.6753);
    final saved = app.addresses.firstWhere((a) => a.id == 'new-address-id');
    expect(saved.latitude, 24.7136);
    expect(saved.longitude, 46.6753);
    final item = CartItem(
      product: kStoreProducts.first,
      weightLabel: 'كيلو',
      weightMultiplier: 1,
      quantity: 1,
      cut: '',
      packaging: 'تفريغ هواء',
      notes: '',
      totalPrice: 80,
    );
    await app.submitCartItem(item, weightId: 'weight-id');
    expect(app.cartItems.single.serverId, 'cart-item-id');
    expect(app.cartItems.single.packaging, 'تفريغ هواء');
    expect(app.cartTotal, 65.25);
    await tester.pumpWidget(host(app, const CartScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أكمل الطلب'));
    await tester.pumpAndSettle();
    expect(find.text('الرجاء اختيار نوع التوصيل'), findsOneWidget);

    final free = find.text('التوصيل العادي');
    final paid = find.text('التوصيل السريع');
    await tester.ensureVisible(free);
    await tester.tap(free);
    await tester.pumpAndSettle();
    expect(app.deliveryFee, 0);
    expect(app.cartTotal, 50.25);
    expect(find.text('الرجاء اختيار نوع التوصيل'), findsNothing);

    await tester.ensureVisible(paid);
    await tester.tap(paid);
    await tester.pumpAndSettle();
    expect(app.deliveryFee, 15);
    expect(app.cartTotal, 65.25);
    await tester.pumpWidget(const SizedBox());
    final quote = await app.quoteLoyalty(app.cartTotal);
    expect(quote, (points: 100, discount: 1.0));
    final date = DateTime(2030, 1, 1);
    final periods = await app.deliverySlots(date);
    expect(periods.first.isAvailable, isFalse);
    final period = periods.last;
    expect(period.isAvailable, isTrue);
    final scheduledAt = period.scheduledAtUtc(date);
    expect(scheduledAt, DateTime.utc(2030, 1, 1, 7, 15));
    final summary = await app.checkoutCash(
      OrderSummary(
          subtotal: 50,
          deliveryFee: 15,
          date: date,
          slot: period.label,
          deliveryMethod: app.deliveryMethod,
          pointsRedeemed: quote.points,
          address: app.currentAddress,
          currency: 'SAR'),
      scheduledAt: scheduledAt,
      idempotencyKey: 'checkout-key',
    );
    expect(summary.reference, 'AW-ORDER-1');
    expect(summary.total, 64.25);
    expect(summary.scheduledAt, scheduledAt);
    expect(summary.deliveryMethod?.name, 'التوصيل السريع');
    expect(app.orders.single.status, 'placed');
    expect(app.cartItems, isEmpty);
    await app.refreshNotifications();
    expect(app.unreadNotifications, 1);
    await app.readServerNotifications();
    expect(app.unreadNotifications, 0);
    await app.refreshLoyalty();
    expect(app.serverLoyaltyBalance, 125);
    expect(app.serverMinimumPoints, 100);
    await app.submitSupportTicket('استفسار عن الطلب');
    await app.signOut();
    expect(app.authenticated, isFalse);
    expect(app.orders, isEmpty);
    expect(app.addresses, isEmpty);
  });

  group('push notifications', () {
    test('signing in registers this device for push notifications', () async {
      final api = PushApiFixture()..existingAccount = true;
      final push = FakePush();
      final app = AppProvider(accountApi: api, push: push);
      addTearDown(app.dispose);

      await app.requestPhoneCode('511100098', '+966');
      await app.verifyPhoneCode('1234');
      await pumpEventQueue();

      expect(api.deviceRequests, [
        {
          'method': 'PUT',
          'session': 'session-token',
          'token': 'device-1',
          'platform': 'android',
        }
      ]);
    });

    test('a refused permission registers nothing', () async {
      final api = PushApiFixture()..existingAccount = true;
      final app = AppProvider(accountApi: api, push: FakePush(token: null));
      addTearDown(app.dispose);

      await app.requestPhoneCode('511100098', '+966');
      await app.verifyPhoneCode('1234');
      await pumpEventQueue();

      expect(api.deviceRequests, isEmpty);
    });

    test('a refreshed device token is sent only while signed in', () async {
      final api = PushApiFixture()..existingAccount = true;
      final push = FakePush();
      final app = AppProvider(accountApi: api, push: push);
      addTearDown(app.dispose);

      push.refresh.add('device-before-sign-in');
      await pumpEventQueue();
      await app.requestPhoneCode('511100098', '+966');
      await app.verifyPhoneCode('1234');
      push.refresh.add('device-2');
      await pumpEventQueue();

      expect(api.deviceRequests.map((request) => request['token']),
          ['device-1', 'device-2']);
    });

    test('a tapped order notification opens the orders tab', () async {
      final api = PushApiFixture()..existingAccount = true;
      final app = AppProvider(accountApi: api, push: FakePush());
      addTearDown(app.dispose);

      expect(app.openOrderFromNotification({'order_id': 'order-1'}), isFalse);
      await app.requestPhoneCode('511100098', '+966');
      await app.verifyPhoneCode('1234');

      expect(app.openOrderFromNotification({'type': 'promotion'}), isFalse);
      expect(app.openOrderFromNotification({'order_id': 'order-1'}), isTrue);
      expect(app.currentTab, 3);
    });

    test('a notification that arrives while open refreshes the list', () async {
      final api = PushApiFixture()
        ..existingAccount = true
        ..serverNotifications = 0;
      final push = FakePush();
      final app = AppProvider(accountApi: api, push: push);
      addTearDown(app.dispose);
      await app.requestPhoneCode('511100098', '+966');
      await app.verifyPhoneCode('1234');
      await pumpEventQueue();
      expect(app.unreadNotifications, 0);

      api.serverNotifications = 2;
      push.arrived.add({'type': 'order_status'});
      await pumpEventQueue();

      expect(app.unreadNotifications, 2);
    });
  });
}

class StoreApiFixture extends AccountApi {
  StoreApiFixture() : super(Uri.parse('http://localhost/api/v1/'));
  bool notificationsRead = false;
  bool existingAccount = false;
  bool showInvoiceOrders = false;
  bool pointsPayment = false;
  bool rejectWallet = false;
  bool accountDeleted = false;
  bool deleteOffline = false;
  AccountApiException? deleteError;
  int loyaltyBalance = 125;
  String paymentResult = 'pending';
  String? paymentIdempotencyKey;
  Map<String, dynamic>? walletCheckoutBody;
  Map<String, dynamic>? cartItemPatch;
  Map<String, dynamic>? savedAddress;
  Map<String, dynamic>? cartItem;
  Map<String, dynamic>? selectedMethod;

  static const address = {
    'id': 'address-id',
    'street': 'شارع المتجر',
    'city': 'الرياض',
    'is_default': true,
  };
  static const user = {'name': 'عميل جديد', 'phone': '966511100098'};
  static const totals = {
    'subtotal': '50.25',
    'delivery_fee': '15.00',
    'total': '65.25',
  };
  static const methods = [
    {'id': 'regular', 'name': 'التوصيل العادي', 'price': '0.00'},
    {'id': 'express', 'name': 'التوصيل السريع', 'price': '15.00'},
  ];

  Map<String, dynamic> get cartData => {
        'items': [if (cartItem != null) cartItem],
        'address': cartItem == null ? null : address,
        'delivery_methods': methods,
        'delivery_method': selectedMethod,
        'totals': selectedMethod?['id'] == 'regular'
            ? {...totals, 'delivery_fee': '0.00', 'total': '50.25'}
            : totals,
      };

  @override
  Future<Object?> data(String method, String path,
      {Map<String, dynamic>? body,
      String? token,
      String? idempotencyKey}) async {
    if (path == 'delivery-slots?date=2030-01-01') {
      expect(method, 'GET');
      return [
        {
          'id': 'closed',
          'starts_at': '09:00',
          'ends_at': '10:15',
          'is_available': false
        },
        {
          'id': 'open',
          'starts_at': '10:15',
          'ends_at': '11:00',
          'is_available': true
        },
      ];
    }
    if (path == 'app-content') {
      return {
        'logo': '/storage/logo.png',
        'texts': {'تسجيل الدخول': 'أهلًا بعودتك'},
      };
    }
    if (path == 'auth/otp/request') {
      expect(body?['phone'], '966511100098');
      expect(body?['purpose'], 'login');
      return null;
    }
    if (path == 'auth/otp/verify') {
      expect(body?['purpose'], 'login');
      expect(body?['code'], '1234');
      expect(body?.containsKey('name'), isFalse);
      return existingAccount
          ? {'user': user, 'token': 'session-token'}
          : {'registration_token': 'registration-token'};
    }
    if (path == 'auth/register') {
      expect(body?['phone'], '966511100098');
      expect(body?['registration_token'], 'registration-token');
      expect(body?['name'], 'عميل جديد');
      return {'user': user, 'token': 'session-token'};
    }
    if (token == 'expired-token') {
      if (path == 'auth/logout') return null;
      throw const AccountApiException(401, null);
    }
    expect(token, 'session-token');
    if (path == 'wishlist/${kStoreProducts.first.id}') {
      expect(method, anyOf('PUT', 'DELETE'));
      return null;
    }
    switch (path) {
      case 'account':
        expect(method, 'DELETE');
        if (deleteOffline) throw const SocketException('offline');
        if (deleteError case final error?) throw error;
        accountDeleted = true;
        return null;
      case 'addresses':
        if (method == 'POST') {
          savedAddress = body;
          return {
            ...address,
            'id': 'new-address-id',
            'is_default': false,
            'latitude': body?['latitude'],
            'longitude': body?['longitude'],
          };
        }
        return [address];
      case 'profile':
        if (method == 'GET') return user;
        expect(method, 'PATCH');
        if (body?['email'] == 'other@example.com') {
          throw const AccountApiException(422, 'VALIDATION_FAILED');
        }
        return {...user, ...?body};
      case 'orders':
        return [
          if (showInvoiceOrders)
            for (final paid in [true, false])
              {
                'id': paid ? 'paid-id' : 'pending-id',
                'order_number': paid ? 'AW-PAID' : 'AW-PENDING',
                'created_at': '2030-01-01T12:00:00Z',
                'status': paid ? 'placed' : 'pending_payment',
                'payment_method': 'mada',
                'payment_status': paid ? 'paid' : 'pending',
                'balance_due': paid ? '12.50' : '0.00',
                'balance_payment_method': paid ? 'online' : null,
                'cash_due_on_delivery': '0.00',
                'customer_invoice_available': paid,
                ...totals,
              },
        ];
      case 'orders/paid-id/invoice':
      case 'orders/order-id/invoice':
        expect(method, 'GET');
        return {
          'number': 'AW-PAID',
          'merchant': 'الوادي للذبائح',
          'created_at': '2030-01-01 15:00',
          'vat_number': '313107759400003',
          'city': 'جدة',
          'delivery_date_text': '1 يناير, 2030',
          'delivery_period': '9 AM - 12 PM',
          'items': [
            {
              'name': 'حري جبر',
              'variant': '16-17 كجم',
              'portion': 'كامل',
              'quantity': '1',
              'cutting': 'تقطيع شوربة',
              'packaging': 'أكياس فاكيوم',
              'preferences': [],
              'amount': '45.00',
            },
          ],
          'totals': [
            {'label': 'رسوم التوصيل', 'amount': '15.00'},
          ],
          'currency': 'SAR',
          'payment_method': 'مدى',
          'payment_status': 'مدفوع',
          'order_status': 'ملغي',
          'paid_amount': '60.00',
          'total': '60.00',
          'weight_adjustment': '-5.00',
          'current_total': '55.00',
        };
      case 'wishlist':
        return [];
      case 'cart':
        return cartData;
      case 'cart/address':
        expect(body?['address_id'], 'address-id');
        return {'items': [], 'address': address, 'totals': totals};
      case 'cart/items':
        expect(body?['product_weight_option_id'], 'weight-id');
        expect(body?['packaging'], 'تفريغ هواء');
        cartItem = {
          'id': 'cart-item-id',
          'quantity': '1.000',
          'line_total': '50.25',
          'packaging': body?['packaging'],
          'product': {
            'id': kStoreProducts.first.id,
            'name': 'منتج API',
            'unit': 'kg',
            'currency': 'SAR',
            'base_price': '50.25',
          },
          'weight_option': {'id': 'weight-id', 'label': 'كيلو'},
        };
        return cartData;
      case 'cart/items/cart-item-id':
        expect(method, 'PATCH');
        cartItemPatch = body;
        cartItem = {
          ...?cartItem,
          'quantity': '${body?['quantity']}',
          'packaging': body?['packaging'],
          'notes': body?['notes'],
          'cutting_option': {
            'id': body?['cutting_preparation_option_id'],
            'name_ar': 'مكعبات'
          },
        };
        return cartData;
      case 'cart/delivery-method':
        expect(method, 'PUT');
        selectedMethod = methods.singleWhere(
            (option) => option['id'] == body?['delivery_method_id']);
        return cartData;
      case 'checkout':
        if (body?['payment_method'] == 'wallet') {
          walletCheckoutBody = body;
          if (rejectWallet) {
            throw const AccountApiException(422, 'POINTS_PAYMENT_DISABLED');
          }
          return {
            ...totals,
            'total': '0.00',
            'loyalty_points_redeemed': 6525,
            'loyalty_discount': '65.25',
            'id': 'order-id',
            'order_number': 'AW-ORDER-2',
            'status': 'placed',
            'customer_invoice_available': true,
            'created_at': '2030-01-01T12:00:00Z',
          };
        }
        expect(body?['payment_method'], 'cash');
        expect(body?['scheduled_at'], '2030-01-01T07:15:00.000Z');
        expect(body?['delivery_method_id'], 'express');
        expect(body?['delivery_method_price'], '15.00');
        expect(body?['loyalty_points'], 100);
        expect(idempotencyKey, 'checkout-key');
        return {
          ...totals,
          'total': '64.25',
          'loyalty_points_redeemed': 100,
          'loyalty_discount': '1.00',
          'id': 'order-id',
          'order_number': 'AW-ORDER-1',
          'delivery_method_name': 'التوصيل السريع',
          'status': 'placed',
          'created_at': '2030-01-01T12:00:00Z',
        };
      case 'payment-methods':
        return [
          {'value': 'cash', 'label': 'نقداً'},
          {'value': 'online', 'label': 'الدفع الإلكتروني'},
        ];
      case 'orders/order-id/payment':
        if (method == 'POST') paymentIdempotencyKey = idempotencyKey;
        return {
          'order_id': 'order-id',
          'order_number': 'AW-ORDER-1',
          'order_status':
              paymentResult == 'paid' ? 'placed' : 'pending_payment',
          'payment_status': paymentResult == 'paid' ? 'paid' : 'pending',
          'result': paymentResult,
          'payment': {
            'state': 'awaiting_payment',
            'payment_url': 'https://payment.paylink.sa/pay/info/123',
          },
          'return_url': 'https://localhost/payments/paylink/return',
          'trusted_hosts': ['paylink.sa', '*.paylink.sa'],
          'balance_due': '0.00',
        };
      case 'auth/logout':
        return null;
      case 'notifications':
        return [
          {
            'id': 'notification-id',
            'read_at': notificationsRead ? '2030-01-01' : null
          },
        ];
      case 'notifications/read-all':
        expect(method, 'POST');
        notificationsRead = true;
        return null;
      case 'loyalty':
        return {
          'balance': loyaltyBalance,
          'settings': {
            'enabled': true,
            'min_redeem_points': 100,
            'points_payment_enabled': pointsPayment,
            'sar_per_point': '0.01',
          }
        };
      case 'loyalty/transactions':
        return [];
      case 'loyalty/quote':
        expect(body?['order_total'], 65.25);
        return {'points': 100, 'discount': '1.00'};
      case 'support':
        expect(method, 'POST');
        expect(body?['message'], 'استفسار عن الطلب');
        return {'id': 'ticket-id'};
      default:
        throw StateError('Unexpected request: $method $path');
    }
  }
}

class FakePush extends PushNotifications {
  FakePush({this.token = 'device-1'});
  final String? token;
  final refresh = StreamController<String>.broadcast();
  final arrived = StreamController<Map<String, dynamic>>.broadcast();

  @override
  Future<String?> deviceToken() async => token;

  @override
  String get platform => 'android';

  @override
  Stream<String> get tokenRefresh => refresh.stream;

  @override
  Stream<Map<String, dynamic>> get received => arrived.stream;
}

class PushApiFixture extends StoreApiFixture {
  final deviceRequests = <Map<String, dynamic>>[];
  int? serverNotifications;

  @override
  Future<Object?> data(String method, String path,
      {Map<String, dynamic>? body,
      String? token,
      String? idempotencyKey}) async {
    if (path == 'device-token') {
      deviceRequests.add({'method': method, 'session': token, ...?body});
      return null;
    }
    if (path == 'notifications' && serverNotifications != null) {
      return List.generate(serverNotifications!,
          (i) => {'id': 'n$i', 'title': 'تحديث على طلبك', 'read_at': null});
    }
    return super.data(method, path,
        body: body, token: token, idempotencyKey: idempotencyKey);
  }
}
