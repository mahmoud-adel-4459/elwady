import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../data/account_api.dart';
import '../models/order_record.dart';
import '../providers/app_provider.dart';
import '../widgets/design_widgets.dart'
    show PrimaryButton, currencySymbol, money;
import 'payment/payment_result_screen.dart';

class OrderInvoiceScreen extends StatefulWidget {
  const OrderInvoiceScreen({super.key, required this.orderId, this.order});

  final String orderId;

  /// The listed order, for its weight-balance and cash-on-delivery amounts.
  final OrderRecord? order;

  @override
  State<OrderInvoiceScreen> createState() => _OrderInvoiceScreenState();
}

class _OrderInvoiceScreenState extends State<OrderInvoiceScreen> {
  late Future<Map<String, dynamic>> invoice;

  @override
  void initState() {
    super.initState();
    invoice = _load();
  }

  Future<Map<String, dynamic>> _load() =>
      context.read<AppProvider>().orderInvoice(widget.orderId);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('فاتورة الطلب')),
        backgroundColor: AppColors.surfaceMuted,
        body: FutureBuilder<Map<String, dynamic>>(
          future: invoice,
          builder: (_, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              final error = snapshot.error;
              final unavailable = error is AccountApiException &&
                  error.code == 'INVOICE_UNAVAILABLE';
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        unavailable
                            ? 'الفاتورة متاحة بعد تأكيد الدفع الإلكتروني.'
                            : 'تعذّر تحميل الفاتورة.',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: () => setState(() => invoice = _load()),
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: _Receipt(invoice: snapshot.requireData),
                  ),
                ),
                if (widget.order case final order?)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: _AmountsDue(order: order),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

/// Weight balance and cash the driver collects, under the receipt.
class _AmountsDue extends StatelessWidget {
  const _AmountsDue({required this.order});

  final OrderRecord order;

  @override
  Widget build(BuildContext context) {
    final currency = order.summary.currency;
    final lines = [
      if (order.hasBalanceDue)
        'المبلغ الإضافي المستحق: ${money(order.balanceDue, currency: currency)}',
      if (order.hasCashBalanceDue)
        'مبلغ إضافي يُحصّل نقداً عند الاستلام: ${money(order.balanceDue, currency: currency)}',
      if (order.showCashDueOnDelivery)
        'المبلغ المطلوب نقداً عند الاستلام: ${money(order.cashDueOnDelivery, currency: currency)}',
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(line,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.deerBlood500)),
            ),
          if (order.hasBalanceDue && order.serverId != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PrimaryButton(
                label: 'دفع المبلغ الإضافي',
                height: 48,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PaymentResultScreen(
                        orderId: order.serverId!,
                        summary: order.summary,
                        startPayment: true,
                        balancePayment: true),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt({required this.invoice});

  final Map<String, dynamic> invoice;

  String _text(String field) => invoice[field]?.toString() ?? '';
  Iterable<Map<String, dynamic>> _rows(String field) =>
      ((invoice[field] as List?) ?? const []).cast<Map<String, dynamic>>();
  String _money(Object? amount) =>
      '$amount ${currencySymbol(_text('currency'))}';

  @override
  Widget build(BuildContext context) {
    final barcode = invoice['barcode'] as Map<String, dynamic>?;
    final theme = Theme.of(context);
    final heading =
        theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    final small = theme.textTheme.bodySmall;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset('assets/images/logo_alwadi_burgundy.png',
              height: 68, fit: BoxFit.contain),
          Text(_text('merchant'), textAlign: TextAlign.center, style: heading),
          Text('إيصال الدفع الإلكتروني',
              textAlign: TextAlign.center, style: small),
          if (_text('vat_number').isNotEmpty)
            Text('الرقم الضريبي ${_text('vat_number')}',
                textAlign: TextAlign.center, style: small),
          if (barcode != null)
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Semantics(
                label: 'باركود الطلب',
                child: SizedBox(
                  height: 44,
                  child: CustomPaint(painter: _BarcodePainter(barcode)),
                ),
              ),
            ),
          Text(_text('number'),
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: heading),
          Text(_text('created_at'),
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: small),
          const Divider(height: 28),
          Text('بيانات العميل والتوصيل', style: heading),
          for (final field in const {
            'customer': 'العميل',
            'phone': 'رقم الجوال',
            'branch': 'الفرع',
            'address': 'العنوان',
            'delivery': 'نوع التوصيل',
            'delivery_date': 'تاريخ التسليم',
            'delivery_period': 'الفترة',
          }.entries)
            if (_text(field.key).isNotEmpty)
              _row(field.value, _text(field.key),
                  digits: const {'phone', 'delivery_date', 'delivery_period'}
                      .contains(field.key)),
          if (_text('notes').isNotEmpty) ...[
            const Divider(height: 28),
            Text('ملاحظات الطلب', style: heading),
            Text(_text('notes'), style: small),
          ],
          const Divider(height: 28),
          Text('المنتجات والتجهيز', style: heading),
          for (final item in _rows('items')) ...[
            const SizedBox(height: 7),
            _row(item['name'] as String, _money(item['amount']), digits: true),
            Text(
              [
                'الكمية ${item['quantity']}',
                if (item['variant'] != null) item['variant'],
                if (item['portion'] != null) item['portion'],
                if (item['cutting'] != null) 'التقطيع: ${item['cutting']}',
                if (item['packaging'] != null) 'التغليف: ${item['packaging']}',
                ...((item['preferences'] as List?) ?? const []),
                if (item['notes'] != null) item['notes'],
              ].join(' · '),
              style: small,
            ),
          ],
          const Divider(height: 28),
          for (final row in _rows('totals'))
            _row(row['label'] as String, _money(row['amount']), digits: true),
          _row('إجمالي الطلب الأصلي', _money(invoice['total']),
              digits: true, style: heading),
          if (invoice['weight_adjustment'] != null) ...[
            _row('تسوية فرق الوزن', _money(invoice['weight_adjustment']),
                digits: true),
            _row('الإجمالي بعد التسوية', _money(invoice['current_total']),
                digits: true),
          ],
          const Divider(height: 28),
          Text('بيانات الدفع', style: heading),
          _row('الطريقة', _text('payment_method')),
          _row('حالة الدفع',
              OrderRecord.paymentStatusText(_text('payment_status')) ?? ''),
          if (_text('order_status').isNotEmpty)
            _row('حالة الطلب', _text('order_status')),
          _row('المدفوع عبر البوابة', _money(invoice['paid_amount']),
              digits: true, style: heading),
          _row('تاريخ الدفع', _text('paid_at'), digits: true),
          _row('مرجع الدفع', _text('payment_reference'), digits: true),
        ],
      ),
    );
  }

  Widget _row(String label, String value,
          {bool digits = false, TextStyle? style}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: style)),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                value,
                textDirection: digits ? TextDirection.ltr : null,
                textAlign: digits ? TextAlign.left : TextAlign.end,
                style: style,
              ),
            ),
          ],
        ),
      );
}

class _BarcodePainter extends CustomPainter {
  const _BarcodePainter(this.barcode);

  final Map<String, dynamic> barcode;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / (barcode['width'] as num);
    final ink = Paint()..color = Colors.black;
    for (final [num x, num width] in barcode['bars'] as List) {
      canvas.drawRect(
          Rect.fromLTWH(x * unit, 0, width * unit, size.height), ink);
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter oldDelegate) =>
      oldDelegate.barcode != barcode;
}
