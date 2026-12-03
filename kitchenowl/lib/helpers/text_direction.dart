import 'dart:ui' show TextDirection;

import 'package:intl/intl.dart' show Bidi;

/// Direction of the first strongly directional character in [text],
/// or null (inherit the ambient direction) if there is none.
TextDirection? textDirectionOf(String text) => Bidi.startsWithRtl(text)
    ? TextDirection.rtl
    : Bidi.startsWithLtr(text)
        ? TextDirection.ltr
        : null;
