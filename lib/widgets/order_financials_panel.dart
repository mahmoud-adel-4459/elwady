import 'package:flutter/material.dart';

import '../core/constants/colors.dart';
import '../models/order_financials.dart';
import '../models/order_record.dart';
import 'design_widgets.dart' show money;

/// Paid, refunded, pending-refund and net amounts of an order, exactly as the
/// server reports them. Renders nothing unless a refund concerns the order;
/// zero rows are hidden.
class OrderFinancialsPanel extends StatelessWidget {
  const OrderFinancialsPanel({super.key, required this.financials});

  final OrderFinancials? financials;

  @override
  Widget build(BuildContext context) {
    final data = financials;
    if (data == null || !data.hasRefund) return const SizedBox.shrink();
    String amount(double value) => money(value, currency: data.currency);
    final status = OrderRecord.paymentStatusText(data.refundStatus);
    final rows = [
      ('المبلغ المدفوع', amount(data.collected), false),
      if (data.refunded > 0) ('المبلغ المسترد', amount(data.refunded), false),
      if (data.refundPending > 0)
        ('المبلغ قيد الاسترداد', amount(data.refundPending), false),
      if (data.refunded > 0)
        ('صافي المبلغ المدفوع', amount(data.netCollected), true),
      if (status != null) ('حالة الاسترداد', status, false),
    ];
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
          color: AppColors.deerBlood50,
          borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        for (final (label, value, strong) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              strong ? FontWeight.w800 : FontWeight.w600))),
              const SizedBox(width: 8),
              Text(value,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: strong
                          ? AppColors.deerBlood500
                          : AppColors.textPrimary)),
            ]),
          ),
      ]),
    );
  }
}
