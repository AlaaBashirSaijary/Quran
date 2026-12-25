import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/index.dart';
import '../quran/quran.dart';
import '../quran/search.dart';
import '../screens/index_screen.dart';
import 'matcher.dart';
import 'recite_screens.dart';
import 'sherpa_source.dart';
import 'speech_model.dart';
import 'speech_source.dart';
import 'voice_search.dart';

/// Say the start of an ayah, or a few words of it, and the app finds it. It
/// hears with the offline model, so no internet is needed. Where there is
/// no recogniser, the words are typed instead.
class VoiceSearchScreen extends StatefulWidget {
  const VoiceSearchScreen({super.key, this.source});

  /// What hears the voice; the offline recogniser, or a typed stand-in.
  final SpeechSource? source;

  @override
  State<VoiceSearchScreen> createState() => _VoiceSearchScreenState();
}

class _VoiceSearchScreenState extends State<VoiceSearchScreen> {
  late final Future<QuranSearch> _quran = QuranSearch.load();
  SpeechSource? _source;
  StreamSubscription<SpeechResult>? _sub;
  final _box = TextEditingController();
  var _listening = false;
  var _heard = '';
  String? _problem;
  List<AyahMatch>? _matches;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_source != null) return;
    SpeechModel? model;
    try {
      model = Provider.of<SpeechModel>(context, listen: false);
    } on ProviderNotFoundException {
      model = null;
    }
    final source = widget.source ?? (model == null ? null : createSherpaSource(model)) ?? TypedSpeechSource();
    _source = source;
    if (!source.typed) {
      _sub = source.results.listen(_onResult, onError: (Object e) {
        if (mounted) setState(() => _problem = '$e');
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _source?.dispose();
    _box.dispose();
    super.dispose();
  }

  Future<void> _search(String text) async {
    final quran = await _quran;
    final heard = heardWords(text);
    if (!mounted) return;
    setState(() => _matches = VoiceSearchIndex.of(quran).find(heard));
  }

  void _onResult(SpeechResult r) {
    if (!_listening) return;
    setState(() => _heard = r.text);
    if (r.isFinal) {
      _listening = false;
      unawaited(_source!.stop());
      _search(r.text);
    }
  }

  Future<void> _toggle() async {
    final source = _source!;
    if (_listening) {
      setState(() => _listening = false);
      await source.stop();
      if (_heard.isNotEmpty) _search(_heard);
      return;
    }
    setState(() {
      _listening = true;
      _heard = '';
      _matches = null;
      _problem = null;
    });
    await source.start();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final source = _source;
    final typed = source == null || source.typed;
    return Scaffold(
      appBar: AppBar(title: Text(tr('ابحث بصوتك', 'Search by voice'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            typed
                ? tr(
                    'التعرف على الصوت يحتاج هاتف Android ونموذج الصوت. اكتب هنا كلمات من الآية بدل ذلك.',
                    'Voice recognition needs an Android phone and the voice model. Type words of the ayah here instead.',
                  )
                : tr(
                    'اضغط الميكروفون وانطق بداية آية أو بعض كلماتها، ثم توقف قليلًا. يعمل بلا إنترنت.',
                    'Press the microphone and say the start of an ayah or a few of its words, then pause. Works offline.',
                  ),
            style: TextStyle(height: 1.7, color: colorScheme.pageNumber),
          ),
          const SizedBox(height: 16),
          if (typed)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _box,
                    textDirection: TextDirection.rtl,
                    decoration: InputDecoration(
                      hintText: tr('كلمات من الآية', 'Words of the ayah'),
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: _search,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: tr('ابحث', 'Search'),
                  icon: const Icon(Icons.search_rounded),
                  onPressed: () => _search(_box.text),
                ),
              ],
            )
          else
            Center(
              child: GestureDetector(
                onTap: _toggle,
                child: Semantics(
                  button: true,
                  label: _listening ? tr('توقف', 'Stop') : tr('ابدأ الاستماع', 'Start listening'),
                  child: Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: _listening ? Colors.red : colorScheme.gold),
                    child: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 44),
                  ),
                ),
              ),
            ),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_problem!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
            ),
          if (!typed && _heard.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                tr('سمعتُ: «$_heard»', 'I heard: "$_heard"'),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.pageNumber),
              ),
            ),
          const SizedBox(height: 12),
          if (_matches != null && _matches!.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr(
                  'لم أجد آية تطابق ما سمعتُ. جرّب كلمات أكثر (ثلاثًا على الأقل) ونطقًا أوضح.',
                  'I found no ayah that fits. Try more words (three at least) and speak clearly.',
                ),
                textAlign: TextAlign.center,
              ),
            ),
          for (final m in _matches ?? const <AyahMatch>[]) _MatchCard(match: m),
        ],
      ),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.match});

  final AyahMatch match;

  @override
  Widget build(BuildContext context) {
    final a = match.ayah;
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('${surahTitle(a.surah)} · الآية ${a.number} · صفحة ${a.page}', '${surahTitle(a.surah)} · ayah ${a.number} · page ${a.page}'),
              style: TextStyle(fontWeight: FontWeight.bold, color: colorScheme.gold),
            ),
            const SizedBox(height: 6),
            Text(
              a.text,
              textDirection: TextDirection.rtl,
              style: const TextStyle(fontFamily: AppTheme.secondaryFontFamily, fontSize: 24, height: 1.9),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.menu_book_rounded),
                  label: Text(tr('افتح في المصحف', 'Open in the mushaf')),
                  onPressed: () => openQuranPage(context, a.page, isTab: true),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.mic_rounded),
                  label: Text(tr('سمّع من هنا', 'Recite from here')),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => ReciteScreen(surah: a.surah, fromAyah: a.number)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
