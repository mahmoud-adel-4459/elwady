import 'package:alwady_app/core/constants/contact.dart';
import 'package:alwady_app/screens/account_screens.dart';
import 'package:alwady_app/screens/flow_screens.dart';
import 'package:alwady_app/screens/login_screen.dart';
import 'package:alwady_app/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_fixture.dart';
import 'widget_test.dart' show host;

void main() {
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');

  List<String> recordLaunches(WidgetTester tester, {bool opens = true}) {
    final urls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcher,
        (call) async {
      if (call.method == 'launch') {
        urls.add((call.arguments as Map)['url'] as String);
      }
      return opens;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, null));
    return urls;
  }

  for (final (name, screen) in [
    ('login', const LoginScreen()),
    ('profile', const ProfileScreen()),
  ]) {
    testWidgets('$name opens the privacy policy', (tester) async {
      final urls = recordLaunches(tester);
      final app = fixtureAppProvider();
      addTearDown(app.dispose);
      await tester.pumpWidget(host(app, screen));
      await tester.pumpAndSettle();
      final link = find.text('سياسة الخصوصية');
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(urls, [kPrivacyPolicyUrl]);
    });
  }

  testWidgets('a link that cannot open shows an error', (tester) async {
    recordLaunches(tester, opens: false);
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    await tester.pumpWidget(host(app, const LoginScreen()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('سياسة الخصوصية'));
    await tester.tap(find.text('سياسة الخصوصية'));
    await tester.pumpAndSettle();
    expect(find.text('تعذّر فتح سياسة الخصوصية'), findsOneWidget);
  });

  testWidgets('adding an address opens the address form directly',
      (tester) async {
    final app = fixtureAppProvider();
    addTearDown(app.dispose);
    await tester.pumpWidget(host(app, const Scaffold(body: AddressesSheet())));
    await tester.pumpAndSettle();
    final add = find.text('+ إضافة عنوان جديد');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.byType(AddressFormScreen), findsOneWidget);
  });
}
