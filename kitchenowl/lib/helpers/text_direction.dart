import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show Bidi;

/// Direction of the first strongly directional character in [text].
/// Without one (e.g. empty), right-to-left if any of the user's system
/// languages is right-to-left, so the cursor starts on that side;
/// otherwise null (inherit the ambient direction).
TextDirection? textDirectionOf(String text) {
  if (Bidi.startsWithRtl(text)) return TextDirection.rtl;
  if (Bidi.startsWithLtr(text)) return TextDirection.ltr;
  // The keyboard language is not exposed, so the system languages stand in.
  return WidgetsBinding.instance.platformDispatcher.locales
          .any((l) => Bidi.isRtlLanguage(l.toLanguageTag()))
      ? TextDirection.rtl
      : null;
}
