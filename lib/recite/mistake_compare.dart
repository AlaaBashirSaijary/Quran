import 'package:flutter/material.dart';

import '../core/index.dart';

/// An ayah as it should be read next to how it was read: the word that
/// went wrong in red in both lines, and the right words round it as they are.
class MistakeComparison extends StatelessWidget {
  const MistakeComparison({
    super.key,
    required this.ayahWords,
    required this.index,
    required this.heard,
    required this.skipped,
  });

  /// The words of the ayah, as written in the mushaf.
  final List<String> ayahWords;

  /// Which of them went wrong (from 0).
  final int index;

  /// What was said in its place; empty when the word was left out.
  final String heard;
  final bool skipped;

  static const _red = Color(0xFFE5484D);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final base = TextStyle(
      fontFamily: AppTheme.secondaryFontFamily,
      fontSize: 24,
      height: 1.9,
      color: colorScheme.onSurface,
    );
    final bad = base.copyWith(color: _red, fontWeight: FontWeight.bold);

    TextSpan line({required bool recited}) {
      final spans = <InlineSpan>[];
      for (var i = 0; i < ayahWords.length; i++) {
        if (i == index && recited) {
          // What was said instead, or a gap where a word was left out.
          spans.add(
            TextSpan(
              text: skipped || heard.isEmpty ? '﹍﹍ ' : '$heard ',
              style: bad,
            ),
          );
        } else if (i == index) {
          spans.add(TextSpan(text: '${ayahWords[i]} ', style: bad));
        } else {
          spans.add(TextSpan(text: '${ayahWords[i]} '));
        }
      }
      return TextSpan(children: spans);
    }

    Widget row(String label, TextSpan text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 74,
            child: Text(label, style: TextStyle(fontSize: 12, color: colorScheme.pageNumber)),
          ),
          Expanded(
            child: Text.rich(text, textDirection: TextDirection.rtl, textAlign: TextAlign.start, style: base),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.div.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          row(tr('متوقع', 'Expected'), line(recited: false)),
          Divider(height: 1, color: colorScheme.div),
          row(tr('ما تم تلاوته', 'What you recited'), line(recited: true)),
        ],
      ),
    );
  }
}
