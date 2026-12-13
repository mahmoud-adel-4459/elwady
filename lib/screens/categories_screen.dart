import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../core/utils/arabic_numbers.dart';
import '../models/product.dart';
import '../providers/app_provider.dart';
import '../widgets/store_widgets.dart';
import '../core/utils/responsive.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final listing = app.categoryListing || app.searchQuery.trim().isNotEmpty;
    final pills = [for (final c in app.categories) (c.id, c.name)];
    final filtered = listing ? app.filteredProducts : const <Product>[];
    final hasCatalog = app.catalogCategories.isNotEmpty;
    return Scaffold(
        body: ContentWidth(
            maxWidth: 1100,
            child: SafeArea(
                bottom: false,
                child: Column(children: [
                  const StoreHeader(),
                  Expanded(
                      child: CustomScrollView(
                          key: ValueKey((
                            app.categoryListing,
                            app.currentCategory,
                            app.currentSubCategory,
                          )),
                          controller: scrollController,
                          slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                          sliver: SliverList.list(children: [
                            const StoreSearch(compact: true),
                            if (!hasCatalog)
                              const CatalogStatus()
                            else if (app.categoryListing) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 34,
                                child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: pills.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(width: 8),
                                    itemBuilder: (_, i) => ChoiceChip(
                                        showCheckmark: false,
                                        label: Text(pills[i].$2),
                                        selected:
                                            app.currentCategory == pills[i].$1,
                                        selectedColor: AppColors.deerBlood700,
                                        backgroundColor: Colors.white,
                                        labelStyle: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: app.currentCategory ==
                                                    pills[i].$1
                                                ? Colors.white
                                                : AppColors.textSecondary),
                                        shape: const StadiumBorder(),
                                        side: const BorderSide(
                                            color: Color(0xFFE2DCDC)),
                                        onSelected: (_) =>
                                            app.setCategory(pills[i].$1))),
                              ),
                            ],
                            if (hasCatalog) ...[
                              if (listing && app.showingSubCategories) ...[
                                const SizedBox(height: 16),
                                SubCategoryGrid(
                                    category: app.categories.firstWhere(
                                        (c) => c.id == app.currentCategory),
                                    onTap: (s) => app.setSubCategory(s.id)),
                              ] else if (listing) ...[
                                const SizedBox(height: 16),
                                Text(
                                    '${ArabicNumbers.convert(filtered.length)} منتجات متاحة',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted)),
                                const SizedBox(height: 10),
                              ] else ...[
                                const SizedBox(height: 18),
                                CategoryGrid(
                                    items: app.catalogCategories,
                                    onTap: (c) => app.openCategory(c.id)),
                              ],
                            ],
                          ]),
                        ),
                        if (hasCatalog &&
                            listing &&
                            (filtered.isNotEmpty ||
                                (!app.catalogLoading && !app.catalogFailed)) &&
                            !app.showingSubCategories)
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: StoreProductSliver(products: filtered),
                          ),
                        if (hasCatalog &&
                            (app.catalogLoading || app.catalogFailed))
                          const SliverToBoxAdapter(child: CatalogStatus()),
                        const SliverToBoxAdapter(child: SizedBox(height: 110)),
                      ])),
                ]))));
  }
}
