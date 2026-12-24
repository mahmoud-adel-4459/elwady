import 'package:alwady_app/data/account_api.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/screens/flow_screens.dart';
import 'package:alwady_app/screens/profile_screen.dart';
import 'package:alwady_app/widgets/whatsapp_fab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show host;

class ContactApiFixture extends AccountApi {
  ContactApiFixture(this.contact)
      : super(Uri.parse('http://localhost/api/v1/'));
  final Map<String, dynamic>? contact;

  @override
  Future<Object?> data(String method, String path,
          {Map<String, dynamic>? body,
          String? token,
          String? idempotencyKey}) async =>
      {
        'logo': null,
        'texts': <String, dynamic>{},
        if (contact != null) 'contact': contact,
      };
}

void main() {
  Future<AppProvider> show(
      WidgetTester tester, Widget screen, Map<String, dynamic>? contact) async {
    final app = AppProvider(accountApi: ContactApiFixture(contact));
    addTearDown(app.dispose);
    await app.refreshAppContent();
    await tester.pumpWidget(host(app, screen));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return app;
  }

  const contact = {
    'whatsapp': '966500000001',
    'phone': '920000001',
    'snapchat': 'https://snapchat.com/add/example',
  };

  testWidgets('contact details from the dashboard show on the profile',
      (tester) async {
    await show(tester, const ProfileScreen(), contact);
    expect(find.text('تواصل معنا عبر الواتس'), findsOneWidget);
    expect(find.text('سناب شات'), findsOneWidget);
    expect(find.text('فيسبوك'), findsNothing);
  });

  testWidgets('support shows WhatsApp and the customer service number',
      (tester) async {
    await show(tester, const SupportScreen(), contact);
    expect(find.text('واتساب'), findsOneWidget);
    expect(find.text('اتصال'), findsOneWidget);
  });

  testWidgets('the WhatsApp button follows the dashboard number',
      (tester) async {
    await show(tester, const Scaffold(body: WhatsAppFab()), contact);
    expect(find.byType(InkWell), findsOneWidget);
  });

  testWidgets('a server without contact details shows no contact buttons',
      (tester) async {
    await show(tester, const Scaffold(body: WhatsAppFab()), null);
    expect(find.byType(InkWell), findsNothing);
    await show(tester, const ProfileScreen(), null);
    expect(find.text('تواصل معنا عبر الواتس'), findsNothing);
    expect(find.text('سناب شات'), findsNothing);
  });
}
