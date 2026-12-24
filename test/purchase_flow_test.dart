import 'catalog_fixture.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/data/account_api.dart';
import 'package:alwady_app/models/cart_item.dart';
import 'package:alwady_app/models/product.dart';
import 'package:alwady_app/screens/cart_screen.dart';
import 'package:alwady_app/models/delivery_slot.dart';
import 'package:alwady_app/screens/main_navigation_screen.dart';
import 'package:alwady_app/screens/product_details_screen.dart';
import 'package:alwady_app/screens/checkout_screen.dart';
import 'package:alwady_app/screens/thank_you_screen.dart';
import 'package:alwady_app/screens/order_tracking_screen.dart';
import 'package:alwady_app/widgets/product_summary_card.dart';
import 'widget_test.dart' show host;

void main() {
  setUpAll(() async {
    final loader = FontLoader('Cairo');
    for (final weight in [400, 500, 600, 700, 800]) {
      loader.addFont(rootBundle.load('assets/fonts/Cairo-$weight.ttf'));
    }
    await loader.load();
  });
  testWidgets('Product summary follows the reference and selected size',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    const product = Product(
      id: 'naemi',
      title: 'نعيمي ١',
      subtitle: '',
      category: 'slaughtered',
      price: 1600,
      currency: 'SAR',
      unit: 'قطعة',
      baseWeight: 1,
      mainImage: 'assets/images/steak.jpg',
      rating: 0,
      reviewsCount: 0,
      description: '',
      fromCatalogApi: true,
      sizeOptions: [
        SizeOption('الحجم الأول', 1600,
            priceWithTax: 1780,
            pointsPrice: 7120,
            weightKg: 16,
            weightMaxKg: 17,
            loyaltyPoints: 890),
        SizeOption('الحجم ٢', 800,
            portion: 'whole',
            portionLabel: 'ذبيحة كاملة',
            priceWithTax: 890,
            pointsPrice: 3560,
            weightKg: 8,
            loyaltyPoints: 445),
        SizeOption('الحجم ٢', 400,
            portion: 'half',
            portionLabel: 'نصف ذبيحة',
            priceWithTax: 445,
            pointsPrice: 1780,
            weightKg: 4,
            loyaltyPoints: 222),
        SizeOption('الحجم ٣', 300, loyaltyPoints: 0),
      ],
    );
    await tester
        .pumpWidget(host(app, const ProductDetailsScreen(product: product)));
    await tester.pumpAndSettle();

    Finder inSummary(String text) => find.descendant(
          of: find.byType(ProductSummaryCard),
          matching: find.text(text),
        );
    final cash = inSummary('السعر شامل الضريبة');
    final points = inSummary('سعر المنتج بالنقاط');
    final weight = inSummary('16-17كيلو');
    final loyalty = inSummary('نقاط الولاء');
    expect(inSummary('نعيمي 1'), findsOneWidget);
    expect(inSummary('1,780'), findsOneWidget);
    expect(inSummary('7,120 نقطة'), findsOneWidget);
    expect(inSummary('اكسب 890.00 نقطة ولاء مع هذا الطلب'), findsOneWidget);
    expect(tester.getCenter(cash).dx, greaterThan(tester.getCenter(points).dx));
    expect(tester.getCenter(cash).dy, lessThan(tester.getCenter(weight).dy));
    expect(tester.getCenter(weight).dy, lessThan(tester.getCenter(loyalty).dy));

    final secondSize = find.text('الحجم 2');
    await tester.ensureVisible(secondSize);
    await tester.tap(secondSize);
    await tester.pumpAndSettle();
    expect(inSummary('890'), findsOneWidget);
    expect(inSummary('3,560 نقطة'), findsOneWidget);
    expect(inSummary('اكسب 445.00 نقطة ولاء مع هذا الطلب'), findsOneWidget);
    expect(inSummary('8 كيلو'), findsOneWidget);

    final half = find.text('نصف ذبيحة');
    await tester.ensureVisible(half);
    await tester.tap(half);
    await tester.pumpAndSettle();
    expect(inSummary('445'), findsOneWidget);
    expect(inSummary('1,780 نقطة'), findsOneWidget);
    expect(inSummary('اكسب 222.00 نقطة ولاء مع هذا الطلب'), findsOneWidget);

    final increase = find.byTooltip('زيادة');
    await tester.ensureVisible(increase);
    await tester.tap(increase);
    await tester.pumpAndSettle();
    expect(find.text('الإجمالي (2 قطع)'), findsOneWidget);
    expect(inSummary('اكسب 444.00 نقطة ولاء مع هذا الطلب'), findsOneWidget);

    final thirdSize = find.text('الحجم 3');
    await tester.ensureVisible(thirdSize);
    await tester.tap(thirdSize);
    await tester.pumpAndSettle();
    expect(points, findsOneWidget);
    expect(inSummary('غير متاح'), findsOneWidget);
    expect(inSummary('اكسب 0.00 نقطة ولاء مع هذا الطلب'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Product data section lists description, origin, barcode and specs',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    Product product({bool withData = true}) => Product(
          id: 'data',
          title: 'حري',
          subtitle: '',
          category: 'slaughtered',
          price: 900,
          currency: 'SAR',
          unit: 'قطعة',
          baseWeight: 1,
          mainImage: 'assets/images/steak.jpg',
          rating: 0,
          reviewsCount: 0,
          description: withData ? 'لحم بلدي طازج' : '',
          fromCatalogApi: true,
          sizeOptions: const [SizeOption('وسط', 900)],
          origin: withData ? 'السعودية' : null,
          barcode: withData ? '6281234567890' : null,
          specifications: withData
              ? const [
                  (label: 'العمر', value: '6 أشهر'),
                  (label: 'التغذية', value: 'طبيعية'),
                ]
              : const [],
        );

    await tester
        .pumpWidget(host(app, ProductDetailsScreen(product: product())));
    await tester.pumpAndSettle();
    final title = find.text('بيانات المنتج');
    await tester.scrollUntilVisible(title, 200,
        scrollable: find.byType(Scrollable).first);
    for (final text in [
      'لحم بلدي طازج',
      'المنشأ',
      'السعودية',
      'الباركود',
      '6281234567890',
      'العمر',
      '6 أشهر',
      'التغذية',
      'طبيعية',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }

    await tester.pumpWidget(
        host(app, ProductDetailsScreen(product: product(withData: false))));
    await tester.pumpAndSettle();
    expect(find.text('بيانات المنتج', skipOffstage: false), findsNothing);
  });

  testWidgets('Guests ordering see a message that opens login', (tester) async {
    final app = AppProvider(
        initialCatalog: fixtureCatalog,
        accountApi: AccountApi(Uri.parse('https://example.test/api/v1/')));
    addTearDown(app.dispose);
    const product = Product(
      id: 'guest',
      title: 'حري',
      subtitle: '',
      category: 'slaughtered',
      price: 900,
      currency: 'SAR',
      unit: 'قطعة',
      baseWeight: 1,
      mainImage: 'assets/images/steak.jpg',
      rating: 0,
      reviewsCount: 0,
      description: '',
      fromCatalogApi: true,
      sizeOptions: [SizeOption('وسط', 900)],
    );

    await tester
        .pumpWidget(host(app, const ProductDetailsScreen(product: product)));
    await tester.pumpAndSettle();
    app.setFlow(AppFlow.main);
    await tester.tap(find.text('أضف للسلة'));
    await tester.pumpAndSettle();
    expect(find.text('سجّل دخولك أولًا'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(app.currentFlow, AppFlow.main);

    await tester.tap(find.text('أضف للسلة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الدخول'));
    await tester.pumpAndSettle();
    expect(app.currentFlow, AppFlow.login);
    expect(app.cartItems, isEmpty);
  });

  testWidgets('A sold out product tells the customer why it was not added',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = _SoldOutProvider();
    addTearDown(app.dispose);
    const product = Product(
      id: 'sold-out',
      title: 'نعيمي كامل',
      subtitle: '',
      category: 'slaughtered',
      price: 1450,
      currency: 'SAR',
      unit: 'قطعة',
      baseWeight: 1,
      mainImage: 'assets/images/steak.jpg',
      rating: 0,
      reviewsCount: 0,
      description: '',
      fromCatalogApi: true,
      sizeOptions: [SizeOption('لباني', 1450)],
    );
    await tester
        .pumpWidget(host(app, const ProductDetailsScreen(product: product)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أضف للسلة'));
    await tester.pumpAndSettle();
    expect(find.text('الكمية المطلوبة غير متوفرة حاليًا.'), findsOneWidget);
  });

  for (final (label, tab) in [('إتمام الطلب', 2), ('متابعة التسوق', 0)]) {
    testWidgets('Adding a product offers "$label"', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = fixtureAppProvider();
      final product = app.products.firstWhere((p) => p.id == '1496');
      await tester.pumpWidget(host(
          app,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => ProductDetailsScreen(
                              product: product,
                              editing: CartItem(
                                  product: product,
                                  weightLabel: '',
                                  weightMultiplier: 1,
                                  quantity: 1,
                                  cut: kCuttingOptions.first.name,
                                  packaging: 'أكياس حفظ وتجميد خاصة',
                                  notes: '',
                                  totalPrice: 0)))),
                  child: const Text('المتجر')))));
      await tester.tap(find.text('المتجر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أضف للسلة'));
      await tester.pumpAndSettle();
      expect(find.text('تمت إضافة المنتج إلى السلة'), findsOneWidget);
      expect(app.cartItems, hasLength(1));

      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(ProductDetailsScreen), findsNothing);
      expect(app.currentTab, tab);
    });
  }

  testWidgets('Cart lines reopen with their selections and save in place',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = fixtureAppProvider();
    final product = app.products.firstWhere((p) => p.id == '1496');
    const packaging = 'أكياس حفظ وتجميد خاصة';
    app.addToCart(CartItem(
        product: product,
        weightId:
            product.sizeOptions.isEmpty ? null : product.sizeOptions.first.id,
        weightLabel: product.sizeOptions.isEmpty
            ? '1 كجم'
            : product.sizeOptions.first.name,
        weightMultiplier: 1,
        quantity: 1,
        cut: kCuttingOptions.first.name,
        packaging: packaging,
        notes: 'تقطيع رفيع',
        totalPrice: 100));
    await tester.pumpWidget(host(app, const CartScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('تعديل المنتج'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'حفظ التعديلات');
    expect(save, findsOneWidget);
    final notes = find.byType(TextField);
    await tester.ensureVisible(notes);
    expect(find.text('تقطيع رفيع'), findsOneWidget);
    await tester.enterText(notes, 'بدون دهون');
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.byType(ProductDetailsScreen), findsNothing);
    expect(app.cartItems, hasLength(1));
    expect(app.cartItems.single.notes, 'بدون دهون');
    expect(app.cartItems.single.cut, kCuttingOptions.first.name);
    expect(app.cartItems.single.packaging, packaging);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Product customization, cart, checkout and tracking form a complete journey',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = fixtureAppProvider()
      ..setTab(1)
      ..openCategory('per_kg');
    await tester.pumpWidget(host(app, const MainNavigationScreen()));
    await tester.pumpAndSettle();
    final product =
        find.text(app.products.firstWhere((p) => p.id == '1496').title).first;
    await tester.ensureVisible(product);
    await tester.tap(product);
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailsScreen), findsOneWidget);
    final addToCart = find.widgetWithText(FilledButton, 'أضف للسلة');
    final before = app.cartItems.length;
    await tester.tap(addToCart);
    await tester.pumpAndSettle();
    final cuttingError = find.text('الرجاء اختيار التقطيع');
    final packagingError = find.text('الرجاء اختيار التغليف');
    expect(cuttingError, findsOneWidget);
    expect(packagingError, findsOneWidget);
    expect(tester.getTopLeft(cuttingError).dy, greaterThanOrEqualTo(0));
    expect(tester.getBottomLeft(cuttingError).dy,
        lessThan(tester.getTopLeft(addToCart).dy));
    expect(app.cartItems.length, before);

    final cutting = find.text(kCuttingOptions.first.name);
    await tester.ensureVisible(cutting);
    await tester.tap(cutting);
    await tester.pumpAndSettle();
    await tester.tap(addToCart);
    await tester.pumpAndSettle();
    expect(cuttingError, findsNothing);
    expect(packagingError, findsOneWidget);
    expect(tester.getTopLeft(packagingError).dy, greaterThanOrEqualTo(0));
    expect(tester.getBottomLeft(packagingError).dy,
        lessThan(tester.getTopLeft(addToCart).dy));
    expect(app.cartItems.length, before);

    const packaging = 'أكياس حفظ وتجميد خاصة';
    final packagingOption = find.text(packaging);
    await tester.ensureVisible(packagingOption);
    await tester.tap(packagingOption);
    await tester.pumpAndSettle();
    expect(packagingError, findsNothing);

    final notes = find.byType(TextField);
    await tester.ensureVisible(notes);
    await tester.tap(notes);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.enterText(notes, 'تقطيع رفيع');
    await tester.pumpAndSettle();
    const keyboardTop = 844 - 300;
    expect(tester.getBottomLeft(addToCart).dy, lessThanOrEqualTo(keyboardTop));
    expect(tester.getBottomLeft(find.textContaining('الإجمالي (1')).dy,
        lessThanOrEqualTo(keyboardTop));
    await tester.tap(addToCart);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(app.cartItems.length, before + 1);
    await tester.tap(find.text('متابعة التسوق'));
    await tester.pumpAndSettle();
    expect(app.cartItems.first.cut, kCuttingOptions.first.name);
    expect(app.cartItems.first.packaging, packaging);
    expect(app.cartItems.first.notes, 'تقطيع رفيع');
    final price = app.cartItems.first.totalPrice;
    app.updateQuantity(0, 2);
    expect(app.cartItems.first.totalPrice, price * 2);
    app.updateQuantity(0, 1);
    expect(app.cartItems.first.totalPrice, price);
    app.setTab(2);
    await tester.pumpAndSettle();
    final pay = find.widgetWithText(FilledButton, 'أكمل الطلب');
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(find.text('الرجاء اختيار يوم التوصيل'), findsOneWidget);
    expect(find.byType(CheckoutScreen), findsNothing);

    final tomorrow = find.byKey(const ValueKey('delivery-day-1'));
    await tester.ensureVisible(tomorrow);
    await tester.tap(tomorrow);
    await tester.pumpAndSettle();
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(find.text('الرجاء اختيار وقت التوصيل'), findsOneWidget);
    expect(find.byType(CheckoutScreen), findsNothing);

    final morning = find.byKey(const ValueKey('delivery-period-09:00'));
    for (final line in ['من 09:00 ص', 'إلى 12:00 م']) {
      expect(find.descendant(of: morning, matching: find.text(line)),
          findsOneWidget);
    }
    await tester.ensureVisible(morning);
    await tester.tap(morning);
    final otherDay = find.byKey(const ValueKey('delivery-day-2'));
    await tester.ensureVisible(otherDay);
    await tester.tap(otherDay);
    await tester.pumpAndSettle();
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(find.text('الرجاء اختيار وقت التوصيل'), findsOneWidget);
    await tester.ensureVisible(morning);
    await tester.tap(morning);
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    final riyadh = riyadhNow();
    expect(
      tester
          .widget<CheckoutScreen>(find.byType(CheckoutScreen))
          .order
          .scheduledAt,
      DateTime.utc(riyadh.year, riyadh.month, riyadh.day + 2, 6),
    );
    final total = app.cartTotal;
    await tester.tap(find.textContaining('تأكيد الطلب الآن'));
    await tester.pumpAndSettle();
    expect(find.byType(ThankYouScreen), findsOneWidget);
    expect(app.cartItems, isEmpty);
    expect(app.completedOrder!.total, total);
    await tester.tap(find.text('متابعة الطلب ←'));
    await tester.pumpAndSettle();
    expect(app.currentTab, 3);
    await tester.tap(find.text('تتبع الطلب').first);
    await tester.pumpAndSettle();
    expect(find.byType(OrderTrackingScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  test('Existing and new phone numbers keep React authentication routing', () {
    final app = fixtureAppProvider();
    app.submitPhoneNumber('501234567', '+966');
    app.verifyOtpSuccess();
    expect(app.currentFlow, AppFlow.locationPermission);
    app.submitPhoneNumber('599000001', '+966');
    app.verifyOtpSuccess();
    expect(app.currentFlow, AppFlow.profileSetup);
    app.completeProfileSetup(name: 'محمد', email: '', city: 'الرياض');
    expect(app.currentFlow, AppFlow.locationPermission);
    expect(app.customerName, 'محمد');
    app.dispose();
  });
}

class _SoldOutProvider extends AppProvider {
  _SoldOutProvider() : super(initialCatalog: fixtureCatalog);

  @override
  Future<void> submitCartItem(CartItem item,
          {String? weightId, String? cuttingId}) async =>
      throw const AccountApiException(
          422, 'INSUFFICIENT_STOCK', 'الكمية المطلوبة غير متوفرة حاليًا.');
}
