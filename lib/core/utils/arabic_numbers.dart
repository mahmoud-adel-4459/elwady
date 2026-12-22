import 'package:intl/intl.dart';

/// The app shows English digits everywhere, including its Arabic texts.
class ArabicNumbers {
  /// Dates, including the calendar dialog, use Arabic digits unless told not to.
  static void useEnglishDates() =>
      DateFormat.useNativeDigitsByDefaultFor('ar', false);

  static String convert(dynamic input) =>
      input == null ? '' : toEnglish(input.toString());

  static String toEnglish(String text) => text.replaceAllMapped(
        RegExp(r'[٠-٩۰-۹]'),
        (match) {
          final digit = match[0]!.codeUnitAt(0);
          return (digit - (digit >= 0x06F0 ? 0x06F0 : 0x0660)).toString();
        },
      );
}
