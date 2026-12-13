import '../widgets/app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../core/utils/arabic_numbers.dart';
import '../data/account_api.dart';
import '../models/order_record.dart';
import '../providers/app_provider.dart';
import '../providers/loyalty_provider.dart';
import '../widgets/design_widgets.dart';
import '../widgets/order_financials_panel.dart';
import '../widgets/store_widgets.dart';
import 'flow_screens.dart';
import 'order_tracking_screen.dart';
import 'order_invoice_screen.dart';
import 'payment/payment_result_screen.dart';
import '../core/utils/responsive.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  bool previous = false;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final placed = app.orders.where((o) => o.delivered == previous).toList();
    return Scaffold(
        body: ContentWidth(
            maxWidth: 720,
            child: SafeArea(
                bottom: false,
                child: Column(children: [
                  const StoreHeader(),
                  Expanded(
                      child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                          children: [
                        const Padding(
                            padding: EdgeInsets.fromLTRB(0, 8, 0, 14),
                            child: AppText('طلباتي',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800))),
                        Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                                color: const Color(0xFFECE6DF),
                                borderRadius: BorderRadius.circular(14)),
                            child: Row(children: [
                              tab('الطلبات الحالية', false),
                              tab('السابقة', true)
                            ])),
                        const SizedBox(height: 14),
                        if (app.authenticated)
                          TextButton.icon(
                            onPressed: app.refreshOrders,
                            icon: const Icon(Icons.refresh),
                            label: Text(app.ordersFailed
                                ? 'تعذّر التحميل، أعد المحاولة'
                                : 'تحديث الطلبات'),
                          ),
                        for (final order in placed)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: realOrderCard(context, order)),
                        if (placed.isEmpty)
                          const Center(child: AppText('لا توجد طلبات')),
                      ])),
                ]))));
  }

  String _when(DateTime d) {
    final localDate = d.toLocal();
    final h = localDate.hour % 12 == 0 ? 12 : localDate.hour % 12;
    final m = localDate.minute.toString().padLeft(2, '0');
    final date = '${localDate.day}/${localDate.month}/${localDate.year}';
    return '${ArabicNumbers.convert(date)}، ${ArabicNumbers.convert(h)}:${ArabicNumbers.convert(m)} ${localDate.hour >= 12 ? 'م' : 'ص'}';
  }

  Widget realOrderCard(BuildContext context, OrderRecord order) {
    final app = context.read<AppProvider>();
    final delivered = order.delivered;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEEE8E8))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 8,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('طلب #${ArabicNumbers.convert(order.reference)}',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
                Text(_when(order.createdAt),
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textMuted)),
              ]),
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  decoration: BoxDecoration(
                      color: delivered
                          ? const Color(0xFFE3EFFF)
                          : const Color(0xFFFDECC8),
                      borderRadius: BorderRadius.circular(99)),
                  child: Text(order.statusLabel,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: delivered
                              ? const Color(0xFF2F6FD1)
                              : const Color(0xFFC77700)))),
            ]),
        const SizedBox(height: 10),
        if (!delivered && order.serverId == null)
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                Expanded(child: step('تم التأكيد', true)),
                line(),
                Expanded(child: step('جاري التحضير', false)),
                line(),
                Expanded(child: step('في الطريق', false)),
              ])),
        Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
                color: const Color(0xFFF1ECE9),
                borderRadius: BorderRadius.circular(12)),
            child: Text(
                (order.itemNames ?? order.items.map((i) => i.product.title))
                    .join('، '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12))),
        if (order.paymentStatusLabel != null &&
            (order.paymentMethod != 'cash' ||
                const {'refund_pending', 'partially_refunded', 'refunded'}
                    .contains(order.paymentStatus)))
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                Icon(
                    const {'refund_pending', 'partially_refunded', 'refunded'}
                            .contains(order.paymentStatus)
                        ? Icons.undo_rounded
                        : Icons.payment_outlined,
                    size: 15,
                    color: AppColors.deerBlood500),
                const SizedBox(width: 6),
                Expanded(
                    child: Text('حالة الدفع: ${order.paymentStatusLabel}',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700))),
              ])),
        OrderFinancialsPanel(financials: order.financials),
        if (order.serverId != null && order.hasBalanceDue)
          Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              decoration: BoxDecoration(
                  color: AppColors.deerBlood50,
                  borderRadius: BorderRadius.circular(12)),
              child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                        'المبلغ الإضافي المستحق: ${money(order.balanceDue, currency: order.summary.currency)}',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.deerBlood500)),
                    TextButton(
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (_) => PaymentResultScreen(
                                  orderId: order.serverId!,
                                  summary: order.summary,
                                  startPayment: true,
                                  balancePayment: true))),
                      child: const AppText('دفع المبلغ الإضافي',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w800)),
                    ),
                  ])),
        if (order.hasCashBalanceDue)
          _cashLine(
              'مبلغ إضافي يُحصّل نقداً عند الاستلام: ${money(order.balanceDue, currency: order.summary.currency)}'),
        if (order.showCashDueOnDelivery)
          _cashLine(
              'المبلغ المطلوب نقداً عند الاستلام: ${money(order.cashDueOnDelivery, currency: order.summary.currency)}'),
        const SizedBox(height: 12),
        const Divider(height: 1, color: Color(0xFFF3EEEE)),
        Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                'الإجمالي: ${money(order.summary.total, currency: order.summary.currency)}',
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              if (!delivered && order.serverId == null) ...[
                TextButton(
                    onPressed: () {
                      app.markOrderDelivered(order);
                      context.read<LoyaltyProvider>().earn(order);
                    },
                    child: const AppText('تأكيد الاستلام',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textMuted))),
                TextButton.icon(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => const OrderTrackingScreen())),
                    icon: const Icon(Icons.local_shipping_outlined, size: 13),
                    label: const AppText('تتبع الطلب',
                        style: TextStyle(fontSize: 12))),
              ] else if (order.serverId == null) ...[
                TextButton(
                    onPressed: () {
                      app.reorder(order.items);
                      showSnack(context, 'تمت إضافة المنتجات إلى السلة');
                    },
                    child: const AppText('إعادة الطلب',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800))),
                TextButton(
                    onPressed: order.rating != null
                        ? null
                        : () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (_) => RateOrderScreen(order: order))),
                    child: Text(
                        order.rating == null
                            ? 'تقييم'
                            : 'تقييمك ${ArabicNumbers.convert(order.rating!)} ★',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textMuted))),
              ] else if (const {'placed', 'confirmed', 'pending_payment'}
                  .contains(order.status)) ...[
                if (order.status == 'pending_payment' &&
                    order.paymentMethod == 'online')
                  TextButton.icon(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => PaymentResultScreen(
                                orderId: order.serverId!,
                                summary: order.summary,
                                startPayment: true))),
                    icon: const Icon(Icons.payment_outlined, size: 15),
                    label: const AppText('إكمال الدفع',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                TextButton(
                  onPressed: () async {
                    final confirmed = await confirmDialog(context,
                        title: 'إلغاء الطلب',
                        message: 'هل تريد إلغاء هذا الطلب؟',
                        confirmLabel: 'إلغاء الطلب',
                        destructive: true,
                        icon: Icons.cancel_outlined);
                    if (!confirmed || !context.mounted) return;
                    try {
                      await app.cancelServerOrder(order);
                    } on AccountApiException catch (error) {
                      // Paid or still being verified: show why, then the
                      // order's current state.
                      final fallback = switch (error.code) {
                        'PAYMENT_UNDER_RECONCILIATION' =>
                          'جارٍ التحقق من الدفع، لا يمكن إلغاء الطلب الآن.',
                        'ORDER_ALREADY_PAID' => 'تم دفع هذا الطلب بالفعل.',
                        _ => null,
                      };
                      if (context.mounted) {
                        showSnack(
                            context,
                            fallback == null
                                ? 'تعذّر إلغاء الطلب.'
                                : error.message ?? fallback);
                      }
                      if (fallback != null) await app.refreshOrders();
                    } catch (_) {
                      if (context.mounted) {
                        showSnack(context, 'تعذّر إلغاء الطلب.');
                      }
                    }
                  },
                  child: const AppText('إلغاء الطلب'),
                ),
              ] else if (const {'delivered', 'completed'}
                  .contains(order.status))
                TextButton(
                  onPressed: order.rating != null
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (_) => RateOrderScreen(order: order)),
                          ),
                  child: Text(order.rating == null
                      ? 'تقييم'
                      : 'تقييمك ${order.rating} ★'),
                ),
            ]),
        if (order.serverId case final id? when order.invoiceAvailable)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) =>
                        OrderInvoiceScreen(orderId: id, order: order)),
              ),
              icon: const Icon(Icons.receipt_long_outlined, size: 17),
              label: const Text('عرض الفاتورة'),
            ),
          ),
      ]),
    );
  }

  Widget _cashLine(String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        const Icon(Icons.payments_outlined,
            size: 15, color: AppColors.deerBlood500),
        const SizedBox(width: 6),
        Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700))),
      ]));

  Widget tab(String title, bool value) => Expanded(
          child: TextButton(
        onPressed: () => setState(() => previous = value),
        style: TextButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            backgroundColor:
                previous == value ? Colors.white : Colors.transparent,
            foregroundColor: previous == value
                ? AppColors.deerBlood700
                : AppColors.textMuted,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
                side: BorderSide(
                    color: previous == value
                        ? AppColors.deerBlood700
                        : Colors.transparent))),
        child: AppText(title,
            style: TextStyle(
                fontSize: 13,
                fontWeight:
                    previous == value ? FontWeight.w800 : FontWeight.w600)),
      ));
  Widget line() =>
      const Expanded(child: Divider(color: AppColors.deerBlood500));
  Widget step(String label, bool done) => Column(children: [
        CircleAvatar(
            radius: 12,
            backgroundColor:
                done ? AppColors.deerBlood500 : const Color(0xFFECE6E4),
            child: Icon(done ? Icons.check : Icons.local_shipping_outlined,
                size: 14, color: done ? Colors.white : AppColors.textMuted)),
        const SizedBox(height: 4),
        AppText(label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
      ]);
}
