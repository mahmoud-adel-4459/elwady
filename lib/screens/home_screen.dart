import '../widgets/app_content_widgets.dart';
import '../core/utils/arabic_numbers.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../widgets/store_widgets.dart';
import '../models/product.dart';
import '../providers/app_provider.dart';
import '../core/utils/responsive.dart';

// Reference: the mobile layout used by App.jsx and HomeSections.jsx.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.scrollController});

  final ScrollController? scrollController;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final featuredPromotions =
        app.promotions.where((promotion) => promotion.isHomeFeature);
    final listing = app.currentCategory != 'all' || app.searchQuery.isNotEmpty;
    final filtered = listing ? app.filteredProducts : const <Product>[];
    final productsByCategory = <String, List<Product>>{};
    if (!listing) {
      for (final product in app.products) {
        final section =
            productsByCategory.putIfAbsent(product.category, () => []);
        if (section.length < 6) section.add(product);
      }
    }
    final popular = app.products
        .where((product) =>
            const {'most_requested', 'best_seller'}.contains(product.badgeCode))
        .take(4)
        .toList();
    final offers =
        app.products.where((product) => product.hasOffer).take(4).toList();
    return Scaffold(
        body: ContentWidth(
            maxWidth: 1100,
            child: SafeArea(
                bottom: false,
                child: Column(children: [
                  const StoreHeader(),
                  Expanded(
                      child: RefreshIndicator(
                          onRefresh: app.loadCatalog,
                          child: CustomScrollView(
                            controller: widget.scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              SliverPadding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 6, 16, 0),
                                sliver: SliverList.list(children: [
                                  const StoreSearch(),
                                  if (app.products.isEmpty)
                                    const CatalogStatus()
                                  else if (listing) ...[
                                    Row(children: [
                                      IconButton(
                                          tooltip: 'رجوع',
                                          onPressed: () {
                                            if (app.currentSubCategory !=
                                                null) {
                                              app.setSubCategory(null);
                                              return;
                                            }
                                            app.setCategory('all');
                                            app.setSearch('');
                                          },
                                          icon:
                                              const Icon(Icons.arrow_forward)),
                                      Expanded(
                                          child: Text(
                                              app.searchQuery.isNotEmpty
                                                  ? 'نتائج البحث'
                                                  : app.selectedCategory.name,
                                              style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight:
                                                      FontWeight.w800))),
                                    ]),
                                    const SizedBox(height: 16),
                                    if (app.showingSubCategories)
                                      SubCategoryGrid(
                                          category: app.selectedCategory,
                                          onTap: (s) =>
                                              app.setSubCategory(s.id))
                                    else ...[
                                      Text(
                                          '${ArabicNumbers.convert(filtered.length)} منتجات متاحة',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textMuted)),
                                      const SizedBox(height: 10),
                                    ],
                                  ] else ...[
                                    const SizedBox(height: 22),
                                    const HomeHero(),
                                    const SizedBox(height: 18),
                                    Row(children: [
                                      _feature(
                                          'جودة مضمونة', 'feature-quality.png'),
                                      const SizedBox(width: 10),
                                      _feature('ذبح يومي', 'feature-daily.png'),
                                      const SizedBox(width: 10),
                                      _feature(
                                          'توصيل سريع', 'feature-delivery.png'),
                                    ]),
                                    _section('الأقسام', () => app.setTab(1)),
                                    CategoryGrid(
                                        items: app.catalogCategories,
                                        onTap: (c) => app.openCategory(c.id)),
                                    _section(
                                        popular.isEmpty
                                            ? 'المنتجات'
                                            : 'الأكثر طلباً',
                                        () => app.setTab(1)),
                                    _products(
                                        context,
                                        popular.isEmpty
                                            ? app.products.take(4).toList()
                                            : popular),
                                    for (final featuredPromotion
                                        in featuredPromotions) ...[
                                      const SizedBox(height: 22),
                                      _promo(
                                          context,
                                          featuredPromotion.title,
                                          featuredPromotion.image,
                                          () => openCatalogPromotion(
                                              context, featuredPromotion)),
                                    ],
                                    if (offers.isNotEmpty) ...[
                                      _section(
                                          'عروض مميزة', () => app.setTab(1)),
                                      _products(context, offers),
                                    ],
                                    for (final category
                                        in app.catalogCategories)
                                      if (productsByCategory
                                          .containsKey(category.id)) ...[
                                        _section(
                                            category.name,
                                            () =>
                                                app.openCategory(category.id)),
                                        _products(context,
                                            productsByCategory[category.id]!),
                                      ],
                                  ],
                                ]),
                              ),
                              if (app.products.isNotEmpty &&
                                  listing &&
                                  (filtered.isNotEmpty ||
                                      (!app.catalogLoading &&
                                          !app.catalogFailed)) &&
                                  !app.showingSubCategories)
                                SliverPadding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  sliver:
                                      StoreProductSliver(products: filtered),
                                ),
                              if (app.products.isNotEmpty &&
                                  (app.catalogLoading || app.catalogFailed))
                                const SliverToBoxAdapter(
                                    child: CatalogStatus()),
                              const SliverToBoxAdapter(
                                  child: SizedBox(height: 110)),
                            ],
                          ))),
                ]))));
  }

  Widget _feature(String label, String image) => Expanded(
          child: Container(
        height: 88,
        decoration: BoxDecoration(
            color: const Color(0xFFEFEDED),
            borderRadius: BorderRadius.circular(16)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Image.asset('assets/images/$image',
              width: 40, height: 40, fit: BoxFit.contain),
          const SizedBox(height: 8),
          AppText(label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary)),
        ]),
      ));
  Widget _section(String title, VoidCallback onAll) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          AppText(title,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          InkWell(
              onTap: onAll,
              child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: AppText('الكل',
                      style: TextStyle(
                          fontSize: 13, color: AppColors.textMuted)))),
        ]),
      );
  Widget _products(BuildContext context, List<Product> products) =>
      _ProductCarousel(products: products);
  Widget _promo(BuildContext context, String title, String? image,
          VoidCallback onOrder) =>
      Container(
        height: (MediaQuery.sizeOf(context).width * .46).clamp(170.0, 200.0),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFF111110), Color(0xFF191817)]),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFF302B25))),
        child: LayoutBuilder(
            builder: (context, constraints) => Row(children: [
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                        const AppText('عروض الوادي',
                            style: TextStyle(
                                fontSize: 13, color: Color(0xFFDCA878))),
                        const SizedBox(height: 8),
                        Expanded(
                            child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: AppText(title,
                                        style: const TextStyle(
                                            fontSize: 24,
                                            height: 1.15,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFFF9EBDF)))))),
                        const SizedBox(height: 10),
                        SizedBox(
                            height: 34,
                            child: FilledButton(
                                onPressed: onOrder,
                                style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.deerBlood500,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 24, vertical: 5),
                                    minimumSize: Size.zero,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(14))),
                                child: const AppText('اطلب الآن',
                                    style: TextStyle(fontSize: 15)))),
                      ])),
                  const SizedBox(width: 16),
                  ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: CatalogImage(image ?? '',
                          width: (constraints.maxWidth - 24) * .43,
                          height: double.infinity,
                          fit: BoxFit.cover)),
                ])),
      );
}

