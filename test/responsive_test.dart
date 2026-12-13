import 'package:alwady_app/core/utils/responsive.dart';
import 'package:alwady_app/models/cart_item.dart';
import 'package:alwady_app/screens/cart_screen.dart';
import 'package:alwady_app/screens/login_screen.dart';
import 'package:alwady_app/screens/product_details_screen.dart';
import 'package:alwady_app/widgets/product_summary_card.dart';
import 'package:alwady_app/widgets/store_widgets.dart';
import 'package:alwady_app/widgets/whatsapp_fab.dart';
import 'package:alwady_app/screens/main_navigation_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_fixture.dart';
import 'widget_test.dart' show host;

void setScreen(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  test('window size classes follow Material breakpoints', () {
    expect(windowSizeFor(599), WindowSize.compact);
    expect(windowSizeFor(600), WindowSize.medium);
    expect(windowSizeFor(839), WindowSize.medium);
    expect(windowSizeFor(840), WindowSize.expanded);
  });

  testWidgets('ContentWidth caps wide screens and leaves phones alone',
      (tester) async {
    Future<double> childWidth(double screen) async {
      setScreen(tester, screen, 900);
      const key = Key('child');
      await tester.pumpWidget(const MaterialApp(
          home: ContentWidth(child: SizedBox.expand(key: key))));
      return tester.getSize(find.byKey(key)).width;
    }

    expect(await childWidth(1024), 720);
    expect(await childWidth(390), 390);
  });

  testWidgets('wide screens navigate with a rail, phones with the bottom bar',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);

    setScreen(tester, 1366, 1024);
    await tester.pumpWidget(host(app, const MainNavigationScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);

    setScreen(tester, 390, 844);
    await tester.pumpWidget(host(app, const MainNavigationScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('الرئيسية'), findsOneWidget);
  });

  testWidgets('unfolding keeps the selected tab', (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    setScreen(tester, 390, 844);
    await tester.pumpWidget(host(app, const MainNavigationScreen()));
    await tester.pumpAndSettle();
    app.setTab(3);
    await tester.pumpAndSettle();

    setScreen(tester, 1024, 768);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(app.currentTab, 3);
    expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        3);

    setScreen(tester, 390, 844);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(app.currentTab, 3);
  });

  testWidgets('phone landscape is a short landscape', (tester) async {
    late bool shortLandscape;
    setScreen(tester, 844, 390);
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      shortLandscape = context.isShortLandscape;
      return const SizedBox();
    })));
    expect(shortLandscape, isTrue);

    setScreen(tester, 1180, 820);
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      shortLandscape = context.isShortLandscape;
      return const SizedBox();
    })));
    expect(shortLandscape, isFalse);
  });

  testWidgets('product grid fills tablets with more columns', (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    Future<int> columns(double width) async {
      setScreen(tester, width, 900);
      await tester.pumpWidget(host(
          app,
          Scaffold(
              body: CustomScrollView(slivers: [
            StoreProductSliver(products: app.products),
          ]))));
      await tester.pumpAndSettle();
      final cards = find.byType(StoreProductCard);
      final top = tester.getTopLeft(cards.first).dy;
      return cards
          .evaluate()
          .where((e) => tester.getTopLeft(find.byWidget(e.widget)).dy == top)
          .length;
    }

    expect(await columns(390), 2);
    expect(await columns(1024), greaterThanOrEqualTo(4));
  });

  testWidgets('product details uses two panes on wide screens', (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    setScreen(tester, 1180, 820);
    await tester
        .pumpWidget(host(app, ProductDetailsScreen(product: app.products[1])));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final gallery = tester.getRect(find.byType(CatalogImage).first);
    final summary = tester.getRect(find.byType(ProductSummaryCard));
    expect((gallery.center.dx - summary.center.dx).abs(), greaterThan(300));
    expect(summary.top, lessThan(gallery.bottom));
    // The add bar stays a bar at the bottom; the panes keep the height.
    final addBar = tester.getRect(find.text('أضف للسلة'));
    expect(addBar.top, greaterThan(820 - 120));
    expect(gallery.height, greaterThan(300));
  });

  testWidgets('cart shows the order summary beside the items on wide screens',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    app.addToCart(CartItem(
        product: app.products[1],
        weightLabel: '1 كيلو',
        weightMultiplier: 1,
        quantity: 1,
        cut: 'مكعبات',
        packaging: 'تغليف عادي',
        notes: '',
        totalPrice: 380));
    app.setTab(2);
    setScreen(tester, 1366, 1024);
    await tester.pumpWidget(host(app, const MainNavigationScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final items = tester.getRect(find.text('المنتجات المختارة'));
    final summary = tester.getRect(find.text('ملخص الحساب'));
    expect((items.center.dx - summary.center.dx).abs(), greaterThan(300));
    // The WhatsApp button must not cover «أكمل الطلب».
    final whatsapp = tester.getRect(find.byType(WhatsAppFab));
    final checkout = tester.getRect(find.ancestor(
        of: find.text('أكمل الطلب'), matching: find.byType(FilledButton)));
    expect(whatsapp.overlaps(checkout.inflate(8)), isFalse);
  });

  testWidgets('login form keeps a readable width on tablets', (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    setScreen(tester, 1024, 768);
    await tester.pumpWidget(host(app, const LoginScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(TextField).first).width,
        lessThanOrEqualTo(480));
  });

  testWidgets('rotating across the rail breakpoint keeps cart screen state',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    app.addToCart(CartItem(
        product: app.products[1],
        weightLabel: '1 كيلو',
        weightMultiplier: 1,
        quantity: 1,
        cut: 'مكعبات',
        packaging: 'تغليف عادي',
        notes: '',
        totalPrice: 380));
    app.setTab(2);
    setScreen(tester, 820, 1180);
    await tester.pumpWidget(host(app, const MainNavigationScreen()));
    await tester.pumpAndSettle();
    final before = tester.state(find.byType(CartScreen));

    setScreen(tester, 1180, 820); // iPad rotated: rail appears
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(identical(tester.state(find.byType(CartScreen)), before), isTrue);
  });

  testWidgets('ContentWidth keeps its child mounted across the cap',
      (tester) async {
    setScreen(tester, 390, 844);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: ContentWidth(maxWidth: 480, child: TextField()))));
    final before = tester.state(find.byType(TextField));

    setScreen(tester, 844, 390);
    await tester.pumpAndSettle();
    expect(identical(tester.state(find.byType(TextField)), before), isTrue);
  });

  testWidgets('cart button follows the two-pane layout at its breakpoint',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    app.addToCart(CartItem(
        product: app.products[1],
        weightLabel: '1 كيلو',
        weightMultiplier: 1,
        quantity: 1,
        cut: 'مكعبات',
        packaging: 'تغليف عادي',
        notes: '',
        totalPrice: 380));
    setScreen(tester, 860, 1000);
    await tester.pumpWidget(host(app, const CartScreen()));
    await tester.pumpAndSettle();
    final items = tester.getRect(find.text('المنتجات المختارة'));
    final summary = tester.getRect(find.text('ملخص الحساب'));
    expect((items.center.dx - summary.center.dx).abs(), greaterThan(200));
    final button = tester.getSize(find.ancestor(
        of: find.text('أكمل الطلب'), matching: find.byType(FilledButton)));
    expect(button.width, 368);
  });

  testWidgets('categories stay two columns on every phone, more on tablets',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    Future<int> columns(double width) async {
      setScreen(tester, width, 900);
      await tester.pumpWidget(host(
          app,
          Scaffold(
              body: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: CategoryGrid(
                      items: app.catalogCategories, onTap: (_) {})))));
      await tester.pumpAndSettle();
      final tiles = find.byType(InkWell);
      final top = tester.getTopLeft(tiles.first).dy;
      return tiles
          .evaluate()
          .where((e) => tester.getTopLeft(find.byWidget(e.widget)).dy == top)
          .length;
    }

    for (final phone in [320.0, 360.0, 375.0, 390.0, 412.0, 430.0]) {
      expect(await columns(phone), 2, reason: 'phone ${phone.toInt()}');
    }
    expect(await columns(820), 3);
    expect(await columns(1100), 4);
  });

  testWidgets('product details is side by side on iPad portrait',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    setScreen(tester, 820, 1180);
    await tester
        .pumpWidget(host(app, ProductDetailsScreen(product: app.products[1])));
    await tester.pumpAndSettle();
    final gallery = tester.getRect(find.byType(CatalogImage).first);
    final summary = tester.getRect(find.byType(ProductSummaryCard));
    expect((gallery.center.dx - summary.center.dx).abs(), greaterThan(250));
    expect(gallery.height, lessThan(400));
  });

  testWidgets('product details image stays moderate on an unfolded Fold',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    setScreen(tester, 673, 841);
    await tester
        .pumpWidget(host(app, ProductDetailsScreen(product: app.products[1])));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(CatalogImage).first).width,
        lessThanOrEqualTo(560));
  });
}
