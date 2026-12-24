import 'package:alwady_app/data/account_api.dart';
import 'package:alwady_app/data/device_location.dart';
import 'package:alwady_app/models/delivery_address.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/screens/flow_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart' show Placemark;
import 'package:provider/provider.dart';

const channel = MethodChannel('flutter.baseflow.com/geolocator');
const jeddahArabic = Placemark(
    subLocality: 'حي الروضة',
    thoroughfare: 'شارع الأمير سلطان',
    subThoroughfare: '12',
    locality: 'جدة');
const jeddahEnglish = Placemark(locality: 'Jeddah');

void main() {
  final realLookup = placemarksAt;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
            channel,
            (call) async => switch (call.method) {
                  'isLocationServiceEnabled' => true,
                  'checkPermission' => 2,
                  'getCurrentPosition' => {
                      'latitude': 21.5,
                      'longitude': 39.1,
                      'timestamp': 0
                    },
                  _ => null,
                });
  });
  tearDown(() {
    placemarksAt = realLookup;
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  void lookup(Placemark arabic, Placemark english) =>
      placemarksAt = (latitude, longitude, locale) async {
        expect((latitude, longitude), (21.5, 39.1));
        return [locale.languageCode == 'ar' ? arabic : english];
      };

  Future<void> open(WidgetTester tester, {DeliveryAddress? existing}) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = AppProvider(
        accountApi: AccountApi(Uri.parse('https://example.test/api/v1/')))
      ..deliveryCities = const ['Dammam', 'Jeddah', 'Riyadh'];
    addTearDown(app.dispose);
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(home: AddressFormScreen(existing: existing))));
    await tester.pumpAndSettle();
  }

  Future<void> useLocation(WidgetTester tester) async {
    await tester.tap(find.text('استخدم موقعي الحالي'));
    await tester.pumpAndSettle();
  }

  testWidgets('the current location fills the address and the city',
      (tester) async {
    lookup(jeddahArabic, jeddahEnglish);
    await open(tester);
    await useLocation(tester);
    expect(find.text('حي الروضة، شارع الأمير سلطان، 12'), findsOneWidget);
    expect(find.text('Jeddah'), findsOneWidget);
    expect(find.text('تم تحديد موقعك على الخريطة'), findsOneWidget);
  });

  testWidgets('details the customer typed are kept', (tester) async {
    lookup(jeddahArabic, jeddahEnglish);
    await open(tester);
    await tester.enterText(find.byType(TextField), 'شقة 5 بجوار المسجد');
    await useLocation(tester);
    expect(find.text('شقة 5 بجوار المسجد'), findsOneWidget);
    expect(find.text('Jeddah'), findsOneWidget);
  });

  testWidgets('a location outside the delivery cities asks for the city',
      (tester) async {
    lookup(
        const Placemark(thoroughfare: 'شارع عباس العقاد', locality: 'القاهرة'),
        const Placemark(locality: 'Cairo'));
    await open(tester,
        existing: const DeliveryAddress(
            id: '1', label: 'المنزل', address: 'حي قديم', city: 'Riyadh'));
    await useLocation(tester);
    expect(find.text('شارع عباس العقاد'), findsOneWidget);
    expect(find.text('Riyadh'), findsNothing);
    expect(find.text('موقعك خارج مدن التوصيل. اختر مدينة التوصيل من القائمة.'),
        findsOneWidget);
  });

  testWidgets('a failed address lookup keeps the position and says so',
      (tester) async {
    placemarksAt = (_, __, ___) async => throw PlatformException(code: 'IO');
    await open(tester);
    await useLocation(tester);
    expect(find.text('تم تحديد موقعك على الخريطة'), findsOneWidget);
    expect(find.text('تم حفظ موقعك، لكن تعذّر جلب العنوان. اكتبه بالتفصيل.'),
        findsOneWidget);
  });
}