class _CarouselControls extends StatelessWidget {
  final ScrollController controller;
  final double step;
  const _CarouselControls({required this.controller, required this.step});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: controller,
      builder: (context, _) =>
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            for (final direction in [-1, 1]) ...[
              SizedBox(
                  width: 34,
                  height: 34,
                  child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: const CircleBorder(),
                          side: const BorderSide(color: Color(0xFFEEE8E8))),
                      onPressed: (!controller.hasClients ||
                                  !controller.position.hasContentDimensions
                              ? direction > 0
                              : (direction < 0
                                  ? controller.offset > 2
                                  : controller.offset <
                                      controller.position.maxScrollExtent - 2))
                          ? () => controller.animateTo(
                              (controller.offset + step * direction).clamp(
                                  0.0, controller.position.maxScrollExtent),
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOut)
                          : null,
                      child: Directionality(
                          textDirection: TextDirection.ltr,
                          child:
                              Icon(direction < 0 ? Icons.chevron_right : Icons.chevron_left, size: 18)))),
              if (direction < 0) const SizedBox(width: 8),
            ]
          ]));
}

class _ProductCarousel extends StatefulWidget {
  final List<Product> products;
  const _ProductCarousel({required this.products});
  @override
  State<_ProductCarousel> createState() => _ProductCarouselState();
}

class _ProductCarouselState extends State<_ProductCarousel> {
  final controller = ScrollController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
            height: 340 * MediaQuery.textScalerOf(context).scale(1),
            child: ListView.separated(
                controller: controller,
                scrollDirection: Axis.horizontal,
                itemCount: widget.products.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => SizedBox(
                    width: 224,
                    child: StoreProductCard(product: widget.products[i])))),
        const SizedBox(height: 10),
        _CarouselControls(controller: controller, step: 236),
      ]);
}
