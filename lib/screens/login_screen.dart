import '../widgets/app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../providers/app_provider.dart';
import '../widgets/design_widgets.dart';
import '../widgets/external_links.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phone = TextEditingController();
  static const _dialCode = '+966';
  static final _saudiMobile = RegExp(r'^(?:\+?966|00966|0)?(5[0-9]{8})$');
  String? error;
  @override
  void dispose() {
    phone.dispose();
    super.dispose();
  }

  bool sending = false;

  Future<void> submit() async {
    if (sending) return;
    final normalized = phone.text.replaceAllMapped(RegExp('[٠-٩۰-۹]'), (match) {
      final digit = match[0]!.codeUnitAt(0);
      return (digit - (digit < 0x6f0 ? 0x660 : 0x6f0)).toString();
    }).replaceAll(RegExp(r'[\s()-]'), '');
    final mobile = _saudiMobile.firstMatch(normalized)?.group(1);
    if (mobile == null) {
      setState(() => error = 'أدخل رقم جوال سعودي صحيح، مثل 5X XXX XXXX.');
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    try {
      await context.read<AppProvider>().requestPhoneCode(mobile, _dialCode);
    } catch (_) {
      if (mounted) setState(() => error = 'تعذّر إرسال الرمز. جرّب مرة أخرى.');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
        header: TextButton(
            onPressed: () => context.read<AppProvider>().continueAfterSignIn(),
            style: TextButton.styleFrom(
                backgroundColor: AppColors.surfaceMuted,
                foregroundColor: const Color(0xFF66615E),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 18)),
            child: const AppText('زائر',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
        child: Column(children: [
          const Padding(
              padding: EdgeInsets.fromLTRB(0, 20, 0, 28),
              child: AppLogo('assets/images/logo_alwadi_burgundy.png',
                  width: 150)),
          const AppText('تسجيل الدخول',
              style: TextStyle(
                  fontSize: 24, height: 1.3, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const AppText('أدخل رقم الجوال للمتابعة واستلام رمز التحقق السريع',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14, height: 1.6, color: AppColors.textMuted)),
          const SizedBox(height: 32),
          const Align(
              alignment: Alignment.centerRight,
              child: AppText('رقم الجوال',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
          const SizedBox(height: 8),
          Container(
              height: 54,
              decoration: BoxDecoration(
                  color: const Color(0xFFFAFAF8),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: error != null
                          ? AppColors.error
                          : const Color(0xFFE2DCDC),
                      width: 1.5)),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(children: [
                    Semantics(
                        label: 'المملكة العربية السعودية',
                        child: SvgPicture.asset('assets/images/flag_SA.svg',
                            width: 24, height: 16)),
                    const SizedBox(width: 6),
                    const Text(_dialCode,
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    const SizedBox(
                        height: 24, child: VerticalDivider(width: 1)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: phone,
                            keyboardType: TextInputType.phone,
                            autofillHints: const [
                              AutofillHints.telephoneNumber
                            ],
                            onChanged: (_) => setState(() => error = null),
                            onSubmitted: (_) => submit(),
                            style: const TextStyle(fontSize: 15),
                            decoration: const InputDecoration(
                                hintText: '5X XXX XXXX',
                                border: InputBorder.none,
                                isDense: true))),
                  ]))),
          if (error != null)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(error!,
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.error))),
          const Padding(
              padding: EdgeInsets.only(top: 18),
              child: AppText(
                  'بمتابعتك أنت توافق على الشروط والأحكام و سياسة الخصوصية',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12, height: 1.6, color: AppColors.textMuted))),
          const PrivacyPolicyButton(),
          const SizedBox(height: 12),
          PrimaryButton(label: 'التالي', onPressed: sending ? null : submit),
        ]),
      );
}
