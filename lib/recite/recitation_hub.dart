import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/index.dart';
import '../recorder/recordings.dart';
import '../recorder/recordings_screen.dart';
import 'mistake_log.dart';
import '../homework/homework.dart';
import '../homework/homework_screens.dart';
import 'recite_screens.dart';
import 'voice_search_screen.dart';

/// "Recitation": the place for everything done with the reciter's own
/// voice: the recitation check, the recordings, and the log of mistakes.
class RecitationHubScreen extends StatelessWidget {
  const RecitationHubScreen({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (context) => screen));

  @override
  Widget build(BuildContext context) {
    final log = Provider.of<MistakeLog>(context);
    final recordings = Provider.of<Recordings>(context);
    final homework = Provider.of<HomeworkBook>(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('التلاوة', 'Recitation'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _HubCard(
            icon: Icons.record_voice_over_rounded,
            title: tr('تسميع سورة', 'Recite a surah'),
            text: tr(
              'تلُ السورة من حفظك: يتتبع التطبيق كلماتك ويقف عند الخطأ ويجمع أخطاءك. يعمل بلا إنترنت.',
              'Recite a surah from memory: the app follows your words, stops at a mistake and keeps them. Works offline.',
            ),
            onTap: () => _open(context, const ReciteSetupScreen()),
          ),
          _HubCard(
            icon: Icons.school_rounded,
            title: tr('واجبات الحلقة', 'Circle homework'),
            text: homework.pending == 0
                ? tr('معلّم؟ أرسل واجبًا لطلابك. طالب؟ استورد واجبك وسمّعه وأرسل تقريرك.', 'Teacher? Send a homework. Student? Import yours, recite it and send the report.')
                : tr('${homework.pending} واجب ينتظرك', '${homework.pending} homework waiting'),
            onTap: () => _open(context, const HomeworkScreen()),
          ),
          _HubCard(
            icon: Icons.manage_search_rounded,
            title: tr('ابحث بصوتك', 'Search by voice'),
            text: tr(
              'انطق بداية آية لا تعرف موضعها فيجدها التطبيق ويفتحها. بلا إنترنت.',
              'Say the start of an ayah you cannot place and the app finds and opens it. Offline.',
            ),
            onTap: () => _open(context, const VoiceSearchScreen()),
          ),
          _HubCard(
            icon: Icons.radio_button_checked_rounded,
            title: tr('تسجيلاتي', 'My recordings'),
            text: recordings.items.isEmpty
                ? tr(
                    'سجّل تلاوتك مع نص السورة أمامك أو بدونه، ثم استمع إليها وشاركها مع التطبيقات الأخرى.',
                    'Record your recitation with the text in front of you or without it, then listen and share it with other apps.',
                  )
                : tr('${recordings.items.length} تسجيل', '${recordings.items.length} recordings'),
            onTap: () => _open(context, const RecordingsScreen()),
          ),
          _HubCard(
            icon: Icons.fact_check_rounded,
            title: tr('سجل أخطائي', 'My mistakes'),
            text: log.isEmpty
                ? tr('لا أخطاء مسجّلة بعد', 'No mistakes yet')
                : tr('${log.total} خطأ في ${log.surahs.length} سور', '${log.total} mistakes in ${log.surahs.length} surahs'),
            onTap: () => _open(context, const MistakesScreen()),
          ),
        ],
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({required this.icon, required this.title, required this.text, required this.onTap});

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(icon, size: 34, color: colorScheme.gold),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(text, style: TextStyle(height: 1.6, color: colorScheme.pageNumber)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
