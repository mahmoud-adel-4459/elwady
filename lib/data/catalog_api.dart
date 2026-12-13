import 'dart:convert';
import 'dart:io';

import '../models/product.dart';
import '../models/customization_options.dart';

typedef Catalog = ({
  List<CategoryItem> categories,
  List<Product> products,
  List<CatalogPromotion> promotions,
});

typedef CatalogPromotion = ({
  String title,
  String? image,
  String? productId,
  String? categoryId,
  bool isHomeFeature,
});

class CatalogApi {
  CatalogApi(this.baseUrl);

  final Uri baseUrl;

  static const _pageSize = '100';
  static const _requestTimeout = Duration(seconds: 20);
  static const _promotionTimeout = Duration(seconds: 4);

  Future<Catalog> load({void Function(Catalog)? onFirstPage}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      return await _load(client, onFirstPage);
    } finally {
      client.close(force: true);
    }
  }

  Future<Catalog> _load(
      HttpClient client, void Function(Catalog)? onFirstPage) async {
    // Start optional work early without putting it in the catalog's critical path.
    final promotionResponse = _get(client, 'promotions')
        .timeout(_promotionTimeout)
        .catchError((Object _) => <String, dynamic>{'data': const []});
    final [categoryResponse, firstProductPage] = await Future.wait([
      _get(client, 'categories'),
      _get(client, 'products', {'page': '1', 'per_page': _pageSize}),
    ], eagerError: true)
        .timeout(_requestTimeout);
    final rows = _rows(categoryResponse['data']);
    final categoriesById = {for (final row in rows) row['id'] as String: row};
    final children = <String, List<SubCategory>>{};
    for (final row in rows) {
      final parent = row['parent_id'] as String?;
      if (categoriesById.containsKey(parent)) {
        children.putIfAbsent(parent!, () => []).add(SubCategory(
            id: row['id'] as String, name: _name(row), image: _image(row)));
      }
    }
    final categories = [
      for (final row in rows)
        if (!categoriesById.containsKey(row['parent_id']))
          CategoryItem(
              id: row['id'] as String,
              slug: row['slug'] as String?,
              name: _name(row),
              icon: '',
              image: _image(row),
              subCategories: children[row['id']] ?? const []),
    ];
    final products = <String, Product>{};
    var page = 1;
    var response = firstProductPage;
    while (true) {
      for (final row in _rows(response['data'])) {
        final product = _product(row, categoriesById);
        products[product.id] = product;
      }
      if (page == 1) {
        onFirstPage?.call((
          categories: categories,
          products: products.values.toList(),
          promotions: const [],
        ));
      }
      final meta = response['meta'] as Map<String, dynamic>;
      if (page >= (meta['last_page'] as int)) break;
      page++;
      response = await _get(
        client,
        'products',
        {'page': '$page', 'per_page': _pageSize},
      ).timeout(_requestTimeout);
    }
    return (
      categories: categories,
      products: products.values.toList(),
      promotions: [
        for (final row in _rows((await promotionResponse)['data']))
          (
            title: _localized(row, 'title'),
            image: _image(row),
            productId: row['product_id'] as String?,
            categoryId: row['category_id'] as String?,
            isHomeFeature: row['banner_position'] == 'home_feature',
          ),
      ],
    );
  }

  Future<Map<String, dynamic>> _get(HttpClient client, String path,
      [Map<String, String>? query]) async {
    final uri = baseUrl.resolve(path).replace(queryParameters: query);
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final response = await request.close();
    final body = await utf8.decoder.bind(response).join();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Catalog request failed', uri: uri);
    }
    final payload = jsonDecode(body) as Map<String, dynamic>;
    if (payload['success'] != true) {
      throw const FormatException('Invalid catalog');
    }
    return payload;
  }

  Product _product(
      Map<String, dynamic> row, Map<String, Map<String, dynamic>> categories) {
    final category = row['category'] as Map<String, dynamic>?;
    var categoryId = category?['id'] as String?;
    final visited = <String>{};
    while (categoryId != null && visited.add(categoryId)) {
      final parent = categories[categoryId]?['parent_id'] as String?;
      if (!categories.containsKey(parent)) break;
      categoryId = parent;
    }
    final originalCategory = category?['id'] as String?;
    return Product(
        id: row['id'] as String,
        title: _name(row),
        subtitle: category == null ? '' : _name(category),
        category: categoryId ?? '',
        subCategory: originalCategory != categoryId ? originalCategory : null,
        sizeOptions: [
          for (final option in _rows(row['weight_options']))
            SizeOption(option['label'] as String,
                _number(option['price_after'] ?? option['price']),
                id: option['id'] as String,
                isDefault: option['is_default'] == true,
                available: option['is_available'] != false,
                portion: option['portion'] as String?,
                portionLabel: option['portion_label'] as String?,
                weightKg: _optionalNumber(option['weight_kg']),
                weightMaxKg: _optionalNumber(option['weight_max_kg']),
                priceWithTax: _optionalNumber(option['price_with_tax']),
                priceBefore: _optionalNumber(option['price_before']),
                pointsPrice: (option['points_price'] as num?)?.toInt(),
                loyaltyPoints: (option['loyalty_points'] as num?)?.toInt()),
        ],
        preparationPreferences: [
          for (final name
              in (row['preparation_preferences'] as List? ?? const [])
                  .whereType<String>())
            name,
        ],
        allowsMultiplePreferences: row['allows_multiple_preferences'] != false,
        badge: row['badge_label'] as String?,
        badgeCode: row['badge'] as String?,
        packagingOptions: [
          for (final name in (row['packaging_options'] as List? ?? const [])
              .whereType<String>())
            PackagingOption(id: name, name: name, desc: ''),
        ],
        cuttingOptions: [
          for (final option in _rows(row['cutting_options']))
            CuttingOption(
                id: option['id'] as String,
                name: _name(option),
                icon: '✂',
                extraPrice: _number(option['extra_price']),
                allowedPortions: (option['allowed_portions'] as List?)
                    ?.whereType<String>()
                    .toList()),
        ],
        price: _number(row['price_after'] ?? row['base_price']),
        priceWithTax: _optionalNumber(row['price_with_tax']),
        priceBefore: _optionalNumber(row['price_before']),
        offerName: (row['offer'] as Map<String, dynamic>?)?['name'] as String?,
        pointsPrice: (row['points_price'] as num?)?.toInt(),
        currency: row['currency'] as String,
        unit: (row['unit_label'] ?? row['unit']) as String,
        baseWeight: 1,
        mainImage: _image(row) ?? _image(row, 'thumbnail') ?? '',
        thumbnail: _image(row, 'thumbnail'),
        rating: 0,
        reviewsCount: 0,
        description: _localized(row, 'description'),
        barcode: _text(row['barcode']),
        origin: _text(row['origin']),
        specifications: [
          for (final spec in _rows(row['specifications']))
            if ((_text(spec['label']), _text(spec['value']))
                case (final label?, final value?))
              (label: label, value: value),
        ],
        hasOffer: row['has_offer'] == true,
        minLoyaltyPoints: (row['min_loyalty_points'] as num?)?.toInt(),
        fromCatalogApi: true);
  }

  /// Trimmed non-empty string, or null.
  static String? _text(Object? value) {
    final text = value is String ? value.trim() : null;
    return text == null || text.isEmpty ? null : text;
  }

  Product productFromResponse(Map<String, dynamic> row) => _product(row, {});

  List<Map<String, dynamic>> _rows(Object? value) =>
      (value as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();

  String _name(Map<String, dynamic> row) => _localized(row, 'name');

  String _localized(Map<String, dynamic> row, String key) {
    final arabic = row['${key}_ar'] as String?;
    return arabic != null && arabic.trim().isNotEmpty
        ? arabic
        : row[key] as String? ?? '';
  }

  double _number(Object? value) => double.parse(value.toString());

  double? _optionalNumber(Object? value) =>
      value == null ? null : double.tryParse(value.toString());

  String? _image(Map<String, dynamic> row, [String field = 'image']) {
    final image = row[field] as String?;
    return image == null || image.isEmpty
        ? null
        : baseUrl.resolve(image).toString();
  }
}
