import 'dart:async';

import 'app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'customer_avatar.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../core/utils/arabic_numbers.dart';
import '../data/catalog_api.dart';

import '../models/product.dart';
import 'design_widgets.dart' show money;
import '../providers/app_provider.dart';
import '../providers/loyalty_provider.dart';
import '../screens/loyalty_wallet_screen.dart';
import '../screens/product_details_screen.dart';
import '../screens/account_screens.dart';
import '../screens/notifications_screen.dart';

class CatalogImage extends StatelessWidget {
  const CatalogImage(this.source,
      {super.key,
      this.fallbackSource,
      this.fit,
      this.width,
      this.height,
      this.alignment = Alignment.center});
  final String source;
  final String? fallbackSource;
  final BoxFit? fit;
  final double? width;
  final double? height;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    Widget placeholder() => SizedBox(
        width: width,
        height: height,
        child: const ColoredBox(
            color: AppColors.border,
            child: Center(child: Icon(Icons.image_outlined))));
    Widget fallback() {
      final alternate = fallbackSource;
      if (alternate == null || alternate.isEmpty || alternate == source) {
        return placeholder();
      }
      return CatalogImage(alternate,
          fit: fit, width: width, height: height, alignment: alignment);
    }

    if (source.isEmpty) return fallback();
    if (source.startsWith('assets/')) {
      return Image.asset(source,
          fit: fit,
          width: width,
          height: height,
          alignment: alignment,
          errorBuilder: (_, __, ___) => fallback());
    }
    return LayoutBuilder(builder: (context, constraints) {
      final displayWidth =
          width != null && width!.isFinite ? width! : constraints.maxWidth;
      return Image.network(source,
          fit: fit,
          width: width,
          height: height,
          alignment: alignment,
          cacheWidth: displayWidth.isFinite && displayWidth > 0
              ? (displayWidth * MediaQuery.devicePixelRatioOf(context))
                  .ceil()
                  .clamp(1, 1440)
              : null,
          errorBuilder: (_, __, ___) => fallback());
    });
  }
}

class CatalogStatus extends StatelessWidget {
  const CatalogStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: app.catalogLoading
            ? const CircularProgressIndicator()
            : app.catalogFailed
                ? Column(children: [
                    AppText(app.products.isEmpty
                        ? 'تعذّر تحميل المتجر'
                        : 'تعذّر تحميل باقي المنتجات'),
                    TextButton(
                        onPressed: app.loadCatalog,
                        child: const AppText('إعادة المحاولة')),
                  ])
                : const AppText('لا توجد منتجات متاحة حاليًا'),
      ),
    );
  }
}

Alignment categoryImageAlignment(String id) => switch (id) {
      'fresh_cuts' => const Alignment(0, -.2),
      'offers' => const Alignment(0, .4),
      'carcasses' => const Alignment(0, -.6),
      'extras' => Alignment.centerLeft,
      _ => Alignment.center,
    };

class StoreHeader extends StatelessWidget {
  const StoreHeader({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final identity = Row(children: [
      InkWell(
          onTap: () => app.setTab(4),
          borderRadius: BorderRadius.circular(26),
          child: const CustomerAvatar(
              radius: 26,
              backgroundColor: Color(0xFFE5534F),
              fallback: Text('🧑🏻‍🦱', style: TextStyle(fontSize: 32)))),
      const SizedBox(width: 12),
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('مساء الخير، ${app.customerName.split(' ').first}👋',
            style: const TextStyle(fontSize: 14, color: Color(0xFF7A7573))),
        InkWell(
            onTap: () => showAddresses(context),
            child: Row(children: [
              SvgPicture.asset('assets/images/header_MapPin.svg',
                  width: 20, height: 20),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(app.deliveryAddress.split('،').take(2).join('،'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w500))),
            ])),
      ])),
    ]);
    final actions = <Widget>[
      InkWell(
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => const LoyaltyWalletScreen())),
          borderRadius: BorderRadius.circular(20),
          child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                  color: const Color(0xFFFFF1D6),
                  borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.star_rounded, size: 16, color: AppColors.gold),
                const SizedBox(width: 3),
                Text(
                    ArabicNumbers.convert(app.accountApi != null
                        ? app.serverLoyaltyBalance
                        : context.watch<LoyaltyProvider>().balance),
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF8A5200))),
              ]))),
      const SizedBox(width: 4),
      IconButton(
          tooltip: 'الإشعارات',
          onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => const NotificationsScreen())),
          icon: Badge(
              isLabelVisible: app.unreadNotifications > 0,
              label: Text('${app.unreadNotifications}'),
              backgroundColor: const Color(0xFFE84A4A),
              child: SvgPicture.asset('assets/images/header_Bell.svg',
                  width: 28, height: 28)),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 44)),
      const SizedBox(width: 14),
      IconButton(
          tooltip: 'السلة',
          onPressed: () => app.setTab(2),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 44),
          icon: Badge(
              isLabelVisible: app.cartItems.isNotEmpty,
              label: Text('${app.cartItems.length}'),
              backgroundColor: AppColors.deerBlood500,
              child: SvgPicture.asset('assets/images/header_ShoppingCart.svg',
                  width: 28, height: 28))),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
          if (constraints.maxWidth < 260 * textScale) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                identity,
                const SizedBox(height: 4),
                Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: actions),
              ],
            );
          }
          return Row(children: [
            Expanded(child: identity),
            const SizedBox(width: 8),
            ...actions
          ]);
        },
      ),
    );
  }
}

