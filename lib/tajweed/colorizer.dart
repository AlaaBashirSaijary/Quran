import 'package:flutter/painting.dart';

/// The rules that can be read straight off the marks of the Uthmani text,
/// with no judgement about what is said. A simplified set: it does not mark
/// ikhfa, idgham, the kinds of madd, or what is read at a stop.
enum ColorRule {
  /// Qalqala: ق ط ب ج د carrying a sukun.
  qalqala,

  /// Ghunna: ن or م with a shadda.
  ghunna,

  /// Iqlab: the small meem written above the noon or tanween.
  iqlab,

  /// Madd: a letter carrying the maddah sign.
  madd,
}

/// A piece of text and the rule it follows (null for plain text).
class TajweedSpan {
  const TajweedSpan(this.text, this.rule);

  final String text;
  final ColorRule? rule;
}

const _qalqalaLetters = 'قطبجد';
const _sukun = 0x06E1; // ۡ in the Uthmani text
const _sukunPlain = 0x0652; // ْ
const _shadda = 0x0651;
const _smallMeem = 0x06E2; // ۢ
const _maddah = 0x0653;

/// Whether [rune] is a mark that sits on the letter before it.
bool _isMark(int rune) =>
    (rune >= 0x064B && rune <= 0x065F) ||
    rune == 0x0670 ||
    (rune >= 0x06D6 && rune <= 0x06DC) ||
    (rune >= 0x06DF && rune <= 0x06E8) ||
    (rune >= 0x06EA && rune <= 0x06ED);

/// Splits [text] into pieces by tajweed rule. A letter and its marks always
/// stay in one piece, so the letters keep joining and the marks keep their
/// places when the pieces are drawn in different colours.
List<TajweedSpan> tajweedSpans(String text) {
  final clusters = <(String, ColorRule?)>[];
  final runes = text.runes.toList();
  var i = 0;
  while (i < runes.length) {
    var j = i + 1;
    while (j < runes.length && _isMark(runes[j])) {
      j++;
    }
    final base = runes[i];
    final marks = runes.sublist(i + 1, j);
    ColorRule? rule;
    final hasSukun = marks.contains(_sukun) || marks.contains(_sukunPlain);
    if (hasSukun && _qalqalaLetters.runes.contains(base)) {
      rule = ColorRule.qalqala;
    } else if (marks.contains(_shadda) && (base == 0x0646 || base == 0x0645)) {
      rule = ColorRule.ghunna;
    } else if (marks.contains(_smallMeem)) {
      rule = ColorRule.iqlab;
    } else if (marks.contains(_maddah)) {
      rule = ColorRule.madd;
    }
    clusters.add((String.fromCharCodes(runes.sublist(i, j)), rule));
    i = j;
  }
  // Neighbours with the same rule are one piece.
  final spans = <TajweedSpan>[];
  for (final (part, rule) in clusters) {
    if (spans.isNotEmpty && spans.last.rule == rule) {
      spans[spans.length - 1] = TajweedSpan(spans.last.text + part, rule);
    } else {
      spans.add(TajweedSpan(part, rule));
    }
  }
  return spans;
}

Color tajweedColor(ColorRule rule) => switch (rule) {
  ColorRule.qalqala => const Color(0xFF3B82F6),
  ColorRule.ghunna => const Color(0xFF22A06B),
  ColorRule.iqlab => const Color(0xFFA855F7),
  ColorRule.madd => const Color(0xFFF97316),
};

String tajweedRuleName(ColorRule rule, {required bool arabic}) => switch (rule) {
  ColorRule.qalqala => arabic ? 'القلقلة' : 'Qalqala',
  ColorRule.ghunna => arabic ? 'الغنّة' : 'Ghunna',
  ColorRule.iqlab => arabic ? 'الإقلاب' : 'Iqlab',
  ColorRule.madd => arabic ? 'المدّ' : 'Madd',
};
