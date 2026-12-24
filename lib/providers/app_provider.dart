import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/utils/arabic_numbers.dart';
import '../data/catalog_api.dart';
import '../data/account_api.dart';
import '../data/push_notifications.dart';
import '../models/product.dart';
import '../models/cart_item.dart';
import '../models/delivery_address.dart';
import '../models/delivery_method.dart';
import '../models/delivery_slot.dart';
import '../models/order_summary.dart';
import '../models/order_record.dart';
import '../models/order_financials.dart';
import '../models/payment_session.dart';

enum AppFlow {
  splash,
  onboarding,
  login,
  otp,
  profileSetup,
  locationPermission,
  main
}

class AppProvider extends ChangeNotifier {
  SharedPreferences? _prefs;
  final AccountApi? accountApi;

  /// Keeps the API session token across launches (Android Keystore / iOS Keychain).
  final FlutterSecureStorage? sessionStorage;
  static const _sessionTokenKey = 'session_token';
  static const _pendingSignOutKey = 'pending_sign_out';
  List<String> deliveryCities = const [];
  Map<String, String> _appTexts = const {};
  String? appLogoUrl;

  /// Contact details set in the dashboard: `whatsapp`, `phone`, `snapchat`,
  /// `facebook` and `tiktok`. Missing ones stay hidden in the app.
  Map<String, String> contact = const {};

  String appText(String defaultText) =>
      ArabicNumbers.toEnglish(_appTexts[defaultText] ?? defaultText);
  String? _sessionToken;
  String? _registrationToken;
  String _otpNumber = '';
  bool get authenticated => _sessionToken != null;

  /// The OTP SMS code is 4 digits (backend `alwadi.otp.length`).
  int get otpLength => 4;

  /// Restores the last flow step, tab and profile data saved by [_persist].
  Future<void> restore() async {
    try {
      final prefs = _prefs = await SharedPreferences.getInstance();
      _pendingPaymentOrderId = prefs.getString(_pendingPaymentKey);
      final flow = prefs.getInt('flow');
      if (flow != null && flow > 0 && flow < AppFlow.values.length) {
        _currentFlow = AppFlow.values[flow];
      }
      _locationPromptDone = prefs.getBool('locationPromptDone') ?? false;
      final tab = prefs.getInt('tab');
      if (tab != null && tab >= 0 && tab < 5) _currentTab = tab;
      if (accountApi != null) {
        unawaited(_retryPendingSignOut());
        final token = await _readStoredToken();
        if (token != null &&
            _currentFlow.index >= AppFlow.locationPermission.index) {
          _sessionToken = token;
          _resumeSession(token);
          unawaited(_registerPushDevice());
          return;
        }
        if (_currentFlow.index > AppFlow.login.index) {
          _currentFlow = AppFlow.login;
          _currentTab = 0;
        }
        return;
      }
      _phoneForOtp = prefs.getString('phoneForOtp') ?? _phoneForOtp;
      _isFirstTimeUser = prefs.getBool('isFirstTimeUser') ?? _isFirstTimeUser;
      _customerName = prefs.getString('customerName') ?? _customerName;
      _customerEmail = prefs.getString('customerEmail') ?? _customerEmail;
      _customerCity = prefs.getString('customerCity') ?? _customerCity;
      _customerPhone = prefs.getString('customerPhone') ?? _customerPhone;
    } catch (_) {
      // Fall back to the default first-launch state.
    }
  }

  void _persist() {
    final prefs = _prefs;
    if (prefs == null) return;
    prefs.setInt('flow', _currentFlow.index);
    prefs.setInt('tab', _currentTab);
    if (accountApi != null) return;
    prefs.setString('phoneForOtp', _phoneForOtp);
    prefs.setBool('isFirstTimeUser', _isFirstTimeUser);
    prefs.setString('customerName', _customerName);
    prefs.setString('customerEmail', _customerEmail);
    prefs.setString('customerCity', _customerCity);
    prefs.setString('customerPhone', _customerPhone);
  }

  /// True when the system back button should close the app.
  bool get canExitApp {
    switch (_currentFlow) {
      case AppFlow.splash:
      case AppFlow.onboarding:
        return true;
      case AppFlow.main:
        return _currentTab == 0 && !_categoryListing && _searchQuery.isEmpty;
      default:
        return false;
    }
  }

  /// Steps back one screen inside the flow (call when [canExitApp] is false).
  void handleBack() {
    switch (_currentFlow) {
      case AppFlow.login:
        setFlow(AppFlow.onboarding);
      case AppFlow.otp:
        setFlow(AppFlow.login);
      case AppFlow.profileSetup:
        // The OTP is already consumed, so going back restarts from the phone.
        setFlow(AppFlow.login);
      case AppFlow.locationPermission:
        setFlow(_isFirstTimeUser ? AppFlow.profileSetup : AppFlow.otp);
      case AppFlow.main:
        if (_categoryListing) {
          if (_currentSubCategory != null) {
            setSubCategory(null);
          } else {
            showCategoryCards();
          }
        } else if (_currentTab != 0 || _searchQuery.isNotEmpty) {
          setTab(0);
        }
      default:
        break;
    }
  }

  AppFlow _currentFlow = AppFlow.splash;
  AppFlow get currentFlow => _currentFlow;

  int _currentTab = 0;
  int get currentTab => _currentTab;

  String _currentCategory = 'all';
  String? _currentSubCategory;
  String? get currentSubCategory => _currentSubCategory;
  String get currentCategory => _currentCategory;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  // Auth & Profile
  String _phoneForOtp = '50 123 4567';
  String get phoneForOtp => _phoneForOtp;

  bool _isFirstTimeUser = true;
  bool get isFirstTimeUser => _isFirstTimeUser;

  final Set<String> _registeredPhones = {'501234567', '555123456'};

  String _customerName = 'أحمد رمضان';
  String get customerName => _customerName;

  String? _customerAvatarUrl;

  /// Uploaded profile photo, or null to show the default avatar.
  String? get customerAvatarUrl => _customerAvatarUrl;

  /// True once the customer answered the location screen on this device.
  bool _locationPromptDone = false;
  AppFlow get _afterSignIn =>
      _locationPromptDone ? AppFlow.main : AppFlow.locationPermission;

  String _customerEmail = 'ahmed@email.com';
  String get customerEmail => _customerEmail;

  String _customerCity = 'الرياض';
  String get customerCity => _customerCity;

  String _customerPhone = '+966 578 234 567';
  String get customerPhone => _customerPhone;

