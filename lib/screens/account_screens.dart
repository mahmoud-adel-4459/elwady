import '../widgets/app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../data/account_api.dart';
import '../providers/app_provider.dart';
import '../providers/loyalty_provider.dart';
import '../models/delivery_address.dart';
import '../widgets/customer_avatar.dart';
import '../widgets/design_widgets.dart';
import '../widgets/store_widgets.dart';
import 'flow_screens.dart';
import '../core/utils/responsive.dart';

Future<void> selectDeliveryAddress(
    BuildContext context, DeliveryAddress address) async {
  final app = context.read<AppProvider>();
  if (app.currentAddress.id == address.id) return;
  if (app.cartItems.isNotEmpty) {
    final confirmed = await showDialog<bool>(
        context: context,
        barrierColor: const Color(0x73000000),
        builder: (dialogContext) => Dialog(
              insetPadding: const EdgeInsets.all(24),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const CircleAvatar(
                        radius: 22,
                        backgroundColor: Color(0xFFFFF4DC),
                        child: Icon(Icons.warning_amber,
                            color: Color(0xFFF59A23), size: 22)),
                    const SizedBox(height: 12),
                    const AppText('تأكيد تغيير العنوان',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    const AppText(
                        'في حالة تغيير العنوان سيؤثر ذلك على بعض منتجاتك في السلة، حسب المتوفر في منطقتك الجديدة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12,
                            height: 1.7,
                            color: Color(0xFF55504D))),
                    const SizedBox(height: 18),
                    Row(children: [
                      Expanded(
                          child: PrimaryButton(
                              label: 'تغيير العنوان',
                              height: 42,
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: PrimaryButton(
                              label: 'إلغاء',
                              height: 42,
                              outlined: true,
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false))),
                    ]),
                  ])),
            ));
    if (confirmed != true) return;
  }
  if (!context.mounted) return;
  try {
    await app.chooseDeliveryAddress(address);
  } catch (_) {
    if (context.mounted) {
      showSnack(context, 'عنوان التوصيل غير متاح للسلة الحالية.');
    }
  }
}

Future<void> showAddresses(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => const AddressesSheet());

class AddressesSheet extends StatelessWidget {
  const AddressesSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    return ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
        child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(children: [
              Row(children: [
                const Expanded(
                    child: AppText('العناوين',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800))),
                IconButton(
                    tooltip: 'إغلاق',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 20))
              ]),
              for (final address in app.addresses)
                Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: address.id == app.currentAddress.id
                                    ? const Color(0xFF2F80ED)
                                    : const Color(0xFFE9E3E3),
                                width: address.id == app.currentAddress.id
                                    ? 1.5
                                    : 1)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                    child: Text(
                                        address.label
                                            .replaceAll(' (الافتراضي)', ''),
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted))),
                                if (address.id == app.currentAddress.id)
                                  const AppText('العنوان الأساسي',
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF2F6FD1)))
                              ]),
                              const SizedBox(height: 6),
                              Text(address.address,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800)),
                              const AppText('الرياض، المملكة العربية السعودية',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted)),
                              const SizedBox(height: 10),
                              InkWell(
                                  onTap: () =>
                                      selectDeliveryAddress(context, address),
                                  child: Row(children: [
                                    Icon(
                                        address.id == app.currentAddress.id
                                            ? Icons.check_circle
                                            : Icons.radio_button_unchecked,
                                        size: 14,
                                        color: const Color(0xFF2F6FD1)),
                                    const SizedBox(width: 4),
                                    Expanded(
                                        child: Text(
                                            address.id == app.currentAddress.id
                                                ? 'معين كعنوان افتراضي'
                                                : 'تعيين كعنوان افتراضي',
                                            style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700))),
                                  ])),
                              const SizedBox(height: 6),
                              Row(children: [
                                _AddressAction(
                                    icon: Icons.edit_outlined,
                                    label: 'تعديل',
                                    onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute<void>(
                                            builder: (_) => AddressFormScreen(
                                                existing: address)))),
                                const SizedBox(width: 16),
                                _AddressAction(
                                    icon: Icons.delete_outline,
                                    label: 'حذف',
                                    onTap: () async {
                                      if (app.accountApi == null &&
                                          app.addresses.length <= 1) {
                                        showSnack(context,
                                            'لا يمكن حذف العنوان الوحيد المحفوظ');
                                        return;
                                      }
                                      final ok = await confirmDialog(context,
                                          title: 'حذف العنوان',
                                          message:
                                              'هل تريد حذف هذا العنوان من عناوينك المحفوظة؟',
                                          confirmLabel: 'حذف',
                                          destructive: true,
                                          icon: Icons.delete_outline);
                                      if (ok && context.mounted) {
                                        try {
                                          await app.deleteDeliveryAddress(
                                              address.id);
                                        } catch (_) {
                                          if (context.mounted) {
                                            showSnack(
                                                context, 'تعذّر حذف العنوان.');
                                          }
                                        }
                                      }
                                    }),
                              ]),
                            ]))),
              const SizedBox(height: 6),
              PrimaryButton(
                  label: '+ إضافة عنوان جديد',
                  height: 50,
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => const LocationPickerScreen()))),
            ])));
  }
}

