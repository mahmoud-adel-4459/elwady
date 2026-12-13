import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/constants/colors.dart';
import '../providers/app_provider.dart';
import 'app_content_widgets.dart';

/// The customer's uploaded photo, or [fallback] when there is none or it
/// fails to load.
class CustomerAvatar extends StatelessWidget {
  const CustomerAvatar({
    super.key,
    required this.radius,
    required this.backgroundColor,
    required this.fallback,
  });

  final double radius;
  final Color backgroundColor;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final url = context.watch<AppProvider>().customerAvatarUrl;
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      foregroundImage: url == null ? null : NetworkImage(url),
      onForegroundImageError: url == null ? null : (_, __) {},
      child: fallback,
    );
  }
}

/// Gallery / camera / remove sheet for the profile photo.
Future<void> editCustomerAvatar(BuildContext context) async {
  final app = context.read<AppProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final action = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheet) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const AppText('صورة الحساب',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const AppText('اختيار من المعرض'),
            onTap: () => Navigator.pop(sheet, 'gallery')),
        ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const AppText('التقاط صورة'),
            onTap: () => Navigator.pop(sheet, 'camera')),
        if (app.customerAvatarUrl != null)
          ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.error),
              title: const AppText('حذف الصورة',
                  style: TextStyle(color: AppColors.error)),
              onTap: () => Navigator.pop(sheet, 'remove')),
      ]),
    ),
  );
  if (action == null) return;
  try {
    if (action == 'remove') {
      await app.removeAvatar();
      messenger.showSnackBar(
          const SnackBar(content: AppText('تم حذف صورة الحساب.')));
      return;
    }
    final file = await ImagePicker().pickImage(
      source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (file == null) return;
    await app.updateAvatar(await file.readAsBytes(), file.name);
    messenger.showSnackBar(
        const SnackBar(content: AppText('تم تحديث صورة الحساب.')));
  } on Exception {
    messenger.showSnackBar(
        const SnackBar(content: AppText('تعذّر تحديث الصورة. حاول مرة أخرى.')));
  }
}
