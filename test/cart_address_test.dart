import 'dart:async';

import 'package:alwady_app/core/utils/arabic_numbers.dart';
import 'package:alwady_app/data/account_api.dart';
import 'package:alwady_app/data/device_location.dart';
import 'package:alwady_app/models/delivery_address.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/screens/account_screens.dart';
import 'package:alwady_app/screens/cart_screen.dart';
import 'package:alwady_app/widgets/design_widgets.dart';
import 'package:alwady_app/widgets/store_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_fixture.dart';
import 'widget_test.dart' show host;

/// A signed-in customer in Dammam (delivery 16) with one line in the cart.
class CartApiFixture extends AccountApi {
  CartApiFixture() : super(Uri.parse('http://localhost/api/v1/'));

  static const fees = {'Dammam': '16.00', 'Jeddah': '25.00'};
  Map<String, dynamic> address = {
    'id': 'address-id',
    'label': 'المنزل',
    'street': 'حي الفضيلة',
    'city': 'Dammam',
    'is_default': true,
  };
  bool addressDeleted = false;
  String cartCity = 'Dammam';
  AccountApiException? quantityError;
  Completer<void>? quantityGate;
  int quantityRequests = 0;

  Map<String, dynamic> get cart => {
        'address': addressDeleted ? null : address,
        'items': [
          {
            'id': 'line-id',
            'quantity': '1.000',
            'line_total': '1450.00',
            'product': {
              'id': kStoreProducts.first.id,
              'name': 'نعيمي كامل',
              'unit': 'piece',
              'currency': 'SAR',
              'base_price': '1450.00',
            },
            'weight_option': {'id': 'weight-id', 'label': 'نعيمي لباني'},
          }
        ],
        'totals': {
          'subtotal': '1450.00',
          'delivery_fee': addressDeleted ? '0.00' : fees[cartCity],
          'total': '1450.00',
        },
      };

  @override
  Future<Object?> data(String method, String path,
      {Map<String, dynamic>? body,
      String? token,
      String? idempotencyKey}) async {
    switch ('$method $path') {
      case 'POST auth/otp/verify':
        return {
          'user': {'name': 'عميل', 'phone': '966511100098'},
          'token': 'session-token'
        };
      case 'GET addresses':
        return [if (!addressDeleted) address];
      case 'PATCH addresses/address-id':
        return address = {...address, ...?body};
      case 'DELETE addresses/address-id':
        addressDeleted = true;
        return null;
      case 'PUT cart/address':
        cartCity = address['city'] as String;
        return cart;
      case 'GET cart':
        return cart;
      case 'PATCH cart/items/line-id':
        quantityRequests++;
        await quantityGate?.future;
        if (quantityError case final error?) throw error;
        return cart;
      default:
        return method == 'GET' ? [] : null;
    }
  }
}

void main() {
  Future<AppProvider> signedIn(CartApiFixture api) async {
    final app = AppProvider(accountApi: api);
    addTearDown(app.dispose);
    await app.requestPhoneCode('511100098', '+966');
    await app.verifyPhoneCode('1234');
    await pumpEventQueue();
    expect(app.deliveryFee, 16);
    return app;
  }

  Future<void> pumpCart(WidgetTester tester, AppProvider app) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(app, const CartScreen()));
    await tester.pumpAndSettle();
  }

  test('editing the city of the cart address updates the delivery fee',
      () async {
    final app = await signedIn(CartApiFixture());
    final current = app.currentAddress;
    await app.saveDeliveryAddress(
        DeliveryAddress(
            id: current.id,
            label: current.label,
            address: current.address,
            city: 'Jeddah'),
        editing: true);
    expect(app.currentAddress.city, 'Jeddah');
    expect(app.deliveryFee, 25);
  });

  testWidgets('a cart without an address never promises free delivery',
      (tester) async {
    final app = (await tester.runAsync(() => signedIn(CartApiFixture())))!;
    await tester.runAsync(() => app.deleteDeliveryAddress('address-id'));
    await pumpCart(tester, app);
    expect(find.text('بعد اختيار العنوان'), findsOneWidget);
    expect(find.text('مجاني'), findsNothing);

    await tester.tap(find.text('أكمل الطلب'));
    await tester.pumpAndSettle();
    expect(find.byType(AddressesSheet), findsOneWidget);
  });

  testWidgets('a rejected quantity shows the reason from the server',
      (tester) async {
    final api = CartApiFixture()
      ..quantityError = const AccountApiException(
          422, 'INSUFFICIENT_STOCK', 'الكمية المطلوبة غير متوفرة حاليًا.');
    final app = (await tester.runAsync(() => signedIn(api)))!;
    await pumpCart(tester, app);
    expect(find.text('1'), findsWidgets);
    expect(find.text('1.0'), findsNothing);
    await tester.tap(find.byTooltip('زيادة'));
    await tester.pumpAndSettle();
    expect(find.text('الكمية المطلوبة غير متوفرة حاليًا.'), findsOneWidget);
  });

  testWidgets('a second tap while the quantity is saving is ignored',
      (tester) async {
    final api = CartApiFixture()..quantityGate = Completer<void>();
    final app = (await tester.runAsync(() => signedIn(api)))!;
    await pumpCart(tester, app);
    await tester.tap(find.byTooltip('زيادة'));
    await tester.pump();
    await tester.tap(find.byTooltip('زيادة'));
    await tester.pump();
    api.quantityGate!.complete();
    await tester.pumpAndSettle();
    expect(api.quantityRequests, 1);
    expect(find.text('تعذّر تعديل السلة.'), findsNothing);
  });

  testWidgets('tapping the home address opens the saved addresses',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    await tester.pumpWidget(host(app, const Scaffold(body: StoreHeader())));
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((widget) =>
        widget is Text &&
        widget.data == app.deliveryAddress.split('،').take(2).join('،')));
    await tester.pumpAndSettle();
    expect(find.byType(AddressesSheet), findsOneWidget);
    expect(find.text('تعديل'), findsWidgets);
  });

  testWidgets('digits are English in prices, texts and the date picker',
      (tester) async {
    ArabicNumbers.useEnglishDates();
    expect(ArabicNumbers.convert('١٢٫5'), '12٫5');
    expect(money(1450), startsWith('1450'));
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    expect(app.appText('لحوم طازجة ١٠٠٪'), 'لحوم طازجة 100٪');
    await tester.pumpWidget(host(
        app,
        Scaffold(
            body: CalendarDatePicker(
                initialDate: DateTime(2030, 1, 15),
                firstDate: DateTime(2030),
                lastDate: DateTime(2031),
                onDateChanged: (_) {}))));
    await tester.pumpAndSettle();
    expect(find.text('15'), findsOneWidget);
    expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
  });

  test('a device without GPS falls back to the network position', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('flutter.baseflow.com/geolocator');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final accuracies = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isLocationServiceEnabled':
          return true;
        case 'checkPermission':
          return 2;
        case 'getCurrentPosition':
          accuracies.add((call.arguments as Map)['accuracy']);
          if (accuracies.length == 1) throw TimeoutException('no GPS');
          return {'latitude': 21.5, 'longitude': 39.1, 'timestamp': 0};
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final position = await currentDeviceLocation();
    expect(position.latitude, 21.5);
    expect(accuracies, hasLength(2));
    expect(accuracies.first, isNot(accuracies.last));
  });
}
