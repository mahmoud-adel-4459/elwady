enum LoyaltyType { earned, redeemed }

class LoyaltyTransaction {
  final LoyaltyType type;
  final int points;
  final int orderNumber;
  final DateTime date;
  const LoyaltyTransaction(
      {required this.type,
      required this.points,
      required this.orderNumber,
      required this.date});

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'points': points,
        'orderNumber': orderNumber,
        'date': date.toIso8601String(),
      };

  factory LoyaltyTransaction.fromJson(Map<String, dynamic> json) =>
      LoyaltyTransaction(
          type: LoyaltyType.values.byName(json['type'] as String),
          points: json['points'] as int,
          orderNumber: json['orderNumber'] as int,
          date: DateTime.parse(json['date'] as String));
}
