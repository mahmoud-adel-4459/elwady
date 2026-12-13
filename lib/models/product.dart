import 'customization_options.dart';

class Product {
  final String id;
  final String title;
  final String subtitle;
  final String category;
  final String? subCategory;
  final List<SizeOption> sizeOptions;
  final String? badge;
  final double price;
  final double? priceWithTax;

  /// Price before the active offer; equals [price] when there is no discount.
  final double? priceBefore;

  /// Name of the active offer, shown for buy-X-get-Y offers that don't lower the price.
  final String? offerName;
  final int? pointsPrice;
  final String currency;
  final String unit;
  final double baseWeight;
  final String mainImage;
  final String? thumbnail;
  final double rating;
  final int reviewsCount;
  final String description;
  final String? barcode;
  final String? origin;
  final List<({String label, String value})> specifications;
  final bool hasOffer;
  final String? badgeCode;
  final List<CuttingOption> cuttingOptions;
  final List<PackagingOption> packagingOptions;
  final List<String> preparationPreferences;
  final bool allowsMultiplePreferences;
  final bool fromCatalogApi;

  /// Lowest loyalty points among the sizes, shown as "اكسب من X نقطة".
  final int? minLoyaltyPoints;

  const Product({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    this.subCategory,
    this.sizeOptions = const [],
    this.badge,
    required this.price,
    this.priceWithTax,
    this.priceBefore,
    this.offerName,
    this.pointsPrice,
    this.currency = 'EGP',
    required this.unit,
    required this.baseWeight,
    required this.mainImage,
    this.thumbnail,
    required this.rating,
    required this.reviewsCount,
    required this.description,
    this.barcode,
    this.origin,
    this.specifications = const [],
    this.hasOffer = false,
    this.badgeCode,
    this.cuttingOptions = const [],
    this.packagingOptions = const [],
    this.preparationPreferences = const [],
    this.allowsMultiplePreferences = true,
    this.fromCatalogApi = false,
    this.minLoyaltyPoints,
  });

  /// "15" for a 15% price discount, or null when the price isn't discounted.
  int? get discountPercent => discountPercentOf(price, priceBefore);

  bool get isCarcass =>
      const {'live', 'slaughtered', 'hashi', 'calf'}.contains(category) &&
      subCategory != 'extras';
}

class CategoryItem {
  final String id;
  final String name;
  final String icon;
  final String? slug;
  final String? image;
  final List<SubCategory> subCategories;

  const CategoryItem({
    required this.id,
    required this.name,
    required this.icon,
    this.slug,
    this.image,
    this.subCategories = const [],
  });
}

class SubCategory {
  final String id;
  final String name;

  final String? image;
  const SubCategory({required this.id, required this.name, this.image});
}

class SizeOption {
  final String name;
  final double price;
  final double? priceWithTax;

  /// Price before the active offer; equals [price] when there is no discount.
  final double? priceBefore;
  final int? pointsPrice;
  final bool available;

  final String? id;
  final bool isDefault;

  /// `whole` / `half` / `quarter`, or null for products sold by kilo/piece.
  final String? portion;
  final String? portionLabel;
  final double? weightKg;
  final double? weightMaxKg;

  /// Loyalty points earned for one unit of this size.
  final int? loyaltyPoints;
  const SizeOption(this.name, this.price,
      {this.available = true,
      this.id,
      this.isDefault = false,
      this.portion,
      this.portionLabel,
      this.weightKg,
      this.weightMaxKg,
      this.priceWithTax,
      this.priceBefore,
      this.pointsPrice,
      this.loyaltyPoints});
}

/// Discount in whole percent from [before] to [after], or null when there is none.
int? discountPercentOf(double after, double? before) {
  if (before == null || before <= 0 || before - after < 0.005) return null;
  final percent = ((1 - after / before) * 100).round();
  return percent < 1 ? 1 : percent;
}

/// The pre-discount price on the same basis as [shown] (with or without tax),
/// or null when [after] is not discounted from [before].
double? priceBeforeDiscount(
    {required double shown, required double after, double? before}) {
  if (discountPercentOf(after, before) == null) return null;
  return after <= 0 ? before : shown * before! / after;
}
