import '../widgets/app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../data/device_location.dart';
import '../providers/app_provider.dart';

class LocationPermissionScreen extends StatelessWidget {
  const LocationPermissionScreen({super.key});
  @override
  Widget build(BuildContext context) {
    // Either answer counts: the screen is not shown again on this device.
    void finish() => context.read<AppProvider>().completeLocationPrompt();

    /// Shows the real system prompt; the app continues whatever the answer.
    Future<void> allow() async {
      try {
        await requestLocationPermission();
      } catch (_) {
        // Location is optional; the customer can still type the address.
      }
      if (context.mounted) finish();
    }

    return Scaffold(
        body: Stack(fit: StackFit.expand, children: [
      Image.asset('assets/images/product_2.jpg', fit: BoxFit.cover),
      const ColoredBox(color: Color(0x52000000)),
      Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 290),
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ColoredBox(
                        color: const Color(0xF5FAFAFA),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          const Padding(
                              padding: EdgeInsets.fromLTRB(16, 20, 16, 16),
                              child: Column(children: [
                                CircleAvatar(
                                    radius: 22,
                                    backgroundColor: AppColors.deerBlood50,
                                    child: Icon(Icons.location_on_outlined,
                                        color: AppColors.deerBlood500,
                                        size: 22)),
                                SizedBox(height: 12),
                                AppText('تحديد موقع التوصيل',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 16,
                                        height: 1.5,
                                        fontWeight: FontWeight.w800)),
                                SizedBox(height: 6),
                                AppText(
                                    'نستخدم موقعك لعرض المنتجات المتاحة في منطقتك وتحديد إمكانية التوصيل لعنوانك.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 12,
                                        height: 1.6,
                                        color: Color(0xFF55504D))),
                              ])),
                          for (final (label, onPressed, primary) in [
                            ('السماح بالوصول للموقع', allow, true),
                            ('لاحقًا', finish, false),
                          ])
                            Container(
                                width: double.infinity,
                                decoration: const BoxDecoration(
                                    border: Border(
                                        top: BorderSide(
                                            color: Color(0x2E3C3C43)))),
                                child: TextButton(
                                    onPressed: onPressed,
                                    style: TextButton.styleFrom(
                                        foregroundColor: primary
                                            ? AppColors.deerBlood500
                                            : AppColors.textMuted,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 13)),
                                    child: AppText(label,
                                        style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: primary
                                                ? FontWeight.w700
                                                : FontWeight.w500)))),
                        ]))),
              ))),
    ]));
  }
}