class StoreSearch extends StatefulWidget {
  final bool compact;
  const StoreSearch({super.key, this.compact = false});
  @override
  State<StoreSearch> createState() => _StoreSearchState();
}

class _StoreSearchState extends State<StoreSearch> {
  late final TextEditingController controller;
  @override
  void initState() {
    super.initState();
    controller =
        TextEditingController(text: context.read<AppProvider>().searchQuery);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = context.watch<AppProvider>().searchQuery;
    if (query != controller.text) {
      controller.value = TextEditingValue(
          text: query,
          selection: TextSelection.collapsed(offset: query.length));
    }
    final compact = widget.compact;
    return SizedBox(
        height: compact ? 44 : 48,
        child: TextField(
          controller: controller,
          onChanged: context.read<AppProvider>().setSearch,
          style: TextStyle(fontSize: compact ? 13 : 14),
          decoration: InputDecoration(
            hintText: 'ابحث عن لحوم، ذبائح، أو تقطيع…',
            hintStyle: TextStyle(
                fontSize: compact ? 13 : 14, color: AppColors.textMuted),
            prefixIcon: const Icon(Icons.search,
                size: 20, color: AppColors.textSecondary),
            suffixIcon: compact
                ? const Icon(Icons.tune, size: 18, color: AppColors.textMuted)
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(compact ? 14 : 24),
                borderSide: const BorderSide(color: Color(0xFFEEE8E8))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(compact ? 14 : 24),
                borderSide: const BorderSide(color: AppColors.deerBlood500)),
          ),
        ));
  }
}