  final List<DeliveryAddress> addresses = [
    const DeliveryAddress(
        id: 'home',
        label: 'المنزل (الافتراضي)',
        address: 'حي النرجس، شارع عثمان بن عفان، الرياض'),
    const DeliveryAddress(
        id: 'work',
        label: 'العمل / المكتب',
        address: 'حي العليا، طريق الملك فهد، الرياض'),
    const DeliveryAddress(
        id: 'chalet',
        label: 'الاستراحة / المزرعة',
        address: 'طريق الثمامة، الرياض'),
  ];
  int _addressIndex = 0;
  DeliveryAddress get currentAddress => addresses.isEmpty
      ? const DeliveryAddress(id: '', label: '', address: 'اختر عنوان التوصيل')
      : addresses[_addressIndex];
  String get deliveryAddress => currentAddress.address;
  bool _categoryListing = false;
  bool get categoryListing => _categoryListing;
  bool _notificationsRead = false;
  bool get notificationsRead => _notificationsRead;
  int get unreadNotifications => accountApi == null
      ? (_notificationsRead ? 0 : 3)
      : serverNotifications
          .where((message) => message['read_at'] == null)
          .length;
  List<Map<String, dynamic>> serverNotifications = const [];
  int serverLoyaltyBalance = 0;
  int? serverMinimumPoints;
  bool pointsPaymentEnabled = false;
  double? sarPerPoint;

  /// Points needed to pay [total] entirely with points, or null when the
  /// admin has not enabled points payment.
  int? pointsNeededFor(double total) {
    final rate = sarPerPoint;
    if (!pointsPaymentEnabled || rate == null || rate <= 0) return null;
    return (total / rate - 1e-9).ceil();
  }

  List<Map<String, dynamic>> serverLoyaltyTransactions = const [];
  OrderSummary? completedOrder;

  /// Server id of the order created by the last successful checkout.
  String? completedOrderId;

  // Orders placed in this session (newest first)
  final List<OrderRecord> orders = [];
  bool ordersFailed = false;

  // Wishlist
  final Set<String> _wishlist = {};
  final Set<String> _wishlistPending = {};
  Set<String> get wishlist => _wishlist;

  // Cart
  final List<CartItem> _cartItems = [];
  List<CartItem> get cartItems => _cartItems;

  static const allCategories = CategoryItem(id: 'all', name: 'الكل', icon: '✨');
  List<CategoryItem> _catalogCategories;
  List<Product> _products;
  List<CatalogPromotion> _promotions;
  List<Product> get products => _products;
  List<CatalogPromotion> get promotions => _promotions;
  List<CategoryItem> get catalogCategories => _catalogCategories;
  List<CategoryItem> get categories => [allCategories, ..._catalogCategories];
  CategoryItem get selectedCategory =>
      categories.firstWhere((category) => category.id == _currentCategory,
          orElse: () => allCategories);

  final Future<Catalog> Function()? _fetchCatalog;
  final CatalogApi? _catalogApi;
  bool catalogLoading = false;
  bool catalogFailed = false;

  final PushNotifications? push;
  final List<StreamSubscription<Object>> _pushSubscriptions = [];

  AppProvider({
    this.accountApi,
    this.sessionStorage,
    this.push,
    Future<Catalog> Function()? fetchCatalog,
    CatalogApi? catalogApi,
    Catalog? initialCatalog,
  })  : _fetchCatalog = fetchCatalog,
        _catalogApi = catalogApi,
        _catalogCategories =
            List.unmodifiable(initialCatalog?.categories ?? const []),
        _products = List.unmodifiable(initialCatalog?.products ?? const []),
        _promotions = List.unmodifiable(initialCatalog?.promotions ?? const []),
        catalogLoading = fetchCatalog != null || catalogApi != null {
    final push = this.push;
    if (push != null) {
      _pushSubscriptions
        ..add(push.tokenRefresh.listen(_registerPushDevice))
        ..add(push.received.listen(_onPushReceived));
    }
    if (accountApi != null) {
      _customerName = '';
      _customerEmail = '';
      _customerPhone = '';
      _phoneForOtp = '';
      _customerCity = '';
      addresses.clear();
    }
  }

  Future<void> loadCatalog() async {
    final fetch = _fetchCatalog;
    final api = _catalogApi;
    if ((fetch == null && api == null) || _catalogRequestActive) return;
    final appContent = _loadOptional(refreshAppContent);
    final deliveryCities = _loadOptional(refreshDeliveryCities);
    _catalogRequestActive = true;
    catalogLoading = true;
    catalogFailed = false;
    notifyListeners();
    try {
      final catalog = api == null
          ? await fetch!()
          : await api.load(
              onFirstPage: _products.isEmpty
                  ? (firstPage) {
                      _applyCatalog(firstPage);
                      notifyListeners();
                    }
                  : null);
      _applyCatalog(catalog);
    } catch (_) {
      catalogFailed = true;
    } finally {
      _catalogRequestActive = false;
      catalogLoading = false;
      notifyListeners();
    }
    await appContent;
    await deliveryCities;
  }

  void _applyCatalog(Catalog catalog) {
    _catalogCategories = List.unmodifiable(catalog.categories);
    _products = List.unmodifiable(catalog.products);
    _promotions = List.unmodifiable(catalog.promotions);
    if (selectedCategory.id != _currentCategory) {
      _currentCategory = 'all';
      _currentSubCategory = null;
    }
  }

  Future<void> refreshAppContent() async {
    final api = accountApi;
    if (api == null) return;
    final content = await api.request('GET', 'app-content');
    final texts = Map<String, String>.from(content['texts'] as Map);
    final logo = content['logo'] as String?;
    appLogoUrl = logo == null ? null : api.baseUrl.resolve(logo).toString();
    _appTexts = texts;
    contact = Map<String, String>.from(content['contact'] as Map? ?? const {});
    notifyListeners();
  }

  Future<void> refreshDeliveryCities() async {
    if (accountApi == null) return;
    final data = await accountApi!.data('GET', 'delivery-cities') as List;
    deliveryCities = data.cast<String>();
    notifyListeners();
  }

  bool _catalogRequestActive = false;
  // Filtered Products
  List<Product> get filteredProducts {
    String normalize(String value) => value
        .toLowerCase()
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    final terms = normalize(_searchQuery)
        .split(' ')
        .where((term) => term.isNotEmpty)
        .toList();
    final categoryNames = terms.isEmpty
        ? const <String, String>{}
        : {
            for (final category in _catalogCategories)
              category.id: category.name
          };
    return products.where((p) {
      if (_currentSubCategory != null && p.subCategory != _currentSubCategory ||
          _currentCategory != 'all' && p.category != _currentCategory) {
        return false;
      }
      if (terms.isEmpty) return true;
      final categoryName = categoryNames[p.category] ?? allCategories.name;
      final searchable =
          normalize('${p.title} ${p.subtitle} ${p.description} $categoryName');
      return terms.every(searchable.contains);
    }).toList();
  }

