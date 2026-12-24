import '../widgets/app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../core/constants/loyalty_config.dart';
import '../core/utils/arabic_numbers.dart';
import '../models/loyalty_transaction.dart';
import '../providers/loyalty_provider.dart';
import '../providers/app_provider.dart';
import '../widgets/design_widgets.dart';
import '../widgets/loyalty_card.dart';
import '../core/utils/responsive.dart';

class LoyaltyWalletScreen extends StatefulWidget {
  const LoyaltyWalletScreen({super.key});
  @override
  State<LoyaltyWalletScreen> createState() => _LoyaltyWalletScreenState();
}

class _LoyaltyWalletScreenState extends State<LoyaltyWalletScreen> {
  bool loading = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AppProvider>().accountApi != null) load();
    });
  }

  Future<void> load() async {
    if (loading) return;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      await context.read<AppProvider>().refreshLoyalty();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  static const _months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر'
  ];

  String _date(DateTime d) =>
      '${ArabicNumbers.convert(d.day)} ${_months[d.month - 1]} ${ArabicNumbers.convert(d.year)}';

  @override
  Widget build(BuildContext context) {
    final loyalty = context.watch<LoyaltyProvider>();
    final app = context.watch<AppProvider>();
    final server = app.accountApi != null;
    final history = loyalty.transactions;
    return Scaffold(
      body: ContentWidth(
          maxWidth: 720,
          child: SafeArea(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ScreenHeading(
                            title: 'محفظة نقاط الولاء',
                            fontSize: 24,
                            onBack: () => Navigator.pop(context)),
                        const SizedBox(height: 8),
                        LoyaltyCard(
                          balance: server
                              ? app.serverLoyaltyBalance
                              : loyalty.balance,
                          minimumPoints: app.serverMinimumPoints,
                          pointValue: app.sarPerPoint,
                        ),
                        if (server) ...[
                          const SizedBox(height: 20),
                          if (loading)
                            const Center(child: CircularProgressIndicator()),
                          if (failed)
                            TextButton(
                                onPressed: load,
                                child: const AppText(
                                    'تعذّر تحميل النقاط، أعد المحاولة')),
                          if (!loading &&
                              !failed &&
                              app.serverLoyaltyTransactions.isEmpty)
                            _empty(),
                          for (final transaction
                              in app.serverLoyaltyTransactions)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: DesignPanel(
                                child: Row(children: [
                                  Expanded(
                                      child: Text((transaction['type_label'] ??
                                          '') as String)),
                                  Text(
                                      '${ArabicNumbers.convert(transaction['points'])} نقطة'),
                                ]),
                              ),
                            ),
                        ] else ...[
                          const SizedBox(height: 22),
                          const AppText('كيف تعمل النقاط؟',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 12),
                          IntrinsicHeight(
                              child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                _step(Icons.shopping_bag_outlined, 'اطلب',
                                    'نقطة لكل ${ArabicNumbers.convert(LoyaltyConfig.spendPerPoint)} ج.م'),
                                const SizedBox(width: 10),
                                _step(Icons.inventory_2_outlined, 'استلم',
                                    'تُضاف النقاط بعد تسليم الطلب'),
                                const SizedBox(width: 10),
                                _step(Icons.savings_outlined, 'وفّر',
                                    '${ArabicNumbers.convert(LoyaltyConfig.pointsPerCurrency)} نقاط = ١ ج.م خصم'),
                              ])),
                          const SizedBox(height: 26),
                          Row(children: [
                            const Expanded(
                                child: AppText('سجل النقاط',
                                    style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800))),
                            if (history.isNotEmpty)
                              Text(
                                  '${ArabicNumbers.convert(history.length)} معاملة',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted)),
                          ]),
                          const SizedBox(height: 12),
                          if (history.isEmpty)
                            _empty()
                          else
                            DesignPanel(
                                padding: EdgeInsets.zero,
                                child: Column(children: [
                                  for (final t in history)
                                    _row(t, identical(t, history.last)),
                                ])),
                        ],
                      ])))),
    );
  }

  Widget _step(IconData icon, String title, String sub) => Expanded(
      child: DesignPanel(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          child: Column(children: [
            Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: Color(0xFFFFF1D6)),
                child: Icon(icon, size: 21, color: const Color(0xFFB86E00))),
            const SizedBox(height: 8),
            AppText(title,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(sub,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 11, height: 1.5, color: AppColors.textMuted)),
          ])));

  Widget _empty() => DesignPanel(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      child: Center(
          child: Column(children: [
        Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
                shape: BoxShape.circle, color: AppColors.deerBlood50),
            child: const Icon(Icons.receipt_long_outlined,
                size: 26, color: AppColors.deerBlood500)),
        const SizedBox(height: 12),
        const AppText('لا توجد معاملات بعد',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const AppText('ستظهر نقاطك هنا بعد أول طلب يتم تسليمه',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
      ])));

  Widget _row(LoyaltyTransaction t, bool last) {
    final earned = t.type == LoyaltyType.earned;
    final color = earned ? AppColors.success : AppColors.deerBlood500;
    final bg = earned ? const Color(0xFFE6F3E7) : AppColors.deerBlood50;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
            border: last
                ? null
                : const Border(bottom: BorderSide(color: Color(0xFFF5F2F2)))),
        child: Row(children: [
          CircleAvatar(
              radius: 19,
              backgroundColor: bg,
              child: Icon(
                  earned
                      ? Icons.arrow_downward_rounded
                      : Icons.arrow_upward_rounded,
                  size: 19,
                  color: color)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(earned ? 'نقاط مكتسبة' : 'نقاط مستبدلة',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                    '${_date(t.date)} - طلب #${ArabicNumbers.convert(t.orderNumber)}',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textMuted)),
              ])),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: bg, borderRadius: BorderRadius.circular(20)),
              child: Text(
                  '${earned ? '+' : '-'}${ArabicNumbers.convert(t.points)}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: color))),
        ]));
  }
}
