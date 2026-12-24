import 'app_content_widgets.dart';
import 'package:flutter/material.dart';
import '../core/constants/colors.dart';
import '../core/constants/loyalty_config.dart';
import '../core/utils/arabic_numbers.dart';
import 'design_widgets.dart';

const _goldSoft = Color(0xFFFFD27A);

/// Points balance card shown on the profile (compact) and the wallet screen.
class LoyaltyCard extends StatelessWidget {
  final int balance;
  final int? minimumPoints;

  /// Riyals one point is worth; the value stays hidden while it is unknown.
  final double? pointValue;
  final bool compact;
  final VoidCallback? onTap;
  const LoyaltyCard(
      {super.key,
      required this.balance,
      this.minimumPoints,
      this.pointValue,
      this.compact = false,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    final min =
        (minimumPoints ?? LoyaltyConfig.minRedeemPoints).clamp(1, 1000000000);
    final ready = balance >= min;
    final remaining = min - balance;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  AppColors.deerBlood900,
                  AppColors.deerBlood600,
                  Color(0xFFB3202B)
                ]),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x33760F18),
                  offset: Offset(0, 8),
                  blurRadius: 18)
            ]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(children: [
            Positioned(
                left: -40,
                top: -40,
                child: _circle(150, const Color(0x0FFFFFFF))),
            Positioned(
                left: 40,
                bottom: -60,
                child: _circle(120, const Color(0x0AFFFFFF))),
            Padding(
              padding: EdgeInsets.all(compact ? 16 : 22),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(
                          width: compact ? 30 : 36,
                          height: compact ? 30 : 36,
                          decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: [
                                _goldSoft,
                                AppColors.gold,
                              ])),
                          child: Icon(Icons.star_rounded,
                              size: compact ? 18 : 22, color: Colors.white)),
                      const SizedBox(width: 10),
                      const Expanded(
                          child: AppText('نقاط الولاء',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xE6FFFFFF)))),
                      if (onTap != null)
                        const Icon(Icons.chevron_left,
                            size: 22, color: Color(0xB3FFFFFF)),
                    ]),
                    SizedBox(height: compact ? 12 : 18),
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(ArabicNumbers.convert(balance),
                          style: TextStyle(
                              fontSize: compact ? 34 : 46,
                              height: 1.1,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                      const SizedBox(width: 6),
                      const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: AppText('نقطة',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xB3FFFFFF)))),
                      const Spacer(),
                      if (pointValue case final value?)
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                                color: const Color(0x26FFD27A),
                                borderRadius: BorderRadius.circular(20),
                                border:
                                    Border.all(color: const Color(0x66FFD27A))),
                            child: Text(
                                'تعادل ${money(balance * value, currency: 'SAR')}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _goldSoft))),
                    ]),
                    SizedBox(height: compact ? 14 : 20),
                    ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                            value: (balance / min).clamp(0.0, 1.0),
                            minHeight: 7,
                            backgroundColor: const Color(0x33FFFFFF),
                            valueColor:
                                const AlwaysStoppedAnimation(AppColors.gold))),
                    const SizedBox(height: 8),
                    Row(children: [
                      Icon(
                          ready
                              ? Icons.check_circle_rounded
                              : Icons.lock_outline_rounded,
                          size: 14,
                          color: ready ? _goldSoft : const Color(0xB3FFFFFF)),
                      const SizedBox(width: 6),
                      Expanded(
                          child: Text(
                              ready
                                  ? 'رصيدك جاهز للاستبدال عند الدفع'
                                  : 'باقي ${ArabicNumbers.convert(remaining)} نقطة لتفعيل الاستبدال',
                              style: const TextStyle(
                                  fontSize: 11.5, color: Color(0xD9FFFFFF)))),
                    ]),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _circle(double size, Color color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color));
}
