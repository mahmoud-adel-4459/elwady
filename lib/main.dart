import 'dart:async';

import 'data/catalog_api.dart';
import 'data/account_api.dart';
import 'data/push_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/arabic_numbers.dart';
import 'providers/app_provider.dart';
import 'providers/loyalty_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/login_screen.dart';
import 'screens/otp_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'screens/main_navigation_screen.dart';
import 'screens/location_permission_screen.dart';
import 'screens/notifications_screen.dart';

final _navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ArabicNumbers.useEnglishDates();
  const defaultApiBaseUrl = 'https://alwadiksa.net/api/v1/';
  const configuredUrl = String.fromEnvironment('API_BASE_URL');
  final url = configuredUrl.isEmpty ? defaultApiBaseUrl : configuredUrl;
  final baseUrl = Uri.parse(url.endsWith('/') ? url : '$url/');
  final catalog = CatalogApi(baseUrl);
  final push = await PushNotifications.start();
  final appProvider = AppProvider(
      catalogApi: catalog,
      accountApi: AccountApi(baseUrl),
      sessionStorage: const FlutterSecureStorage(),
      push: push);
  final loyaltyProvider = LoyaltyProvider();
  unawaited(appProvider.loadCatalog());
  await Future.wait([appProvider.restore(), loyaltyProvider.restore()]);
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: appProvider),
        ChangeNotifierProvider.value(value: loyaltyProvider),
      ],
      child: const AlWadyApp(),
    ),
  );
  if (push != null) {
    void open(Map<String, dynamic> data) {
      if (appProvider.openOrderFromNotification(data) ||
          !appProvider.authenticated) {
        return;
      }
      _navigatorKey.currentState?.push(
          MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()));
    }

    push.taps.listen(open);
    final launchData = push.takeLaunchData();
    if (launchData != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => open(launchData));
    }
  }
}

class AlWadyApp extends StatelessWidget {
  const AlWadyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: context
          .select<AppProvider, String>((app) => app.appText('الوادي للذبائح')),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // Enforce Arabic RTL Everywhere
      locale: const Locale('ar', 'SA'),
      supportedLocales: const [
        Locale('ar', 'SA'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Consumer<AppProvider>(
        builder: (context, provider, _) => PopScope(
          canPop: provider.canExitApp,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) provider.handleBack();
          },
          child: _buildFlow(provider),
        ),
      ),
    );
  }

  Widget _buildFlow(AppProvider provider) {
    switch (provider.currentFlow) {
      case AppFlow.splash:
        return const SplashScreen();
      case AppFlow.onboarding:
        return const OnboardingScreen();
      case AppFlow.login:
        return const LoginScreen();
      case AppFlow.otp:
        return const OtpScreen();
      case AppFlow.profileSetup:
        return const ProfileSetupScreen();
      case AppFlow.locationPermission:
        return const LocationPermissionScreen();
      case AppFlow.main:
        return const MainNavigationScreen();
    }
  }
}