class StoreProductCard extends StatelessWidget {
  final Product product;
  final bool compact;
  const StoreProductCard(
      {super.key, required this.product, this.compact = false});
  @override
  Widget build(BuildContext context) {
    void open() => Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => ProductDetailsScreen(product: product)));
    final oldPrice = priceBeforeDiscount(
        shown: product.price,
        after: product.price,
        before: product.priceBefore);
    final percent = product.discountPercent;
    final discountLabel = percent != null
        ? 'خصم $percent%'
        : (product.hasOffer ? product.offerName : null);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 18 : 20),
          side: const BorderSide(color: Color(0xFFEEE8E8))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
          onTap: open,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              CatalogImage(product.thumbnail ?? product.mainImage,
                  fallbackSource: product.mainImage,
                  height: compact ? 140 : 190,
                  width: double.infinity,
                  fit: BoxFit.cover),
              Positioned(
                  top: 6,
                  left: 6,
                  child: _FavoriteButton(product: product, compact: compact)),
              if (product.badge != null)
                Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 3),
                        decoration: BoxDecoration(
                            color: compact
                                ? AppColors.deerBlood700
                                : const Color(0xD9FFFFFF),
                            borderRadius: BorderRadius.circular(99)),
                        child: Text(product.badge!,
                            style: TextStyle(
                                fontSize: compact ? 11 : 12,
                                fontWeight: FontWeight.w700,
                                color: compact
                                    ? Colors.white
                                    : AppColors.deerBlood700)))),
              if (discountLabel != null)
                Positioned(
                    bottom: 10,
                    right: 10,
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: AppColors.deerBlood500,
                            borderRadius: BorderRadius.circular(99)),
                        child: Text(discountLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: compact ? 11 : 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)))),
              if (!product.fromCatalogApi || product.reviewsCount > 0)
                Positioned(
                    bottom: 10,
                    left: 10,
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(99)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.star,
                              color: AppColors.gold, size: 12),
                          const SizedBox(width: 4),
                          Text(ArabicNumbers.convert(product.rating),
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w700)),
                        ]))),
            ]),
            Padding(
                padding: EdgeInsets.fromLTRB(
                    compact ? 10 : 14, 12, compact ? 10 : 14, 14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: compact ? 14 : 17,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(product.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: compact ? 11 : 13,
                              color: AppColors.textMuted)),
                      if ((product.minLoyaltyPoints ?? 0) > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                            'اكسب من ${ArabicNumbers.convert(product.minLoyaltyPoints!)} نقطة',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: compact ? 10 : 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.deerBlood700)),
                      ],
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Text.rich(TextSpan(children: [
                                  TextSpan(
                                      text: money(product.price,
                                          currency: product.currency),
                                      style: TextStyle(
                                          fontSize: compact ? 15 : 18,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.deerBlood500)),
                                  TextSpan(
                                      text: ' / ${product.unit}',
                                      style: TextStyle(
                                          fontSize: compact ? 10 : 12,
                                          color: AppColors.textMuted)),
                                  if (oldPrice != null)
                                    TextSpan(
                                        text:
                                            '  ${money(oldPrice, currency: product.currency)}',
                                        style: TextStyle(
                                            fontSize: compact ? 11 : 13,
                                            color: AppColors.textMuted,
                                            decoration:
                                                TextDecoration.lineThrough)),
                                ])))),
                        SizedBox(
                            width: compact ? 28 : 36,
                            height: compact ? 28 : 36,
                            child: IconButton(
                                tooltip: 'إضافة',
                                onPressed: open,
                                padding: EdgeInsets.zero,
                                style: IconButton.styleFrom(
                                    backgroundColor: AppColors.deerBlood700,
                                    foregroundColor: Colors.white),
                                icon: const Icon(Icons.add, size: 20))),
                      ]),
                    ])),
          ])),
    );
  }
}

/// Adds the product to the wishlist, or removes it, without opening it.
class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.product, required this.compact});
  final Product product;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final favorite = context
        .select<AppProvider, bool>((app) => app.wishlist.contains(product.id));
    final size = compact ? 32.0 : 38.0;
    return SizedBox(
        width: size,
        height: size,
        child: IconButton(
            tooltip: favorite ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
            padding: EdgeInsets.zero,
            style:
                IconButton.styleFrom(backgroundColor: const Color(0xE6FFFFFF)),
            onPressed: () async {
              final app = context.read<AppProvider>();
              try {
                await app.toggleWishlist(product.id);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(app.authenticated
                        ? 'تعذّر تحديث المفضلة.'
                        : 'سجّل دخولك لحفظ المفضلة.'),
                  ));
                }
              }
            },
            icon: Icon(favorite ? Icons.favorite : Icons.favorite_border,
                size: compact ? 17 : 20,
                color: favorite
                    ? AppColors.deerBlood500
                    : AppColors.textPrimary)));
  }
}

class StoreProductGrid extends StatelessWidget {
  final List<Product> products;
  const StoreProductGrid({super.key, required this.products});
  @override
  Widget build(BuildContext context) => CustomScrollView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        slivers: [
          StoreProductSliver(products: products),
        ],
      );
}

class StoreProductSliver extends StatelessWidget {
  const StoreProductSliver({super.key, required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: AppText('لا توجد منتجات مطابقة للبحث')),
        ),
      );
    }
    return SliverLayoutBuilder(
        builder: (context, constraints) => SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  // Cards ~220 px wide: 2 columns on phones, 3 on foldables, 4–6 on tablets.
                  crossAxisCount:
                      (constraints.crossAxisExtent / 232).ceil().clamp(2, 6),
                  mainAxisExtent:
                      270 * MediaQuery.textScalerOf(context).scale(1),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12),
              itemCount: products.length,
              itemBuilder: (_, i) =>
                  StoreProductCard(product: products[i], compact: true),
            ));
  }
}

void openCatalogPromotion(BuildContext context, CatalogPromotion promotion) {
  final app = context.read<AppProvider>();
  for (final product in app.products) {
    if (product.id == promotion.productId) {
      Navigator.push(
          context,
          MaterialPageRoute<void>(
              builder: (_) => ProductDetailsScreen(product: product)));
      return;
    }
  }
  for (final category in app.catalogCategories) {
    if (category.id == promotion.categoryId) {
      app.openCategory(category.id);
      return;
    }
    for (final subcategory in category.subCategories) {
      if (subcategory.id == promotion.categoryId) {
        app.openCategory(category.id, subCategoryId: subcategory.id);
        return;
      }
    }
  }
  app.setTab(1);
}

