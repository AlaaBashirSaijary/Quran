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
const _levelKey = 'recite.level';
const _falseStopsKey = 'recite.falseStops';

String _levelName(MatchLevel l) => switch (l) {
  MatchLevel.lenient => tr('متساهل', 'Easy'),
  MatchLevel.normal => tr('متوسط', 'Medium'),
  MatchLevel.strict => tr('دقيق', 'Exact'),
};

String _levelHelp(MatchLevel l) => switch (l) {
  MatchLevel.lenient => tr(
    'يتجاوز ما يقاربه من الكلمات وما يشبهه في الحروف، ولا يقف إلا عند خطأ واضح. الأنسب مع هاتف يخطئ في السمع.',
    'Lets close words and look-alikes pass, and stops only at a clear mistake. Best when the phone mishears.',
  ),
  MatchLevel.normal => tr('تسامح معتدل في حرف أو حرفين من الكلمة الطويلة.', 'A moderate allowance of a letter or two in a long word.'),
  MatchLevel.strict => tr('أقرب ما يكون إلى المطابقة الحرفية.', 'As near as it gets to letter-for-letter.'),
};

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
  final _scroll = ScrollController();
  final _keys = <int, GlobalKey>{};
  final _wordKey = GlobalKey();
  var _lastFollow = '';
  ReciteSession? _session;
  List<Ayah> _ayahs = const [];
  int _logged = 0;
  bool _reveal = true;
  var _level = MatchLevel.lenient;
  int _falseStops = 0;
  bool _listening = false;
  String _heard = '';
  String? _problem;
  String _note = '';
  int _tentative = 0;
  StreamSubscription<SpeechResult>? _sub;
  StreamSubscription<String>? _notes;

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      if (widget.initialReveal == null) _reveal = prefs.getBool(_revealKey) ?? true;
      _level = MatchLevel.values[(prefs.getInt(_levelKey) ?? 0).clamp(0, MatchLevel.values.length - 1)];
      _falseStops = prefs.getInt(_falseStopsKey) ?? 0;
      _session?.level = _level;
    });
  }

  Future<void> _setReveal(bool value) async {
    setState(() => _reveal = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_revealKey, value);
  }

  Future<void> _setLevel(MatchLevel value) async {
    setState(() {
      _level = value;
      _session?.level = value;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_levelKey, value.index);
  }

  @override
  void initState() {
    super.initState();
    _reveal = widget.initialReveal ?? true;
    _loadPrefs();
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

  /// A tap on a word: go on from it. The words before count as said.
  void _jumpTo(int index) {
    final session = _session!;
    final wasPending = session.pending != null;
    session.jumpTo(index);
    _tentative = 0;
    setState(() {});
    // A stop had ended the listening: it starts again from the chosen word.
    if (wasPending && !_source.typed && !_listening) _toggleMic();
  }

  /// The reciter says the app was wrong: the mistake is taken back (from the
  /// log too), the word counts, and listening goes on.
  Future<void> _dismiss() async {
    final session = _session!;
    final gone = session.pendingGroup;
    session.dismiss();
    final log = Provider.of<MistakeLog>(context, listen: false);
    for (final m in gone) {
      log.unrecord(m);
    }
    _logged -= gone.length;
    _falseStops++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_falseStopsKey, _falseStops);
    if (!mounted) return;
    setState(() {});
    if (!_source.typed && !session.finished) _toggleMic();
    if (session.finished) _logMistakes();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _notes?.cancel();
    _source.dispose();
    _box.dispose();
    _scroll.dispose();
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
    _session = ReciteSession(reciteWords(_ayahs), basmala: basmala, level: _level);
    _logged = 0;
    _notifiedFinish = false;
    _lastFollow = '';
  }

  void _send() {
    final session = _session;
    if (session == null || _box.text.trim().isEmpty) return;
    session.hear(heardWords(_box.text), isFinal: true);
    _box.clear();
    _logMistakes();
    setState(() {});
  }

  /// The index in [_ayahs] of the ayah the next word to say is in.
  int _currentAyah(ReciteSession session) {
    if (session.finished) return _ayahs.length - 1;
    final w = session.words[session.position];
    final i = _ayahs.indexWhere((a) => a.surah == w.surah && a.number == w.ayah);
    return i < 0 ? 0 : i;
  }

  /// Keeps the word to say now in view, in the upper part of the list (above
  /// the panel at the bottom), however long the ayah it is in. It scrolls
  /// only when the word is near the edges, so the text does not keep moving.
  void _follow(ReciteSession session, int ayah) {
    final signature = '${session.position}:${session.pending != null}:${session.finished}';
    if (signature == _lastFollow) return;
    _lastFollow = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final word = _wordKey.currentContext;
      if (word == null) {
        // The ayah is not drawn yet (a jump): bring it into view first.
        final ctx = _keys[ayah]?.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(ctx, alignment: 0.2, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
        return;
      }
      final box = word.findRenderObject();
      final scrollable = Scrollable.maybeOf(word);
      if (box is! RenderBox || scrollable == null || !box.hasSize) return;
      final viewport = scrollable.context.findRenderObject();
      if (viewport is! RenderBox) return;
      final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      final height = viewport.size.height;
      if (top < height * 0.05 || top + box.size.height > height * 0.75) {
        Scrollable.ensureVisible(word, alignment: 0.3, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('إعدادات التسميع', 'Recitation settings'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 14),
                Text(tr('حساسية الخطأ', 'How strict'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                SegmentedButton<MatchLevel>(
                  showSelectedIcon: false,
                  segments: [for (final l in MatchLevel.values) ButtonSegment(value: l, label: Text(_levelName(l)))],
                  selected: {_level},
                  onSelectionChanged: (v) {
                    _setLevel(v.first);
                    setSheet(() {});
                  },
                ),
                const SizedBox(height: 8),
                Text(_levelHelp(_level), style: TextStyle(height: 1.6, color: Theme.of(context).colorScheme.pageNumber)),
                const SizedBox(height: 12),
                Text(
                  tr(
                    'إن أوقفك التطبيق على كلمة قلتَها صحيحة فاضغط «قلتُها صحيحة»: يسحب الخطأ ويكمل. ($_falseStops مرة حتى الآن)',
                    'If the app stops you on a word you said right, press "I said it right": it takes the mistake back and goes on. ($_falseStops times so far)',
                  ),
                  style: TextStyle(fontSize: 13, height: 1.6, color: Theme.of(context).colorScheme.pageNumber),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final log = Provider.of<MistakeLog>(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.page != null
              ? tr('تسميع صفحة ${widget.page}', 'Recite page ${widget.page}')
              : tr('تسميع سورة ${getSurahNameArabic(widget.surah!)}', 'Recite ${surahNameOf(widget.surah!)}'),
        ),
        actions: [
          IconButton(
            tooltip: tr('إعدادات التسميع', 'Recitation settings'),
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openSettings,
          ),
          IconButton(
            tooltip: tr('سجل الأخطاء', 'Mistakes'),
            icon: Badge(
              isLabelVisible: !log.isEmpty,
              label: Text('${log.total}'),
              child: const Icon(Icons.fact_check_rounded),
            ),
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
          final current = _currentAyah(session);
          _follow(session, current);
          return Column(
            children: [
              _Header(
                session: session,
                ayah: current + 1,
                of: _ayahs.length,
                reveal: _reveal,
                onReveal: _setReveal,
              ),
              Expanded(
                child: ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                  itemCount: _ayahs.length,
                  itemBuilder: (context, i) => KeyedSubtree(
                    key: _keys.putIfAbsent(i, GlobalKey.new),
                    child: _ayah(_ayahs[i], session, i == current && !session.finished, Theme.of(context).colorScheme),
                  ),
                ),
              ),
              _bottom(context, session, quran),
            ],
          );
        },
      ),
    );
  }

  Widget _bottom(BuildContext context, ReciteSession session, QuranSearch quran) {
    final colorScheme = Theme.of(context).colorScheme;
    final Widget child;
    if (session.pending != null) {
      child = _MistakePanel(
        session: session,
        phrase: _heard,
        onResume: () {
          setState(session.resume);
          if (!_source.typed) _toggleMic();
        },
        onDismiss: _dismiss,
      );
    } else if (session.finished) {
      child = _Summary(session: session, onAgain: () => setState(() => _begin(quran)));
    } else if (_source.typed) {
      child = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr('وضع تجريبي: اكتب ما «تتلوه» كلمات ثم أرسل.', 'Test mode: type the words you "recite", then send.'),
            style: TextStyle(fontSize: 12.5, color: colorScheme.pageNumber),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _box,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    hintText: tr('اكتب ما تتلوه', 'Type what you recite'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(tooltip: tr('أرسل', 'Send'), onPressed: _send, icon: const Icon(Icons.send_rounded)),
            ],
          ),
        ],
      );
    } else {
      child = _MicPanel(
        listening: _listening,
        heard: _heard,
        note: _note,
        problem: _problem,
        onToggle: _toggleMic,
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(top: BorderSide(color: colorScheme.div)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.55),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: child,
          ),
        ),
      ),
    );
  }

  /// An ayah as running text, word by word: the words said right in green,
  /// the one to say now in gold, the stopping word in red, and the rest
  /// shown (text in front) or as blanks of the same length (from memory).
  /// A tap on a word goes on from it.
  Widget _ayah(Ayah ayah, ReciteSession session, bool isCurrent, ColorScheme colorScheme) {
    final start = session.words.indexWhere((w) => w.surah == ayah.surah && w.ayah == ayah.number);
    const font = TextStyle(fontFamily: AppTheme.secondaryFontFamily, fontSize: 30, height: 2.0);
    final words = <Widget>[];
    for (var i = start; i < session.words.length && session.words[i].surah == ayah.surah && session.words[i].ayah == ayah.number; i++) {
      final word = session.words[i];
      Color? color;
      Color? background;
      FontWeight? weight;
      TextDecoration? decoration;
      var text = word.text;
      if (i < session.position) {
        color = colorScheme.primary;
      } else if (i == session.position && session.pending != null) {
        color = const Color(0xFFE5484D);
        weight = FontWeight.bold;
        decoration = TextDecoration.underline;
      } else if (i == session.position) {
        background = colorScheme.gold.withValues(alpha: _reveal ? 0.28 : 0.18);
        color = _reveal ? colorScheme.onSurface : colorScheme.gold;
        weight = _reveal ? FontWeight.bold : null;
        if (!_reveal) text = _blank(word.norm);
      } else if (i < _tentative && session.pending == null) {
        color = colorScheme.primary.withValues(alpha: 0.55);
      } else if (_reveal) {
        color = colorScheme.pageNumber;
      } else {
        color = colorScheme.pageNumber.withValues(alpha: 0.55);
        text = _blank(word.norm);
      }
      final index = i;
      words.add(
        GestureDetector(
          key: i == session.position ? _wordKey : null,
          behavior: HitTestBehavior.opaque,
          onTap: () => _jumpTo(index),
          child: Container(
            key: i == session.position ? const ValueKey('word-now') : null,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: background == null ? null : BoxDecoration(color: background, borderRadius: BorderRadius.circular(8)),
            child: Text(text, style: font.copyWith(color: color, fontWeight: weight, decoration: decoration)),
          ),
        ),
      );
    }
    words.add(Text('﴿${ayah.number}﴾', style: font.copyWith(color: colorScheme.gold, fontSize: 20)));
    final heading = widget.page != null && ayah.number == 1
        ? Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              tr('سورة ${getSurahNameArabic(ayah.surah)}', surahNameOf(ayah.surah)),
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold, color: colorScheme.gold, fontSize: 17),
            ),
          )
        : null;
    final body = Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isCurrent ? colorScheme.gold.withValues(alpha: 0.10) : null,
        borderRadius: BorderRadius.circular(14),
        border: isCurrent ? Border.all(color: colorScheme.gold.withValues(alpha: 0.35)) : null,
      ),
      child: Wrap(
        textDirection: TextDirection.rtl,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        children: words,
      ),
    );
    return heading == null ? body : Column(children: [heading, body]);
  }

  /// A hidden word: a line as long as the word.
  static String _blank(String norm) => 'ـ' * (norm.length.clamp(2, 7));
}