class LocationPickerScreen extends StatelessWidget {
  const LocationPickerScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
          body: Stack(fit: StackFit.expand, children: [
        Image.asset('assets/images/product_2.jpg', fit: BoxFit.cover),
        Align(
            alignment: Alignment.topCenter,
            child: Container(
                decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.vertical(bottom: Radius.circular(22))),
                child: SafeArea(
                    bottom: false,
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          ScreenHeading(
                              title: 'اختر منطقة التوصيل',
                              fontSize: 17,
                              onBack: () => Navigator.pop(context)),
                          TextField(
                              decoration: designInput('ابحث عن حيك أو مدينتك',
                                  icon: Icons.search)),
                          const SizedBox(height: 10),
                          const DesignPanel(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              radius: 12,
                              child: Row(children: [
                                Icon(Icons.location_on_outlined,
                                    size: 14, color: AppColors.deerBlood700),
                                SizedBox(width: 6),
                                Expanded(
                                    child: AppText(
                                        'موقعك الحالي: حي الياسمين، الرياض',
                                        style: TextStyle(fontSize: 12)))
                              ])),
                        ]))))),
        const Center(
            child: Icon(Icons.location_on,
                size: 44, color: AppColors.deerBlood700)),
        Positioned(
            left: 20,
            bottom: 96,
            child: IconButton(
                tooltip: 'موقعي',
                onPressed: () => showSnack(
                    context, 'تم تحديد موقعك الحالي: حي الياسمين، الرياض'),
                style: IconButton.styleFrom(backgroundColor: Colors.white),
                icon: const Icon(Icons.navigation_outlined, size: 18))),
        Positioned(
            left: 20,
            right: 20,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
            child: PrimaryButton(
                label: 'تأكيد المنطقة',
                height: 52,
                onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => const AddressFormScreen())))),
      ]));
}

class PersonalInfoScreen extends StatelessWidget {
  const PersonalInfoScreen({super.key});

