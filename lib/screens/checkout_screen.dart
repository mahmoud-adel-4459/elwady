import '../widgets/app_content_widgets.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../core/constants/loyalty_config.dart';
import '../core/utils/arabic_numbers.dart';
import '../data/account_api.dart';
import '../models/order_summary.dart';
import '../providers/app_provider.dart';
import '../providers/loyalty_provider.dart';
import '../widgets/design_widgets.dart';
import 'payment/payment_result_screen.dart';
import 'thank_you_screen.dart';
import '../core/utils/responsive.dart';

enum CheckoutIssue { deliverySlot, deliveryMethod }

class CheckoutScreen extends StatefulWidget {
  final OrderSummary order;
  final String? notes;
  const CheckoutScreen({super.key, required this.order, this.notes});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String method = 'cash';

  /// Methods enabled on the server; null while loading (server mode only).
  List<({String value, String label})>? serverMethods;
  bool methodsFailed = false;
  bool usePoints = false;
  bool payWithPoints = false;
  bool submitting = false;
  bool attempted = false;
  ({int points, double discount})? loyaltyQuote;
  bool quoteFailed = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppProvider>();
    if (app.accountApi != null) loadPaymentMethods();
    if (app.authenticated) {
      loadQuote();
      app.refreshLoyalty().then((_) {
        if (mounted) setState(() {});
      }, onError: (_) {});
    }
  }

  Future<void> loadQuote() async {
    try {
      final quote =
          await context.read<AppProvider>().quoteLoyalty(widget.order.total);
      if (mounted) {
        setState(() {
          loyaltyQuote = quote;
          quoteFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => quoteFailed = true);
    }
  }

  Future<void> loadPaymentMethods() async {
    try {
      final methods = await context.read<AppProvider>().fetchPaymentMethods();
      if (!mounted) return;
      setState(() {
        serverMethods = methods;
        if (methods.isNotEmpty &&
            !methods.any((entry) => entry.value == method)) {
          method = methods.first.value;
        }
      });
    } catch (_) {
      // Fall back to cash on delivery, which the store has always accepted;
      // the server still rejects it if it is disabled.
      if (mounted) {
        setState(() {
          serverMethods = const [(value: 'cash', label: cashLabel)];
          methodsFailed = true;
          method = 'cash';
        });
      }
    }
  }

  late final String checkoutKey = List.generate(16,
          (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'))
      .join();
  static const cashLabel = 'الدفع نقداً أو شبكة عند الاستلام';

  Future<void> confirm(AppProvider app, LoyaltyProvider loyalty,
      OrderSummary order, int points) async {
    if (submitting) return;
    final scheduledAt = order.scheduledAt;
    if (scheduledAt == null || !scheduledAt.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: AppText('اختر موعد توصيل قادم.')));
      Navigator.pop(context, CheckoutIssue.deliverySlot);
      return;
    }
    OrderSummary confirmed = order;
    final paymentMethod = payWithPoints ? 'wallet' : method;
    if (app.accountApi == null) {
      app.confirmOrder(order, paymentMethod: method);
      loyalty.redeem(points, app.orders.first.number);
    } else {
      setState(() {
        submitting = true;
        attempted = true;
      });
      try {
        confirmed = await app.checkoutCash(order,
            scheduledAt: scheduledAt,
            idempotencyKey: checkoutKey,
            paymentMethod: paymentMethod,
            notes: widget.notes);
      } catch (error) {
        if (mounted) {
          if (error is AccountApiException) {
            if (const {
              'PAYMENT_METHOD_UNAVAILABLE',
              'ONLINE_PAYMENT_BELOW_MINIMUM'
            }.contains(error.code)) {
              // Rejected before an order exists: let the customer pick
              // another method.
              setState(() => attempted = false);
              loadPaymentMethods();
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(error.message ??
                      'طريقة الدفع غير متاحة لهذا الطلب، اختر طريقة أخرى.')));
              return;
            }
            final pointsMessage = switch (error.code) {
              'POINTS_PAYMENT_DISABLED' ||
              'LOYALTY_DISABLED' =>
                'الدفع بالنقاط غير متاح حاليًا.',
              'INSUFFICIENT_POINTS' => 'رصيدك من النقاط لا يكفي لدفع الطلب.',
              _ => null,
            };
            if (pointsMessage != null) {
              // A rejected request is not cached under the idempotency key,
              // so the customer may pick another payment method.
              setState(() {
                payWithPoints = false;
                attempted = false;
              });
              app.refreshLoyalty().catchError((_) {});
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: AppText(pointsMessage)));
              return;
            }
            final issue = switch (error.code) {
              'DELIVERY_SLOT_UNAVAILABLE' => CheckoutIssue.deliverySlot,
              'DELIVERY_METHOD_REQUIRED' ||
              'DELIVERY_METHOD_UNAVAILABLE' ||
              'DELIVERY_METHOD_PRICE_CHANGED' =>
                CheckoutIssue.deliveryMethod,
              _ => null,
            };
            if (issue != null) {
              Navigator.pop(context, issue);
              return;
            }
          }
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content:
                  AppText('تعذّر تأكيد الطلب. راجع السلة وحاول مرة أخرى.')));
        }
        return;
      } finally {
        if (mounted) setState(() => submitting = false);
      }
    }
    if (!mounted) return;
    final orderId = app.completedOrderId;
    if (app.accountApi != null &&
        paymentMethod == 'online' &&
        orderId != null) {
      // The order exists and the cart is cleared; payment happens next.
      Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
              builder: (_) => PaymentResultScreen(
                  orderId: orderId, summary: confirmed, startPayment: true)));
      return;
    }
    Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
            builder: (_) => ThankYouScreen(order: confirmed)));
  }

  Widget row(String label, String value, [IconData? icon]) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: AppColors.deerBlood500),
          const SizedBox(width: 8)
        ],
        Expanded(
            child: AppText(label,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF554D4A)))),
        const SizedBox(width: 8),
        Flexible(
            child: Text(value,
                textAlign: TextAlign.left,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700))),
      ]));
  @override
  Widget build(BuildContext context) {
    final loyalty = context.watch<LoyaltyProvider>();
    final app = context.read<AppProvider>();
    final server = app.accountApi != null;
    final maxPoints = server
        ? loyaltyQuote?.points ?? 0
        : loyalty.maxRedeemable(widget.order.subtotal);
    final points = usePoints ? maxPoints : 0;
    final base = widget.order;
    final quotedDiscount =
        server && usePoints ? loyaltyQuote?.discount ?? 0.0 : 0.0;
    final balance = server ? app.serverLoyaltyBalance : loyalty.balance;
    final minimum =
        server ? app.serverMinimumPoints : LoyaltyConfig.minRedeemPoints;
    final pointsNeeded = server ? app.pointsNeededFor(base.total) : null;
    final canPayWithPoints = pointsNeeded != null && balance >= pointsNeeded;
    final walletPayment = payWithPoints && canPayWithPoints;
    final selectedMethod = walletPayment ? 'wallet' : method;
    final order = OrderSummary(
        subtotal: base.subtotal,
        deliveryFee: base.deliveryFee,
        date: base.date,
        slot: base.slot,
        scheduledAt: base.scheduledAt,
        deliveryMethod: base.deliveryMethod,
        address: base.address,
        pointsRedeemed: walletPayment ? pointsNeeded : points,
        serverTotal: walletPayment
            ? 0
            : server
                ? base.total - quotedDiscount
                : base.serverTotal,
        serverPointsDiscount: walletPayment
            ? base.total
            : server
                ? quotedDiscount
                : null,
        currency: base.currency);
    final paymentMethods = [
      if (!server)
        ('cash', cashLabel)
      else
        for (final entry in serverMethods ?? const [])
          (entry.value, entry.value == 'cash' ? cashLabel : entry.label),
      if (pointsNeeded != null)
        (
          'wallet',
          'الدفع بالنقاط (${ArabicNumbers.convert(pointsNeeded)} نقطة)'
        ),
    ];
    return Scaffold(
      body: ContentWidth(
          maxWidth: 720,
          child: SafeArea(
              bottom: false,
              child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ScreenHeading(
                            title: 'إتمام وتأكيد الطلب',
                            fontSize: 24,
                            onBack: () => Navigator.pop(context)),
                        const SizedBox(height: 14),
                        if (quoteFailed)
                          TextButton(
                              onPressed: attempted ? null : loadQuote,
                              child: const AppText(
                                  'تعذّر حساب خصم النقاط، أعد المحاولة')),
                        DesignPanel(
                            padding: EdgeInsets.zero,
                            child: Column(children: [
                              row(
                                  'التوصيل إلى',
                                  'المنزل · ${order.address.address.split('،').first}',
                                  Icons.location_on_outlined),
                              const Divider(height: 1),
                              row(
                                  'طريقة الشحن',
                                  order.deliveryMethod?.name ??
                                      'سيارات مبردة ومعقمة',
                                  Icons.local_shipping_outlined),
                              const Divider(height: 1),
                              row(
                                  'موعد التوصيل',
                                  '${ArabicNumbers.toEnglish(DateFormat('EEEE d MMMM', 'ar').format(order.date))} · ${order.slot}',
                                  Icons.access_time),
                            ])),
                        const SizedBox(height: 14),
                        DesignPanel(
                            padding: EdgeInsets.zero,
                            child: Column(children: [
                              row(
                                  'المجموع الفرعي',
                                  money(order.subtotal,
                                      currency: app.cartCurrency)),
                              const Divider(height: 1),
                              if (order.pointsRedeemed > 0) ...[
                                row(
                                    walletPayment
                                        ? 'مدفوع بالنقاط (${ArabicNumbers.convert(order.pointsRedeemed)} نقطة)'
                                        : 'خصم نقاط الولاء (${ArabicNumbers.convert(order.pointsRedeemed)} نقطة)',
                                    '- ${money(order.pointsDiscount, currency: app.cartCurrency)}'),
                                const Divider(height: 1),
                              ],
                              row(
                                  'رسوم التوصيل',
                                  order.deliveryFee == 0
                                      ? 'مجاني'
                                      : money(order.deliveryFee,
                                          currency: order.currency,
                                          englishDigits: true)),
                              Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 14),
                                  decoration: const BoxDecoration(
                                      color: AppColors.deerBlood50,
                                      borderRadius: BorderRadius.vertical(
                                          bottom: Radius.circular(18))),
                                  child: Row(children: [
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          const AppText('الإجمالي المستحق',
                                              style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800)),
                                          // VAT wording only when the server
                                          // actually charged tax on the cart.
                                          if (!server || app.cartTax > 0)
                                            const AppText(
                                                'شامل ضريبة القيمة المضافة',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        AppColors.textMuted)),
                                        ])),
                                    Text(
                                        money(order.total,
                                            currency: app.cartCurrency),
                                        style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.deerBlood500))
                                  ])),
                            ])),
                        const SizedBox(height: 14),
                        if (!walletPayment)
                          DesignPanel(
                              color: maxPoints > 0
                                  ? const Color(0xFFFFF6E5)
                                  : Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 6),
                              child: maxPoints > 0
                                  ? Material(
                                      type: MaterialType.transparency,
                                      child: SwitchListTile(
                                          contentPadding: EdgeInsets.zero,
                                          secondary: Container(
                                              width: 38,
                                              height: 38,
                                              decoration: const BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: AppColors.gold),
                                              child: const Icon(
                                                  Icons.star_rounded,
                                                  size: 22,
                                                  color: Colors.white)),
                                          activeThumbColor:
                                              AppColors.deerBlood500,
                                          value: usePoints,
                                          onChanged: attempted
                                              ? null
                                              : (v) =>
                                                  setState(() => usePoints = v),
                                          title: Text(
                                              'استخدم ${ArabicNumbers.convert(maxPoints)} نقطة',
                                              style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800)),
                                          subtitle: Text(
                                              'خصم ${money(server ? loyaltyQuote!.discount : maxPoints / LoyaltyConfig.pointsPerCurrency, currency: app.cartCurrency)}\nرصيدك ${ArabicNumbers.convert(balance)} نقطة',
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppColors.textMuted))))
                                  : Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                      child: Row(children: [
                                        const Icon(Icons.stars_rounded,
                                            size: 18,
                                            color: AppColors.deerBlood500),
                                        const SizedBox(width: 8),
                                        Expanded(
                                            child: Text(
                                                'رصيد نقاطك ${ArabicNumbers.convert(balance)} نقطة${minimum == null ? '' : ' · الحد الأدنى للاستبدال ${ArabicNumbers.convert(minimum)} نقطة'}',
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        AppColors.textMuted))),
                                      ]))),
                        const SizedBox(height: 22),
                        const AppText('اختر طريقة الدفع',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        if (server && serverMethods == null)
                          const Padding(
                              padding: EdgeInsets.only(bottom: 10),
                              child: Center(
                                  child: CircularProgressIndicator(
                                      color: AppColors.deerBlood500))),
                        if (server &&
                            serverMethods != null &&
                            paymentMethods.isEmpty)
                          const Padding(
                              padding: EdgeInsets.only(bottom: 10),
                              child: AppText(
                                  'لا توجد طرق دفع متاحة حالياً، حاول لاحقاً.',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textMuted))),
                        if (methodsFailed)
                          TextButton(
                              onPressed: attempted
                                  ? null
                                  : () {
                                      setState(() => methodsFailed = false);
                                      loadPaymentMethods();
                                    },
                              child: const AppText(
                                  'تعذّر تحميل طرق الدفع، أعد المحاولة')),
                        for (final entry in paymentMethods)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                  onTap: attempted ||
                                          (entry.$1 == 'wallet' &&
                                              !canPayWithPoints)
                                      ? null
                                      : () => setState(() {
                                            payWithPoints =
                                                server && entry.$1 == 'wallet';
                                            if (entry.$1 != 'wallet') {
                                              method = entry.$1;
                                            }
                                          }),
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 54),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 8),
                                    decoration: BoxDecoration(
                                        color: selectedMethod == entry.$1
                                            ? AppColors.deerBlood50
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                            color: selectedMethod == entry.$1
                                                ? AppColors.deerBlood500
                                                : AppColors.border,
                                            width: selectedMethod == entry.$1
                                                ? 1.5
                                                : 1)),
                                    child: Row(children: [
                                      Icon(
                                          selectedMethod == entry.$1
                                              ? Icons.radio_button_checked
                                              : Icons.radio_button_unchecked,
                                          size: 20,
                                          color: entry.$1 == 'wallet' &&
                                                  !canPayWithPoints
                                              ? AppColors.textMuted
                                              : AppColors.deerBlood500),
                                      const SizedBox(width: 12),
                                      Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                            Text(entry.$2,
                                                style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight:
                                                        selectedMethod ==
                                                                entry.$1
                                                            ? FontWeight.w800
                                                            : FontWeight.w600)),
                                            if (entry.$1 == 'wallet' &&
                                                !canPayWithPoints)
                                              AppText(
                                                  'رصيدك لا يكفي · رصيدك ${ArabicNumbers.convert(balance)} نقطة',
                                                  style: const TextStyle(
                                                      fontSize: 11,
                                                      color:
                                                          AppColors.textMuted)),
                                          ])),
                                      const SizedBox(width: 4),
                                      if (entry.$1 == 'online')
                                        const Icon(Icons.lock_outline,
                                            size: 18,
                                            color: AppColors.deerBlood500),
                                      if (entry.$1 == 'cash')
                                        const AppText('نقدي / شبكة',
                                            style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.deerBlood500)),
                                    ]),
                                  ))),
                        const SizedBox(height: 18),
                        const DesignPanel(
                            color: AppColors.successBg,
                            radius: 12,
                            padding: EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            child: Row(children: [
                              Icon(Icons.verified_user_outlined,
                                  size: 20, color: AppColors.success),
                              SizedBox(width: 10),
                              Expanded(
                                  child: AppText(
                                      'ضمان الجودة الذهبي: لحوم طازجة ١٠٠٪ وذبح بإشراف بيطري كامل.',
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.success))),
                            ])),
                      ])))),
      bottomNavigationBar: ContentWidth(
          maxWidth: 720,
          child: SafeArea(
              top: false,
              child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: AppColors.border))),
                  child: PrimaryButton(
                      label:
                          'تأكيد الطلب الآن · ${money(order.total, currency: order.currency)}',
                      onPressed: submitting ||
                              app.cartBusy ||
                              (server &&
                                  !walletPayment &&
                                  !paymentMethods
                                      .any((entry) => entry.$1 == method))
                          ? null
                          : () => confirm(app, loyalty, order, points))))),
    );
  }
}