/// The strip above the text: where in the passage, and the choice between
/// the text in front of the reciter and from memory.
class _Header extends StatelessWidget {
  const _Header({required this.session, required this.ayah, required this.of, required this.reveal, required this.onReveal});

  final ReciteSession session;
  final int ayah;
  final int of;
  final bool reveal;
  final ValueChanged<bool> onReveal;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final share = session.words.isEmpty ? 0.0 : session.recited / session.words.length;
    return Column(
      children: [
        LinearProgressIndicator(value: share, minHeight: 4),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                session.finished
                    ? tr('انتهيتَ', 'Finished')
                    : tr('الآية $ayah من $of · ${(share * 100).round()} بالمئة', 'Ayah $ayah of $of · ${(share * 100).round()}%'),
                style: TextStyle(fontWeight: FontWeight.bold, color: colorScheme.pageNumber),
              ),
              const SizedBox(height: 6),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(value: true, icon: const Icon(Icons.visibility_rounded, size: 18), label: Text(tr('على الحاضر', 'Text shown'))),
                  ButtonSegment(value: false, icon: const Icon(Icons.visibility_off_rounded, size: 18), label: Text(tr('على الغايب', 'From memory'))),
                ],
                selected: {reveal},
                onSelectionChanged: (v) => onReveal(v.first),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The big microphone, with what is going on beside it.
class _MicPanel extends StatelessWidget {
  const _MicPanel({required this.listening, required this.heard, required this.note, required this.problem, required this.onToggle});

