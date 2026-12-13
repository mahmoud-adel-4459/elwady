import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/loyalty_config.dart';
import '../models/loyalty_transaction.dart';
import '../models/order_record.dart';

class LoyaltyProvider extends ChangeNotifier {
  static const _key = 'loyalty_transactions';
  SharedPreferences? _prefs;

  /// Newest first.
  final List<LoyaltyTransaction> _transactions = [];
  List<LoyaltyTransaction> get transactions => List.unmodifiable(_transactions);

  int get balance => _transactions.fold(0,
      (sum, t) => sum + (t.type == LoyaltyType.earned ? t.points : -t.points));

  Future<void> restore() async {
    try {
      final prefs = _prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return;
      _transactions.addAll((jsonDecode(raw) as List)
          .map((e) => LoyaltyTransaction.fromJson(e as Map<String, dynamic>)));
    } catch (_) {
      // Start with an empty wallet if the saved history is unreadable.
      _transactions.clear();
    }
  }

  void _persist() => _prefs?.setString(
      _key, jsonEncode(_transactions.map((t) => t.toJson()).toList()));

  /// Most points that can be redeemed against [subtotal] (0 below the minimum).
  int maxRedeemable(double subtotal) {
    if (balance < LoyaltyConfig.minRedeemPoints) return 0;
    final cap = (subtotal * LoyaltyConfig.pointsPerCurrency).floor();
    final points = min(balance, cap);
    return points - points % LoyaltyConfig.pointsPerCurrency;
  }

  void redeem(int points, int orderNumber) {
    if (points <= 0 || points > balance) return;
    _add(LoyaltyType.redeemed, points, orderNumber);
  }

  /// Credits points for a delivered order, once per order.
  void earn(OrderRecord order) {
    final alreadyEarned = _transactions.any(
        (t) => t.type == LoyaltyType.earned && t.orderNumber == order.number);
    if (alreadyEarned) return;
    final paid = order.summary.subtotal - order.summary.pointsDiscount;
    final points = (paid / LoyaltyConfig.spendPerPoint).floor();
    if (points > 0) _add(LoyaltyType.earned, points, order.number);
  }

  Future<void> clear() async {
    _transactions.clear();
    notifyListeners();
    try {
      await _prefs?.remove(_key);
    } catch (_) {}
  }

  void _add(LoyaltyType type, int points, int orderNumber) {
    _transactions.insert(
        0,
        LoyaltyTransaction(
            type: type,
            points: points,
            orderNumber: orderNumber,
            date: DateTime.now()));
    _persist();
    notifyListeners();
  }
}
