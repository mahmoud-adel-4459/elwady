import '../widgets/app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../providers/app_provider.dart';
import '../widgets/design_widgets.dart';
import '../core/utils/responsive.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool loading = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AppProvider>().accountApi != null) load();
    });
  }

  Future<void> load({bool markRead = false, String? id}) async {
    if (loading) return;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final app = context.read<AppProvider>();
      if (markRead) {
        await app.readServerNotifications(id: id);
      } else {
        await app.refreshNotifications();
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  static const items = [
    (
      Icons.local_shipping_outlined,
      'طلبك في الطريق إليك! 🚚',
      'طلب #TAJ-20250727 في طريقه إليك الآن، سيكون عندك قريباً.',
      'قبل 15 دقيقة.'
    ),
    (
      Icons.local_offer_outlined,
      'عرض خاص على اللحوم الطازجة! 🔥',
      'احصل على خصم 25٪ على جميع أنواع اللحوم لمدة 48 ساعة فقط.',
      'قبل ساعة.'
    ),
    (
      Icons.sync,
      'تم تأكيد وزن اللحوم المشتراة! ♻️',
      'تم تسوية فرق الوزن، وسيُعاد مبلغ 75 ج.م إلى وسيلة الدفع الأصلية.',
      'قبل 3 ساعات.'
    ),
  ];
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    return Scaffold(
        body: ContentWidth(
            maxWidth: 720,
            child: SafeArea(
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                    children: [
                  ScreenHeading(
                      title: 'الإشعارات', onBack: () => Navigator.pop(context)),
                  if (app.accountApi != null) ...[
                    if (loading)
                      const Center(child: CircularProgressIndicator()),
                    if (failed)
                      TextButton(
                          onPressed: load,
                          child: const AppText(
                              'تعذّر تحميل الإشعارات، أعد المحاولة')),
                    if (!loading && !failed && app.serverNotifications.isEmpty)
                      const Center(child: AppText('لا توجد إشعارات')),
                    if (app.unreadNotifications > 0)
                      TextButton(
                        onPressed: loading ? null : () => load(markRead: true),
                        child: const AppText('تحديد الكل كمقروء'),
                      ),
                    for (final message in app.serverNotifications)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: DesignPanel(
                          radius: 18,
                          color: message['read_at'] == null
                              ? const Color(0xFFFFF7E8)
                              : Colors.white,
                          child: Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              leading: const Icon(Icons.notifications_outlined,
                                  color: AppColors.deerBlood500),
                              title: Text(message['title'] as String),
                              subtitle: Text(message['body'] as String),
                              onTap: loading || message['read_at'] != null
                                  ? null
                                  : () => load(
                                      markRead: true,
                                      id: message['id'] as String),
                            ),
                          ),
                        ),
                      ),
                  ] else
                    for (final day in ['اليوم', 'أمس']) ...[
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(day,
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w800)),
                            if (day == 'اليوم')
                              TextButton(
                                  onPressed: app.markNotificationsRead,
                                  child: const AppText('تحديد الكل كمقروء',
                                      style: TextStyle(
                                          fontSize: 12,
                                          decoration:
                                              TextDecoration.underline))),
                          ]),
                      const SizedBox(height: 10),
                      for (int i = 0; i < items.length; i++)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              onTap: i == 2
                                  ? () => showWeightNotice(context)
                                  : null,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 14),
                                decoration: BoxDecoration(
                                    color: i < 2 && !app.notificationsRead
                                        ? const Color(0xFFFFF7E8)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                        color: i < 2 && !app.notificationsRead
                                            ? const Color(0xFFF6DCAA)
                                            : const Color(0xFFE9E3E3))),
                                child: Row(children: [
                                  Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          color: i == 2
                                              ? const Color(0xFFF3DCDF)
                                              : const Color(0xFFFDECC8)),
                                      child: Icon(items[i].$1,
                                          size: 24,
                                          color: i == 2
                                              ? const Color(0xFF9E3A45)
                                              : const Color(0xFFF59A23))),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(items[i].$2,
                                            style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800)),
                                        Text(items[i].$3,
                                            style: const TextStyle(
                                                fontSize: 13,
                                                height: 1.5,
                                                color: Color(0xFF55504D))),
                                        const SizedBox(height: 4),
                                        Text(items[i].$4,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF9A9391))),
                                      ])),
                                  if (i < 2 && !app.notificationsRead)
                                    const Padding(
                                        padding: EdgeInsets.only(right: 4),
                                        child: CircleAvatar(
                                            radius: 4.5,
                                            backgroundColor:
                                                Color(0xFFF59A23))),
                                ]),
                              ),
                            )),
                      const SizedBox(height: 12),
                    ],
                ]))));
  }
}

Future<void> showWeightNotice(BuildContext context) => showDialog<void>(
    context: context,
    barrierColor: const Color(0xA6000000),
    builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.all(20),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                        tooltip: 'إغلاق',
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, size: 16))),
                const CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.deerBlood50,
                    child: Icon(Icons.scale_outlined,
                        size: 30, color: AppColors.deerBlood500)),
                const SizedBox(height: 14),
                const AppText('تأكيد وزن اللحوم وتسوية الفرق ⚖️',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const AppText('طلب رقم #ORD-84920',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                const SizedBox(height: 18),
                const DesignPanel(
                    radius: 12,
                    padding: EdgeInsets.all(14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText('ريش غنم بلدي طازجة',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w800)),
                          SizedBox(height: 8),
                          AppText('الوزن المطلوب للدفع: 2.00 كجم (760 ج.م)',
                              style: TextStyle(fontSize: 12)),
                          Divider(),
                          AppText(
                              'الوزن الفعلي بعد التشفية: 1.85 كجم (703 ج.م)',
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.deerBlood500)),
                          Divider(),
                          AppText('الفارق المسترد للعميل: + 57.00 ج.م',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.success)),
                        ])),
                const SizedBox(height: 16),
                const DesignPanel(
                    color: AppColors.successBg,
                    radius: 12,
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(children: [
                      Icon(Icons.check_circle_outline,
                          color: AppColors.success, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                          child: AppText(
                              'سيُعاد مبلغ 57.00 ج.م إلى وسيلة الدفع الأصلية، أو يُخصم من المبلغ المستحق عند الاستلام.',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.success))),
                    ])),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                      child: PrimaryButton(
                          label: 'طلباتي',
                          height: 48,
                          onPressed: () {
                            context.read<AppProvider>().setTab(3);
                            Navigator.pop(ctx);
                            Navigator.pop(context);
                          })),
                  const SizedBox(width: 8),
                  Expanded(
                      child: PrimaryButton(
                          label: 'حسناً، فهمت',
                          height: 48,
                          outlined: true,
                          onPressed: () => Navigator.pop(ctx))),
                ]),
              ])),
        ));
