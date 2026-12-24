import '../widgets/app_content_widgets.dart';
import '../widgets/store_widgets.dart' show CatalogImage;
import 'package:flutter/services.dart';
import '../widgets/design_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../core/utils/arabic_numbers.dart';
import '../data/account_api.dart';
import '../models/product.dart';
import '../models/cart_item.dart';
import '../models/customization_options.dart';
import '../widgets/mini_cart.dart';
import '../widgets/product_option_cards.dart';
import '../widgets/product_summary_card.dart';
import '../providers/app_provider.dart';
import '../core/utils/responsive.dart';
import 'flow_screens.dart' show confirmDialog;

const List<CuttingOption> kCuttingOptions = [
  CuttingOption(id: 'cubes', name: 'مكعبات خضار وطبخ (قطع صغيرة)', icon: '🍲'),
  CuttingOption(id: 'mandi', name: 'مندي وكبسة (قطع كبيرة بالعظم)', icon: '🍖'),
  CuttingOption(id: 'steaks', name: 'شرائح ستيك رفيعة للتحمير', icon: '🥩'),
  CuttingOption(id: 'minced', name: 'مفروم ناعم (وجهين)', icon: '🔪'),
  CuttingOption(id: 'whole', name: 'كامل بدون تقطيع (مجهز ومعلق)', icon: '🐑'),
];

const List<PackagingOption> kPackagingOptions = [
  PackagingOption(
    id: 'vacuum',
    name: 'أطباق فوم مفرغة من الهواء (Vacuum)',
    desc: 'تحافظ على نضارة وطراوة اللحم حتى 7 أيام في الثلاجة',
  ),
  PackagingOption(
    id: 'bags',
    name: 'أكياس حفظ وتجميد خاصة',
    desc: 'أكياس صحية سميكة مناسبة للتفريز المباشر',
  ),
];

const List<CarcassOption> kHeadOptions = [
  CarcassOption(id: 'charred', name: 'رأس مشلوط ومجهز'),
  CarcassOption(id: 'skinned', name: 'رأس مسلوخ'),
  CarcassOption(id: 'none', name: 'بدون رأس'),
];

const List<CarcassOption> kOffalOptions = [
  CarcassOption(id: 'cleaned', name: 'كراعين وأحشاء منظفة بالكامل'),
  CarcassOption(id: 'none', name: 'بدون أحشاء وكراعين'),
];

/// Labels for the backend portion codes (used when a cutting method is restricted).
const Map<String, String> kPortionLabels = {
  'whole': 'ذبيحة كاملة',
  'half': 'نصف ذبيحة',
  'quarter': 'ربع ذبيحة',
};

class ProductDetailsScreen extends StatefulWidget {
  final Product product;

