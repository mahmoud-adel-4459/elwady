import 'cart_item.dart';
import 'order_financials.dart';
import 'order_summary.dart';

class OrderRecord {
  final int number;
  final String? serverId;
  final String? status;
  final List<String>? itemNames;
  final bool invoiceAvailable;
  String get reference => summary.reference ?? number.toString();
  String get statusLabel => switch (status) {
        'pending_payment' => 'بانتظار الدفع',
        'placed' => 'تم استلام الطلب',
        'confirmed' => 'تم التأكيد',
        'preparing' => 'جاري التحضير',
        'ready_for_delivery' => 'جاهز للتوصيل',
        'out_for_delivery' => 'في الطريق',
        'delivered' || 'completed' => 'تم التوصيل',
        'cancelled' => 'ملغي',
        'refunded' => 'تم رد المبلغ',
        _ => delivered ? 'تم التوصيل' : 'جاري التحضير',
      };
  final List<CartItem> items;
  final OrderSummary summary;
  final String paymentMethod;

  /// pending | paid | failed | refund_pending | partially_refunded |
  /// refunded | cancelled
  final String? paymentStatus;

  /// Extra amount owed when the actual weight came out higher (prepaid
  /// orders only); 0 normally.
  final double balanceDue;

  /// How [balanceDue] is collected: `online` (Paylink, SAR 5 and above),
  /// `cash` (below the Paylink minimum, collected on delivery) or null.
  final String? balancePaymentMethod;

  /// Amount the driver collects in cash on delivery; 0 when nothing.
  final double cashDueOnDelivery;

  /// True when the customer should be asked to pay [balanceDue] online.
  bool get hasBalanceDue =>
      balanceDue > 0 &&
      balancePaymentMethod == 'online' &&
      !const {'cancelled', 'refunded'}.contains(status);

  bool get _active => !const {'delivered', 'completed', 'cancelled', 'refunded'}
      .contains(status);

  /// A small balance the driver collects in cash on delivery.
  bool get hasCashBalanceDue =>
      balanceDue > 0 && balancePaymentMethod == 'cash' && _active;

  /// Shows "المبلغ المطلوب نقداً عند الاستلام" unless the same amount is
  /// already on the card: the total of a cash-on-delivery order, or the cash
  /// balance line of a prepaid order.
  bool get showCashDueOnDelivery {
    if (cashDueOnDelivery <= 0 || !_active) return false;
    bool same(double amount) => (cashDueOnDelivery - amount).abs() < 0.005;
    if (paymentMethod == 'cash' && same(summary.total)) return false;
    if (hasCashBalanceDue && same(balanceDue)) return false;
    return true;
  }

  /// Server money summary (paid, refunded, pending refund, net); null when
  /// the server did not send it.
  final OrderFinancials? financials;

  String? get paymentStatusLabel => paymentStatusText(paymentStatus);

  /// Arabic label for a `payment_status` code; unknown values pass through.
  static String? paymentStatusText(String? status) => switch (status) {
        'pending' => 'بانتظار الدفع',
        'paid' => 'مدفوع',
        'failed' => 'فشل الدفع',
        'refund_pending' => 'بانتظار الاسترداد',
        'partially_refunded' => 'مسترد جزئياً',
        'refunded' => 'مسترد',
        'cancelled' => 'ملغي',
        _ => status,
      };
  final DateTime createdAt;
  bool delivered;
  int? rating;
  OrderRecord(
      {required this.number,
      this.serverId,
      this.status,
      this.itemNames,
      this.invoiceAvailable = false,
      required this.items,
      required this.summary,
      required this.paymentMethod,
      this.paymentStatus,
      this.balanceDue = 0,
      this.balancePaymentMethod,
      this.cashDueOnDelivery = 0,
      this.financials,
      required this.createdAt,
      this.delivered = false,
      this.rating});
}
