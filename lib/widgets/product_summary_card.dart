import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart' show NumberFormat;

class ProductSummaryCard extends StatelessWidget {
  const ProductSummaryCard({
    super.key,
    required this.title,
    required this.price,
    required this.currency,
    required this.includesTax,
    this.priceBefore,
    this.discountLabel,
    this.pointsPrice,
    this.weightKg,
    this.weightMaxKg,
    this.earnedPoints,
  });

  final String title;
  final double price;
  final String currency;
  final bool includesTax;

  /// Price before the offer, shown struck through.
  final double? priceBefore;

  /// "خصم 15%" or the offer name.
  final String? discountLabel;
  final int? pointsPrice;
  final double? weightKg;
  final double? weightMaxKg;
  final int? earnedPoints;

  static const _ink = Color(0xFF191919);
  static const _muted = Color(0xFF6B7280);
  static const _burgundy = Color(0xFF702342);
  static const _pink = Color(0xFFFCEEF5);
  static const _outline = Color(0xFFE5E5E5);
  static const _walletIcon = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <g fill="none" stroke="#702342" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
    <rect x="3.5" y="8" width="17" height="12.5" rx="2"/>
    <path d="M5.5 8l3-4.5a2 2 0 0 1 2.7-.6l2 1.1m.7 4 2.2-4a1.5 1.5 0 0 1 2.7 0l1.4 4M20.5 14h-4"/>
  </g>
</svg>
''';
  static const _weightIcon = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <g fill="none" stroke="#702342" stroke-width="1.8" stroke-linejoin="round">
    <path d="M7.7 8.6h8.6c.8 0 1.3.5 1.5 1.2l3.1 8.7c.3 1-.4 2-1.5 2H4.6c-1.1 0-1.8-1-1.5-2l3.1-8.7c.2-.7.7-1.2 1.5-1.2Z"/>
    <circle cx="12" cy="6" r="2.6"/>
  </g>
</svg>
''';
  static const _valueStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: _ink,
    height: 1.25,
  );
  static const _captionStyle = TextStyle(
    fontSize: 12,
    color: _muted,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  @override
  Widget build(BuildContext context) {
    final priceLabel = NumberFormat('#,##0.##', 'en').format(price);
    final weight = weightKg;
    final maximum = weightMaxKg;
    final weightFormat = NumberFormat('0.###', 'en');
    final weightLabel = weight == null
        ? null
        : maximum != null && maximum > weight
            ? '${weightFormat.format(weight)}-${weightFormat.format(maximum)}كيلو'
            : '${weightFormat.format(weight)} كيلو';
    final earn = earnedPoints;
    final points = pointsPrice;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A827349),
              blurRadius: 12,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: _valueStyle.copyWith(fontSize: 21),
                    ),
                  ),
                  if (discountLabel case final label?)
                    Container(
                      margin:
                          const EdgeInsetsDirectional.only(start: 8, top: 3),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _burgundy,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _priceTile(
                        icon: SvgPicture.string(_walletIcon,
                            width: 16, height: 16),
                        caption: includesTax ? 'السعر شامل الضريبة' : 'السعر',
                        value: Wrap(
                          spacing: 5,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              priceLabel,
                              textDirection: TextDirection.ltr,
                              style: _valueStyle.copyWith(color: _burgundy),
                            ),
                            if (currency == 'SAR')
                              SvgPicture.asset(
                                'assets/images/saudi_riyal.svg',
                                width: 14,
                                height: 15,
                                semanticsLabel: 'ريال سعودي',
                                colorFilter: const ColorFilter.mode(
                                  _burgundy,
                                  BlendMode.srcIn,
                                ),
                              )
                            else
                              Text(currency, style: _captionStyle),
                            if (priceBefore case final before?)
                              Text(
                                NumberFormat('#,##0.##', 'en').format(before),
                                textDirection: TextDirection.ltr,
                                style: _captionStyle.copyWith(
                                  fontSize: 13,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: _priceTile(
                        icon: const Icon(
                          Icons.star_border_rounded,
                          size: 16,
                          color: _ink,
                        ),
                        caption: 'سعر المنتج بالنقاط',
                        value: Text(
                          points == null
                              ? 'غير متاح'
                              : '${NumberFormat.decimalPattern('en').format(points)} نقطة',
                          style: _valueStyle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (weightLabel != null && weight! > 0) ...[
                const SizedBox(height: 12),
                _detailTile(
                  icon: SvgPicture.string(_weightIcon, width: 23, height: 23),
                  title: weightLabel,
                  caption: const Text('الكمية', style: _captionStyle),
                ),
              ],
              const SizedBox(height: 12),
              _detailTile(
                icon: const Icon(
                  Icons.star_border_rounded,
                  size: 25,
                  color: _burgundy,
                ),
                title: 'نقاط الولاء',
                caption: earn == null
                    ? const Text('غير متاحة', style: _captionStyle)
                    : Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: 'اكسب '),
                            TextSpan(
                              text: NumberFormat('#,##0.00', 'en').format(earn),
                              style: _valueStyle.copyWith(color: _burgundy),
                            ),
                            const TextSpan(text: ' نقطة ولاء مع هذا الطلب'),
                          ],
                        ),
                        style: _captionStyle,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _priceTile({
    required Widget icon,
    required String caption,
    required Widget value,
  }) =>
      _tile(
        minHeight: 69,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(children: [
              icon,
              const SizedBox(width: 5),
              Flexible(child: value),
            ]),
            const SizedBox(height: 7),
            Text(caption, style: _captionStyle),
          ],
        ),
      );

  Widget _detailTile({
    required Widget icon,
    required String title,
    required Widget caption,
  }) =>
      _tile(
        minHeight: 63,
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: _pink,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SizedBox(
                width: 36,
                height: 36,
                child: Center(child: icon),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: _valueStyle),
                  const SizedBox(height: 2),
                  caption,
                ],
              ),
            ),
          ],
        ),
      );

  Widget _tile({required double minHeight, required Widget child}) => Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _outline),
          borderRadius: BorderRadius.circular(14),
        ),
        child: child,
      );
}
