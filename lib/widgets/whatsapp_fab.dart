import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import 'external_links.dart';

/// Floating WhatsApp button that opens a chat with the store.
class WhatsAppFab extends StatelessWidget {
  const WhatsAppFab({super.key});

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AppProvider>().contact.containsKey('whatsapp')) {
      return const SizedBox.shrink();
    }
    return Semantics(
        button: true,
        label: 'تواصل عبر واتساب',
        child: Material(
            color: const Color(0xFF25D366),
            shape: const CircleBorder(),
            elevation: 6,
            child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => openWhatsApp(context),
                child: SizedBox(
                    width: 54,
                    height: 54,
                    child: Padding(
                        padding: const EdgeInsets.all(13),
                        child:
                            SvgPicture.asset('assets/images/whatsapp.svg'))))));
  }
}
