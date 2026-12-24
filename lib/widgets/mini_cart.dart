import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/colors.dart';
import '../core/utils/arabic_numbers.dart';
import '../providers/app_provider.dart';
import 'app_content_widgets.dart';
import 'design_widgets.dart';
import 'store_widgets.dart' show CatalogImage;

/// Shown after adding a product: the cart so far, with a way to complete the
/// order. Returns true when the customer chose to complete it.
Future<bool> showMiniCart(BuildContext context) async =>
    await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: Colors.white,
        builder: (_) => const _MiniCart()) ??
    false;

class _MiniCart extends StatelessWidget {
  const _MiniCart();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    return SafeArea(
        child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.8),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                      child: ListView(shrinkWrap: true, children: [
                    const Row(children: [
                      Icon(Icons.check_circle, color: Color(0xFF1E9E4A)),
                      SizedBox(width: 8),
                      Expanded(
                          child: AppText('تمت إضافة المنتج إلى السلة',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800))),
                    ]),
                    for (final item in app.cartItems)
                      Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Row(children: [
                            ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CatalogImage(item.product.mainImage,
                                    width: 52, height: 52, fit: BoxFit.cover)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(item.product.title,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800)),
                                  Text(
                                      '${item.weightLabel} × ${ArabicNumbers.convert(item.quantity)}',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted)),
                                ])),
                            const SizedBox(width: 8),
                            Text(
                                money(item.totalPrice,
                                    currency: item.product.currency),
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.deerBlood500)),
                          ])),
                    const Divider(height: 24),
                    Row(children: [
                      const Expanded(
                          child: AppText('المجموع الفرعي',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700))),
                      Text(money(app.cartSubtotal, currency: app.cartCurrency),
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                    ]),
                  ])),
                  const SizedBox(height: 14),
                  PrimaryButton(
                      label: 'إتمام الطلب',
                      height: 50,
                      onPressed: () => Navigator.pop(context, true)),
                  const SizedBox(height: 10),
                  PrimaryButton(
                      label: 'متابعة التسوق',
                      height: 46,
                      outlined: true,
                      onPressed: () => Navigator.pop(context, false)),
                ]))));
  }
}