  /// Cart line being edited and its index; null when adding a new item.
  final CartItem? editing;
  final int? editingIndex;
  const ProductDetailsScreen(
      {super.key, required this.product, this.editing, this.editingIndex});
  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  int selectedWeight = 1;
  int sizeIndex = 0;
  final Set<String> without = {};
  bool get siteStyle => widget.product.sizeOptions.isNotEmpty;
  int quantity = 1;
  int thumb = 0;
  CuttingOption? cut;
  List<CuttingOption> get cuttingOptions => widget.product.fromCatalogApi
      ? widget.product.cuttingOptions
      : kCuttingOptions;
  List<PackagingOption> get packagingOptions => widget.product.fromCatalogApi
      ? widget.product.packagingOptions
      : kPackagingOptions;
  PackagingOption? packaging;
  CarcassOption head = kHeadOptions.first;
  CarcassOption offal = kOffalOptions.first;
  final notes = TextEditingController();
  final _cuttingSectionKey = GlobalKey();
  final _packagingSectionKey = GlobalKey();
  bool _showRequiredErrors = false;
  late final List<WeightPreset> weights;
  @override
  void initState() {
    super.initState();
    weights = widget.product.isCarcass
        ? const [
            WeightPreset(
                label: 'ربع ذبيحة', short: 'ربع ذبيحة', multiplier: .25),
            WeightPreset(
                label: 'نصف ذبيحة', short: 'نصف ذبيحة', multiplier: .5),
            WeightPreset(label: 'ذبيحة كاملة', short: 'كاملة', multiplier: 1),
          ]
        : const [
            WeightPreset(label: '500 جم', short: '500 جم', multiplier: .5),
            WeightPreset(label: '1 كجم', short: '1 كجم', multiplier: 1),
            WeightPreset(label: '2 كجم', short: '2 كجم', multiplier: 2),
            WeightPreset(label: '3 كجم', short: '3 كجم', multiplier: 3),
            WeightPreset(label: '5 كجم', short: '5 كجم', multiplier: 5),
          ];
    selectedWeight = widget.product.isCarcass ? 2 : 1;
    final options = widget.product.sizeOptions;
    final defaultSize =
        options.indexWhere((size) => size.isDefault && size.available);
    final firstAvailable = options.indexWhere((size) => size.available);
    if (defaultSize >= 0) {
      sizeIndex = defaultSize;
    } else if (firstAvailable >= 0) {
      sizeIndex = firstAvailable;
    }
    final editing = widget.editing;
    if (editing != null) {
      final size = options.indexWhere(
          (option) => option.id != null && option.id == editing.weightId);
      if (size >= 0) sizeIndex = size;
      final preset =
          weights.indexWhere((weight) => weight.label == editing.weightLabel);
      if (preset >= 0) selectedWeight = preset;
      cut = cuttingOptions
          .where((option) => editing.cuttingId != null
              ? option.id == editing.cuttingId
              : option.name == editing.cut)
          .firstOrNull;
      packaging = packagingOptions
          .where((option) => option.name == editing.packaging)
          .firstOrNull;
      without.addAll(editing.preferences);
      notes.text = editing.notes;
      if (editing.quantity >= 1) quantity = editing.quantity.round();
    }
  }

  SizeOption? get variant =>
      siteStyle ? widget.product.sizeOptions[sizeIndex] : null;

  bool get cuttingRequired =>
      cuttingOptions.any((option) => option.allowsPortion(variant?.portion));

  bool get _missingCut => cuttingRequired && cut == null;
  bool get _missingPackaging =>
      packagingOptions.isNotEmpty && packaging == null;

  /// Distinct size names in catalog order (each may have several portions).
  List<String> get sizeLabels =>
      {for (final option in widget.product.sizeOptions) option.name}.toList();

  /// Indices of the variants that share the selected size name.
  List<int> portionIndices(String label) => [
        for (var i = 0; i < widget.product.sizeOptions.length; i++)
          if (widget.product.sizeOptions[i].name == label) i,
      ];

  /// The variant shown for a size: same portion as now if offered, else the first available one.
  int representativeIndex(String label) {
    final indices = portionIndices(label);
    final options = widget.product.sizeOptions;
    return indices.firstWhere(
        (i) => options[i].portion == variant?.portion && options[i].available,
        orElse: () => indices.firstWhere((i) => options[i].available,
            orElse: () => indices.first));
  }

  void selectVariant(int index) {
    sizeIndex = index;
    // Drop a cutting method that the new portion does not allow (mirrors backend validation).
    if (cut != null && !cut!.allowsPortion(variant?.portion)) cut = null;
  }

  /// Size row for the size card: price/weight of the variant that would be selected.
  SizeOption _sizeSummary(String label) {
    final options = widget.product.sizeOptions;
    final option = options[representativeIndex(label)];
    return SizeOption(label, option.price,
        id: option.id,
        // Only carcass sizes carry a real kilogram weight; per-piece/box products store a count.
        weightKg: option.portion != null ? option.weightKg : null,
        priceWithTax: option.priceWithTax,
        priceBefore: option.priceBefore,
        loyaltyPoints: option.loyaltyPoints,
        available: portionIndices(label).any((i) => options[i].available));
  }

