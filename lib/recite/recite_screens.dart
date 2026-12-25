import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/index.dart';
import '../kids/word_games.dart' show wordsOf;
import '../quran/quran.dart';
import '../providers/quran.dart';
import '../quran/search.dart';
import '../widgets/surah_number.dart';
import 'listen_button.dart';
import 'matcher.dart';
import 'mistake_compare.dart';
import 'sherpa_source.dart';
import 'speech_model.dart';
import 'mistake_log.dart';
import 'speech_source.dart';

/// "Recitation": choose a surah to recite, and see the mistakes so far.
class ReciteSetupScreen extends StatelessWidget {
  const ReciteSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final log = Provider.of<MistakeLog>(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('التسميع', 'Recitation check'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              tr(
                'اختر سورة وتلُها من حفظك. يتتبع التطبيق كلماتك ويقف عند أول خطأ ويخبرك به، '
                    'وتُجمع أخطاؤك في سجل لتراجعها.\n\n'
                    'ميزة تجريبية: اختر سورة واضغط «ابدأ التسميع» ثم تلُها بصوتك؛ تعمل بلا إنترنت. '
                    'في النسخة الخفيفة يُنزَّل نموذج الصوت مرة واحدة (نحو 108 م.ب).',
                'Choose a surah and recite it from memory. The app follows your words, stops at the first mistake and tells you, and your mistakes are kept in a log to review.\n\nExperimental: pick a surah, press "Start reciting" and recite aloud; it works with no internet. The light build downloads the voice model once (about 108 MB).',
              ),
              style: const TextStyle(height: 1.7),
            ),
          ),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: ListTile(
              leading: Icon(Icons.fact_check_rounded, color: colorScheme.gold),
              title: Text(tr('سجل أخطائي', 'My mistakes')),
              subtitle: Text(
                log.isEmpty
                    ? tr('لا أخطاء مسجّلة بعد', 'No mistakes yet')
                    : tr('${log.total} خطأ في ${log.surahs.length} سور', '${log.total} mistakes in ${log.surahs.length} surahs'),
              ),
              trailing: const Icon(Icons.chevron_left_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const MistakesScreen()),
              ),
            ),
          ),
          if (sherpaSupported) const _ModelCard(),
          const SizedBox(height: 8),
          for (var surah = 1; surah <= 114; surah++)
            ListTile(
              leading: SurahNumber(number: surah),
              title: Text(surahTitle(surah)),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ReciteScreen(
                    surah: surah,
                    source: createSherpaSource(
                      Provider.of<SpeechModel>(context, listen: false),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Download, state and removal of the offline voice model.
class _ModelCard extends StatelessWidget {
  const _ModelCard();

  @override
  Widget build(BuildContext context) {
    final model = Provider.of<SpeechModel>(context);
    final colorScheme = Theme.of(context).colorScheme;
    // A build that carries the model needs nothing from the user.
    if (model.bundledModel && model.ready) return const SizedBox.shrink();
    final Widget trailing;
    final String subtitle;
    switch (model.state) {
      case SpeechModelState.ready:
        subtitle = tr('جاهز، يعمل بلا إنترنت', 'Ready, works offline');
        trailing = IconButton(
          tooltip: tr('حذف النموذج', 'Delete the model'),
          icon: const Icon(Icons.delete_outline_rounded),
          onPressed: model.delete,
        );
      case SpeechModelState.downloading:
        subtitle = tr(
          'جارٍ التنزيل ${(model.progress * 100).round()}٪ — أبقِ الشاشة مفتوحة',
          'Downloading ${(model.progress * 100).round()}% — keep the screen open',
        );
        trailing = IconButton(
          tooltip: tr('إلغاء', 'Cancel'),
          icon: const Icon(Icons.close_rounded),
          onPressed: model.cancel,
        );
      case SpeechModelState.preparing:
        subtitle = tr('جارٍ تجهيز نموذج الصوت (مرة واحدة)…', 'Getting the voice model ready (once)…');
        trailing = const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2));
      case SpeechModelState.missing:
      case SpeechModelState.unsupported:
        subtitle = model.error == null
            ? tr('نموذج الصوت (نحو 108 م.ب) — يُنزَّل مرة واحدة', 'Voice model (about 108 MB), downloaded once')
            : tr('تعذّر ذلك: ${model.error}', 'It failed: ${model.error}');
        trailing = FilledButton(
          onPressed: model.state == SpeechModelState.unsupported ? null : model.download,
          child: Text(tr('نزّل', 'Download')),
        );
    }
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.mic_rounded, color: colorScheme.gold),
            title: Text(tr('التعرف على الصوت', 'Voice recognition')),
            subtitle: Text(subtitle),
            trailing: trailing,
          ),
          if (model.state == SpeechModelState.downloading || model.state == SpeechModelState.preparing)
            LinearProgressIndicator(value: model.progress),
        ],
      ),
    );
  }
}

