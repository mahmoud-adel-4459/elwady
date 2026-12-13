import '../core/constants/loyalty_config.dart';
import 'delivery_address.dart';
import 'delivery_method.dart';

class OrderSummary {
  final double subtotal;
  final double deliveryFee;
  final DateTime date;
  final String slot;
  final DateTime? scheduledAt;
  final DeliveryMethod? deliveryMethod;
  final DeliveryAddress address;
  final int pointsRedeemed;
  final double? serverTotal;
  final double? serverPointsDiscount;
  final String? reference;
  final String currency;
  const OrderSummary(
      {required this.subtotal,
      required this.deliveryFee,
      required this.date,
      required this.slot,
      this.scheduledAt,
      this.deliveryMethod,
      required this.address,
      this.pointsRedeemed = 0,
      this.serverTotal,
      this.serverPointsDiscount,
      this.reference,
      this.currency = 'EGP'});
  double get pointsDiscount =>
      serverPointsDiscount ?? pointsRedeemed / LoyaltyConfig.pointsPerCurrency;
  double get total => serverTotal ?? subtotal - pointsDiscount + deliveryFee;
}
