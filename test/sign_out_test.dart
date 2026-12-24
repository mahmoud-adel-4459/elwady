import 'dart:async';
import 'dart:io' show SocketException;

import 'package:alwady_app/data/account_api.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers sign-in, and lets each test decide what logout and the cart do.
class SignOutApiFixture extends AccountApi {
  SignOutApiFixture() : super(Uri.parse('http://localhost/api/v1/'));

  Future<Object?> Function() onLogout = () async => null;
  Future<Object?> Function() onCart = () async => emptyCart;
  final revoked = <String?>[];

  static const emptyCart = {
    'items': <Object?>[],
    'totals': {'subtotal': '0.00', 'delivery_fee': '0.00', 'total': '0.00'},
    'delivery_methods': [
      {'id': 'regular', 'name': 'التوصيل العادي', 'price': '0.00'},
    ],
  };

  @override
  Future<Object?> data(String method, String path,
      {Map<String, dynamic>? body,
      String? token,
      String? idempotencyKey}) async {
    switch (path) {
      case 'auth/otp/request':
        return null;
      case 'auth/otp/verify':
        return {
          'user': {'name': 'عميل', 'phone': '966511100098'},
          'token': 'session-token',
        };
      case 'auth/logout':
        revoked.add(token);
        return onLogout();
      case 'cart':
        return onCart();
      default:
        return path == 'loyalty' ? <String, dynamic>{} : <Object?>[];
    }
  }
}

void main() {
  const storage = FlutterSecureStorage();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<AppProvider> signedIn(SignOutApiFixture api) async {
    final app = AppProvider(accountApi: api, sessionStorage: storage);
    addTearDown(app.dispose);
    await app.requestPhoneCode('511100098', '+966');
    await app.verifyPhoneCode('1234');
    expect(app.authenticated, isTrue);
    return app;
  }

  Future<void> expectSignedOut(AppProvider app) async {
    expect(app.authenticated, isFalse);
    expect(app.currentFlow, AppFlow.login);
    expect(await storage.read(key: 'session_token'), isNull);
  }

  final failures = <String, Future<Object?> Function()>{
    'there is no internet': () async => throw const SocketException('offline'),
    'the server fails': () async => throw const AccountApiException(500, null),
    'the account is suspended': () async =>
        throw const AccountApiException(403, null),
    'the server never answers': () => Completer<Object?>().future,
  };
  failures.forEach((reason, onLogout) {
    test('signing out works when $reason', () async {
      final api = SignOutApiFixture()..onLogout = onLogout;
      final app = await signedIn(api);

      await app.signOut().timeout(const Duration(seconds: 1));

      await expectSignedOut(app);
    });
  });

  test('signing out works while the cart is loading and keeps it empty',
      () async {
    final api = SignOutApiFixture();
    final app = await signedIn(api);
    final cart = Completer<Object?>();
    api.onCart = () => cart.future;
    final refresh = app.refreshCart().catchError((Object _) {});
    expect(app.cartBusy, isTrue);

    await app.signOut();
    cart.complete(SignOutApiFixture.emptyCart);
    await refresh;

    await expectSignedOut(app);
    expect(app.deliveryMethods, isEmpty);
  });

  test('a logout the server missed is sent again on the next launch', () async {
    final offline = SignOutApiFixture()
      ..onLogout = () async => throw const SocketException('offline');
    final app = await signedIn(offline);
    await app.signOut();
    await pumpEventQueue();

    final online = SignOutApiFixture();
    final relaunched = AppProvider(accountApi: online, sessionStorage: storage);
    addTearDown(relaunched.dispose);
    await relaunched.restore();
    await pumpEventQueue();

    expect(relaunched.authenticated, isFalse);
    expect(online.revoked, ['session-token']);
    expect(await storage.readAll(), isEmpty);
  });
}