const _revealKey = 'recite.reveal';

/// Reciting a surah, or one page of the mushaf: the words are followed as
/// they are recited, and it stops at a mistake. The text is either in front
/// of the reciter ("على الحاضر": the words colour as they are said) or
/// hidden ("على الغايب": they appear only once recited right).
class ReciteScreen extends StatefulWidget {
  const ReciteScreen({
    super.key,
    this.surah,
    this.fromAyah = 1,
    this.toAyah,
    this.page,
    this.initialReveal,
    this.source,
    this.onFinished,
  }) : assert(surah != null || page != null, 'a surah or a page');

  final int? surah;
  final int fromAyah;

  /// The last ayah to recite; the end of the surah when not given.
  final int? toAyah;

  /// Called once when the whole passage has been recited, with the session
  /// (its mistakes among other things).
  final void Function(ReciteSession session)? onFinished;

  /// A page of the mushaf to recite (all the ayahs printed on it), in place
  /// of a surah.
  final int? page;

  /// Whether to start with the text in front of the reciter. When not given,
  /// the last choice is used.
  final bool? initialReveal;

  /// What hears the voice. The typed stand-in when not given.
  final SpeechSource? source;

  @override
  State<ReciteScreen> createState() => _ReciteScreenState();
}

class _ReciteScreenState extends State<ReciteScreen> {
  late final Future<QuranSearch> _quran = QuranSearch.load();
  late final SpeechSource _source = widget.source ?? TypedSpeechSource();
  final _box = TextEditingController();
  ReciteSession? _session;
  List<Ayah> _ayahs = const [];
  int _logged = 0;
  bool _reveal = true;
  bool _listening = false;
  String _heard = '';
  String? _problem;
  String _note = '';
  int _tentative = 0;
  StreamSubscription<SpeechResult>? _sub;
  StreamSubscription<String>? _notes;

