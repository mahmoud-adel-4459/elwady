import 'order_financials.dart';

/// State of an online (Paylink) payment for one order, as returned by
/// `GET|POST orders/{id}/payment`. The server is the only source of truth for
/// the outcome; the app never decides a payment succeeded on its own.
class PaymentSession {
  const PaymentSession({
    required this.orderId,
    required this.orderNumber,
    required this.orderStatus,
    required this.result,
    this.paymentStatus,
    this.paymentUrl,
    this.returnUrl,
    this.trustedHosts = const [],
    this.balanceDue = 0,
    this.purpose = 'order',
    this.balancePaymentMethod,
    this.cashDueOnDelivery = 0,
    this.financials,
  });

  factory PaymentSession.fromJson(Map<String, dynamic> json) {
    final payment = json['payment'] as Map<String, dynamic>?;
    return PaymentSession(
      orderId: json['order_id'] as String,
      orderNumber: json['order_number'] as String? ?? '',
      orderStatus: json['order_status'] as String? ?? '',
      result: json['result'] as String? ?? 'pending',
      paymentStatus: json['payment_status'] as String?,
      paymentUrl: payment?['payment_url'] as String?,
      returnUrl: json['return_url'] as String?,
      trustedHosts: [
        for (final host in json['trusted_hosts'] as List? ?? const [])
          host.toString(),
      ],
      balanceDue: double.tryParse('${json['balance_due'] ?? 0}') ?? 0,
      purpose: payment?['purpose'] as String? ?? 'order',
      balancePaymentMethod: json['balance_payment_method'] as String?,
      cashDueOnDelivery:
          double.tryParse('${json['cash_due_on_delivery'] ?? 0}') ?? 0,
      financials: OrderFinancials.tryParse(json['financials']),
    );
  }

  final String orderId;
  final String orderNumber;
  final String orderStatus;

  /// paid | pending | failed | cancelled | refunded | not_started |
  /// balance_due (paid, but a higher actual weight left an amount owed)
  final String result;

  /// Order `payment_status`; tells `refund_pending`, `partially_refunded` and
  /// `refunded` apart when [result] is `refunded`.
  final String? paymentStatus;

  /// Server money summary (paid, refunded, pending refund, net).
  final OrderFinancials? financials;

  /// Extra amount owed after a weight increase; 0 normally.
  final double balanceDue;

  /// `order` for the order total, `balance` for a weight-difference balance.
  final String purpose;
  bool get isBalancePayment => purpose == 'balance';

  /// Present only while the invoice can still be paid.
  final String? paymentUrl;
  final String? returnUrl;
  final List<String> trustedHosts;

  bool get awaitingPayment => orderStatus == 'pending_payment';

  /// `online` (Paylink), `cash` (below the Paylink minimum, collected on
  /// delivery) or null when there is no balance.
  final String? balancePaymentMethod;
  final double cashDueOnDelivery;

  bool get hasOnlineBalance =>
      balanceDue > 0 && balancePaymentMethod == 'online';
  bool get hasCashBalance => balanceDue > 0 && balancePaymentMethod == 'cash';

  /// Something is still payable online: the order total or a weight balance.
  /// Cash balances are collected on delivery and never count.
  bool get canPay => awaitingPayment || hasOnlineBalance;

  /// The payment page may only be opened over https on a Paylink host.
  Uri? get trustedPaymentUri {
    final uri = Uri.tryParse(paymentUrl ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    final host = uri.host.toLowerCase();
    final trusted = trustedHosts.any((pattern) {
      final rule = pattern.toLowerCase();
      if (rule.startsWith('*.')) return host.endsWith(rule.substring(1));
      return host == rule;
    });
    return trusted ? uri : null;
  }
}
