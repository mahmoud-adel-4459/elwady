import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:alwady_app/data/account_api.dart';
import 'package:alwady_app/data/catalog_api.dart';
import 'package:alwady_app/models/product.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const liveBaseUrl = String.fromEnvironment('CATALOG_TEST_BASE_URL');
  test('AccountApi.upload sends a multipart file and returns data', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    String? contentType;
    String? authorization;
    String? body;
    server.listen((request) async {
      contentType = request.headers.contentType?.mimeType;
      authorization = request.headers.value(HttpHeaders.authorizationHeader);
      body = latin1
          .decode(await request.fold<List<int>>([], (a, b) => a..addAll(b)));
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'success': true,
          'data': {'avatar_url': 'u'}
        }));
      await request.response.close();
    });
    final api =
        AccountApi(Uri.parse('http://127.0.0.1:${server.port}/api/v1/'));
    final result = await api.upload('profile/avatar',
        field: 'avatar', bytes: [65, 66, 67], filename: 'me.png', token: 't');
    expect(result, {'avatar_url': 'u'});
    expect(contentType, 'multipart/form-data');
    expect(authorization, 'Bearer t');
    expect(body, contains('name="avatar"; filename="me.png"'));
    expect(body, contains('Content-Type: image/png'));
    expect(body, contains('ABC'));
  });

  test('a non-object JSON error body becomes an AccountApiException', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response
        ..statusCode = 502
        ..headers.contentType = ContentType.json
        ..write('["bad gateway"]');
      await request.response.close();
    });
    final api =
        AccountApi(Uri.parse('http://127.0.0.1:${server.port}/api/v1/'));
    await expectLater(
        api.request('DELETE', 'account'),
        throwsA(
            isA<AccountApiException>().having((e) => e.status, 'status', 502)));
  });

  test('parses product data: barcode, origin and specifications', () {
    Map<String, dynamic> row(Map<String, dynamic> extra) => {
          'id': 'p1',
          'name_ar': 'نعيمي',
          'base_price': '100.00',
          'currency': 'SAR',
          'unit': 'piece',
          ...extra,
        };
    final api = CatalogApi(Uri.parse('http://localhost/api/v1/'));
    final full = api.productFromResponse(row({
      'barcode': '6281234567890',
      'origin': 'السعودية',
      'specifications': [
        {'label': 'العمر', 'value': '6 أشهر'},
        {'label': '', 'value': 'تُهمل'},
      ],
    }));
    expect(full.barcode, '6281234567890');
    expect(full.origin, 'السعودية');
    expect(full.specifications, [(label: 'العمر', value: '6 أشهر')]);

    final empty = api.productFromResponse(row({
      'barcode': null,
      'origin': '',
      'specifications': null,
    }));
    expect(empty.barcode, isNull);
    expect(empty.origin, isNull);
    expect(empty.specifications, isEmpty);
  });

  test('reads the price before and after an offer for products and sizes', () {
    final api = CatalogApi(Uri.parse('http://localhost/api/v1/'));
    final product = api.productFromResponse({
      'id': 'p1',
      'name_ar': 'نعيمي',
      'base_price': '200.00',
      'price_before': '200.00',
      'price_after': '170.00',
      'has_offer': true,
      'offer': {'name': 'خصم الجمعة', 'type': 'percentage'},
      'currency': 'SAR',
      'unit': 'piece',
      'weight_options': [
        {
          'id': 'w1',
          'label': 'كامل',
          'price': '1000.00',
          'price_before': '1000.00',
          'price_after': '850.00',
        },
      ],
    });

    expect(product.price, 170);
    expect(product.priceBefore, 200);
    expect(product.discountPercent, 15);
    expect(product.offerName, 'خصم الجمعة');
    expect(product.sizeOptions.single.price, 850);
    expect(product.sizeOptions.single.priceBefore, 1000);
  });

  test('a regular price has no discount', () {
    expect(discountPercentOf(100, 100), isNull);
    expect(discountPercentOf(100, null), isNull);
    expect(priceBeforeDiscount(shown: 115, after: 100, before: 100), isNull);
    // With 15% VAT shown, the old price is shown with VAT too.
    expect(priceBeforeDiscount(shown: 92, after: 80, before: 100), 115);
  });

  test('loads the configured Laravel catalog', () async {
    final catalog = await CatalogApi(Uri.parse(liveBaseUrl)).load();

    expect(catalog.categories, isNotEmpty);
    expect(catalog.products, isNotEmpty);
    expect(catalog.products.every((product) => product.fromCatalogApi), isTrue);
  }, skip: liveBaseUrl.isEmpty);

  test('a one-page catalog is available while promotions are pending',
      () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final releasePromotions = Completer<void>();
    final firstPage = Completer<Catalog>();
    server.listen((request) async {
      if (request.uri.path == '/promotions') {
        await releasePromotions.future;
      }
      final isProducts = request.uri.path == '/products';
      request.response.write(jsonEncode({
        'success': true,
        'data': isProducts
            ? [
                {
                  'id': 'first',
                  'name': 'First product',
                  'base_price': '10.00',
                  'currency': 'SAR',
                  'unit': 'kg',
                  'image': '/storage/product.jpg',
                  'thumbnail': '/storage/product.thumb.webp',
                }
              ]
            : [],
        if (isProducts) 'meta': {'last_page': 1},
      }));
      await request.response.close();
    });

    final root = Uri.parse('http://127.0.0.1:${server.port}/');
    final loading = CatalogApi(root).load(onFirstPage: firstPage.complete);
    try {
      final product =
          (await firstPage.future.timeout(const Duration(seconds: 2)))
              .products
              .single;
      expect(releasePromotions.isCompleted, isFalse);
      expect(
          product.mainImage, root.resolve('/storage/product.jpg').toString());
      expect(product.thumbnail,
          root.resolve('/storage/product.thumb.webp').toString());
    } finally {
      releasePromotions.complete();
      await loading;
    }
  });

  test('loads all product pages and resolves category and media references',
      () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final root = Uri.parse('http://127.0.0.1:${server.port}');
    Catalog? firstPage;
    Catalog? visibleWhenSecondPageWasRequested;
    final parent = {'id': 'parent-uuid', 'name_ar': 'اللحوم'};
    final child = {
      'id': 'child-uuid',
      'parent_id': 'parent-uuid',
      'name_ar': 'اللحوم الطازجة',
      'image': '/storage/category.png',
    };

    server.listen((request) async {
      final page = request.uri.queryParameters['page'];
      if (page == '2') {
        visibleWhenSecondPageWasRequested = firstPage;
      }
      final data = switch (request.uri.path) {
        '/api/v1/categories' => [parent, child],
        '/api/v1/promotions' => [
            {
              'title_ar': 'عرض اليوم',
              'image': '/storage/promo.png',
              'banner_position': 'home_feature',
            }
          ],
        '/api/v1/products' => [
            {
              'id': 'product-$page-uuid',
              'name_ar': 'منتج $page',
              'category': child,
              'image': '/storage/product.png',
              'unit': 'kg',
              'unit_label': 'كيلو',
              'base_price': '52.50',
              'currency': 'SAR',
              'price_after': '49.50',
              'price_with_tax': '56.92',
              'points_price': 228,
              'packaging_options': ['تفريغ هواء'],
              'weight_options': [
                {
                  'id': 'weight-uuid',
                  'label': '١ كيلو',
                  'price': '49.50',
                  'price_with_tax': '56.92',
                  'points_price': 228,
                  'weight_kg': '1.000',
                  'weight_max_kg': 1.5,
                  'is_default': true,
                },
              ],
            },
          ],
        _ => throw StateError('Unexpected catalog route: ${request.uri}'),
      };
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({
        'success': true,
        'data': data,
        if (page != null) 'meta': {'last_page': 2},
      }));
      await request.response.close();
    });

    final catalog = await CatalogApi(root.resolve('/api/v1/'))
        .load(onFirstPage: (page) => firstPage = page);

    expect(visibleWhenSecondPageWasRequested?.products.single.id,
        'product-1-uuid');
    expect(catalog.categories.single.subCategories.single.id, 'child-uuid');
    expect(catalog.products.map((product) => product.id),
        ['product-1-uuid', 'product-2-uuid']);
    final product = catalog.products.first;
    expect(product.category, 'parent-uuid');
    expect(product.subCategory, 'child-uuid');
    expect(product.price, 49.50);
    expect(product.priceWithTax, 56.92);
    expect(product.pointsPrice, 228);
    expect(product.currency, 'SAR');
    expect(product.mainImage, root.resolve('/storage/product.png').toString());
    expect(product.sizeOptions.single.id, 'weight-uuid');
    expect(product.sizeOptions.single.isDefault, isTrue);
    expect(product.sizeOptions.single.priceWithTax, 56.92);
    expect(product.sizeOptions.single.pointsPrice, 228);
    expect(product.sizeOptions.single.weightMaxKg, 1.5);
    expect(product.packagingOptions.single.name, 'تفريغ هواء');
    expect(catalog.promotions.single.title, 'عرض اليوم');
    expect(catalog.promotions.single.isHomeFeature, isTrue);
  });

  test('keeps the first page available when a later page fails', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final root = Uri.parse('http://127.0.0.1:${server.port}/api/v1/');
    final app = AppProvider(catalogApi: CatalogApi(root));
    addTearDown(app.dispose);
    server.listen((request) async {
      final page = request.uri.queryParameters['page'];
      if (page == '2') {
        request.response.statusCode = HttpStatus.serviceUnavailable;
      } else {
        request.response.write(jsonEncode({
          'success': true,
          'data': page == null
              ? []
              : [
                  {
                    'id': 'first',
                    'name': 'First product',
                    'base_price': '10.00',
                    'currency': 'SAR',
                    'unit': 'kg',
                  }
                ],
          if (page != null) 'meta': {'last_page': 2},
        }));
      }
      await request.response.close();
    });

    await app.loadCatalog();

    expect(app.products.single.id, 'first');
    expect(app.catalogLoading, isFalse);
    expect(app.catalogFailed, isTrue);
  });
}
