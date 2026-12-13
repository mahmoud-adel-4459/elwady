import 'app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/constants/contact.dart';

/// Floating WhatsApp button that opens a chat with the store.
class WhatsAppFab extends StatelessWidget {
  const WhatsAppFab({super.key});

  Future<void> _open(BuildContext context) async {
    if (kWhatsAppNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: AppText('رقم الواتساب غير مضبوط')));
      return;
    }
    final opened = await launchUrl(Uri.parse('https://wa.me/$kWhatsAppNumber'),
        mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: AppText('تعذّر فتح واتساب')));
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      label: 'تواصل عبر واتساب',
      child: Material(
          color: const Color(0xFF25D366),
          shape: const CircleBorder(),
          elevation: 6,
          child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _open(context),
              child: SizedBox(
                  width: 54,
                  height: 54,
                  child: Padding(
                      padding: const EdgeInsets.all(13),
                      child:
                          SvgPicture.asset('assets/images/whatsapp.svg'))))));
}
