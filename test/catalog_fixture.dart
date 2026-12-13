import 'package:alwady_app/data/catalog_api.dart';
import 'package:alwady_app/providers/app_provider.dart';
import 'package:alwady_app/models/product.dart';

const _imgLive = 'assets/images/onboarding_1.png';
const _imgSlaughtered = 'assets/images/steak.jpg';
const _imgHashi = 'assets/images/steak.jpg';
const _imgMeat = 'assets/images/steak.jpg';
const _imgCalf = 'assets/images/onboarding_2.jpg';
const _imgPoultry = 'assets/images/product_2.jpg';
const _imgMince = 'assets/images/onboarding_2.jpg';
const _imgBoxes = 'assets/images/product_2.jpg';
const _imgGrills = 'assets/images/steak.jpg';

/// Categories in the same order as the store's home grid.
const kStoreCategories = [
  CategoryItem(id: 'live', name: 'الذبائح الحية', icon: '🐑', image: _imgLive),
  CategoryItem(
      id: 'slaughtered',
      name: 'الذبائح المذبوحة',
      icon: '🥩',
      image: _imgSlaughtered,
      subCategories: [
        SubCategory(id: 'naemi', name: 'نعيمي بلدي'),
        SubCategory(id: 'najdi', name: 'نجدي بلدي'),
        SubCategory(id: 'hari', name: 'حري بلدي'),
        SubCategory(id: 'teis', name: 'تيس بلدي عارضي'),
        SubCategory(id: 'sawakni', name: 'سواكني هرفي مربى'),
        SubCategory(id: 'extras', name: 'ملحقات الذبائح'),
      ]),
  CategoryItem(id: 'hashi', name: 'حاشي', icon: '🐪', image: _imgHashi),
  CategoryItem(id: 'per_kg', name: 'لحوم بالكيلو', icon: '🥩', image: _imgMeat),
  CategoryItem(id: 'calf', name: 'عجل', icon: '🐄', image: _imgCalf),
  CategoryItem(id: 'poultry', name: 'دواجن', icon: '🍗', image: _imgPoultry),
  CategoryItem(id: 'mince', name: 'مفروم', icon: '🥩', image: _imgMince),
  CategoryItem(id: 'boxes', name: 'بوكسات', icon: '📦', image: _imgBoxes),
  CategoryItem(
      id: 'grills', name: 'مشاوي ولحوم مجهزة', icon: '🔥', image: _imgGrills),
  CategoryItem(
      id: 'donations', name: 'سلة التبرعات', icon: '🤝', image: _imgMince),
];

Product _p(int id, String title, String category, double price,
    {String? unit,
    String? sub,
    double weight = 1,
    List<SizeOption> sizes = const []}) {
  final image = kStoreCategories.firstWhere((c) => c.id == category).image!;
  return Product(
    id: id.toString(),
    title: title,
    subtitle: '',
    category: category,
    subCategory: sub,
    sizeOptions: sizes,
    price: price,
    unit: unit ?? _defaultUnit[category]!,
    baseWeight: weight,
    mainImage: image,
    rating: 4.8,
    reviewsCount: 0,
    description: '',
  );
}

const _defaultUnit = {
  'live': 'ذبيحة',
  'slaughtered': 'ذبيحة',
  'hashi': 'ذبيحة',
  'per_kg': 'كيلو',
  'calf': 'ذبيحة',
  'poultry': 'حبة',
  'mince': 'كيلو',
  'boxes': 'بوكس',
  'grills': 'كيلو',
  'donations': 'بوكس',
};

