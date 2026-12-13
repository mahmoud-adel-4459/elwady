import 'catalog_fixture.dart';
import 'package:alwady_app/data/catalog_api.dart';
import 'package:alwady_app/widgets/store_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:alwady_app/core/theme/app_theme.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/providers/loyalty_provider.dart';
import 'package:alwady_app/screens/home_screen.dart';
import 'package:alwady_app/screens/categories_screen.dart';
import 'package:alwady_app/screens/onboarding_screen.dart';
import 'package:alwady_app/screens/main_navigation_screen.dart';
import 'package:alwady_app/models/product.dart';
import 'package:alwady_app/screens/product_details_screen.dart';

Widget host(AppProvider app, Widget screen) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: app),
        ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar', 'SA'),
        supportedLocales: const [Locale('ar', 'SA')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: screen,
      ),
    );

void main() {
  setUpAll(() async {
    final loader = FontLoader('Cairo');
    for (final weight in [400, 500, 600, 700, 800]) {
      loader.addFont(rootBundle.load('assets/fonts/Cairo-$weight.ttf'));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  testWidgets('A discounted product card shows the discount and the old price',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    Product product({double? before, bool hasOffer = false, String? name}) =>
        Product(
            id: 'offer-product',
            title: 'نعيمي',
            subtitle: 'ذبائح',
            category: 'live',
            price: 170,
            priceBefore: before,
            hasOffer: hasOffer,
            offerName: name,
            currency: 'SAR',
            unit: 'رأس',
            baseWeight: 1,
            mainImage: '',
            rating: 0,
            reviewsCount: 0,
            description: '',
            fromCatalogApi: true);
    Future<void> show(Product product) => tester.pumpWidget(host(
        app,
        Scaffold(
            body: SizedBox(
                width: 220,
                child: StoreProductCard(product: product, compact: true)))));

    await show(product(before: 200, hasOffer: true, name: 'خصم الجمعة'));
    expect(find.text('خصم 15%'), findsOneWidget);
    final struck = <String>[];
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        if (span is TextSpan &&
            span.style?.decoration == TextDecoration.lineThrough) {
          struck.add(span.text ?? '');
        }
        return true;
      });
    }
    expect(struck, hasLength(1));
    expect(struck.single, contains('200'));

    await show(product(before: 170));
    expect(find.textContaining('خصم'), findsNothing);

    await show(product(before: 170, hasOffer: true, name: 'اشترِ 2 واحصل 1'));
    expect(find.text('اشترِ 2 واحصل 1'), findsOneWidget);
  });

  testWidgets('The heart on a product card toggles the wishlist in place',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    final product = app.products.first;
    await tester.pumpWidget(host(
        app,
        Scaffold(
            body: SizedBox(
                width: 220,
                child: StoreProductCard(product: product, compact: true)))));

    await tester.tap(find.byTooltip('إضافة للمفضلة'));
    await tester.pumpAndSettle();

    expect(app.wishlist, contains(product.id));
    expect(find.byType(ProductDetailsScreen), findsNothing);
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.tap(find.byTooltip('إزالة من المفضلة'));
    await tester.pumpAndSettle();

    expect(app.wishlist, isNot(contains(product.id)));
  });

  testWidgets(
      'Catalog retries after a failed request and displays the response',
      (tester) async {
    var requests = 0;
    final app = AppProvider(fetchCatalog: () async {
      if (++requests == 1) throw StateError('Catalog unavailable');
      return fixtureCatalog;
    });
    await tester.pumpWidget(host(app, const HomeScreen()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await app.loadCatalog();
    await tester.pumpAndSettle();
    expect(find.text('تعذّر تحميل المتجر'), findsOneWidget);
    expect(app.products, isEmpty);

    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(find.text('تعذّر تحميل المتجر'), findsNothing);
    expect(find.text('جودة مضمونة'), findsOneWidget);
    expect(requests, 2);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('Server product details display the returned weight and currency',
      (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = AppProvider();
    const product = Product(
      id: 'server-product-id',
      title: 'منتج من المتجر',
      subtitle: '',
      category: 'server-category-id',
      price: 49.5,
      currency: 'SAR',
      unit: 'كيلو',
      baseWeight: 1,
      mainImage: '',
      rating: 0,
      reviewsCount: 0,
      description: 'وصف المنتج',
      sizeOptions: [SizeOption('وزن المتجر', 49.5, id: 'server-weight-id')],
      fromCatalogApi: true,
    );
    await tester
        .pumpWidget(host(app, const ProductDetailsScreen(product: product)));
    await tester.pumpAndSettle();
    expect(find.text('منتج من المتجر'), findsOneWidget);
    expect(find.text('وزن المتجر'), findsOneWidget);
    expect(find.textContaining('\u20C1'), findsWidgets);
    expect(find.textContaining('ج.م'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  for (final width in [320.0, 390.0, 430.0]) {
    testWidgets('Home fits an Arabic mobile viewport of $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = fixtureAppProvider();
      await tester.pumpWidget(host(app, const HomeScreen()));
      await tester.pumpAndSettle();
      expect(find.text('جودة مضمونة'), findsOneWidget);
      expect(find.text('ذبح يومي'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    });
  }

  testWidgets('Hero displays promotion images from the catalog after refresh',
      (tester) async {
    var hasBanner = false;
    final app = AppProvider(fetchCatalog: () async {
      final List<CatalogPromotion> promotions = [
        (
          title: 'البنر المستقل',
          image: 'assets/images/steak.jpg',
          productId: null,
          categoryId: null,
          isHomeFeature: true,
        ),
        (
          title: 'بنر إضافي بين الأقسام',
          image: 'assets/images/steak.jpg',
          productId: null,
          categoryId: null,
          isHomeFeature: true,
        ),
        (
          title: 'عرض بدون صورة',
          image: null,
          productId: null,
          isHomeFeature: false,
          categoryId: null
        ),
        if (hasBanner)
          (
            title: 'عرض الواجهة',
            image: 'assets/images/product_2.jpg',
            productId: null,
            isHomeFeature: false,
            categoryId: 'per_kg'
          ),
      ];
      return (
        categories: fixtureCatalog.categories,
        products: fixtureCatalog.products,
        promotions: promotions,
      );
    });
    await app.loadCatalog();
    await tester.pumpWidget(host(app, const Scaffold(body: HomeHero())));
    expect(find.byType(PageView), findsNothing);
    hasBanner = true;
    await app.loadCatalog();
    await tester.pumpAndSettle();
    final image = find.byType(CatalogImage);
    expect(tester.widget<CatalogImage>(image).source,
        'assets/images/product_2.jpg');
    await tester.tap(image);
    expect(app.currentCategory, 'per_kg');
    expect(app.currentTab, 1);
    app.setCategory('all');
    await tester.pumpWidget(host(app, const HomeScreen()));
    final homeScroll = find
        .byWidgetPredicate((widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down)
        .first;
    await tester.scrollUntilVisible(find.text('البنر المستقل'), 300,
        scrollable: homeScroll);
    expect(find.text('البنر المستقل'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('بنر إضافي بين الأقسام'), 200,
        scrollable: homeScroll);
    expect(find.text('بنر إضافي بين الأقسام'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('Search keeps focus, filters results and clears via back',
      (tester) async {
    final app = fixtureAppProvider();
    await tester.pumpWidget(host(app, const HomeScreen()));
    await tester.enterText(find.byType(TextField), 'كبدة حاشي');
    await tester.pumpAndSettle();
    expect(find.text('نتائج البحث'), findsOneWidget);
    expect(find.text('كبدة حاشي بلدي لباني 500جرام'), findsOneWidget);
    expect(find.text('دجاج كامل 800'), findsNothing);
    await tester.enterText(find.byType(TextField), 'منتج غير موجود');
    await tester.pumpAndSettle();
    expect(find.text('لا توجد منتجات مطابقة للبحث'), findsOneWidget);
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(app.searchQuery, isEmpty);
    expect(app.currentCategory, 'all');
    expect(find.text('جودة مضمونة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('Category images open a filtered listing', (tester) async {
    final app = fixtureAppProvider();
    await tester.pumpWidget(host(app, const CategoriesScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('لحوم بالكيلو'));
    await tester.pumpAndSettle();
    expect(app.currentCategory, 'per_kg');
    expect(find.text('نعيمي بلدي كيلو'), findsOneWidget);
    expect(find.text('النعيمي'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('Category with sub-categories shows their cards first',
      (tester) async {
    final app = fixtureAppProvider();
    await tester.pumpWidget(host(app, const CategoriesScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الذبائح المذبوحة'));
    await tester.pumpAndSettle();
    expect(app.showingSubCategories, isTrue);
    expect(find.text('نعيمي بلدي'), findsOneWidget);
    expect(find.text('نص نعيمي'), findsNothing);
    await tester.ensureVisible(find.text('نعيمي بلدي'));
    await tester.tap(find.text('نعيمي بلدي'));
    await tester.pumpAndSettle();
    expect(app.currentSubCategory, 'naemi');
    expect(find.text('نص نعيمي'), findsOneWidget);
    expect(find.text('نص نجدي'), findsNothing);
    app.setFlow(AppFlow.main);
    app.handleBack();
    await tester.pumpAndSettle();
    expect(app.showingSubCategories, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('Onboarding advances through both slides', (tester) async {
    final app = fixtureAppProvider()..setFlow(AppFlow.onboarding);
    await tester.pumpWidget(host(app, const OnboardingScreen()));
    await tester.pumpAndSettle();
    expect(find.text('لحوم فاخرة تصل إلى بابك'), findsOneWidget);
    await tester.ensureVisible(find.text('التالي'));
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('اختر تقطيعك وكمياتك'), findsOneWidget);
    await tester.ensureVisible(find.text('ابدأ التسوق'));
    await tester.tap(find.text('ابدأ التسوق'));
    expect(app.currentFlow, AppFlow.login);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('Floating navigation opens categories and profile',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = fixtureAppProvider();
    await tester.pumpWidget(host(app, const MainNavigationScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأقسام').last);
    await tester.pumpAndSettle();
    expect(app.currentTab, 1);
    await tester.tap(find.text('حسابي'));
    await tester.pumpAndSettle();
    expect(app.currentTab, 4);
    expect(find.text('المعلومات الشخصية'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('Home and Categories tabs clear the previous category listing',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = fixtureAppProvider()..setFlow(AppFlow.main);
    addTearDown(app.dispose);
    await tester.pumpWidget(host(app, const MainNavigationScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(InkWell, 'الأقسام').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('لحوم بالكيلو'));
    await tester.pumpAndSettle();
    expect(find.text('نعيمي بلدي كيلو'), findsOneWidget);

    await tester.tap(find.widgetWithText(InkWell, 'الرئيسية').last);
    await tester.pumpAndSettle();
    expect(find.text('جودة مضمونة'), findsOneWidget);
    expect(app.currentCategory, 'all');

    await tester.tap(find.widgetWithText(InkWell, 'الأقسام').last);
    await tester.pumpAndSettle();
    expect(find.byType(CategoryGrid), findsOneWidget);
    await tester.tap(find.text('لحوم بالكيلو'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, 'الأقسام').last);
    await tester.pumpAndSettle();
    expect(find.byType(CategoryGrid), findsOneWidget);
    expect(app.categoryListing, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Store tab buttons return scrolled pages to the top',
      (tester) async {
    tester.view.physicalSize = const Size(390, 690);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = fixtureAppProvider()..setFlow(AppFlow.main);
    addTearDown(app.dispose);
    await tester.pumpWidget(host(app, const MainNavigationScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(CategoriesScreen, skipOffstage: false), findsNothing);

    final homeView = find.descendant(
        of: find.byType(HomeScreen), matching: find.byType(CustomScrollView));
    final homeController =
        tester.widget<CustomScrollView>(homeView).controller!;
    await tester.drag(homeView, const Offset(0, -340));
    await tester.pumpAndSettle();
    expect(homeController.offset, greaterThan(100));

    await tester.tap(find.widgetWithText(InkWell, 'الأقسام').last);
    await tester.pumpAndSettle();
    expect(find.byType(CategoryGrid), findsOneWidget);

    await tester.tap(find.widgetWithText(InkWell, 'الرئيسية').last);
    await tester.pumpAndSettle();
    expect(homeController.offset, 0);
    expect(find.text('جودة مضمونة'), findsOneWidget);

    await tester.drag(homeView, const Offset(0, -340));
    await tester.pumpAndSettle();
    expect(homeController.offset, greaterThan(100));
    await tester.tap(find.widgetWithText(InkWell, 'الرئيسية').last);
    await tester.pumpAndSettle();
    expect(homeController.offset, 0);
    await tester.pumpWidget(const SizedBox());
  });
}
