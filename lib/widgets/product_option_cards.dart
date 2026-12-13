import 'app_content_widgets.dart';
import 'package:flutter/material.dart';
import '../core/constants/colors.dart';
import '../core/utils/arabic_numbers.dart';
import '../models/product.dart';
import 'design_widgets.dart';

/// "الحجم" card: two-column radio list with the price of each size.
class SizeOptionsCard extends StatelessWidget {
  final List<SizeOption> options;
  final int selected;
  final ValueChanged<int> onSelect;
  final String currency;
  const SizeOptionsCard(
      {super.key,
      required this.options,
      required this.selected,
      required this.onSelect,
      required this.currency});

  @override
  Widget build(BuildContext context) => DesignPanel(
      color: const Color(0xFFFAF7F5),
      radius: 14,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const AppText('الحجم',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.deerBlood700)),
        const SizedBox(height: 12),
        for (final i in List.generate(options.length, (i) => i))
          _row(i, options[i]),
      ]));

  Widget _row(int i, SizeOption o) {
    final on = selected == i;
    final muted = !o.available;
    return InkWell(
        onTap: o.available ? () => onSelect(i) : null,
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                          color: on
                              ? AppColors.deerBlood500
                              : const Color(0xFFE2DCDC),
                          width: on ? 6 : 1.5))),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(ArabicNumbers.toEnglish(o.name),
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            decoration:
                                muted ? TextDecoration.lineThrough : null,
                            color: muted
                                ? AppColors.textMuted
                                : AppColors.textPrimary)),
                    if (o.weightKg != null && o.weightKg! > 0)
                      Text(formatKg(o.weightKg!),
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textMuted)),
                    if ((o.loyaltyPoints ?? 0) > 0)
                      Text(loyaltyPointsLabel(o.loyaltyPoints!),
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.deerBlood500)),
                  ])),
              const SizedBox(width: 8),
              if (muted)
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: const Color(0xFFFDEEEE),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFF2B8B8))),
                    child: const AppText('غير متاح بمدينتك',
                        style:
                            TextStyle(fontSize: 10, color: Color(0xFFE05555))))
              else
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(
                      '+${money(o.priceWithTax ?? o.price, currency: currency, englishDigits: true)}',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deerBlood700)),
                  if (_oldPrice(o) case final old?)
                    Text(money(old, currency: currency, englishDigits: true),
                        style: _oldPriceStyle),
                ]),
            ])));
  }
}

/// Pre-discount price of [o] on the same basis as its shown price, or null.
double? _oldPrice(SizeOption o) => priceBeforeDiscount(
    shown: o.priceWithTax ?? o.price, after: o.price, before: o.priceBefore);

const _oldPriceStyle = TextStyle(
    fontSize: 11,
    color: AppColors.textMuted,
    decoration: TextDecoration.lineThrough);

/// "11 كجم" / "6.5 كجم".
String formatKg(double kg) =>
    '${kg % 1 == 0 ? kg.toStringAsFixed(0) : kg.toStringAsFixed(kg * 10 % 1 == 0 ? 1 : 2)} كجم';

/// "اكسب 700 نقطة".
String loyaltyPointsLabel(int points) => 'اكسب $points نقطة';

/// Portion chips (whole / half / quarter) for the selected size, each with its own price and weight.
class PortionOptions extends StatelessWidget {
  final List<SizeOption> options;
  final SizeOption selected;
  final String currency;
  final ValueChanged<SizeOption> onSelect;
  const PortionOptions(
      {super.key,
      required this.options,
      required this.selected,
      required this.currency,
      required this.onSelect});

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (final o in options)
          ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 96),
              child: InkWell(
                  onTap: o.available ? () => onSelect(o) : null,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                          color: identical(o, selected)
                              ? AppColors.deerBlood50
                              : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: identical(o, selected)
                                  ? AppColors.deerBlood500
                                  : const Color(0xFFE2DCDC),
                              width: identical(o, selected) ? 2 : 1)),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(ArabicNumbers.toEnglish(o.portionLabel ?? o.name),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: o.available
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted)),
                        const SizedBox(height: 4),
                        Text(
                            o.available
                                ? money(o.priceWithTax ?? o.price,
                                    currency: currency, englishDigits: true)
                                : 'غير متوفر',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.deerBlood700)),
                        if (o.available)
                          if (_oldPrice(o) case final old?)
                            Text(
                                money(old,
                                    currency: currency, englishDigits: true),
                                style: _oldPriceStyle),
                        if (o.weightKg != null && o.weightKg! > 0)
                          Text(formatKg(o.weightKg!),
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.textMuted)),
                        if ((o.loyaltyPoints ?? 0) > 0)
                          Text(loyaltyPointsLabel(o.loyaltyPoints!),
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.deerBlood500)),
                      ])))),
      ]);
}

/// "بدونها ولا أرغب بها" card: checkbox list of parts to leave out.
class WithoutOptionsCard extends StatelessWidget {
  /// Fallback list for demo (non-API) products only; API products pass their own options.
  static const parts = ['بدون كوارع', 'بدون رأس', 'بدون لية', 'بدون كرشة'];
  final List<String> options;
  final bool singleChoice;
  final Set<String> selected;
  final void Function(String part, bool on) onChanged;
  const WithoutOptionsCard(
      {super.key,
      List<String>? parts,
      this.singleChoice = false,
      required this.selected,
      required this.onChanged})
      : options = parts ?? WithoutOptionsCard.parts;

  @override
  Widget build(BuildContext context) => DesignPanel(
      color: const Color(0xFFFAF7F5),
      radius: 14,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const AppText('بدونها ولا أرغب بها',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.deerBlood700)),
        if (singleChoice)
          const AppText('يمكن اختيار خيار واحد فقط',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        const SizedBox(height: 8),
        for (final p in options)
          InkWell(
              onTap: () => onChanged(p, !selected.contains(p)),
              child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                            color: selected.contains(p)
                                ? AppColors.deerBlood500
                                : Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: selected.contains(p)
                                    ? AppColors.deerBlood500
                                    : const Color(0xFFE2DCDC))),
                        child: selected.contains(p)
                            ? const Icon(Icons.check,
                                size: 16, color: Colors.white)
                            : null),
                    const SizedBox(width: 12),
                    Text(ArabicNumbers.toEnglish(p),
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                  ]))),
      ]));
}

/// "ملاحظات" card with a free-text box.
class NotesCard extends StatelessWidget {
  final TextEditingController controller;
  const NotesCard({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => DesignPanel(
      color: const Color(0xFFFAF7F5),
      radius: 14,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const AppText('ملاحظات',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.deerBlood700)),
        const SizedBox(height: 12),
        TextField(
            controller: controller,
            maxLines: 4,
            style: const TextStyle(fontSize: 14),
            decoration: designInput('اكتب الملاحظات المطلوبة')),
      ]));
}