  // Cart Totals
  Map<String, dynamic>? _cartTotals;
  List<DeliveryMethod> _deliveryMethods = const [];
  DeliveryMethod? _deliveryMethod;
  List<DeliveryMethod> get deliveryMethods => _deliveryMethods;
  DeliveryMethod? get deliveryMethod => _deliveryMethod;
  String? _serverCartAddressId;
  bool cartBusy = false;
  double get cartSubtotal => _cartTotals == null
      ? _cartItems.fold(0.0, (sum, item) => sum + item.totalPrice)
      : _amount(_cartTotals!['subtotal']);
  double get deliveryFee => _cartTotals == null
      ? (accountApi == null ? 25.0 : 0.0)
      : _amount(_cartTotals!['delivery_fee']);

  /// True while the server cart has no address, so its delivery fee is unknown.
  bool get cartNeedsAddress =>
      _cartTotals != null && _serverCartAddressId == null;
  double get cartTotal => _cartTotals == null
      ? cartSubtotal + deliveryFee
      : _amount(_cartTotals!['total']);
  double get cartDiscount => _amount(_cartTotals?['discount_amount'] ?? 0);
  double get cartTax => _amount(_cartTotals?['tax_amount'] ?? 0);
  String get cartCurrency =>
      _cartItems.isEmpty ? 'EGP' : _cartItems.first.product.currency;

  // Flow Navigation Methods
  void setFlow(AppFlow flow) {
    _currentFlow = flow;
    _persist();
    notifyListeners();
  }

  void setTab(int index) {
    _currentTab = index;
    if (index == 0 || index == 1) {
      _resetCatalogNavigation();
    }
    if (index == 3) unawaited(refreshOrders());
    _persist();
    notifyListeners();
  }

  /// Sub-categories of the open category (empty when it has none).
  List<SubCategory> get currentSubCategories => selectedCategory.subCategories;

  /// True while the sub-category cards (not products) should be shown.
  bool get showingSubCategories =>
      currentSubCategories.isNotEmpty &&
      _currentSubCategory == null &&
      _searchQuery.trim().isEmpty;

  void setCategory(String catId) {
    _currentCategory = catId;
    _currentSubCategory = null;
    notifyListeners();
  }

  void setSubCategory(String? subId) {
    _currentSubCategory = subId;
    notifyListeners();
  }

  void openCategory(String catId, {String? subCategoryId}) {
    _currentTab = 1;
    _currentCategory = catId;
    _currentSubCategory = subCategoryId;
    _searchQuery = '';
    _categoryListing = true;
    _persist();
    notifyListeners();
  }

  void showCategoryCards() {
    _resetCatalogNavigation();
    notifyListeners();
  }

  void _resetCatalogNavigation() {
    _categoryListing = false;
    _currentCategory = 'all';
    _currentSubCategory = null;
    _searchQuery = '';
  }

  void selectAddress(DeliveryAddress address) {
    final index = addresses.indexWhere((a) => a.id == address.id);
    if (index < 0) return;
    _addressIndex = index;
    notifyListeners();
  }

  void updateProfile({String? name, String? email, String? phone}) {
    if (name != null) _customerName = name;
    if (email != null) _customerEmail = email;
    if (phone != null) _customerPhone = phone;
    _persist();
    notifyListeners();
  }

  void markNotificationsRead() {
    _notificationsRead = true;
    notifyListeners();
  }

  void confirmOrder(OrderSummary order, {String paymentMethod = 'cash'}) {
    completedOrder = order;
    orders.insert(
        0,
        OrderRecord(
            number: 5413 + orders.length,
            items: List.of(_cartItems),
            summary: order,
            paymentMethod: paymentMethod,
            createdAt: DateTime.now()));
    _cartItems.clear();
    notifyListeners();
  }

  void markOrderDelivered(OrderRecord order) {
    order.delivered = true;
    notifyListeners();
  }

  void rateOrder(OrderRecord order, int rating) {
    order.rating = rating;
    notifyListeners();
  }

  /// Copies the items of a previous order back into the cart.
  void reorder(Iterable<CartItem> items) {
    for (final i in items) {
      _cartItems.insert(
          0,
          CartItem(
              product: i.product,
              weightLabel: i.weightLabel,
              weightMultiplier: i.weightMultiplier,
              quantity: i.quantity,
              cut: i.cut,
              packaging: i.packaging,
              headOption: i.headOption,
              offalOption: i.offalOption,
              preferences: i.preferences,
              notes: i.notes,
              totalPrice: i.totalPrice));
    }
    _currentTab = 2;
    _persist();
    notifyListeners();
  }

  // Addresses
  void addAddress(DeliveryAddress address, {bool makeDefault = false}) {
    addresses.add(address);
    if (makeDefault) _addressIndex = addresses.length - 1;
    notifyListeners();
  }

  void updateAddress(DeliveryAddress address) {
    final index = addresses.indexWhere((a) => a.id == address.id);
    if (index < 0) return;
    addresses[index] = address;
    notifyListeners();
  }

  bool removeAddress(String id) {
    if (addresses.length <= 1) return false;
    final currentId = currentAddress.id;
    addresses.removeWhere((a) => a.id == id);
    final keep = addresses.indexWhere((a) => a.id == currentId);
    _addressIndex = keep < 0 ? 0 : keep;
    notifyListeners();
    return true;
  }

  /// Deletes the account on the server (when signed in), then clears every
  /// piece of user data and returns to the login screen. Server errors are
  /// rethrown before anything local is cleared.
  Future<void> deleteAccount() async {
    if (authenticated) {
      if (cartBusy) throw StateError('Cart operation is in progress');
      try {
        await accountApi!.request('DELETE', 'account', token: _sessionToken);
      } on AccountApiException catch (error) {
        // Already deleted (e.g. on the web page) or revoked: nothing left to delete.
        if (error.status != 401) rethrow;
      }
      await _clearSession();
    }
    _cartItems.clear();
    orders.clear();
    _wishlist.clear();
    completedOrder = null;
    _customerName = '';
    _customerEmail = '';
    _customerCity = 'الرياض';
    _customerPhone = '';
    _isFirstTimeUser = true;
    _currentTab = 0;
    _categoryListing = false;
    _currentCategory = 'all';
    _currentSubCategory = null;
    _searchQuery = '';
    try {
      await _prefs?.clear();
      // Location permission belongs to the device, not the deleted account.
      if (_locationPromptDone) {
        await _prefs?.setBool('locationPromptDone', true);
      }
    } catch (_) {}
    _currentFlow = AppFlow.login;
    _persist();
    notifyListeners();
  }