  Future<void> _editField(BuildContext context, String label, String value,
      Future<void> Function(String) save,
      {required bool isEmail}) async {
    var draft = value;
    var saving = false;
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> submit() async {
            if (saving) return;
            if (!isEmail && draft.trim().isEmpty) {
              setDialogState(() => error = 'اكتب الاسم الكامل.');
              return;
            }
            setDialogState(() {
              saving = true;
              error = null;
            });
            try {
              await save(draft.trim());
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } catch (failure) {
              if (!dialogContext.mounted) return;
              setDialogState(() {
                saving = false;
                error = switch (failure) {
                  AccountApiException(status: 401) => 'سجّل الدخول مرة أخرى.',
                  AccountApiException(status: 422) when isEmail =>
                    'البريد غير صالح أو مستخدم في حساب آخر.',
                  AccountApiException(status: 422) =>
                    'راجع الاسم وحاول مرة أخرى.',
                  _ => 'تعذّر الحفظ. حاول مرة أخرى.',
                };
              });
            }
          }

          return AlertDialog(
            title: AppText(label),
            content: TextFormField(
              initialValue: value,
              autofocus: true,
              enabled: !saving,
              keyboardType:
                  isEmail ? TextInputType.emailAddress : TextInputType.name,
              textDirection: isEmail ? TextDirection.ltr : TextDirection.rtl,
              decoration: InputDecoration(errorText: error),
              onChanged: (text) => draft = text,
              onFieldSubmitted: (_) => submit(),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const AppText('إلغاء'),
              ),
              TextButton(
                  onPressed: saving ? null : submit,
                  child: const AppText('حفظ')),
            ],
          );
        },
      ),
    );
    if (saved == true && context.mounted) showSnack(context, 'تم حفظ التعديل.');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final canEdit = app.accountApi == null || app.authenticated;
    Widget field(String label, String value, IconData icon,
            Future<void> Function(String)? save,
            {bool ltr = false, bool isEmail = false}) =>
        ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: CircleAvatar(
              radius: 17,
              backgroundColor: const Color(0xFFF6EEEE),
              child: Icon(icon, size: 16, color: AppColors.deerBlood500)),
          title: AppText(label,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
          subtitle: Text(value,
              textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
              textAlign: TextAlign.right,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          trailing: IconButton(
              tooltip: 'تعديل $label',
              icon: const Icon(Icons.edit_outlined, size: 15),
              onPressed: !canEdit || save == null
                  ? null
                  : () => _editField(context, label, value, save,
                      isEmail: isEmail)),
        );
    return Scaffold(
        body: SafeArea(
            child: ContentWidth(
                maxWidth: 720,
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                    children: [
                      ScreenHeading(
                          title: 'المعلومات الشخصية',
                          onBack: () => Navigator.pop(context)),
                      Center(
                          child: Tooltip(
                              message: 'تغيير صورة الحساب',
                              child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: app.authenticated
                                      ? () => editCustomerAvatar(context)
                                      : null,
                                  child:
                                      Stack(clipBehavior: Clip.none, children: [
                                    const CustomerAvatar(
                                        radius: 42,
                                        backgroundColor: AppColors.deerBlood50,
                                        fallback: Text('🧑‍🍳',
                                            style: TextStyle(fontSize: 44))),
                                    if (app.authenticated)
                                      const PositionedDirectional(
                                          bottom: 0,
                                          end: 0,
                                          child: CircleAvatar(
                                              radius: 14,
                                              backgroundColor:
                                                  AppColors.deerBlood500,
                                              child: Icon(
                                                  Icons.photo_camera_outlined,
                                                  size: 15,
                                                  color: Colors.white))),
                                  ])))),
                      const SizedBox(height: 8),
                      Text(app.customerName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 18),
                      if (!canEdit)
                        const Center(
                            child: AppText('سجّل الدخول لتعديل بيانات حسابك.')),
                      DesignPanel(
                          padding: EdgeInsets.zero,
                          radius: 16,
                          child: Material(
                              type: MaterialType.transparency,
                              child: Column(children: [
                                field(
                                    'الاسم الكامل',
                                    app.customerName,
                                    Icons.person_outline,
                                    (v) => app.saveAccountProfile(name: v)),
                                const Divider(height: 1),
                                field(
                                    'البريد الإلكتروني',
                                    app.customerEmail,
                                    Icons.mail_outline,
                                    (v) => app.saveAccountProfile(email: v),
                                    isEmail: true,
                                    ltr: true),
                                const Divider(height: 1),
                                field(
                                    'رقم الهاتف',
                                    app.customerPhone,
                                    Icons.phone_outlined,
                                    app.accountApi == null
                                        ? (v) async =>
                                            app.updateProfile(phone: v)
                                        : null,
                                    ltr: true),
                              ]))),
                      const SizedBox(height: 14),
                      DesignPanel(
                          padding: EdgeInsets.zero,
                          radius: 16,
                          child: Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                  onTap: () async {
                                    final ok = await confirmDialog(context,
                                        title: 'حذف الحساب',
                                        message: app.accountApi == null
                                            ? 'سيتم حذف حسابك وبياناتك وطلباتك نهائياً ولا يمكن التراجع عن ذلك.'
                                            : 'سيتم حذف بياناتك الشخصية وعناوينك ونقاطك نهائياً. تبقى الفواتير محفوظة بدون بياناتك كما يتطلب النظام.',
                                        confirmLabel: 'حذف نهائي',
                                        destructive: true,
                                        icon: Icons.person_remove_outlined);
                                    if (!ok || !context.mounted) return;
                                    final loyalty =
                                        context.read<LoyaltyProvider>();
                                    final navigator = Navigator.of(context);
                                    try {
                                      await app.deleteAccount();
                                    } on AccountApiException catch (error) {
                                      if (!context.mounted) return;
                                      showSnack(
                                          context,
                                          error.status == 409 &&
                                                  error.message != null
                                              ? error.message!
                                              : 'تعذّر حذف الحساب. حاول مرة أخرى.');
                                      return;
                                    } on StateError {
                                      if (!context.mounted) return;
                                      showSnack(context,
                                          'انتظر حتى ينتهي تحديث السلة ثم حاول مرة أخرى.');
                                      return;
                                    } on Exception {
                                      if (!context.mounted) return;
                                      showSnack(context,
                                          'تعذّر حذف الحساب. تحقق من الاتصال وحاول مرة أخرى.');
                                      return;
                                    }
                                    navigator.popUntil((r) => r.isFirst);
                                    await loyalty.clear();
                                  },
                                  leading: const Icon(
                                      Icons.person_remove_outlined,
                                      color: AppColors.deerBlood500),
                                  title: const AppText('حذف الحساب',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted)),
                                  subtitle: const AppText('حذف نهائي للحساب',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800)),
                                  trailing: const Icon(Icons.chevron_left,
                                      size: 16)))),
                    ]))));
  }
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final products =
        app.products.where((p) => app.wishlist.contains(p.id)).toList();
    return Scaffold(
        body: SafeArea(
            child: ContentWidth(
                maxWidth: 1100,
                child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                    child: Column(children: [
                      ScreenHeading(
                          title: 'المفضلة',
                          onBack: () => Navigator.pop(context)),
                      Align(
                          alignment: Alignment.centerRight,
                          child: Text('${products.length} منتجات متاحة',
                              style: const TextStyle(
                                  fontSize: 12, color: AppColors.textMuted))),
                      const SizedBox(height: 10),
                      StoreProductGrid(products: products),
                    ])))));
  }
}

class _AddressAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _AddressAction(
      {required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: AppColors.deerBlood500),
            const SizedBox(width: 4),
            AppText(label,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.deerBlood500)),
          ])));
}
