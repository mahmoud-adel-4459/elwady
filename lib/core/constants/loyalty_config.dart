/// Loyalty program rules. Change the numbers here to tune the program.
class LoyaltyConfig {
  /// One point is earned for every [spendPerPoint] spent (delivery excluded).
  static const int spendPerPoint = 10;

  /// [pointsPerCurrency] points are worth one unit of currency as a discount.
  static const int pointsPerCurrency = 10;

  /// Points can only be redeemed once the balance reaches this amount.
  static const int minRedeemPoints = 100;
}
