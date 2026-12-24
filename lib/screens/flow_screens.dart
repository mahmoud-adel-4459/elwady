import '../widgets/app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import '../core/utils/arabic_numbers.dart';
import '../data/device_location.dart';
import '../models/delivery_address.dart';
import '../models/order_record.dart';
import '../providers/app_provider.dart';
import '../widgets/design_widgets.dart';
import '../widgets/external_links.dart';
import '../core/utils/responsive.dart';

void showSnack(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.deerBlood500,
          content: Text(message,
              style: const TextStyle(
                  fontFamily: 'Cairo', fontWeight: FontWeight.w600))));

/// Confirmation dialog matching the existing "change address" dialog style.
Future<bool> confirmDialog(BuildContext context,
        {required String title,
        required String message,
        required String confirmLabel,
        IconData icon = Icons.warning_amber,
        bool destructive = false}) async =>
    (await showDialog<bool>(
        context: context,
        barrierColor: const Color(0x73000000),
        builder: (ctx) => Dialog(
            insetPadding: const EdgeInsets.all(24),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CircleAvatar(
                      radius: 22,
                      backgroundColor: destructive
                          ? AppColors.deerBlood50
                          : const Color(0xFFFFF4DC),
                      child: Icon(icon,
                          color: destructive
                              ? AppColors.deerBlood500
                              : const Color(0xFFF59A23),
                          size: 22)),
                  const SizedBox(height: 12),
                  AppText(title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 12, height: 1.7, color: Color(0xFF55504D))),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(
                        child: PrimaryButton(
                            label: confirmLabel,
                            height: 46,
                            onPressed: () => Navigator.pop(ctx, true))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: PrimaryButton(
                            label: 'إلغاء',
                            height: 46,
                            outlined: true,
                            onPressed: () => Navigator.pop(ctx, false))),
                  ]),
                ]))))) ??
    false;