  void setSearch(String query) {
    _searchQuery = query;
    if (_currentTab == 1 && !_categoryListing) {
      _currentCategory = 'all';
      _currentSubCategory = null;
    }
    notifyListeners();
  }

  // Auth Logic: Phone entry & verification
  Future<void> requestPhoneCode(String phone, String dialCode) async {
    final api = accountApi;
    if (api == null) {
      submitPhoneNumber(phone, dialCode);
      return;
    }
    final number = '$dialCode$phone'.replaceAll(RegExp(r'\D'), '');
    await api.request('POST', 'auth/otp/request',
        body: {'phone': number, 'purpose': 'login'});
    _registrationToken = null;
    _otpNumber = number;
    _phoneForOtp = '+$number';
    _isFirstTimeUser = false;
    setFlow(AppFlow.otp);
  }

  Future<void> resendPhoneCode() async {
    await accountApi?.request('POST', 'auth/otp/request', body: {
      'phone': _otpNumber,
      'purpose': 'login',
    });
  }

  Future<void> verifyPhoneCode(String code) async {
    if (accountApi == null) {
      verifyOtpSuccess();
      return;
    }

    final data = await accountApi!.request('POST', 'auth/otp/verify',
        body: {'phone': _otpNumber, 'code': code, 'purpose': 'login'});
    final registrationToken = data['registration_token'];
    if (registrationToken is String && registrationToken.isNotEmpty) {
      _registrationToken = registrationToken;
      _isFirstTimeUser = true;
      setFlow(AppFlow.profileSetup);
      return;
    }

    _applySession(data);
    setFlow(_afterSignIn);
    await _loadCustomerData();
  }

  void _applySession(Map<String, dynamic> data) {
    _applyAccount(data['user'] as Map<String, dynamic>);
    _sessionToken = data['token'] as String;
    _storeToken(_sessionToken);
    unawaited(_registerPushDevice());
  }

  /// Registers this device so the server can push notifications to it.
  /// Signing out removes it on the server.
  Future<void> _registerPushDevice([String? deviceToken]) async {
    final api = accountApi;
    final push = this.push;
    final session = _sessionToken;
    if (api == null || push == null || session == null) return;
    try {
      final token = deviceToken ?? await push.deviceToken();
      if (token == null || session != _sessionToken) return;
      await api.request('PUT', 'device-token',
          token: session, body: {'token': token, 'platform': push.platform});
    } catch (_) {
      // Push is optional; the next launch or token refresh registers again.
    }
  }

  void _onPushReceived(Map<String, dynamic> data) {
    if (!authenticated) return;
    unawaited(_loadOptional(refreshNotifications));
    if (data['order_id'] != null) unawaited(_loadOptional(refreshOrders));
  }

  /// Opens the orders tab for a tapped order notification. Returns false when
  /// the notification isn't about an order.
  bool openOrderFromNotification(Map<String, dynamic> data) {
    if (!authenticated || data['order_id'] == null) return false;
    unawaited(_loadOptional(refreshOrders));
    setTab(3);
    return true;
  }

