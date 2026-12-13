// New-customer lifecycle on a real device against a real API: register,
// browse, open a product with product data, visit the account pages and
// delete the account.
//
// Run against a local or staging backend only — it creates and deletes an
// account with a fresh phone number on every run:
//   flutter test integration_test/account_lifecycle_test.dart -d <device> \
//     --dart-define=API_BASE_URL=http://<host>:8000/api/v1/ \
//     --dart-define=E2E_OTP=1234
import 'package:alwady_app/main.dart' as app;
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/screens/account_screens.dart';
import 'package:alwady_app/screens/orders_screen.dart';
import 'package:alwady_app/screens/product_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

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
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a new customer registers, browses and deletes the account',
      (tester) async {
    expect(otp, isNotEmpty, reason: 'Pass --dart-define=E2E_OTP');
    // A fresh Saudi mobile number per run: 59XXXXXXX.
    final phone =
        '59${(DateTime.now().millisecondsSinceEpoch % 10000000).toString().padLeft(7, '0')}';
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

    await pumpUntil(tester, find.text('أدخل رمز التحقق'));
    final digits = find.byType(TextField);
    for (var i = 0; i < otp.length; i++) {
      await tester.enterText(digits.at(i), otp[i]);
      await tester.pump();
    }

    // Registration: profile details.
    await pumpUntil(tester, find.text('استكمال البيانات'));
    await tester.enterText(find.byType(TextField).first, 'عميل اختبار الجهاز');
    // Close the keyboard and let any SnackBar from the OTP step disappear:
    // both sit over the save button at the bottom.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('حفظ ومتابعة'));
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

    // Browse: categories tab, then a product that has product data.
    final deadline = DateTime.now().add(const Duration(seconds: 40));
    while (provider.catalogLoading && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(provider.products, isNotEmpty, reason: 'Catalog is empty');
    provider.setTab(1);
    await tester.pumpAndSettle();
    expect(find.text('الأقسام'), findsWidgets);

    provider.setTab(0);
    await tester.pumpAndSettle();
    final product = provider.products.firstWhere(
        (p) => p.fromCatalogApi && ProductDataCard.hasData(p),
        orElse: () => provider.products.first);
    provider.setSearch(product.title);
    await tester.pumpAndSettle();
    final title = find.text(product.title).last;
    await pumpUntil(tester, title);
    await tapVisible(tester, title);
    await pumpUntil(tester, find.byType(ProductDetailsScreen));
    provider.setSearch('');
    if (product.origin != null || product.specifications.isNotEmpty) {
      final section = find.text('بيانات المنتج');
      await tester.scrollUntilVisible(section, 300,
          scrollable: find
              .descendant(
                  of: find.byType(ProductDetailsScreen),
                  matching: find.byType(Scrollable))
              .first);
      if (product.origin case final origin?) {
        expect(find.text(origin), findsOneWidget);
      }
      for (final spec in product.specifications) {
        expect(find.text(spec.value), findsOneWidget);
      }
    }
    Navigator.of(tester.element(find.byType(ProductDetailsScreen))).pop();
    await tester.pumpAndSettle();

    // Orders tab renders for a brand-new account.
    provider.setTab(3);
    await pumpUntil(tester, find.byType(OrdersScreen));

    // Account: personal info, then delete.
    provider.setTab(4);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('المعلومات الشخصية'));
    await pumpUntil(tester, find.byType(PersonalInfoScreen));
    final delete = find.text('حذف الحساب').last;
    await tapVisible(tester, delete);
    await tester.tap(find.text('حذف نهائي'));
    await pumpUntil(tester, find.text('تسجيل الدخول'));
    expect(provider.authenticated, isFalse);
  });
}
