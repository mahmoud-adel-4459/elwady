import 'dart:math' as math;

import '../widgets/app_content_widgets.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../providers/app_provider.dart';
import '../widgets/design_widgets.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  late final List<TextEditingController> controllers;
  late final List<FocusNode> focuses;
  int seconds = 60;
  bool busy = false;
  Timer? timer;
  String? error;
  @override
  void initState() {
    super.initState();
    final length = context.read<AppProvider>().otpLength;
    controllers = List.generate(length, (_) => TextEditingController());
    focuses = List.generate(length, (_) => FocusNode());
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && seconds > 0) setState(() => seconds--);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    for (final c in controllers) {
      c.dispose();
    }
    for (final f in focuses) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> verify() async {
    if (busy) return;
    if (controllers.any((c) => c.text.isEmpty)) {
      setState(() => error = 'يرجى إدخال رمز التحقق كاملاً');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await context.read<AppProvider>().verifyPhoneCode(
          controllers.map((controller) => controller.text).join());
    } catch (_) {
      if (mounted) {
        setState(() =>
            error = 'تعذّر التحقق من الرمز. تأكد منه أو اطلب رمزًا جديدًا.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resend() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await context.read<AppProvider>().resendPhoneCode();
      if (mounted) setState(() => seconds = 60);
    } catch (_) {
      if (mounted) setState(() => error = 'تعذّرت إعادة إرسال الرمز.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = context.watch<AppProvider>().phoneForOtp;
    return AuthShell(
      header: IconButton(
          tooltip: 'رجوع',
          onPressed: busy
              ? null
              : () => context.read<AppProvider>().setFlow(AppFlow.login),
          style: IconButton.styleFrom(backgroundColor: AppColors.surfaceMuted),
          icon: const Icon(Icons.arrow_forward, size: 20)),
      child: Column(children: [
        const AppText('أدخل رمز التحقق',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        Text('أدخل رمز التحقق المكوّن من ${controllers.length} أرقام',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 14, height: 1.6, color: AppColors.textMuted)),
        Text(phone.startsWith('+') ? phone : '+966 $phone',
            textDirection: TextDirection.ltr,
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.deerBlood500)),
        const SizedBox(height: 36),
        LayoutBuilder(
            builder: (context, constraints) => Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                        controllers.length,
                        (i) => Padding(
                            padding: EdgeInsets.only(
                                right: i < controllers.length - 1 ? 8 : 0),
                            child: SizedBox(
                                // Never wider than the form column (tablets), same as before on phones.
                                width: (math.min(
                                            MediaQuery.sizeOf(context).width -
                                                100,
                                            constraints.maxWidth -
                                                8 * (controllers.length - 1)) /
                                        controllers.length)
                                    .clamp(28.0, 62.0),
                                height: 64,
                                child: TextField(
                                  controller: controllers[i],
                                  focusNode: focuses[i],
                                  autofocus: i == 0,
                                  textAlign: TextAlign.center,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(1)
                                  ],
                                  style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF741018)),
                                  decoration: designInput('').copyWith(
                                      contentPadding: EdgeInsets.zero),
                                  onChanged: (v) {
                                    setState(() => error = null);
                                    if (v.isNotEmpty &&
                                        i < controllers.length - 1) {
                                      focuses[i + 1].requestFocus();
                                    }
                                    if (v.isEmpty && i > 0) {
                                      focuses[i - 1].requestFocus();
                                    }
                                    if (controllers
                                        .every((c) => c.text.isNotEmpty)) {
                                      verify();
                                    }
                                  },
                                ))))))),
        const SizedBox(height: 20),
        if (error != null)
          Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(error!,
                  style:
                      const TextStyle(fontSize: 12, color: AppColors.error))),
        if (seconds > 0)
          Text('إعادة إرسال الرمز بعد 00:${seconds.toString().padLeft(2, '0')}',
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted))
        else
          TextButton(
              onPressed: busy ? null : resend,
              child: const AppText('إعادة إرسال الرمز الآن')),
        const SizedBox(height: 32),
        PrimaryButton(label: 'تأكيد ومتابعة', onPressed: busy ? null : verify),
      ]),
    );
  }
}