// ---------------------------------------------------------------------------
// Support / Help center
// ---------------------------------------------------------------------------

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final message = TextEditingController();
  int? open;
  static const faqs = [
    (
      'كم تستغرق مدة التوصيل؟',
      'نوصّل طلبك خلال ساعتين إلى أربع ساعات حسب الموعد الذي تختاره عند إتمام الطلب.'
    ),
    (
      'هل يمكنني تعديل أو إلغاء الطلب؟',
      'يمكنك التواصل معنا قبل بدء التجهيز لتعديل الطلب أو إلغائه دون أي رسوم.'
    ),
    ('ما طرق الدفع المتاحة؟', 'تظهر طرق الدفع المتاحة لطلبك عند إتمام الطلب.'),
    (
      'كيف أضمن جودة اللحوم؟',
      'جميع الذبائح تُذبح في نفس اليوم تحت إشراف بيطري كامل مع ضمان الجودة الذهبي.'
    ),
  ];

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  bool sending = false;

  Future<void> send() async {
    if (sending) return;
    if (message.text.trim().isEmpty) {
      showSnack(context, 'يرجى كتابة رسالتك أولاً');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => sending = true);
    try {
      await context
          .read<AppProvider>()
          .submitSupportTicket(message.text.trim());
    } catch (_) {
      if (mounted) {
        showSnack(context, 'تعذّر إرسال الرسالة. سجّل دخولك وحاول مرة أخرى.');
      }
      return;
    } finally {
      if (mounted) setState(() => sending = false);
    }
    if (!mounted) return;
    message.clear();
    showSnack(context, 'تم إرسال رسالتك، سنرد عليك في أقرب وقت');
  }

  Widget contactTile(IconData icon, String title, String sub, Color bg,
          Color fg, VoidCallback onTap) =>
      Expanded(
          child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                      color: bg, borderRadius: BorderRadius.circular(16)),
                  child: Column(children: [
                    CircleAvatar(
                        radius: 18,
                        backgroundColor: fg,
                        child: Icon(icon, size: 19, color: Colors.white)),
                    const SizedBox(height: 8),
                    AppText(title,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800)),
                    Text(sub,
                        style: const TextStyle(
                            fontSize: 10, color: AppColors.textMuted)),
                  ]))));

  @override
  Widget build(BuildContext context) {
    final contact = context.watch<AppProvider>().contact;
    final whatsapp = contact['whatsapp'];
    final phone = contact['phone'];
    return Scaffold(
        body: ContentWidth(
            maxWidth: 720,
            child: SafeArea(
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                    children: [
                  ScreenHeading(
                      title: 'المساعدة والدعم',
                      onBack: () => Navigator.pop(context)),
                  if (whatsapp != null || phone != null)
                    Row(spacing: 12, children: [
                      if (whatsapp != null)
                        contactTile(
                            Icons.phone,
                            'واتساب',
                            'تواصل معنا',
                            const Color(0xFFD0F4DC),
                            const Color(0xFF26CE50),
                            () => openWhatsApp(context)),
                      if (phone != null)
                        contactTile(
                            Icons.headset_mic_outlined,
                            'اتصال',
                            'خدمة العملاء',
                            AppColors.deerBlood50,
                            AppColors.deerBlood500, () {
                          Clipboard.setData(ClipboardData(text: phone));
                          showSnack(context, 'تم نسخ رقم خدمة العملاء: $phone');
                        }),
                    ]),
                  const Padding(
                      padding: EdgeInsets.only(top: 22, bottom: 10),
                      child: AppText('الأسئلة الشائعة',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800))),
                  DesignPanel(
                      padding: EdgeInsets.zero,
                      radius: 16,
                      child: Column(children: [
                        for (int i = 0; i < faqs.length; i++) ...[
                          InkWell(
                              onTap: () =>
                                  setState(() => open = open == i ? null : i),
                              child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Expanded(
                                              child: AppText(faqs[i].$1,
                                                  style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w700))),
                                          Icon(
                                              open == i
                                                  ? Icons.keyboard_arrow_up
                                                  : Icons.keyboard_arrow_down,
                                              size: 20,
                                              color: AppColors.textMuted),
                                        ]),
                                        if (open == i)
                                          Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 8),
                                              child: AppText(faqs[i].$2,
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      height: 1.7,
                                                      color: AppColors
                                                          .textMuted))),
                                      ]))),
                          if (i < faqs.length - 1) const Divider(height: 1),
                        ]
                      ])),
                  const Padding(
                      padding: EdgeInsets.only(top: 22, bottom: 10),
                      child: AppText('أرسل لنا رسالة',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800))),
                  TextField(
                      controller: message,
                      minLines: 4,
                      maxLines: 6,
                      decoration: designInput('اكتب استفسارك أو ملاحظتك هنا')),
                  const SizedBox(height: 14),
                  PrimaryButton(
                      label: 'إرسال',
                      height: 52,
                      onPressed: sending ? null : send),
                ]))));
  }
}

// ---------------------------------------------------------------------------
// Rate order
// ---------------------------------------------------------------------------

class RateOrderScreen extends StatefulWidget {
  final OrderRecord? order;
  const RateOrderScreen({super.key, this.order});
  @override
  State<RateOrderScreen> createState() => _RateOrderScreenState();
}

class _RateOrderScreenState extends State<RateOrderScreen> {
  int stars = 0;
  final comment = TextEditingController();
  final Set<String> tags = {};
  static const options = [
    'جودة اللحم',
    'سرعة التوصيل',
    'التغليف',
    'التقطيع',
    'تعامل المندوب'
  ];

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  String get label => switch (stars) {
        1 => 'سيئ',
        2 => 'مقبول',
        3 => 'جيد',
        4 => 'جيد جداً',
        5 => 'ممتاز',
        _ => 'اضغط على النجوم لتقييم طلبك'
      };

  bool submittingReview = false;

