/// Money summary of one order as computed by the server (`financials` in
/// `GET orders`, `GET orders/{id}` and `GET|POST orders/{id}/payment`).
/// Amounts are shown as received; the app never recalculates them.
class OrderFinancials {
  const OrderFinancials({
    required this.currency,
    required this.collected,
    required this.refunded,
    required this.refundPending,
    required this.netCollected,
    this.refundStatus,
  });

  /// Null when the server did not send `financials` (older backend).
  static OrderFinancials? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    double amount(String key) => double.tryParse('${json[key] ?? 0}') ?? 0;
    return OrderFinancials(
      currency: json['currency'] as String? ?? 'SAR',
      collected: amount('collected_amount'),
      refunded: amount('refunded_amount'),
      refundPending: amount('refund_pending_amount'),
      netCollected: amount('net_collected_amount'),
      refundStatus: json['refund_status'] as String?,
    );
  }

  final String currency;

  /// Money actually received (verified payments).
  final double collected;

  /// Refunds confirmed returned.
  final double refunded;

  /// Refunds requested but not yet returned; not deducted from [netCollected].
  final double refundPending;

  /// [collected] minus [refunded], as computed by the server.
  final double netCollected;

  /// `refund_pending` | `partially_refunded` | `refunded`, or null.
  final String? refundStatus;

  /// Whether any refund (full, partial or pending) concerns this order.
  bool get hasRefund =>
      refunded > 0 || refundPending > 0 || refundStatus != null;
}