  Future<void> _loadReveal() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted && widget.initialReveal == null) {
      setState(() => _reveal = prefs.getBool(_revealKey) ?? true);
    }
  }

  Future<void> _setReveal(bool value) async {
    setState(() => _reveal = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_revealKey, value);
  }

  @override
  void initState() {
    super.initState();
    _reveal = widget.initialReveal ?? true;
    _loadReveal();
    if (!_source.typed) {
      _sub = _source.results.listen(_onResult, onError: (Object e) {
        if (mounted) setState(() => _problem = '$e');
      });
      _notes = _source.notes.listen((n) {
        if (mounted && _listening) setState(() => _note = n);
      });
    }
  }

  void _onResult(SpeechResult r) {
    final session = _session;
    // Nothing is judged while it is stopped: a late result from before the
    // stop would be counted twice.
    if (session == null || !_listening || session.pending != null) return;
    _heard = r.text;
    final heard = heardWords(r.text);
    session.hear(heard, isFinal: r.isFinal);
    // Words heard but not yet settled show at once in a lighter colour.
    _tentative = r.isFinal ? session.position : session.preview(heard);
    _logMistakes();
    if (session.pending != null || session.finished) {
      _listening = false;
      unawaited(_source.stop());
    }
    if (mounted) setState(() {});
  }

  var _notifiedFinish = false;

  void _logMistakes() {
    final session = _session!;
    if (session.finished && !_notifiedFinish) {
      _notifiedFinish = true;
      widget.onFinished?.call(session);
    }
    final log = Provider.of<MistakeLog>(context, listen: false);
    for (; _logged < session.mistakes.length; _logged++) {
      log.record(session.mistakes[_logged]);
    }
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      _listening = false;
      setState(() {});
      await _source.stop();
    } else {
      _problem = null;
      _heard = '';
      _note = '';
      _tentative = 0;
      _listening = true;
      setState(() {});
      await _source.start();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _notes?.cancel();
    _source.dispose();
    _box.dispose();
    super.dispose();
  }

  void _begin(QuranSearch quran) {
    if (widget.page != null) {
      _ayahs = quran.ayahsOnPage(widget.page!);
    } else {
      _ayahs = [
        for (final a in quran.ayahsOfSurah(widget.surah!))
          if (a.number >= widget.fromAyah && (widget.toAyah == null || a.number <= widget.toAyah!)) a,
      ];
    }
    final first = _ayahs.first;
    // The basmala may open a surah that is recited from its start.
    final basmala = first.surah == 1 || first.surah == 9 || first.number != 1
        ? const <String>[]
        : heardWords(quran.ayahsOfSurah(1).first.text);
    _session = ReciteSession(reciteWords(_ayahs), basmala: basmala);
    _logged = 0;
    _notifiedFinish = false;
  }

  void _send() {
    final session = _session;
    if (session == null || _box.text.trim().isEmpty) return;
    session.hear(heardWords(_box.text), isFinal: true);
    _box.clear();
    _logMistakes();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.page != null
              ? tr('تسميع صفحة ${widget.page}', 'Recite page ${widget.page}')
              : tr('تسميع سورة ${getSurahNameArabic(widget.surah!)}', 'Recite ${surahNameOf(widget.surah!)}'),
        ),
        actions: [
          IconButton(
            tooltip: tr('سجل الأخطاء', 'Mistakes'),
            icon: const Icon(Icons.fact_check_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const MistakesScreen()),
            ),
          ),
        ],
      ),
      body: FutureBuilder<QuranSearch>(
        future: _quran,
        initialData: QuranSearch.loaded,
        builder: (context, snap) {
          final quran = snap.data;
          if (quran == null) return const Center(child: CircularProgressIndicator());
          if (_session == null) _begin(quran);
          final session = _session!;
          return Column(
            children: [
              LinearProgressIndicator(value: session.words.isEmpty ? 0 : session.recited / session.words.length),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.visibility_rounded),
                      label: Text(tr('على الحاضر', 'Text shown')),
                    ),
                    ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.visibility_off_rounded),
                      label: Text(tr('على الغايب', 'From memory')),
                    ),
                  ],
                  selected: {_reveal},
                  onSelectionChanged: (v) => _setReveal(v.first),
                ),
              ),
              if (_source.typed)
                Container(
                  width: double.infinity,
                  color: colorScheme.primaryContainer.withValues(alpha: 0.5),
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    tr(
                      'وضع تجريبي: اكتب ما «تتلوه» كلمات ثم أرسل.',
                      'Test mode: type the words you "recite", then send.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final a in _ayahs) _ayah(a, session, colorScheme),
                    if (session.pending != null) _MistakeCard(session: session, phrase: _heard, onResume: () {
                      setState(session.resume);
                      if (!_source.typed) _toggleMic();
                    }),
                    if (session.finished) _Summary(session: session, onAgain: () => setState(() => _begin(quran))),
                  ],
                ),
              ),
              if (!_source.typed && !session.finished)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_problem != null)
                          Text(_problem!, style: const TextStyle(color: Colors.red)),
                        if (_listening && _heard.isNotEmpty)
                          Text(
                            _heard,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(color: colorScheme.pageNumber),
                          ),
                        if (_listening && _note.isNotEmpty)
                          Text(
                            _note,
                            style: TextStyle(fontSize: 11, color: colorScheme.pageNumber.withValues(alpha: 0.7)),
                          ),
                        const SizedBox(height: 6),
                        if (session.pending == null)
                          FilledButton.icon(
                            onPressed: _toggleMic,
                            icon: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded),
                            label: Text(
                              _listening
                                  ? tr('أوقف الاستماع', 'Stop listening')
                                  : tr('ابدأ التسميع', 'Start reciting'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (_source.typed && !session.finished)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _box,
                            textDirection: TextDirection.rtl,
                            decoration: InputDecoration(
                              hintText: tr('اكتب ما تتلوه', 'Type what you recite'),
                              border: const OutlineInputBorder(),
                            ),
                            onSubmitted: (_) => _send(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          tooltip: tr('أرسل', 'Send'),
                          onPressed: _send,
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// An ayah with the words recited so far, and the stopping word in red.
  Widget _ayah(Ayah ayah, ReciteSession session, ColorScheme colorScheme) {
    final start = session.words.indexWhere((w) => w.surah == ayah.surah && w.ayah == ayah.number);
    final spans = <InlineSpan>[];
    for (var i = start; i < session.words.length && session.words[i].surah == ayah.surah && session.words[i].ayah == ayah.number; i++) {
      final word = session.words[i];
      final TextStyle? style;
      if (i < session.position) {
        style = TextStyle(color: colorScheme.primary);
      } else if (i == session.position && session.pending != null) {
        style = const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, decoration: TextDecoration.underline);
      } else if (i < _tentative && session.pending == null) {
        style = TextStyle(color: colorScheme.primary.withValues(alpha: 0.55));
      } else if (_reveal) {
        // The next word to say stands out, as a finger following the line.
        style = i == session.position && _listening
            ? TextStyle(color: colorScheme.gold, fontWeight: FontWeight.bold)
            : TextStyle(color: colorScheme.pageNumber);
      } else {
        continue;
      }
      spans.add(TextSpan(text: '${word.text} ', style: style));
    }
    final heading = widget.page != null && ayah.number == 1
        ? Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              tr('سورة ${getSurahNameArabic(ayah.surah)}', surahNameOf(ayah.surah)),
              style: TextStyle(fontWeight: FontWeight.bold, color: colorScheme.gold),
            ),
          )
        : null;
    // Hidden, an ayah is a blank line with its number, to be filled in.
    if (spans.isEmpty) {
      return Column(
        children: [
          ?heading,
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
            decoration: BoxDecoration(
              color: colorScheme.div.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Text('﴿${ayah.number}﴾', style: TextStyle(color: colorScheme.pageNumber)),
                const SizedBox(width: 12),
                Expanded(child: Divider(color: colorScheme.div)),
              ],
            ),
          ),
        ],
      );
    }
    spans.add(TextSpan(text: '﴿${ayah.number}﴾', style: TextStyle(color: colorScheme.pageNumber, fontSize: 20)));
    final card = Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.div.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text.rich(
        TextSpan(children: spans),
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: const TextStyle(fontFamily: AppTheme.secondaryFontFamily, fontSize: 28, height: 2),
      ),
    );
    return heading == null ? card : Column(children: [heading, card]);
  }
}