  Future<void> submit() async {
    if (submittingReview) return;
    final order = widget.order;
    if (order != null) {
      setState(() => submittingReview = true);
      try {
        await context
            .read<AppProvider>()
            .submitOrderRating(order, stars, comment.text.trim());
      } catch (_) {
        if (mounted) showSnack(context, 'تعذّر حفظ التقييم.');
        return;
      } finally {
        if (mounted) setState(() => submittingReview = false);
      }
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(const SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.deerBlood500,
        content: AppText('شكراً لتقييمك! رأيك يهمنا')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      body: ContentWidth(
          maxWidth: 720,
          child: SafeArea(
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                  children: [
                ScreenHeading(
                    title: 'تقييم الطلب', onBack: () => Navigator.pop(context)),
                const SizedBox(height: 10),
                const Center(
                    child: CircleAvatar(
                        radius: 36,
                        backgroundColor: AppColors.deerBlood50,
                        child: Text('🥩', style: TextStyle(fontSize: 34)))),
                const SizedBox(height: 14),
                Text(
                    widget.order == null
                        ? 'كيف كانت تجربتك؟'
                        : 'كيف كان طلب #${ArabicNumbers.convert(widget.order!.number)}؟',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (int i = 1; i <= 5; i++)
                    IconButton(
                        tooltip: '${ArabicNumbers.convert(i)} نجوم',
                        onPressed: () => setState(() => stars = i),
                        iconSize: 38,
                        icon: Icon(i <= stars ? Icons.star : Icons.star_border,
                            color: AppColors.gold)),
                ]),
                AppText(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textMuted)),
                const SizedBox(height: 20),
                const AppText('ما الذي أعجبك؟',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final t in options)
                    ChoiceChip(
                        label: Text(t, style: const TextStyle(fontSize: 12)),
                        selected: tags.contains(t),
                        showCheckmark: false,
                        selectedColor: AppColors.deerBlood50,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                            color: tags.contains(t)
                                ? AppColors.deerBlood500
                                : AppColors.borderSubtle),
                        labelStyle: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: tags.contains(t)
                                ? AppColors.deerBlood500
                                : AppColors.textPrimary),
                        onSelected: (v) =>
                            setState(() => v ? tags.add(t) : tags.remove(t))),
                ]),
                const SizedBox(height: 18),
                TextField(
                    controller: comment,
                    minLines: 3,
                    maxLines: 5,
                    decoration: designInput('أضف تعليقاً (اختياري)')),
                const SizedBox(height: 20),
                PrimaryButton(
                    label: 'إرسال التقييم',
                    height: 52,
                    onPressed: stars == 0 || submittingReview ? null : submit),
              ]))));
}

// ---------------------------------------------------------------------------
// Add / edit address
// ---------------------------------------------------------------------------

class AddressFormScreen extends StatefulWidget {
  final DeliveryAddress? existing;
  const AddressFormScreen({super.key, this.existing});
  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  static const types = [
    ('home', 'المنزل', Icons.home_outlined),
    ('work', 'العمل / المكتب', Icons.work_outline),
    ('chalet', 'الاستراحة / المزرعة', Icons.cabin_outlined),
    ('other', 'أخرى', Icons.place_outlined),
  ];
  late String type;
  late final TextEditingController details;
  late final TextEditingController city;

