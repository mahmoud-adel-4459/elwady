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
    final number = _text('number');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      color: Colors.white,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.black, fontSize: 13, height: 1.6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.asset('assets/images/logo_alwadi_burgundy.png',
                height: 86, fit: BoxFit.contain),
            const SizedBox(height: 8),
            Text(_text('merchant'),
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            if (_text('legal_name').isNotEmpty)
              Text(_text('legal_name'), textAlign: TextAlign.center),
            _line('الرقم الضريبي', _text('vat_number'), center: true),
            _line('الرقم الموحد', _text('unified_number'), center: true),
            const _DashedLine(),
            Text(number.split('-').last,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18)),
            if (barcode != null)
              Center(
                child: Semantics(
                  label: 'باركود الطلب',
                  child: FractionallySizedBox(
                    widthFactor: .75,
                    child: SizedBox(
                      height: 56,
                      child: CustomPaint(painter: _BarcodePainter(barcode)),
                    ),
                  ),
                ),
              ),
            Text(number,
                textAlign: TextAlign.center, textDirection: TextDirection.ltr),
            const SizedBox(height: 12),
            _line('اسم العميل', _text('customer')),
            _line('رقم الجوال', _text('phone')),
            _line('الفرع', _text('branch')),
            _line('المدينة', _text('city')),
            _line('العنوان', _text('street_address')),
            _line('تاريخ الطلب', _text('created_at')),
            const _DashedLine(),
            _line('نوع التوصيل', _text('delivery')),
            _line('تاريخ التسليم', _text('delivery_date_text')),
            _line('فترة', _text('delivery_period')),
            const _DashedLine(),
            Text('الملاحظات: ${_text('notes')}'),
            const SizedBox(height: 8),
            Table(
              textDirection: TextDirection.rtl,
              border: TableBorder.all(),
              columnWidths: const {
                0: FlexColumnWidth(3),
                1: FlexColumnWidth(2.4),
                2: FlexColumnWidth(1.7),
                3: FlexColumnWidth(3),
              },
              children: [
                TableRow(children: [
                  for (final label in const [
                    'التجهيز',
                    'التقطيع',
                    'الكمية',
                    'الوصف'
                  ])
                    _cell(label, bold: true),
                ]),
                for (final item in _rows('items'))
                  TableRow(children: [
                    _cell([
                      item['packaging'],
                      ...((item['preferences'] as List?) ?? const []),
                      item['notes'],
                    ].nonNulls.join('، ')),
                    _cell('${item['cutting'] ?? ''}'),
                    _cell('${item['quantity']}'),
                    _cell([
                      item['name'],
                      item['variant'],
                      item['portion'],
                      _money(item['amount']),
                    ].nonNulls.join('\n')),
                  ]),
              ],
            ),
            const _DashedLine(),
            for (final row in _rows('totals'))
              _line(row['label'] as String, _money(row['amount'])),
            _line('الإجمالي', _money(invoice['total']), bold: true),
            if (invoice['includes_tax'] == true)
              const Text('المجموع يشمل ضريبة القيمة المضافة'),
            if (invoice['weight_adjustment'] != null) ...[
              _line('تسوية فرق الوزن', _money(invoice['weight_adjustment'])),
              _line('الإجمالي بعد التسوية', _money(invoice['current_total'])),
            ],
            const _DashedLine(),
            _line('طريقة الدفع', _text('payment_method')),
            _line('حالة الدفع',
                OrderRecord.paymentStatusText(_text('payment_status')) ?? ''),
            _line('حالة الطلب', _text('order_status')),
          ],
        ),
      ),
    );
  }

  /// One "label: value" line; the value is isolated so numbers keep their order.
  Widget _line(String label, String value,
          {bool center = false, bool bold = false}) =>
      value.isEmpty
          ? const SizedBox.shrink()
          : Text('$label: \u2068$value\u2069',
              textAlign: center ? TextAlign.center : null,
              style:
                  bold ? const TextStyle(fontWeight: FontWeight.w800) : null);

  Widget _cell(String text, {bool bold = false}) => Padding(
        padding: const EdgeInsets.all(4),
        child: Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 12, fontWeight: bold ? FontWeight.w800 : null)),
      );
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Text('-' * 120,
            maxLines: 1, softWrap: false, overflow: TextOverflow.clip),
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
