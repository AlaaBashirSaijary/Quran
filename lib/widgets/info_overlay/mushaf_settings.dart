import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/index.dart';
import '../../providers/settings_provider.dart';
import '../../tajweed/colorizer.dart';

/// The reader's settings: page images or text, and the tajweed colours.
Future<void> showMushafSettings(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (context) => const SafeArea(child: MushafSettingsSheet()),
);

class MushafSettingsSheet extends StatelessWidget {
  const MushafSettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final colorScheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('إعدادات المصحف', 'Mushaf settings'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            tr('اختر ما يناسب تلاوتك وحفظك.', 'Choose what suits your recitation and memorisation.'),
            style: TextStyle(color: colorScheme.pageNumber),
          ),
          const SizedBox(height: 14),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.image_rounded), label: Text(tr('صفحات المصحف', 'Mushaf pages'))),
              ButtonSegment(value: true, icon: const Icon(Icons.text_fields_rounded), label: Text(tr('نص', 'Text'))),
            ],
            selected: {settings.textMode},
            onSelectionChanged: (v) => settings.setTextMode(v.first),
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.edit_rounded),
            title: Text(tr('قلم الأخطاء', 'Mistakes pen')),
            subtitle: Text(
              tr(
                'اضغط كلمة أخطأتَ فيها لتُعلَّم باللون الأحمر وتُحفظ للمراجعة. تعمل في وضع النص.',
                'Tap a word you got wrong: it is marked in red and kept for review. Works in text mode.',
              ),
            ),
            value: settings.penOn,
            onChanged: (on) {
              settings.setPen(on);
              if (on) Navigator.pop(context);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('ألوان التجويد', 'Tajweed colours')),
            subtitle: Text(
              tr(
                'تظهر في وضع النص، وتتحول القراءة إليه عند التفعيل.',
                'Shown in text mode; turning them on switches the reader to it.',
              ),
            ),
            value: settings.tajweedColors,
            onChanged: (on) {
              settings.setTajweedColors(on);
              if (on) settings.setTextMode(true);
            },
          ),
          if (settings.tajweedColors) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                for (final rule in ColorRule.values)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 14, color: tajweedColor(rule)),
                      const SizedBox(width: 6),
                      Text(tajweedRuleName(rule, arabic: !isEnglish)),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              tr(
                'ألوان مبسّطة: تُستخرج من علامات النص نفسها (القلقلة والغنّة والإقلاب والمدّ)، '
                    'ولا تشمل الإخفاء والإدغام وأنواع المدّ. لم يراجعها مقرئ مجاز، فلا تغني عن المصحف الملوّن ولا عن المعلّم.',
                'Simplified colours, read off the marks of the text itself (qalqala, ghunna, iqlab, madd). They do not cover ikhfa, idgham or the kinds of madd, and no licensed reciter has reviewed them, so they do not replace a coloured mushaf or a teacher.',
              ),
              style: TextStyle(fontSize: 12.5, height: 1.6, color: colorScheme.pageNumber),
            ),
          ],
        ],
      ),
    );
  }
}