  final bool listening;
  final String heard;
  final String note;
  final String? problem;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (problem != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(problem!, style: const TextStyle(color: Colors.red))),
        Text(
          listening ? tr('أستمع… تلُ الآية', 'Listening… recite') : tr('اضغط الميكروفون وابدأ التلاوة', 'Press the microphone and begin'),
          style: TextStyle(fontWeight: FontWeight.bold, color: listening ? colorScheme.primary : colorScheme.pageNumber),
        ),
        if (listening && heard.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(heard, textDirection: TextDirection.rtl, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: colorScheme.pageNumber)),
          ),
        if (listening && note.isNotEmpty)
          Text(note, style: TextStyle(fontSize: 11, color: colorScheme.pageNumber.withValues(alpha: 0.7))),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          label: listening ? tr('أوقف الاستماع', 'Stop listening') : tr('ابدأ التسميع', 'Start reciting'),
          child: GestureDetector(
            onTap: onToggle,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: listening ? const Color(0xFFE5484D) : colorScheme.gold,
                boxShadow: [BoxShadow(color: (listening ? const Color(0xFFE5484D) : colorScheme.gold).withValues(alpha: 0.4), blurRadius: listening ? 24 : 12)],
              ),
              child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 38),
            ),
          ),
        ),
      ],
    );
  }
}

