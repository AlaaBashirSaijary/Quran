import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/index.dart';
import '../quran/quran.dart';
import '../quran/search.dart';
import '../recite/recite_screens.dart';
import '../recite/sherpa_source.dart';
import '../recite/speech_model.dart';
import '../recorder/recordings_screen.dart';
import 'homework.dart';

int _ayahCount(int surah) => QuranSearch.loaded?.ayahsOfSurah(surah).length ?? 286;

/// The circle's homeworks: a teacher makes one and sends it as a message;
/// a student imports it, recites it with the check, and sends the report
/// (and, if they like, a recording) back.
class HomeworkScreen extends StatelessWidget {
  const HomeworkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final book = Provider.of<HomeworkBook>(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('واجبات الحلقة', 'Circle homework'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr(
              'المعلّم يكتب واجبًا ويرسله برسالة (واتساب أو غيره)، والطالب يستورده هنا ويسمّعه، ثم يرسل تقريره وتسجيله. لا حساب ولا خادم.',
              'A teacher writes a homework and sends it as a message (WhatsApp or other); the student imports it here, recites it, then sends the report and recording back. No account, no server.',
            ),
            style: TextStyle(height: 1.7, color: colorScheme.pageNumber),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.edit_note_rounded),
                  label: Text(tr('أنشئ واجبًا', 'Make a homework')),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const NewHomeworkScreen())),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.download_rounded),
                  label: Text(tr('استورد واجبًا', 'Import one')),
                  onPressed: () => _import(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (book.items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                tr('لا واجبات بعد.', 'No homework yet.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.pageNumber),
              ),
            ),
          for (final h in book.items) _HomeworkCard(homework: h),
        ],
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final book = Provider.of<HomeworkBook>(context, listen: false);
    final box = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('استورد واجبًا', 'Import a homework')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: box,
              maxLines: 5,
              minLines: 3,
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(
                hintText: tr('الصق رسالة المعلّم هنا', 'Paste the teacher’s message here'),
                border: const OutlineInputBorder(),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.paste_rounded),
              label: Text(tr('لصق من الحافظة', 'Paste from the clipboard')),
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (data?.text != null) box.text = data!.text!;
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('استورد', 'Import'))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await QuranSearch.load();
    final h = parseHomework(box.text, ayahCount: _ayahCount, now: book.now);
    if (!context.mounted) return;
    if (h == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('لم أجد رمز واجب في هذه الرسالة.', 'No homework code in that message.'))),
      );
      return;
    }
    book.add(h);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('أُضيف الواجب.', 'Homework added.'))));
  }
}

class _HomeworkCard extends StatelessWidget {
  const _HomeworkCard({required this.homework});

  final Homework homework;

  @override
  Widget build(BuildContext context) {
    final book = Provider.of<HomeworkBook>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final h = homework;
    final late = h.overdue(book.now);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(homeworkWhat(h), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                IconButton(
                  tooltip: tr('حذف', 'Delete'),
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => book.remove(h.id),
                ),
              ],
            ),
            Text(
              [
                if (h.teacher.isNotEmpty) tr('من ${h.teacher}', 'from ${h.teacher}'),
                if (h.due != null) tr('الموعد ${homeworkDate(h.due!)}', 'due ${homeworkDate(h.due!)}'),
                if (h.done) tr('أُنجز: ${h.mistakes.isEmpty ? 'بلا أخطاء' : '${h.mistakes.length} من الأخطاء'}', 'done: ${h.mistakes.isEmpty ? 'no mistakes' : '${h.mistakes.length} mistakes'}'),
              ].join(' · '),
              style: TextStyle(color: late ? Colors.red : colorScheme.pageNumber),
            ),
            if (late)
              Text(tr('تأخّر الموعد', 'Overdue'), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilledButton.icon(
                  icon: Icon(h.done ? Icons.refresh_rounded : Icons.mic_rounded),
                  label: Text(h.done ? tr('أعد التسميع', 'Again') : tr('سمّع', 'Recite')),
                  onPressed: () {
                    final model = Provider.of<SpeechModel>(context, listen: false);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ReciteScreen(
                          surah: h.surah,
                          fromAyah: h.from,
                          toAyah: h.to,
                          source: createSherpaSource(model),
                          onFinished: (session) => book.complete(h.id, mistakesOf(session.mistakes)),
                        ),
                      ),
                    );
                  },
                ),
                if (h.done) ...[
                  OutlinedButton.icon(
                    icon: const Icon(Icons.ios_share_rounded),
                    label: Text(tr('أرسل التقرير', 'Send the report')),
                    onPressed: () => book.send(homeworkReport(h)),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.keyboard_voice_rounded),
                    label: Text(tr('سجّل قراءتك', 'Record yourself')),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => RecordSurahScreen(surah: h.surah)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The teacher's side: choose the surah and the ayahs, the day, and send.
class NewHomeworkScreen extends StatefulWidget {
  const NewHomeworkScreen({super.key});

  @override
  State<NewHomeworkScreen> createState() => _NewHomeworkScreenState();
}

class _NewHomeworkScreenState extends State<NewHomeworkScreen> {
  var _surah = 114;
  final _from = TextEditingController(text: '1');
  final _to = TextEditingController();
  late final _teacher = TextEditingController(text: Provider.of<HomeworkBook>(context, listen: false).teacherName);
  DateTime? _due;
  String? _error;

  @override
  void initState() {
    super.initState();
    QuranSearch.load().then((_) {
      if (mounted) setState(() => _to.text = '${_ayahCount(_surah)}');
    });
    _to.text = '${_ayahCount(_surah)}';
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _teacher.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final from = int.tryParse(_from.text.trim()), to = int.tryParse(_to.text.trim());
    final count = _ayahCount(_surah);
    if (from == null || to == null || from < 1 || to < from || to > count) {
      setState(() => _error = tr('الآيات من 1 إلى $count، والأولى قبل الأخيرة.', 'Ayahs run from 1 to $count, the first before the last.'));
      return;
    }
    setState(() => _error = null);
    final book = Provider.of<HomeworkBook>(context, listen: false);
    book.teacherName = _teacher.text;
    await book.send(homeworkMessage(_surah, from, to, due: _due, teacher: _teacher.text));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text(tr('واجب جديد', 'New homework'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<int>(
            initialValue: _surah,
            decoration: InputDecoration(labelText: tr('السورة', 'Surah'), border: const OutlineInputBorder()),
            items: [for (var s = 1; s <= 114; s++) DropdownMenuItem(value: s, child: Text(surahTitle(s)))],
            onChanged: (v) => setState(() {
              _surah = v ?? _surah;
              _from.text = '1';
              _to.text = '${_ayahCount(_surah)}';
            }),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _from,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: tr('من الآية', 'From ayah'), border: const OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _to,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: tr('إلى الآية', 'To ayah'), border: const OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.event_rounded),
            label: Text(_due == null ? tr('الموعد (اختياري)', 'Due date (optional)') : homeworkDate(_due!)),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _due ?? now.add(const Duration(days: 1)),
                firstDate: now,
                lastDate: now.add(const Duration(days: 365)),
              );
              if (d != null) setState(() => _due = d);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _teacher,
            decoration: InputDecoration(labelText: tr('اسمك (اختياري)', 'Your name (optional)'), border: const OutlineInputBorder()),
          ),
          if (_error != null)
            Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: const Icon(Icons.send_rounded),
            label: Text(tr('أرسل الواجب', 'Send the homework')),
            onPressed: _send,
          ),
        ],
      ),
    );
  }
}
