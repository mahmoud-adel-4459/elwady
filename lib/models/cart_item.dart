import 'product.dart';

class CartItem {
  final Product product;
  final String? serverId;

  /// Catalog ids of the chosen size and cutting method, used to reopen the
  /// item for editing.
  final String? weightId;
  final String? cuttingId;
  final String weightLabel;
  final double weightMultiplier;
  num quantity;
  final String cut;
  final String packaging;
  final String? headOption;
  final String? offalOption;
  final String notes;
  final double totalPrice;

  /// Selected preparation preferences, e.g. "بدون لية".
  final List<String> preferences;

  CartItem({
    this.preferences = const [],
    required this.product,
    this.serverId,
    this.weightId,
    this.cuttingId,
    required this.weightLabel,
    required this.weightMultiplier,
    required this.quantity,
    required this.cut,
    required this.packaging,
    this.headOption,
    this.offalOption,
    required this.notes,
    required this.totalPrice,
  });
}