  /// The details as last filled by the app; anything else was typed by the customer.
  late String filledDetails;
  bool makeDefault = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    filledDetails = e?.address ?? '';
    // Server addresses have UUID ids, so match the saved label instead.
    type = e == null
        ? 'home'
        : types
            .firstWhere((t) => t.$1 == e.id || e.label.startsWith(t.$2),
                orElse: () => types.last)
            .$1;
    details = TextEditingController(text: filledDetails);
    latitude = e?.latitude;
    longitude = e?.longitude;
    city = TextEditingController(
        text: e?.city ?? context.read<AppProvider>().customerCity);
  }

  @override
  void dispose() {
    details.dispose();
    city.dispose();
    super.dispose();
  }

  bool saving = false;
  bool locating = false;
  double? latitude;
  double? longitude;
  bool locationNeedsSettings = false;

  Future<void> useCurrentLocation() async {
    if (locating) return;
    setState(() {
      locating = true;
      error = null;
      locationNeedsSettings = false;
    });
    try {
      final position = await currentDeviceLocation();
      if (!mounted) return;
      setState(() {
        latitude = position.latitude;
        longitude = position.longitude;
      });
      await fillAddress(position.latitude, position.longitude);
    } on DeviceLocationException catch (e) {
      if (mounted) {
        setState(() {
          error = e.message;
          locationNeedsSettings = e.openSettings;
        });
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> fillAddress(double latitude, double longitude) async {
    final cities = context.read<AppProvider>().deliveryCities;
    try {
      final found = await addressAt(latitude, longitude, cities);
      if (!mounted) return;
      setState(() {
        if (found.address.isNotEmpty && details.text == filledDetails) {
          details.text = filledDetails = found.address;
        }
        if (cities.isEmpty) return;
        city.text = found.city ?? '';
        if (found.city == null) {
          error = 'موقعك خارج مدن التوصيل. اختر مدينة التوصيل من القائمة.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() =>
            error = 'تم حفظ موقعك، لكن تعذّر جلب العنوان. اكتبه بالتفصيل.');
      }
    }
  }

  Future<void> save() async {
    if (saving) return;
    if (details.text.trim().length < 5) {
      setState(() => error = 'يرجى كتابة تفاصيل العنوان (الحي والشارع)');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final app = context.read<AppProvider>();
    if (app.accountApi != null && city.text.trim().isEmpty) {
      setState(() {
        error = 'اختر مدينة التوصيل.';
        saving = false;
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final label = types.firstWhere((t) => t.$1 == type).$2;
    final e = widget.existing;
    try {
      await app.saveDeliveryAddress(
        DeliveryAddress(
          id: e?.id ?? 'addr_${DateTime.now().microsecondsSinceEpoch}',
          label: label,
          address: details.text.trim(),
          city: city.text.trim(),
          recipientName: e?.recipientName,
          phone: e?.phone,
          latitude: latitude,
          longitude: longitude,
        ),
        editing: e != null,
        makeDefault: makeDefault,
      );
    } catch (_) {
      if (mounted) {
        setState(() => error = app.authenticated
            ? 'تعذّر حفظ العنوان.'
            : 'سجّل دخولك لحفظ العنوان.');
      }
      return;
    } finally {
      if (mounted) setState(() => saving = false);
    }
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.deerBlood500,
        content: Text(e == null ? 'تمت إضافة العنوان' : 'تم تحديث العنوان')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
          body: SafeArea(
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                  children: [
            ScreenHeading(
                title: widget.existing == null
                    ? 'تفاصيل العنوان'
                    : 'تعديل العنوان',
                onBack: () => Navigator.pop(context)),
            const AppText('نوع العنوان',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            for (final t in types)
              ChoiceTile(
                  title: t.$2,
                  leading: Icon(t.$3, size: 20, color: AppColors.deerBlood500),
                  selected: type == t.$1,
                  onTap: () => setState(() => type = t.$1)),
            const SizedBox(height: 12),
            if (context.read<AppProvider>().accountApi != null) ...[
              if (context.watch<AppProvider>().deliveryCities.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: context
                          .read<AppProvider>()
                          .deliveryCities
                          .contains(city.text)
                      ? city.text
                      : null,
                  decoration: designInput('المدينة'),
                  items: [
                    for (final name
                        in context.read<AppProvider>().deliveryCities)
                      DropdownMenuItem(value: name, child: Text(name)),
                  ],
                  onChanged: (value) => setState(() => city.text = value ?? ''),
                )
              else
                TextField(controller: city, decoration: designInput('المدينة')),
              const SizedBox(height: 12),
            ],
            const AppText('العنوان بالتفصيل',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            TextField(
                controller: details,
                minLines: 2,
                maxLines: 4,
                onChanged: (_) {
                  if (error != null) setState(() => error = null);
                },
                decoration: designInput('الحي، الشارع، رقم المبنى',
                    icon: Icons.location_on_outlined)),
            const SizedBox(height: 10),
            OutlinedButton.icon(
                onPressed: locating ? null : useCurrentLocation,
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.deerBlood500,
                    side: const BorderSide(color: AppColors.deerBlood500),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
                icon: locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(latitude == null
                        ? Icons.my_location
                        : Icons.check_circle_outline),
                label: AppText(
                    locating
                        ? 'جارٍ تحديد موقعك…'
                        : latitude == null
                            ? 'استخدم موقعي الحالي'
                            : 'تم تحديد موقعك على الخريطة',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700))),
            if (error != null)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error!,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.error))),
            if (locationNeedsSettings)
              const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                      onPressed: Geolocator.openAppSettings,
                      child: AppText('فتح إعدادات التطبيق'))),
            if (widget.existing == null)
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.deerBlood500,
                  title: const AppText('تعيين كعنوان افتراضي',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  value: makeDefault,
                  onChanged: (v) => setState(() => makeDefault = v)),
            const SizedBox(height: 16),
            PrimaryButton(
                label:
                    widget.existing == null ? 'حفظ العنوان' : 'حفظ التعديلات',
                height: 52,
                onPressed: saving ? null : save),
          ])));
}
