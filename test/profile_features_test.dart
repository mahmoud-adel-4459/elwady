import 'package:alwady_app/data/account_api.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/screens/account_screens.dart';
import 'package:alwady_app/widgets/store_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_fixture.dart';
import 'widget_test.dart' show host;

/// Minimal signed-in API for the profile-photo and location-prompt flows.
class ProfileApiFixture extends AccountApi {
  ProfileApiFixture() : super(Uri.parse('http://localhost/api/v1/'));

  String? avatarUrl;
  String? uploadedFilename;
  List<int>? uploadedBytes;

  Map<String, dynamic> get user => {
        'name': 'عميل',
        'phone': '966511100098',
        'avatar_url': avatarUrl,
      };

  @override
  Future<Object?> data(String method, String path,
      {Map<String, dynamic>? body,
      String? token,
      String? idempotencyKey}) async {
    switch (path) {
      case 'auth/otp/request':
      case 'auth/logout':
        return null;
      case 'auth/otp/verify':
        return {'user': user, 'token': 'session-token'};
      case 'profile/avatar':
        expect(method, 'DELETE');
        avatarUrl = null;
        return user;
      case 'profile' || 'me' || 'auth/me':
        return user;
      default:
        return path.startsWith('addresses') ||
                path.startsWith('orders') ||
                path.startsWith('wishlist') ||
                path.startsWith('notifications') ||
                path.startsWith('loyalty')
            ? <Object?>[]
            : <String, dynamic>{};
    }
  }

  @override
  Future<Object?> upload(String path,
      {required String field,
      required List<int> bytes,
      required String filename,
      String? token}) async {
    expect(path, 'profile/avatar');
    expect(field, 'avatar');
    expect(token, 'session-token');
    uploadedFilename = filename;
    uploadedBytes = bytes;
    avatarUrl =
        '/storage/avatars/me.jpg'; // Laravel's public disk URL is relative
    return user;
  }
}

void main() {
  test('profile photo uploads, shows the server URL and can be removed',
      () async {
    final api = ProfileApiFixture();
    final app = AppProvider(accountApi: api);
    addTearDown(app.dispose);
    await app.requestPhoneCode('511100098', '+966');
    await app.verifyPhoneCode('1234');
    expect(app.customerAvatarUrl, isNull);

    await app.updateAvatar(const [1, 2, 3], 'me.jpg');
    expect(api.uploadedFilename, 'me.jpg');
    expect(api.uploadedBytes, [1, 2, 3]);
    expect(app.customerAvatarUrl, 'http://localhost/storage/avatars/me.jpg');

    await app.removeAvatar();
    expect(app.customerAvatarUrl, isNull);
  });

  test('the location prompt is shown once, not after every sign-in', () async {
    final app = AppProvider(accountApi: ProfileApiFixture());
    addTearDown(app.dispose);
    await app.requestPhoneCode('511100098', '+966');
    await app.verifyPhoneCode('1234');
    expect(app.currentFlow, AppFlow.locationPermission);

    app.completeLocationPrompt();
    expect(app.currentFlow, AppFlow.main);

    await app.signOut();
    await app.requestPhoneCode('511100098', '+966');
    await app.verifyPhoneCode('1234');
    expect(app.currentFlow, AppFlow.main);
  });

  testWidgets('home banners advance by themselves and loop', (tester) async {
    final app = AppProvider(initialCatalog: (
      categories: fixtureCatalog.categories,
      products: fixtureCatalog.products,
      promotions: [
        for (final image in [
          'assets/images/steak.jpg',
          'assets/images/product_2.jpg'
        ])
          (
            title: 'عرض',
            image: image,
            productId: null,
            isHomeFeature: false,
            categoryId: null
          ),
      ],
    ));
    addTearDown(app.dispose);
    await tester.pumpWidget(host(app, const Scaffold(body: HomeHero())));
    int shownBanner() =>
        tester
            .widget<PageView>(find.byType(PageView))
            .controller!
            .page!
            .round() %
        2;
    Future<void> waitForNextBanner() async {
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    }

    expect(shownBanner(), 0);
    await waitForNextBanner();
    expect(shownBanner(), 1);
    await waitForNextBanner();
    expect(shownBanner(), 0);

    // Swiping back from the first banner loops to the last one, and the wait
    // starts again after the swipe.
    await tester.pump(const Duration(seconds: 3));
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(shownBanner(), 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(shownBanner(), 1);
  });

  testWidgets('tapping the photo offers gallery, camera and remove',
      (tester) async {
    final api = ProfileApiFixture()
      ..avatarUrl = 'http://localhost/storage/avatars/me.jpg';
    final app = AppProvider(accountApi: api);
    addTearDown(app.dispose);
    await app.requestPhoneCode('511100098', '+966');
    await app.verifyPhoneCode('1234');
    await tester.pumpWidget(host(app, const PersonalInfoScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('تغيير صورة الحساب'));
    await tester.pumpAndSettle();
    expect(find.text('اختيار من المعرض'), findsOneWidget);
    expect(find.text('التقاط صورة'), findsOneWidget);
    await tester.tap(find.text('حذف الصورة'));
    await tester.pumpAndSettle();
    expect(app.customerAvatarUrl, isNull);
    expect(find.text('تم حذف صورة الحساب.'), findsOneWidget);
  });
}