class _MistakeCard extends StatelessWidget {
  const _MistakeCard({required this.session, required this.onResume, this.phrase = ''});

  final ReciteSession session;

  /// All that was heard in the phrase, to see what the recogniser made of it.
  final String phrase;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final m = session.pending!;
    return Card(
      color: Colors.red.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('توقفتُ هنا', 'Stopped here'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Colors.red),
            ),
            const SizedBox(height: 10),
            MistakeComparison(
              ayahWords: [
                for (final w in session.words)
                  if (w.surah == m.word.surah && w.ayah == m.word.ayah) w.text,
              ],
              index: m.word.number - 1,
              heard: m.heard,
              skipped: m.kind == MistakeKind.skipped,
            ),
            const SizedBox(height: 8),
            Text(
              m.kind == MistakeKind.wrong
                  ? tr(
                      'الكلمة المطلوبة: «${m.word.text}» (الآية ${m.word.ayah}). سمعتُ: «${m.heard}».',
                      'Expected: "${m.word.text}" (ayah ${m.word.ayah}). I heard: "${m.heard}".',
                    )
                  : tr(
                      'فاتتك كلمة «${m.word.text}» (الآية ${m.word.ayah}).',
                      'You left out "${m.word.text}" (ayah ${m.word.ayah}).',
                    ),
              style: const TextStyle(fontSize: 16, height: 1.7),
            ),
            if (phrase.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                tr('العبارة التي سمعتُها: «$phrase»', 'The phrase I heard: "$phrase"'),
                textDirection: TextDirection.rtl,
                style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.pageNumber),
              ),
            ],
            const SizedBox(height: 10),
            ListenAyahButton(surah: m.word.surah, ayah: m.word.ayah),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: onResume,
              child: Text(tr('تابع من هذه الكلمة', 'Go on from this word')),
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.session, required this.onAgain});

  final ReciteSession session;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final n = session.mistakes.length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(
              n == 0 ? Icons.emoji_events_rounded : Icons.check_circle_rounded,
              size: 56,
              color: Theme.of(context).colorScheme.gold,
            ),
            const SizedBox(height: 8),
            Text(
              n == 0
                  ? tr('ما شاء الله! أتممتَها بلا خطأ', 'Mashallah! You finished it without a mistake')
                  : tr('أتممتَها بـ $n من الأخطاء', 'You finished it with $n mistakes'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onAgain,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(tr('أعد التسميع', 'Again')),
                ),
                if (n > 0)
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const MistakesScreen()),
                    ),
                    icon: const Icon(Icons.fact_check_rounded),
                    label: Text(tr('سجل الأخطاء', 'Mistakes')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A logged mistake, with its ayah as it should be read and as it was read.
Future<void> _showComparison(BuildContext context, LoggedMistake m) async {
  final quran = await QuranSearch.load();
  if (!context.mounted) return;
  final ayah = quran.ayahsOfSurah(m.surah).firstWhere((a) => a.number == m.ayah);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('${surahTitle(m.surah)} · الآية ${m.ayah}', '${surahTitle(m.surah)} · ayah ${m.ayah}'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (m.manual)
              // Marked with the pen: the ayah with the word in red, no recited line.
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.div.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      for (final (i, w) in wordsOf(ayah.text).indexed)
                        TextSpan(
                          text: '$w ',
                          style: i == m.number - 1
                              ? const TextStyle(color: Color(0xFFE5484D), fontWeight: FontWeight.bold)
                              : null,
                        ),
                    ],
                  ),
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontFamily: AppTheme.secondaryFontFamily, fontSize: 26, height: 2),
                ),
              )
            else
              MistakeComparison(
                ayahWords: wordsOf(ayah.text),
                index: m.number - 1,
                heard: m.heard,
                skipped: m.skipped,
              ),
            const SizedBox(height: 12),
            ListenAyahButton(surah: m.surah, ayah: m.ayah),
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(Icons.mic_rounded),
              label: Text(tr('سمّع من هذه الآية', 'Recite from this ayah')),
              onPressed: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => ReciteScreen(surah: m.surah, fromAyah: m.ayah)),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// The words that went wrong, by surah, with a way back to recite from