  @override
  void dispose() {
    for (final subscription in _pushSubscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  Future<String?> _readStoredToken() async {
    try {
      return await sessionStorage?.read(key: _sessionTokenKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> _storeToken(String? token) async {
    try {
      if (token == null) {
        await sessionStorage?.delete(key: _sessionTokenKey);
      } else {
        await sessionStorage?.write(key: _sessionTokenKey, value: token);
      }
    } catch (_) {
      // Without secure storage the session simply lasts until the app closes.
    }
  }

  /// Reloads the account for a token restored at launch; an expired or
  /// revoked token sends the customer back to login.
  Future<void> _resumeSession(String token) async {
    try {
      final user = await accountApi!.request('GET', 'profile', token: token);
      if (token != _sessionToken) return;
      _applyAccount(user);
      notifyListeners();
    } on AccountApiException catch (error) {
      if (error.status == 401 && token == _sessionToken) {
        await signOut();
        return;
      }
    } catch (_) {
      // Offline at launch: keep the session; each screen retries its data.
    }
    if (token == _sessionToken) await _loadCustomerData();
  }

  void _applyAccount(Map<String, dynamic> user) {
    _customerName = user['name'] as String;
    _customerEmail = user['email'] as String? ?? '';
    _customerPhone = user['phone'] as String;
    // Laravel returns /storage/... without a host; resolve it against the API.
    final avatar = user['avatar_url'] as String?;
    _customerAvatarUrl = avatar == null || avatar.isEmpty
        ? null
        : accountApi?.baseUrl.resolve(avatar).toString() ?? avatar;
  }

  /// Uploads a new profile photo and shows it everywhere.
  Future<void> updateAvatar(List<int> bytes, String filename) async {
    final user = await accountApi!.upload('profile/avatar',
        field: 'avatar',
        bytes: bytes,
        filename: filename,
        token: _sessionToken);
    _applyAccount(user as Map<String, dynamic>);
    notifyListeners();
  }

  /// Removes the profile photo and returns to the default avatar.
  Future<void> removeAvatar() async {
    _applyAccount(await accountApi!
        .request('DELETE', 'profile/avatar', token: _sessionToken));
    notifyListeners();
  }

  /// The customer answered the location screen: never show it again here.
  void completeLocationPrompt() {
    _locationPromptDone = true;
    try {
      _prefs?.setBool('locationPromptDone', true);
    } catch (_) {}
    setFlow(AppFlow.main);
  }

  /// After sign-in or "skip": the location screen only the first time.
  void continueAfterSignIn() => setFlow(_afterSignIn);

  Future<void> saveNewAccount(
      {required String name,
      required String email,
      required String city}) async {
    if (accountApi == null) {
      completeProfileSetup(name: name, email: email, city: city);
      return;
    }
    if (!authenticated) {
      try {
        _applySession(await accountApi!.request('POST', 'auth/register', body: {
          'phone': _otpNumber,
          'registration_token': _registrationToken,
          'name': name,
        }));
      } on AccountApiException catch (error) {
        if (error.code == 'REGISTRATION_TOKEN_INVALID') {
          // The verified session expired; start again from the phone number.
          _registrationToken = null;
          setFlow(AppFlow.login);
        }
        rethrow;
      }
      _registrationToken = null;
    }
    if (email.isNotEmpty) await saveAccountProfile(email: email);
    _customerCity = city;
    setFlow(_afterSignIn);
    await _loadCustomerData();
  }

  Future<void> saveAccountProfile({String? name, String? email}) async {
    name = name?.trim();
    email = email?.trim();
    if (accountApi == null) {
      updateProfile(name: name, email: email);
      return;
    }
    final token = _sessionToken;
    final user = await _accountRequest('PATCH', 'profile', body: {
      if (name != null) 'name': name,
      if (email != null) 'email': email.isEmpty ? null : email
    });
    if (token != _sessionToken) return;
    _applyAccount(user);
    notifyListeners();
  }

  /// Signs out on this device at once; a slow or unreachable server must never
  /// keep the customer signed in.
  Future<void> signOut() async {
    final token = _sessionToken;
    if (token != null) {
      await _clearSession();
      unawaited(_revokeSession(token));
    }
    setTab(0);
    setFlow(AppFlow.login);
  }

  /// Ends the session on the server, which also stops its notifications to
  /// this device. The token is kept until the server answers.
  Future<void> _revokeSession(String token) async {
    try {
      await sessionStorage?.write(key: _pendingSignOutKey, value: token);
    } catch (_) {
      // Without secure storage there is just no retry.
    }
    try {
      await accountApi!.request('POST', 'auth/logout', token: token);
    } on AccountApiException catch (error) {
      if (error.status >= 500) return;
    } catch (_) {
      return; // Offline: retried on the next launch.
    }
    try {
      await sessionStorage?.delete(key: _pendingSignOutKey);
    } catch (_) {}
  }

  Future<void> _retryPendingSignOut() async {
    try {
      final token = await sessionStorage?.read(key: _pendingSignOutKey);
      if (token != null) await _revokeSession(token);
    } catch (_) {}
  }

  /// Forgets the server session and every piece of account data it loaded.
  Future<void> _clearSession() async {
    _customerAvatarUrl = null;
    _sessionToken = null;
    await _storeToken(null);
    _customerName = '';
    _customerEmail = '';
    _customerPhone = '';
    _cartItems.clear();
    _cartTotals = null;
    _deliveryMethods = const [];
    _deliveryMethod = null;
    _serverCartAddressId = null;
    orders.clear();
    ordersFailed = false;
    serverNotifications = const [];
    serverLoyaltyBalance = 0;
    serverMinimumPoints = null;
    pointsPaymentEnabled = false;
    sarPerPoint = null;
    serverLoyaltyTransactions = const [];
    _wishlist.clear();
    addresses.clear();
    _addressIndex = 0;
    await clearPendingPayment();
  }

  DeliveryAddress _addressFromApi(Map<String, dynamic> data) => DeliveryAddress(
      id: data['id'] as String,
      label: data['label'] as String? ?? 'عنوان التوصيل',
      address: data['street'] as String,
      city: data['city'] as String?,
      phone: data['phone'] as String?,
      recipientName: data['recipient_name'] as String?,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble());

  Future<void> refreshAddresses() async {
    if (!authenticated) return;
    final token = _sessionToken;
    final rows = await accountApi!
        .data('GET', 'addresses', token: _sessionToken) as List<dynamic>;
    final selected = currentAddress.id;
    if (token != _sessionToken) return;
    addresses
      ..clear()
      ..addAll(rows.cast<Map<String, dynamic>>().map(_addressFromApi));
    final kept = addresses.indexWhere((address) => address.id == selected);
    final preferred = rows.indexWhere((row) => row['is_default'] == true);
    _addressIndex = kept >= 0 ? kept : (preferred >= 0 ? preferred : 0);
    if (currentAddress.city case final city?) _customerCity = city;
    notifyListeners();
  }

  Future<void> saveDeliveryAddress(DeliveryAddress address,
      {bool makeDefault = false, bool editing = false}) async {
    if (accountApi == null) {
      if (editing) {
        updateAddress(address);
      } else {
        addAddress(address, makeDefault: makeDefault);
      }
      return;
    }
    if (!authenticated) throw const AccountApiException(401, null);
    final saved = await accountApi!.request(editing ? 'PATCH' : 'POST',
        editing ? 'addresses/${address.id}' : 'addresses',
        token: _sessionToken,
        body: {
          'label': address.label,
          'street': address.address,
          'city': address.city ?? _customerCity,
          'phone': address.phone ?? _customerPhone,
          'recipient_name': address.recipientName ?? _customerName,
          if (address.latitude != null) 'latitude': address.latitude,
          if (address.longitude != null) 'longitude': address.longitude,
          if (makeDefault) 'is_default': true,
        });
    final updated = _addressFromApi(saved);
    if (editing) {
      updateAddress(updated);
      if (makeDefault) selectAddress(updated);
    } else {
      addAddress(updated, makeDefault: makeDefault);
    }
    await _loadOptional(_syncCartAddress);
  }

  /// Re-applies the current address so the cart's delivery fee follows an
  /// address that was edited, replaced or deleted.
  Future<void> _syncCartAddress() async {
    if (_cartItems.isEmpty) return;
    if (addresses.isEmpty) return refreshCart();
    _serverCartAddressId = null;
    await _cartOperation(() => _setServerCartAddress(currentAddress));
  }

  Future<void> deleteDeliveryAddress(String id) async {
    if (accountApi != null) {
      if (!authenticated) throw const AccountApiException(401, null);
      await accountApi!
          .request('DELETE', 'addresses/$id', token: _sessionToken);
    }
    if (addresses.length == 1 && accountApi != null) {
      addresses.clear();
      _addressIndex = 0;
      notifyListeners();
    } else {
      removeAddress(id);
    }
    if (accountApi != null) await _loadOptional(_syncCartAddress);
  }

  void submitPhoneNumber(String phone, String dialCode) {
    final cleanPhone = phone
        .replaceAll(RegExp(r'\D'), '')
        .replaceFirst(RegExp(r'^966'), '')
        .replaceFirst(RegExp(r'^0+'), '');
    _isFirstTimeUser = !_registeredPhones.contains(cleanPhone);
    _phoneForOtp = '$dialCode $phone';
    _currentFlow = AppFlow.otp;
    _persist();
    notifyListeners();
  }

  void verifyOtpSuccess() {
    if (_isFirstTimeUser) {
      _currentFlow = AppFlow.profileSetup;
    } else {
      _currentFlow = _afterSignIn;
    }
    _persist();
    notifyListeners();
  }

  void completeProfileSetup(
      {required String name, required String email, required String city}) {
    _customerName = name;
    _customerEmail = email;
    _customerCity = city;
    _customerPhone = _phoneForOtp;
    final clean = _phoneForOtp
        .replaceAll(RegExp(r'\D'), '')
        .replaceFirst(RegExp(r'^966'), '')
        .replaceFirst(RegExp(r'^0+'), '');
    if (clean.isNotEmpty) {
      _registeredPhones.add(clean);
    }
    _currentFlow = _afterSignIn;
    _persist();
    notifyListeners();
  }

  // Cart Operations
  static double _amount(Object? value) => double.parse(value.toString());

  Future<void> cancelServerOrder(OrderRecord order) async {
    await _accountRequest('POST', 'orders/${order.serverId}/cancel', body: {});
    await refreshOrders();
  }

  Future<void> submitSupportTicket(String message) async {
    if (accountApi == null) return;
    await _accountRequest('POST', 'support',
        body: {'subject': 'رسالة من تطبيق الوادي', 'message': message});
  }

  Future<void> refreshNotifications() async {
    final token = _sessionToken;
    if (token == null) return;
    final rows =
        await accountApi!.data('GET', 'notifications', token: token) as List;
    if (token != _sessionToken) return;
    serverNotifications = rows.cast<Map<String, dynamic>>();
    notifyListeners();
  }

  Future<void> refreshLoyalty() async {
    final token = _sessionToken;
    if (token == null) return;
    final balance = await _accountRequest('GET', 'loyalty');
    final history = await accountApi!
        .data('GET', 'loyalty/transactions', token: token) as List;
    if (token != _sessionToken) return;
    serverLoyaltyBalance = balance['balance'] as int;
    final settings = balance['settings'] as Map<String, dynamic>;
    serverMinimumPoints = settings['min_redeem_points'] as int;
    pointsPaymentEnabled = settings['enabled'] != false &&
        settings['points_payment_enabled'] == true;
    final rate = settings['sar_per_point'];
    sarPerPoint = rate == null ? null : _amount(rate);
    serverLoyaltyTransactions = history.cast<Map<String, dynamic>>();
    notifyListeners();
  }

  Future<({int points, double discount})> quoteLoyalty(double total) async {
    final data = await _accountRequest('POST', 'loyalty/quote',
        body: {'order_total': total});
    return (points: data['points'] as int, discount: _amount(data['discount']));
  }

  Future<void> readServerNotifications({String? id}) async {
    await _accountRequest('POST',
        id == null ? 'notifications/read-all' : 'notifications/$id/read');
    await refreshNotifications();
  }

  Future<void> submitOrderRating(
      OrderRecord order, int rating, String comment) async {
    if (order.serverId != null) {
      await _accountRequest('POST', 'reviews/orders/${order.serverId}', body: {
        'rating': rating,
        if (comment.isNotEmpty) 'comment': comment,
      });
    }
    rateOrder(order, rating);
  }

  Future<Map<String, dynamic>> _accountRequest(String method, String path,
      {Map<String, dynamic>? body, String? idempotencyKey}) async {
    final token = _sessionToken;
    if (token == null) throw const AccountApiException(401, null);
    final data = await accountApi!.request(method, path,
        token: token, body: body, idempotencyKey: idempotencyKey);
    // Signed out meanwhile: this data belongs to the previous customer.
    if (token != _sessionToken) throw const AccountApiException(401, null);
    return data;
  }

  /// "ذبيحة نعيمي (هرفي وسط · نصف ذبيحة)" from the order-time snapshot.
  String _orderItemLabel(Map<String, dynamic> item) {
    final name = (item['product_name_ar'] ?? item['product_name']) as String;
    final specs = [item['variant_label'], item['portion_label']]
        .whereType<String>()
        .where((value) => value.isNotEmpty && value != name)
        .join(' · ');
    return specs.isEmpty ? name : '$name ($specs)';
  }

  /// The API sends decimals ("1.000"); whole quantities show as "1".
  num _quantity(Object? value) {
    final quantity = num.parse(value.toString());
    return quantity % 1 == 0 ? quantity.toInt() : quantity;
  }

  void _applyCart(Map<String, dynamic> cart) {
    final items = <CartItem>[];
    final parser = CatalogApi(accountApi!.baseUrl);
    for (final row in (cart['items'] as List).cast<Map<String, dynamic>>()) {
      final product =
          parser.productFromResponse(row['product'] as Map<String, dynamic>);
      final weight = row['weight_option'] as Map<String, dynamic>;
      final cutting = row['cutting_option'] as Map<String, dynamic>?;
      final weightKg = weight['weight_kg'] == null
          ? null
          : double.tryParse(weight['weight_kg'].toString());
      items.add(CartItem(
        serverId: row['id'] as String,
        weightId: weight['id'] as String?,
        cuttingId: cutting?['id'] as String?,
        product: product,
        // e.g. "نعيمي هرفي وسط · نصف ذبيحة · 6.5 كجم"
        weightLabel: [
          weight['label'] as String,
          if (weight['portion_label'] != null)
            weight['portion_label'] as String,
          if (weight['portion'] != null && weightKg != null && weightKg > 0)
            '${weightKg.toStringAsFixed(weightKg % 1 == 0 ? 0 : 1)} كجم',
        ].join(' · '),
        weightMultiplier: 1,
        cut: (cutting?['name_ar'] ?? cutting?['name'] ?? '') as String,
        packaging: row['packaging'] as String? ?? '',
        preferences: (row['preferences'] as List? ?? const [])
            .whereType<String>()
            .toList(),
        quantity: _quantity(row['quantity']),
        totalPrice: _amount(row['line_total']),
        notes: row['notes'] as String? ?? '',
      ));
    }
    _cartItems
      ..clear()
      ..addAll(items);
    _cartTotals = cart['totals'] as Map<String, dynamic>;
    _deliveryMethods = [
      for (final option in cart['delivery_methods'] as List? ?? const [])
        DeliveryMethod.fromJson(option as Map<String, dynamic>),
    ];
    final method = cart['delivery_method'] as Map<String, dynamic>?;
    _deliveryMethod = method == null ? null : DeliveryMethod.fromJson(method);
    _serverCartAddressId =
        (cart['address'] as Map<String, dynamic>?)?['id'] as String?;
    final addressIndex =
        addresses.indexWhere((item) => item.id == _serverCartAddressId);
    if (addressIndex >= 0) _addressIndex = addressIndex;
  }

  Future<void> _cartOperation(Future<void> Function() operation) async {
    if (cartBusy) throw StateError('Cart operation is in progress');
    cartBusy = true;
    notifyListeners();
    try {
      await operation();
    } finally {
      cartBusy = false;
      notifyListeners();
    }
  }

  Future<void> refreshCart() async {
    if (!authenticated) return;
    await _cartOperation(
        () async => _applyCart(await _accountRequest('GET', 'cart')));
  }

  Future<void> _loadCustomerData() async {
    try {
      await refreshAddresses();
      await refreshCart();
    } catch (_) {
      // The customer can retry either request without resubmitting the OTP.
    }
    await refreshOrders();
    await Future.wait([
      _loadOptional(refreshWishlist),
      _loadOptional(refreshNotifications),
      _loadOptional(refreshLoyalty),
    ]);
  }

  Future<void> _loadOptional(Future<void> Function() load) async {
    try {
      await load();
    } catch (_) {
      // Optional account data can be refreshed independently from its screen.
    }
  }

  Future<void> refreshOrders() async {
    if (!authenticated) return;
    final token = _sessionToken;
    try {
      final rows =
          await accountApi!.data('GET', 'orders', token: token) as List;
      if (token != _sessionToken) return;
      final currency = _cartItems.isNotEmpty
          ? cartCurrency
          : (_products.firstOrNull?.currency ?? 'SAR');
      final records = rows.cast<Map<String, dynamic>>().map((row) {
        final snapshot = row['address'] as Map<String, dynamic>?;
        final created = DateTime.parse(row['created_at'] as String);
        final status = row['status'] as String;
        return OrderRecord(
          number: 0,
          serverId: row['id'] as String,
          status: status,
          invoiceAvailable: row['customer_invoice_available'] == true,
          rating: (row['review'] as Map<String, dynamic>?)?['rating'] as int?,
          delivered: const {'delivered', 'completed', 'cancelled', 'refunded'}
              .contains(status),
          createdAt: created,
          paymentMethod: row['payment_method'] as String,
          paymentStatus: row['payment_status'] as String?,
          balanceDue: _amount(row['balance_due'] ?? 0),
          balancePaymentMethod: row['balance_payment_method'] as String?,
          cashDueOnDelivery: _amount(row['cash_due_on_delivery'] ?? 0),
          financials: OrderFinancials.tryParse(row['financials']),
          items: const [],
          itemNames: [
            for (final item in row['items'] as List? ?? const [])
              _orderItemLabel(item as Map<String, dynamic>),
          ],
          summary: OrderSummary(
            subtotal: _amount(row['subtotal']),
            deliveryFee: _amount(row['delivery_fee']),
            serverTotal: _amount(row['total']),
            reference: row['order_number'] as String,
            currency: currency,
            date: DateTime.tryParse(row['scheduled_at'] as String? ?? '') ??
                created,
            slot: '',
            address:
                snapshot == null ? currentAddress : _addressFromApi(snapshot),
          ),
        );
      }).toList();
      orders
        ..clear()
        ..addAll(records);
      ordersFailed = false;
    } catch (_) {
      if (token == _sessionToken) ordersFailed = true;
    }
    notifyListeners();
  }

  Future<Map<String, dynamic>> orderInvoice(String orderId) =>
      _accountRequest('GET', 'orders/$orderId/invoice');

  Future<void> _setServerCartAddress(DeliveryAddress address) async {
    if (address.id.isEmpty) throw StateError('A delivery address is required');
    if (_serverCartAddressId == address.id) return;
    _applyCart(await _accountRequest('PUT', 'cart/address',
        body: {'address_id': address.id}));
  }

  Future<void> chooseDeliveryAddress(DeliveryAddress address) async {
    if (authenticated && _cartItems.isNotEmpty) {
      await _cartOperation(() => _setServerCartAddress(address));
    }
    selectAddress(address);
  }

  Future<void> submitCartItem(CartItem item,
      {String? weightId, String? cuttingId}) async {
    if (accountApi == null) {
      addToCart(item);
      return;
    }
    if (weightId == null) throw StateError('A weight option is required');
    await _cartOperation(() async {
      await _setServerCartAddress(currentAddress);
      _applyCart(await _accountRequest('POST', 'cart/items', body: {
        'product_id': item.product.id,
        'product_weight_option_id': weightId,
        if (cuttingId != null) 'cutting_preparation_option_id': cuttingId,
        if (item.packaging.isNotEmpty) 'packaging': item.packaging,
        if (item.preferences.isNotEmpty) 'preferences': item.preferences,
        'quantity': item.quantity,
        'notes': item.notes,
      }));
    });
  }

  /// Saves new selections for an existing cart line; PATCH keeps its server id.
  Future<void> updateCartItem(int index, CartItem item,
      {String? weightId, String? cuttingId}) async {
    if (accountApi == null) {
      _cartItems[index] = item;
      notifyListeners();
      return;
    }
    final serverId = _cartItems[index].serverId;
    await _cartOperation(() async {
      _applyCart(await _accountRequest('PATCH', 'cart/items/$serverId', body: {
        if (weightId != null) 'product_weight_option_id': weightId,
        'cutting_preparation_option_id': cuttingId,
        'packaging': item.packaging.isEmpty ? null : item.packaging,
        'preferences': item.preferences,
        'quantity': item.quantity,
        'notes': item.notes,
      }));
    });
  }

  Future<void> changeCartQuantity(int index, num quantity) async {
    if (accountApi == null) {
      updateQuantity(index, quantity);
      return;
    }
    final item = _cartItems[index];
    await _cartOperation(() async => _applyCart(await _accountRequest(
          quantity <= 0 ? 'DELETE' : 'PATCH',
          'cart/items/${item.serverId}',
          body: quantity <= 0 ? null : {'quantity': quantity},
        )));
  }

  Future<void> selectDeliveryMethod(String methodId) async {
    await _cartOperation(() async {
      _applyCart(await _accountRequest('PUT', 'cart/delivery-method', body: {
        'delivery_method_id': methodId,
      }));
    });
  }

  Future<List<DeliverySlot>> deliverySlots(DateTime date) async {
    final api = accountApi;
    if (api == null) return DeliverySlot.fallback;

    final day = DateTime.utc(date.year, date.month, date.day)
        .toIso8601String()
        .split('T')
        .first;
    final result = await api.data('GET', 'delivery-slots?date=$day') as List;
    return result
        .map((row) => DeliverySlot.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<OrderSummary> checkoutCash(OrderSummary input,
      {required DateTime scheduledAt,
      required String idempotencyKey,
      String paymentMethod = 'cash',
      String? notes}) async {
    late OrderSummary confirmed;
    await _cartOperation(() async {
      if (_serverCartAddressId != input.address.id) {
        throw StateError('The selected address does not match the cart');
      }
      final items = List<CartItem>.of(_cartItems);
      final method = input.deliveryMethod;
      final result = await _accountRequest('POST', 'checkout',
          idempotencyKey: idempotencyKey,
          body: {
            'delivery_type': 'delivery',
            'payment_method': paymentMethod,
            'scheduled_at': scheduledAt.toUtc().toIso8601String(),
            if (method != null) ...{
              'delivery_method_id': method.id,
              'delivery_method_price': method.price.toStringAsFixed(2),
            },
            if (paymentMethod != 'wallet' && input.pointsRedeemed > 0)
              'loyalty_points': input.pointsRedeemed,
            if (notes != null && notes.isNotEmpty) 'notes': notes,
          });
      confirmed = OrderSummary(
        subtotal: _amount(result['subtotal']),
        deliveryFee: _amount(result['delivery_fee']),
        serverTotal: _amount(result['total']),
        pointsRedeemed: result['loyalty_points_redeemed'] as int? ?? 0,
        serverPointsDiscount: _amount(result['loyalty_discount'] ?? 0),
        reference: result['order_number'] as String,
        currency: input.currency,
        date: input.date,
        slot: input.slot,
        scheduledAt: scheduledAt,
        deliveryMethod: method == null
            ? null
            : DeliveryMethod(
                id: method.id,
                name: result['delivery_method_name'] as String? ?? method.name,
                price: method.price,
              ),
        address: input.address,
      );
      completedOrder = confirmed;
      completedOrderId = result['id'] as String;
      orders.insert(
          0,
          OrderRecord(
            number: 0,
            serverId: result['id'] as String,
            status: result['status'] as String,
            invoiceAvailable: result['customer_invoice_available'] == true,
            summary: confirmed,
            paymentMethod: result['payment_method'] as String? ?? paymentMethod,
            paymentStatus: result['payment_status'] as String?,
            createdAt: DateTime.parse(result['created_at'] as String),
            items: items,
          ));
      _cartItems.clear();
      _cartTotals = null;
      _deliveryMethod = null;
      _serverCartAddressId = null;
    });
    return confirmed;
  }

  /// Checkout payment methods the admin currently enables (`cash`, `online`).
  /// Paying with points (`wallet`) is offered separately from the loyalty
  /// settings and never appears here.
  Future<List<({String value, String label})>> fetchPaymentMethods() async {
    final rows = await accountApi!
        .data('GET', 'payment-methods', token: _sessionToken) as List;
    return [
      for (final row in rows.cast<Map<String, dynamic>>())
        (value: row['value'] as String, label: row['label'] as String),
    ];
  }

  static const _pendingPaymentKey = 'pendingPaymentOrderId';
  String? _pendingPaymentOrderId;

  /// Online-paid order whose payment outcome the customer has not seen yet;
  /// survives app restarts so the payment can be resumed.
  String? get pendingPaymentOrderId => _pendingPaymentOrderId;

  Future<void> _rememberPendingPayment(String orderId) async {
    _pendingPaymentOrderId = orderId;
    try {
      await _prefs?.setString(_pendingPaymentKey, orderId);
    } catch (_) {}
  }

  Future<void> clearPendingPayment() async {
    _pendingPaymentOrderId = null;
    try {
      await _prefs?.remove(_pendingPaymentKey);
    } catch (_) {}
  }

  /// Opens (or reuses) the Paylink invoice for [orderId]. Send a fresh
  /// [idempotencyKey] for every attempt the customer starts.
  Future<PaymentSession> startOrderPayment(String orderId,
      {required String idempotencyKey}) async {
    await _rememberPendingPayment(orderId);
    final session = PaymentSession.fromJson(await _accountRequest(
        'POST', 'orders/$orderId/payment',
        body: {}, idempotencyKey: idempotencyKey));
    await _settlePendingPayment(session);
    return session;
  }

  /// Current payment outcome; the only source of truth for the result.
  Future<PaymentSession> orderPayment(String orderId) async {
    final session = PaymentSession.fromJson(
        await _accountRequest('GET', 'orders/$orderId/payment'));
    await _settlePendingPayment(session);
    return session;
  }

  /// Forgets the resumable order once nothing is left to pay or verify.
  Future<void> _settlePendingPayment(PaymentSession session) async {
    if (session.orderId != _pendingPaymentOrderId) return;
    final finished =
        const {'paid', 'cancelled', 'refunded'}.contains(session.result) ||
            (!session.canPay && session.result != 'pending');
    if (finished) await clearPendingPayment();
  }

  void addToCart(CartItem item) {
    _cartItems.insert(0, item);
    notifyListeners();
  }

  void updateQuantity(int index, num newQty) {
    if (index >= 0 && index < _cartItems.length) {
      if (newQty <= 0) {
        _cartItems.removeAt(index);
      } else {
        final item = _cartItems[index];
        final unitPrice = item.totalPrice / item.quantity;
        item.quantity = newQty;
        // Total price recalculation
        _cartItems[index] = CartItem(
          product: item.product,
          weightLabel: item.weightLabel,
          weightMultiplier: item.weightMultiplier,
          quantity: newQty,
          cut: item.cut,
          packaging: item.packaging,
          headOption: item.headOption,
          offalOption: item.offalOption,
          preferences: item.preferences,
          notes: item.notes,
          totalPrice: unitPrice * newQty,
        );
      }
      notifyListeners();
    }
  }

  void removeFromCart(int index) {
    if (index >= 0 && index < _cartItems.length) {
      _cartItems.removeAt(index);
      notifyListeners();
    }
  }

  Future<void> refreshWishlist() async {
    final token = _sessionToken;
    if (token == null) return;
    final rows =
        await accountApi!.data('GET', 'wishlist', token: token) as List;
    if (token != _sessionToken) return;
    _wishlist
      ..clear()
      ..addAll(rows.cast<String>());
    notifyListeners();
  }

  Future<void> toggleWishlist(String productId) async {
    final remove = _wishlist.contains(productId);
    if (accountApi != null) {
      if (!_wishlistPending.add(productId)) return;
      final token = _sessionToken;
      try {
        await _accountRequest(remove ? 'DELETE' : 'PUT', 'wishlist/$productId');
        if (token != _sessionToken) return;
      } finally {
        _wishlistPending.remove(productId);
      }
    }
    if (remove) {
      _wishlist.remove(productId);
    } else {
      _wishlist.add(productId);
    }
    notifyListeners();
  }

  void clearCart() {
    _cartItems.clear();
    notifyListeners();
  }
}