  String _allowedPortionsText(CuttingOption option) =>
      (option.allowedPortions ?? const [])
          .map((portion) =>
              ArabicNumbers.toEnglish(kPortionLabels[portion] ?? portion))
          .join('، ');

  List<String> get preferenceOptions => widget.product.fromCatalogApi
      ? widget.product.preparationPreferences
      : WithoutOptionsCard.parts;

  void togglePreference(String preference, bool on) {
    if (!on) {
      without.remove(preference);
      return;
    }
    if (widget.product.fromCatalogApi &&
        !widget.product.allowsMultiplePreferences) {
      without.clear();
    }
    without.add(preference);
  }

  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  double get total => siteStyle
      ? (widget.product.sizeOptions[sizeIndex].price + (cut?.extraPrice ?? 0)) *
          quantity
      : (widget.product.price * weights[selectedWeight].multiplier)
              .roundToDouble() *
          quantity;
  Future<void> add() async {
    if (_missingCut || _missingPackaging) {
      setState(() => _showRequiredErrors = true);
      FocusScope.of(context).unfocus();
      final missingSection =
          (_missingCut ? _cuttingSectionKey : _packagingSectionKey)
              .currentContext;
      if (missingSection != null) {
        await Scrollable.ensureVisible(
          missingSection,
          alignment: 0.05,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
      return;
    }

    final weight = weights[selectedWeight];
    final app = context.read<AppProvider>();
    if (app.accountApi != null && !app.authenticated) {
      final ok = await confirmDialog(context,
          title: 'سجّل دخولك أولًا',
          message: 'لإتمام طلبك سجّل الدخول أو أنشئ حسابًا جديدًا برقم جوالك.',
          confirmLabel: 'تسجيل الدخول',
          icon: Icons.person_outline);
      if (!ok || !mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      app.setFlow(AppFlow.login);
      return;
    }
    if (app.accountApi != null && app.addresses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أضف عنوان توصيل أولًا.')));
      return;
    }
    final weightId =
        siteStyle ? widget.product.sizeOptions[sizeIndex].id : null;
    final editingIndex = widget.editingIndex;
    try {
      final item = CartItem(
          product: widget.product,
          weightId: weightId,
          cuttingId: cut?.id,
          weightLabel: siteStyle
              ? widget.product.sizeOptions[sizeIndex].name
              : weight.label,
          weightMultiplier: siteStyle ? 1 : weight.multiplier,
          quantity: quantity,
          cut: cut?.name ?? '',
          packaging: packaging?.name ?? '',
          headOption: widget.product.isCarcass && !siteStyle ? head.name : null,
          offalOption: widget.product.fromCatalogApi
              ? null
              : siteStyle
                  ? (without.isEmpty ? null : without.join("، "))
                  : widget.product.isCarcass
                      ? offal.name
                      : null,
          preferences: widget.product.fromCatalogApi
              ? [
                  for (final p in preferenceOptions)
                    if (without.contains(p)) p,
                ]
              : const [],
          notes: notes.text.trim(),
          totalPrice: total);
      if (editingIndex != null) {
        await app.updateCartItem(editingIndex, item,
            weightId: weightId, cuttingId: cut?.id);
      } else {
        await app.submitCartItem(item, weightId: weightId, cuttingId: cut?.id);
      }
    } catch (error) {
      final stockReason = error is AccountApiException &&
              const {'INSUFFICIENT_STOCK', 'PRODUCT_UNAVAILABLE'}
                  .contains(error.code)
          ? error.message
          : null;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: AppText(stockReason ??
                (editingIndex != null
                    ? 'تعذّر حفظ التعديلات. حاول مرة أخرى.'
                    : 'تعذّر إضافة المنتج إلى السلة. راجع التوفر والعنوان.'))));
      }
      return;
    }
    if (!mounted) return;
    if (editingIndex == null) {
      final completeOrder = await showMiniCart(context);
      if (!mounted) return;
      if (completeOrder) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        app.setTab(2);
        return;
      }
    }
    Navigator.pop(context);
  }

  Widget section(String title, {Key? key, String? subtitle, String? error}) =>
      Padding(
          key: key,
          padding: const EdgeInsets.only(top: 22, bottom: 12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AppText(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            if (error != null)
              Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        size: 16, color: AppColors.error),
                    const SizedBox(width: 5),
                    Expanded(
                      child: AppText(
                        error,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else if (subtitle != null)
              AppText(subtitle,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted)),
          ]));
  Widget optionGrid(List<CarcassOption> options, CarcassOption selected,
          void Function(CarcassOption) onSelect) =>
      Row(
          children: options
              .map((o) => Expanded(
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: OutlinedButton(
                        onPressed: () => setState(() => onSelect(o)),
                        style: OutlinedButton.styleFrom(
                            backgroundColor: selected.id == o.id
                                ? AppColors.deerBlood50
                                : Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 10),
                            side: BorderSide(
                                color: selected.id == o.id
                                    ? AppColors.deerBlood500
                                    : const Color(0xFFE2DCDC)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12))),
                        child: Text(o.name,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: selected.id == o.id
                                    ? AppColors.deerBlood500
                                    : AppColors.textPrimary)),
                      ))))
              .toList());
  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final product = widget.product;
    final selectedSize = variant;
    final weightMultiplier = !siteStyle && !product.fromCatalogApi
        ? weights[selectedWeight].multiplier
        : 1.0;
    final basePriceWithTax = product.priceWithTax;
    final priceWithTax = selectedSize == null && basePriceWithTax != null
        ? basePriceWithTax * weightMultiplier
        : selectedSize?.priceWithTax;
    final price =
        priceWithTax ?? selectedSize?.price ?? product.price * weightMultiplier;
    final priceAfterOffer =
        selectedSize?.price ?? product.price * weightMultiplier;
    final priceBeforeOffer = selectedSize == null
        ? (product.priceBefore == null
            ? null
            : product.priceBefore! * weightMultiplier)
        : selectedSize.priceBefore;
    final discountPercent =
        discountPercentOf(priceAfterOffer, priceBeforeOffer);
    final earnedPoints = selectedSize == null
        ? product.minLoyaltyPoints
        : selectedSize.loyaltyPoints;
    final weightKg = selectedSize?.weightKg ??
        (!product.fromCatalogApi && !product.isCarcass
            ? product.baseWeight * weights[selectedWeight].multiplier
            : null);
    final app = context.watch<AppProvider>();
    final favorite = app.wishlist.contains(product.id);
    final gallery = [
      product.mainImage,
      if (!product.fromCatalogApi) ...[
        'assets/images/steak.jpg',
        'assets/images/onboarding_1.png',
      ],
    ];
    // Side by side from iPad mini portrait up, and on phones held sideways.
    final wide =
        MediaQuery.sizeOf(context).width >= 700 || context.isShortLandscape;
    final header = SizedBox(
        height: 56,
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(
              tooltip: 'رجوع',
              onPressed: () => Navigator.pop(context),
              style:
                  IconButton.styleFrom(backgroundColor: AppColors.surfaceMuted),
              icon: const Icon(Icons.arrow_back, size: 22)),
          const Expanded(
              child: AppText('تفاصيل المنتج',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          IconButton(
              tooltip: 'مشاركة',
              onPressed: () async {
                await Clipboard.setData(ClipboardData(
                    text:
                        '${ArabicNumbers.toEnglish(product.title)} من الوادي للذبائح — ${money(price, currency: product.currency, englishDigits: true)} / ${ArabicNumbers.toEnglish(product.unit)}'));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: AppText('تم نسخ بيانات المنتج بنجاح')));
                }
              },
              style:
                  IconButton.styleFrom(backgroundColor: AppColors.surfaceMuted),
              icon: const Icon(Icons.share_outlined, size: 19)),
          IconButton(
              tooltip: 'المفضلة',
              onPressed: () async {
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
              style:
                  IconButton.styleFrom(backgroundColor: AppColors.surfaceMuted),
              icon: Icon(favorite ? Icons.favorite : Icons.favorite_border,
                  size: 20,
                  color: favorite
                      ? AppColors.deerBlood500
                      : AppColors.textPrimary)),
        ]));
    final galleryView = ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: AspectRatio(
            aspectRatio: 1.25,
            child: Stack(fit: StackFit.expand, children: [
              CatalogImage(gallery[thumb], fit: BoxFit.cover),
              if (product.badge != null)
                Positioned(
                    top: 14,
                    right: 14,
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                            color: AppColors.deerBlood500,
                            borderRadius: BorderRadius.circular(20)),
                        child: Text(ArabicNumbers.toEnglish(product.badge!),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w800)))),
              Positioned(
                  bottom: 12,
                  right: 12,
                  child: Row(
                      children: List.generate(
                          gallery.length,
                          (i) => Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: InkWell(
                                  onTap: () => setState(() => thumb = i),
                                  child: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                              color: thumb == i
                                                  ? AppColors.deerBlood500
                                                  : Colors.white,
                                              width: 2.5)),
                                      clipBehavior: Clip.antiAlias,
                                      child: CatalogImage(gallery[i],
                                          fit: BoxFit.cover))))))),
            ])));
    final details = <Widget>[
      ProductSummaryCard(
        title: ArabicNumbers.toEnglish(product.title),
        price: price,
        currency: product.currency,
        includesTax: priceWithTax != null,
        priceBefore: priceBeforeDiscount(
            shown: price, after: priceAfterOffer, before: priceBeforeOffer),
        discountLabel: discountPercent != null
            ? 'خصم $discountPercent%'
            : (product.hasOffer ? product.offerName : null),
        pointsPrice: selectedSize == null
            ? product.pointsPrice
            : selectedSize.pointsPrice,
        weightKg: weightKg,
        weightMaxKg: selectedSize?.weightMaxKg,
        earnedPoints: earnedPoints == null ? null : earnedPoints * quantity,
      ),
      if (product.subtitle.isNotEmpty || product.reviewsCount > 0)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(
            spacing: 12,
            children: [
              if (product.subtitle.isNotEmpty)
                Text(ArabicNumbers.toEnglish(product.subtitle),
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF706764))),
              if (product.reviewsCount > 0)
                Text('⭐ ${product.rating} (${product.reviewsCount} تقييم)',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      const SizedBox(height: 14),
      const DesignPanel(
          color: AppColors.deerBlood50,
          radius: 12,
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Icon(Icons.verified_user_outlined,
                size: 18, color: AppColors.deerBlood500),
            SizedBox(width: 10),
            Expanded(
                child: AppText(
                    'ذبح طازج يومياً تحت إشراف أطباء بيطريين معتمدين',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.deerBlood700))),
          ])),
      if (siteStyle) ...[
        const SizedBox(height: 22),
        SizeOptionsCard(
            options: [
              for (final label in sizeLabels) _sizeSummary(label),
            ],
            currency: product.currency,
            selected: sizeLabels.indexOf(variant!.name),
            onSelect: (i) => setState(
                () => selectVariant(representativeIndex(sizeLabels[i])))),
        if (portionIndices(variant!.name).length > 1 ||
            variant!.portion != null) ...[
          section('اختر الحصة', subtitle: 'السعر والوزن حسب الحصة المختارة'),
          PortionOptions(
              options: [
                for (final i in portionIndices(variant!.name))
                  product.sizeOptions[i],
              ],
              selected: variant!,
              currency: product.currency,
              onSelect: (option) => setState(
                  () => selectVariant(product.sizeOptions.indexOf(option)))),
        ],
      ] else if (product.fromCatalogApi) ...[
        section('لا تتوفر خيارات وزن لهذا المنتج حاليًا'),
      ] else ...[
        section('اختر الوزن والكمية',
            subtitle: 'اختر حجم القطعية أو وزن الذبيحة المطلوب'),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: weights.length > 3 ? 3 : weights.length,
              mainAxisExtent: 82 * MediaQuery.textScalerOf(context).scale(1),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10),
          itemCount: weights.length,
          itemBuilder: (_, i) => InkWell(
              onTap: () => setState(() => selectedWeight = i),
              child: Container(
                decoration: BoxDecoration(
                    color: selectedWeight == i
                        ? AppColors.deerBlood50
                        : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: selectedWeight == i
                            ? AppColors.deerBlood500
                            : const Color(0xFFE2DCDC),
                        width: selectedWeight == i ? 2 : 1)),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(weights[i].short,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                          money(product.price * weights[i].multiplier,
                              currency: product.currency, englishDigits: true),
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textMuted))
                    ]),
              )),
        ),
      ],
      if (cuttingOptions.isNotEmpty)
        section('طريقة التقطيع والتجهيز',
            key: _cuttingSectionKey,
            subtitle: cuttingRequired ? 'اختيار إلزامي' : null,
            error: _showRequiredErrors && _missingCut
                ? 'الرجاء اختيار التقطيع'
                : null),
      for (final c in cuttingOptions)
        if (c.allowsPortion(variant?.portion))
          ChoiceTile(
              title: ArabicNumbers.toEnglish(c.name),
              subtitle: c.extraPrice > 0
                  ? '+${money(c.extraPrice, currency: product.currency, englishDigits: true)}'
                  : null,
              leading: Text(c.icon, style: const TextStyle(fontSize: 18)),
              selected: cut?.id == c.id,
              onTap: () => setState(() => cut = c))
        else
          Opacity(
              opacity: .45,
              child: ChoiceTile(
                  title: ArabicNumbers.toEnglish(c.name),
                  subtitle:
                      'غير متاح لـ ${ArabicNumbers.toEnglish(variant?.portionLabel ?? 'هذه الحصة')}',
                  leading: const Icon(Icons.block, size: 18),
                  selected: false,
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: AppText(
                          '${ArabicNumbers.toEnglish(c.name)} متاح فقط لـ: ${_allowedPortionsText(c)}'))))),
      if (!product.fromCatalogApi && product.isCarcass && !siteStyle) ...[
        section('تجهيز الرأس'),
        optionGrid(kHeadOptions, head, (v) => head = v),
        section('الكراعين والأحشاء'),
        optionGrid(kOffalOptions, offal, (v) => offal = v),
      ],
      if (packagingOptions.isNotEmpty)
        section('طريقة التغليف والحفظ',
            key: _packagingSectionKey,
            subtitle: 'اختيار إلزامي',
            error: _showRequiredErrors && _missingPackaging
                ? 'الرجاء اختيار التغليف'
                : null),
      for (final p in packagingOptions)
        ChoiceTile(
            title: ArabicNumbers.toEnglish(p.name),
            subtitle: p.desc.isEmpty ? null : ArabicNumbers.toEnglish(p.desc),
            selected: packaging?.id == p.id,
            onTap: () => setState(() => packaging = p)),
      if ((siteStyle && !product.fromCatalogApi) ||
          (product.fromCatalogApi && preferenceOptions.isNotEmpty)) ...[
        const SizedBox(height: 22),
        WithoutOptionsCard(
            parts: preferenceOptions,
            singleChoice:
                product.fromCatalogApi && !product.allowsMultiplePreferences,
            selected: without,
            onChanged: (p, on) => setState(() => togglePreference(p, on))),
        const SizedBox(height: 14),
        NotesCard(controller: notes),
      ] else ...[
        section('ملاحظات خاصة للقصاب',
            subtitle: 'أي طلبات إضافية بخصوص التشفية أو فصل العظام'),
        TextField(
            controller: notes,
            maxLines: 3,
            style: const TextStyle(fontSize: 14),
            decoration: designInput(
                'مثال: يرجى تقطيع الضلوع منفصلة وتنعيم اللحم المفروم وجهين إضافيين...')),
      ],
      if (ProductDataCard.hasData(product)) ...[
        section('بيانات المنتج'),
        ProductDataCard(product: product),
      ],
    ];
    final quantityRow = Row(children: [
      IconButton(
          tooltip: 'إنقاص',
          visualDensity: VisualDensity.compact,
          onPressed: quantity > 1 ? () => setState(() => quantity--) : null,
          style: IconButton.styleFrom(
              side: const BorderSide(color: AppColors.border)),
          icon: const Icon(Icons.remove, size: 16)),
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(quantity.toString(),
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
      IconButton(
          tooltip: 'زيادة',
          visualDensity: VisualDensity.compact,
          onPressed: () => setState(() => quantity++),
          style: IconButton.styleFrom(
              backgroundColor: AppColors.deerBlood500,
              foregroundColor: Colors.white),
          icon: const Icon(Icons.add, size: 16)),
      const SizedBox(width: 12),
      Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('الإجمالي ($quantity ${quantity == 1 ? 'قطعة' : 'قطع'})',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
                money(total, currency: product.currency, englishDigits: true),
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.deerBlood500))),
      ])),
    ]);
    final addButton = SizedBox(
        width: double.infinity,
        child: PrimaryButton(
            label: widget.editingIndex != null ? 'حفظ التعديلات' : 'أضف للسلة',
            onPressed: (product.fromCatalogApi && !siteStyle) ||
                    app.cartBusy ||
                    variant?.available == false
                ? null
                : add));
    return Scaffold(
      body: SafeArea(
          bottom: false,
          child: wide
              // Tablets, iPads and phones held sideways: gallery beside options.
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: Column(children: [
                    header,
                    const SizedBox(height: 10),
                    Expanded(
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Expanded(
                              flex: 45,
                              child: SingleChildScrollView(
                                  padding: const EdgeInsets.only(bottom: 24),
                                  child: galleryView)),
                          const SizedBox(width: 24),
                          Expanded(
                              flex: 55,
                              child: SingleChildScrollView(
                                  padding: const EdgeInsets.only(bottom: 24),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: details))),
                        ])),
                  ]))
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
                  child: ContentWidth(
                      maxWidth: 560,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            header,
                            const SizedBox(height: 10),
                            galleryView,
                            const SizedBox(height: 18),
                            ...details,
                          ])))),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: keyboardInset),
        child: SafeArea(
            top: false,
            child: Container(
              padding:
                  EdgeInsets.fromLTRB(20, 12, 20, keyboardInset > 0 ? 12 : 24),
              decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                  boxShadow: [
                    BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 20,
                        offset: Offset(0, -4))
                  ]),
              child: wide
                  ? Align(
                      alignment: AlignmentDirectional.centerEnd,
                      heightFactor: 1,
                      child: FractionallySizedBox(
                          widthFactor: .55,
                          // Column gives the row unbounded height, so the bar keeps its own height.
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Row(children: [
                              Expanded(child: quantityRow),
                              const SizedBox(width: 16),
                              Expanded(child: addButton),
                            ])
                          ])))
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      quantityRow,
                      const SizedBox(height: 10),
                      addButton,
                    ]),
            )),
      ),
    );
  }
}

/// Description, origin, barcode and specifications from the catalog.
class ProductDataCard extends StatelessWidget {
  const ProductDataCard({super.key, required this.product});

  final Product product;

  static bool hasData(Product product) =>
      product.description.trim().isNotEmpty ||
      product.origin != null ||
      product.barcode != null ||
      product.specifications.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final rows = [
      if (product.origin case final origin?) (label: 'المنشأ', value: origin),
      if (product.barcode case final barcode?)
        (label: 'الباركود', value: barcode),
      ...product.specifications,
    ];
    Widget row(({String label, String value}) item) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                flex: 2,
                child: AppText(item.label,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted))),
            const SizedBox(width: 12),
            Expanded(
                flex: 3,
                child: AppText(item.value,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700))),
          ]),
        );
    return DesignPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (product.description.trim().isNotEmpty) ...[
          AppText(product.description.trim(),
              style: const TextStyle(fontSize: 14, height: 1.6)),
          if (rows.isNotEmpty) const Divider(height: 22),
        ],
        for (final item in rows) row(item),
      ]),
    );
  }
}