final List<Product> kStoreProducts = [
  _p(1507, 'النعيمي', 'live', 1450, sizes: _liveNaemiSizes),
  _p(1508, 'الحري', 'live', 1450),
  _p(1509, 'النجدي', 'live', 1550),
  _p(1510, 'السواكني الهرفي', 'live', 1250),
  _p(1511, 'التيس', 'live', 1250),
  _p(552, 'نعيمي', 'slaughtered', 1600,
      sub: 'naemi', sizes: _slaughteredNaemiSizes),
  _p(553, 'نص نعيمي', 'slaughtered', 800, sub: 'naemi'),
  _p(1267, 'ربع نعيمي', 'slaughtered', 400, sub: 'naemi'),
  _p(555, 'نجدي', 'slaughtered', 1700, sub: 'najdi'),
  _p(556, 'نص نجدي', 'slaughtered', 850, sub: 'najdi'),
  _p(1268, 'ربع نجدي', 'slaughtered', 462.5, sub: 'najdi'),
  _p(558, 'حري', 'slaughtered', 1600, sub: 'hari'),
  _p(559, 'نص حري', 'slaughtered', 800, sub: 'hari'),
  _p(1269, 'ربع حري', 'slaughtered', 400, sub: 'hari'),
  _p(561, 'تيس بلدي عارضي', 'slaughtered', 1400, sub: 'teis'),
  _p(562, 'نص تيس بلدي عارضي', 'slaughtered', 700, sub: 'teis'),
  _p(1425, 'ربع تيس بلدي عارضي', 'slaughtered', 350, sub: 'teis'),
  _p(610, 'سواكني هرفي مرابى', 'slaughtered', 1320, sub: 'sawakni'),
  _p(611, 'نص سواكني هرفي مرابى', 'slaughtered', 660, sub: 'sawakni'),
  _p(1427, 'ربع سواكني', 'slaughtered', 330, sub: 'sawakni'),
  _p(575, 'كبدة غنم 1حبه', 'slaughtered', 85, unit: 'حبة', sub: 'extras'),
  _p(1204, 'كرشه غنم', 'slaughtered', 35, unit: 'حبة', sub: 'extras'),
  _p(1205, 'مغاضيف (نص كيلو)', 'slaughtered', 50,
      unit: '500 جرام', sub: 'extras'),
  _p(1434, 'كوارع غنم 5حبة', 'slaughtered', 25, unit: 'حبة', sub: 'extras'),
  _p(578, 'كوارع غنم 10حبه', 'slaughtered', 50, unit: 'حبة', sub: 'extras'),
  _p(563, 'حاشي بلدي لباني كامل', 'hashi', 5600),
  _p(564, 'نص حاشي بلدي لباني', 'hashi', 2800),
  _p(565, 'ربع حاشي بلدي لباني', 'hashi', 1400),
  _p(655, 'كبدة حاشي بلدي لباني 500جرام', 'hashi', 35,
      unit: '500 جرام', weight: .5),
  _p(1496, 'نعيمي بلدي كيلو', 'per_kg', 95),
  _p(1497, 'نص كيلو نعيمي بلدي', 'per_kg', 48, unit: '500 جرام', weight: .5),
  _p(567, 'عجل بلدي لباني كامل', 'calf', 4750),
  _p(568, 'نص عجل بلدي لباني', 'calf', 2375),
  _p(569, 'ربع عجل بلدي لباني', 'calf', 1200),
  _p(576, 'كبدة عجل 500جرام', 'calf', 25, unit: '500 جرام', weight: .5),
  _p(579, 'كوارع عجل 1حبه', 'calf', 80, unit: 'حبة'),
  _p(348, 'دجاج كامل 800', 'poultry', 21, weight: .8),
  _p(1196, 'دجاج كامل 900', 'poultry', 22.5, weight: .9),
  _p(1197, 'دجاج كامل 1000', 'poultry', 23),
  _p(1198, 'دجاج كامل 1100', 'poultry', 23.5, weight: 1.1),
  _p(469, 'دجاج متبل 800جرام', 'poultry', 22.5, weight: .8),
  _p(369, 'صدور دجاج ( فيليه )', 'poultry', 23.5),
  _p(490, 'مفروم دجاج طازج', 'poultry', 23.5),
  _p(1251, 'نص كيلو مفروم غنم', 'mince', 47.5, unit: '500 جرام', weight: .5),
  _p(571, 'مفروم غنم 1كيلو', 'mince', 95),
  _p(1202, 'بوكس كبسه حاشي', 'boxes', 220, weight: 2),
  _p(1203, 'بوكس كبسه غنم', 'boxes', 250),
  _p(414, 'خروف مجهز للشواء', 'grills', 1850, unit: 'ذبيحة'),
  _p(444, 'نص خروف مجهز للشواء', 'grills', 925, unit: '6 كيلو', weight: 6),
  _p(446, 'مجهز للشواء بالكيلو 1كجم', 'grills', 170),
  _p(372, 'بوكس العطاء', 'donations', 350),
  _p(1181, 'بوكس الخير', 'donations', 400),
];

const _liveNaemiSizes = [
  SizeOption('النعيمي الهرفي', 1450),
  SizeOption('النعيمي الهرفي الوسط', 1600),
  SizeOption('النعيمي الهرفي الفاخر', 1700),
  SizeOption('النعيمي الجذع الوسط (يجزئ للعقيقة)', 1850),
  SizeOption('النعيمي الجذع الطيب / الجبر (يجزئ للعقيقة)', 2000),
  SizeOption('النعيمي الجبر ناهي (يجزئ للعقيقة)', 0, available: false),
];

const _slaughteredNaemiSizes = [
  SizeOption('نعيمي- هرفي', 1600),
  SizeOption('نعيمي هرفي وسط', 1750),
  SizeOption('نعيمي هرفي فاخر', 1850),
  SizeOption('نعيمي جذع وسط (يجزئ العقيقة)', 2000),
  SizeOption('نعيمي جذع طيب / جبر (يجزئ العقيقة)', 2150),
  SizeOption('نعيمي جبر ناهي', 0, available: false),
];

final Catalog fixtureCatalog = (
  categories: kStoreCategories,
  products: kStoreProducts,
  promotions: [],
);

AppProvider fixtureAppProvider() => AppProvider(initialCatalog: fixtureCatalog);
