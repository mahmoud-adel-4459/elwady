import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants/contact.dart';
import '../providers/app_provider.dart';
import 'app_content_widgets.dart';

Future<void> _open(BuildContext context, String url, String failure) async {
  var opened = false;
  try {
    opened =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    // Reported below like any other failure.
  }
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: AppText(failure)));
  }
}

Future<void> openWhatsApp(BuildContext context) => _open(
    context,
    'https://wa.me/${context.read<AppProvider>().contact['whatsapp']}',
    'تعذّر فتح واتساب');

Future<void> openSocialPage(BuildContext context, String url) =>
    _open(context, url, 'تعذّر فتح الرابط');

Future<void> openPrivacyPolicy(BuildContext context) =>
    _open(context, kPrivacyPolicyUrl, 'تعذّر فتح سياسة الخصوصية');

class PrivacyPolicyButton extends StatelessWidget {
  const PrivacyPolicyButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
      onPressed: () => openPrivacyPolicy(context),
      child: const AppText('سياسة الخصوصية',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.underline)));
}