/// What to do when it stops: the ayah as it should be and as it was said,
/// listen to it, go on, or say the app was wrong.
class _MistakePanel extends StatelessWidget {
  const _MistakePanel({required this.session, required this.onResume, required this.onDismiss, this.phrase = ''});

  final ReciteSession session;

  /// All that was heard in the phrase, to see what the recogniser made of it.
  final String phrase;
  final VoidCallback onResume;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final m = session.pending!;
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.error_outline_rounded, color: Color(0xFFE5484D)),
            const SizedBox(width: 8),
            Text(tr('توقفتُ هنا', 'Stopped here'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFFE5484D))),
          ],
        ),
        const SizedBox(height: 8),
        MistakeComparison(
          ayahWords: [
            for (final w in session.words)
              if (w.surah == m.word.surah && w.ayah == m.word.ayah) w.text,
          ],
          index: m.word.number - 1,
          heard: m.heard,
          skipped: m.kind == MistakeKind.skipped,
        ),
        const SizedBox(height: 6),
        Text(
          m.kind == MistakeKind.wrong
              ? tr('سمعتُ «${m.heard}» بدل «${m.word.text}»', 'I heard "${m.heard}" instead of "${m.word.text}"')
              : tr('فاتتك كلمة «${m.word.text}»', 'You left out "${m.word.text}"'),
          style: const TextStyle(fontSize: 15, height: 1.5),
        ),
        if (phrase.isNotEmpty)
          Text(
            tr('العبارة التي سمعتُها: «$phrase»', 'The phrase I heard: "$phrase"'),
            textDirection: TextDirection.rtl,
            style: TextStyle(fontSize: 12.5, color: colorScheme.pageNumber),
          ),
        const SizedBox(height: 8),
        ListenAyahButton(surah: m.word.surah, ayah: m.word.ayah),
        const SizedBox(height: 8),
        FilledButton(onPressed: onResume, child: Text(tr('تابع من هذه الكلمة', 'Go on from this word'))),
        TextButton(onPressed: onDismiss, child: Text(tr('قلتُها صحيحة', 'I said it right'))),
      ],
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          n == 0 ? Icons.emoji_events_rounded : Icons.check_circle_rounded,
          size: 48,
          color: Theme.of(context).colorScheme.gold,
        ),
        const SizedBox(height: 6),
        Text(
          n == 0
              ? tr('ما شاء الله! أتممتَها بلا خطأ', 'Mashallah! You finished it without a mistake')
              : tr('أتممتَها بـ $n من الأخطاء', 'You finished it with $n mistakes'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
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