/// them.
class MistakesScreen extends StatelessWidget {
  const MistakesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final log = Provider.of<MistakeLog>(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('سجل أخطائي', 'My mistakes')),
        actions: [
          if (!log.isEmpty)
            IconButton(
              tooltip: tr('مسح السجل', 'Clear the log'),
              icon: const Icon(Icons.delete_sweep_rounded),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    content: Text(tr('مسح كل الأخطاء المسجّلة؟', 'Clear every recorded mistake?')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(tr('إلغاء', 'Cancel')),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(tr('مسح', 'Clear')),
                      ),
                    ],
                  ),
                );
                if (ok == true) log.clear();
              },
            ),
        ],
      ),
      body: log.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  tr(
                    'لا أخطاء مسجّلة. حين تخطئ في كلمة أثناء التسميع تُسجَّل هنا لتنتبه لها.',
                    'No mistakes recorded. A word you get wrong while reciting is kept here so you can watch for it.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colorScheme.pageNumber),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                for (final surah in log.surahs) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      surahTitle(surah),
                      style: TextStyle(fontWeight: FontWeight.bold, color: colorScheme.gold),
                    ),
                  ),
                  for (final m in log.ofSurah(surah))
                    ListTile(
                      title: Text(
                        m.text,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(fontFamily: AppTheme.secondaryFontFamily, fontSize: 26),
                      ),
                      subtitle: Text(
                        tr(
                          'الآية ${m.ayah}، الكلمة ${m.number} · ${m.manual ? 'علّمتَها بالقلم' : m.skipped ? 'فاتتك' : 'سمعتُ: ${m.heard}'} · ${m.count} مرة',
                          'Ayah ${m.ayah}, word ${m.number} · ${m.manual ? 'marked with the pen' : m.skipped ? 'left out' : 'heard: ${m.heard}'} · ${m.count}×',
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: tr('راجع من هذه الآية', 'Recite from this ayah'),
                        icon: const Icon(Icons.mic_rounded),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ReciteScreen(surah: m.surah, fromAyah: m.ayah),
                          ),
                        ),
                      ),
                      onTap: () => _showComparison(context, m),
                      onLongPress: () => log.remove(m),
                    ),
                ],
              ],
            ),
    );
  }
}

/// From the reader: asks how to recite the page being read (text in front of
/// the reciter, or from memory) and opens the recitation of that page.
Future<void> startReciteOfPage(BuildContext context) async {
  final page = Provider.of<Quran>(context, listen: false).currentPage;
  final model = Provider.of<SpeechModel>(context, listen: false);
  final reveal = await showModalBottomSheet<bool>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              tr('تسميع الصفحة $page', 'Recite page $page'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.visibility_rounded),
            title: Text(tr('على الحاضر', 'Text shown')),
            subtitle: Text(tr('النص أمامك وتتلوّن كلماته وأنت تتلو', 'The text in front of you, its words colour as you recite')),
            onTap: () => Navigator.pop(context, true),
          ),
          ListTile(
            leading: const Icon(Icons.visibility_off_rounded),
            title: Text(tr('على الغايب', 'From memory')),
            subtitle: Text(tr('النص مخفي ويظهر ما أصبتَ فيه', 'The text is hidden and shows what you got right')),
            onTap: () => Navigator.pop(context, false),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (reveal == null || !context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => ReciteScreen(page: page, initialReveal: reveal, source: createSherpaSource(model)),
    ),
  );
}
