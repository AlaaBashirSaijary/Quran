import 'dart:convert';

import 'package:flutter/services.dart';

/// A text with where it comes from.
class SourcedText {
  const SourcedText(this.text, this.source);

  final String text;
  final String source;
}

const riyadAsset = 'assets/content/riyad.json';

/// What each of the three is recognised by in Riyad as-Salihin.
const _wanted = [
  ('إذا دخل العشر الأواخر', 'أحيا'),
  ('تحروا ليلة القدر في الوتر', ''),
  ('اللهم إنك عفو تحب العفو', ''),
];

/// The hadiths of the last ten nights, taken word for word from the bundled
/// Riyad as-Salihin (never written from memory): the Prophet's way in the
/// last ten, the odd nights, and the du‘a for the Night of Qadr.
Future<List<SourcedText>> loadLastTenTexts({Future<String> Function()? loader}) async {
  final raw = await (loader ?? () => rootBundle.loadString(riyadAsset))();
  final json = jsonDecode(raw) as Map<String, dynamic>;
  final all = <String>[
    for (final book in json['books'] as List) ...[for (final h in (book as Map<String, dynamic>)['hadiths'] as List) h as String],
  ];
  final source = '${json['title']}، ${json['author']}';
  final found = <SourcedText>[];
  for (final (a, b) in _wanted) {
    for (final h in all) {
      if (h.contains(a) && (b.isEmpty || h.contains(b))) {
        found.add(SourcedText(h.trim(), source));
        break;
      }
    }
  }
  return found;
}