class HomeHero extends StatelessWidget {
  const HomeHero({super.key});

  @override
  Widget build(BuildContext context) {
    final banners = context
        .watch<AppProvider>()
        .promotions
        .where((promotion) =>
            !promotion.isHomeFeature && promotion.image?.isNotEmpty == true)
        .toList();
    if (banners.isEmpty) return const SizedBox.shrink();
    return _PromotionSlider(
      key: ValueKey(banners.map((banner) => banner.image).join('\n')),
      banners: banners,
    );
  }
}

class _PromotionSlider extends StatefulWidget {
  const _PromotionSlider({super.key, required this.banners});
  final List<CatalogPromotion> banners;

  @override
  State<_PromotionSlider> createState() => _PromotionSliderState();
}

/// Banners advance by themselves in an endless loop; a swipe restarts the wait.
class _PromotionSliderState extends State<_PromotionSlider> {
  // Each banner takes this share of the width so its neighbours peek in.
  static const _fraction = 0.92;
  static const _interval = Duration(seconds: 4);
  late final bool _loops = widget.banners.length > 1;
  // Starting far from page 0 lets the customer swipe back past the first banner.
  late int page = _loops ? widget.banners.length * 1000 : 0;
  late final controller =
      PageController(viewportFraction: _fraction, initialPage: page);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _scheduleNext();
  }

  void _scheduleNext() {
    _timer?.cancel();
    if (_loops) _timer = Timer(_interval, () => _goTo(page + 1));
  }

  void _goTo(int target) => controller.animateToPage(target,
      duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification) _timer?.cancel();
    if (notification is ScrollEndNotification) _scheduleNext();
    return false;
  }

  @override
  void dispose() {
    _timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.banners.length;
    final index = page % count;
    return Column(children: [
      AspectRatio(
          aspectRatio: 2 / _fraction,
          child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: PageView.builder(
                  controller: controller,
                  clipBehavior: Clip.none,
                  itemCount: _loops ? null : count,
                  onPageChanged: (i) => setState(() => page = i),
                  itemBuilder: (_, i) {
                    final banner = widget.banners[i % count];
                    return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Semantics(
                            button: true,
                            label: banner.title,
                            child: GestureDetector(
                                onTap: () =>
                                    openCatalogPromotion(context, banner),
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: CatalogImage(banner.image!,
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        height: double.infinity)))));
                  }))),
      if (_loops) ...[
        const SizedBox(height: 10),
        Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
                count,
                (i) => GestureDetector(
                    onTap: () => _goTo(page + i - index),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.5),
                        child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: i == index ? 20 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                                color: i == index
                                    ? AppColors.deerBlood500
                                    : const Color(0xFFD9D4D4),
                                borderRadius: BorderRadius.circular(3))))))),
      ],
    ]);
  }
}

/// Two-column grid of the store categories (image with title overlay).
class CategoryGrid extends StatelessWidget {
  final void Function(CategoryItem category) onTap;
  final List<CategoryItem> items;
  const CategoryGrid({super.key, required this.onTap, required this.items});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (context, constraints) => GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              // Two columns on every phone; 3 on tablets in portrait, 4 in landscape.
              crossAxisCount: (constraints.maxWidth / 260).floor().clamp(2, 5),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.3),
          itemBuilder: (_, i) {
            final cat = items[i];
            return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onTap(cat),
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(fit: StackFit.expand, children: [
                      CatalogImage(cat.image ?? '',
                          fit: BoxFit.cover,
                          alignment:
                              categoryImageAlignment(cat.slug ?? cat.id)),
                      Container(color: const Color(0x99570C11)),
                      Center(
                          child: Text(cat.name,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFF2C94C)))),
                    ])));
          }));
}

/// Cards for the sub-categories of [category], using the category image.
class SubCategoryGrid extends StatelessWidget {
  final CategoryItem category;
  final void Function(SubCategory sub) onTap;
  const SubCategoryGrid(
      {super.key, required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) => CategoryGrid(
          items: [
            for (final s in category.subCategories)
              CategoryItem(
                  id: s.id,
                  name: s.name,
                  icon: '',
                  image: s.image ?? category.image)
          ],
          onTap: (c) =>
              onTap(category.subCategories.firstWhere((s) => s.id == c.id)));
}
