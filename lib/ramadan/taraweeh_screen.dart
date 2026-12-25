import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/index.dart';
import '../quran/quran.dart';
import '../quran/search.dart';
import '../recite/matcher.dart';
import '../recite/sherpa_source.dart';
import '../recite/speech_model.dart';
import '../recite/speech_source.dart';
import '../recite/voice_search.dart';
import '../screens/index_screen.dart';

/// Where the imam is: the phone listens, an ayah at a time, and says which
/// ayah and page it was at last (and which ayahs it caught tonight), so the
/// reader can follow in the mushaf. Experimental: from across a mosque,
/// with the echo and the other voices, it will miss, and it says so.
class TaraweehCompanionScreen extends StatefulWidget {
  const TaraweehCompanionScreen({super.key, this.source});

  final SpeechSource? source;

  @override
  State<TaraweehCompanionScreen> createState() => _TaraweehCompanionScreenState();
}

class _TaraweehCompanionScreenState extends State<TaraweehCompanionScreen> {
  late final Future<QuranSearch> _quran = QuranSearch.load();
  SpeechSource? _source;
  StreamSubscription<SpeechResult>? _sub;
  var _listening = false;
  Ayah? _now;
  final _caught = <Ayah>[];
  String? _problem;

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
    _sub = source.results.listen(_onResult, onError: (Object e) {
      if (mounted) setState(() => _problem = '$e');
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _source?.dispose();
    super.dispose();
  }

  /// A phrase heard: the ayah it fits best, preferring one near where the
  /// imam was a moment ago (a phrase can occur in many places).
  Future<void> _onResult(SpeechResult r) async {
    if (!_listening || !r.isFinal) return;
    final quran = await _quran;
    final heard = heardWords(r.text);
    if (heard.length < 3) return;
    // The first words of the phrase carry the ayah's start; the rest may
    // run on into the next ayah.
    final matches = VoiceSearchIndex.of(quran).find(heard.take(7).toList(), limit: 8);
    if (matches.isEmpty) return;
    final before = _now;
    AyahMatch best = matches.first;
    if (before != null) {
      int distance(Ayah a) => a.surah == before.surah ? (a.number - before.number).abs() : 1000 + (a.surah - before.surah).abs();
      // Among matches about as good as the best, the one nearest the last.
      final good = matches.where((m) => m.score >= matches.first.score - 0.1).toList()
        ..sort((a, b) => distance(a.ayah).compareTo(distance(b.ayah)));
      best = good.first;
    }
    if (!mounted) return;
    setState(() {
      _now = best.ayah;
      if (_caught.isEmpty || _caught.last.surah != best.ayah.surah || _caught.last.number != best.ayah.number) {
        _caught.add(best.ayah);
      }
    });
  }

  Future<void> _toggle() async {
    final source = _source!;
    if (_listening) {
      setState(() => _listening = false);
      await source.stop();
    } else {
      setState(() {
        _listening = true;
        _problem = null;
      });
      await source.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final typed = _source?.typed ?? true;
    final now = _now;
    return Scaffold(
      appBar: AppBar(title: Text(tr('رفيق التراويح (تجريبي)', 'Taraweeh companion (experimental)'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: colorScheme.gold.withValues(alpha: 0.14),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                tr(
                  'ضع الهاتف قريبًا منك ودعه يستمع إلى الإمام، فيُظهر الآية والصفحة التي وصل إليها لتتابع في المصحف. تجريبي: من بعيد ومع الصدى قد لا يلتقط كل الآيات، وليس بديلًا عن إنصاتك.',
                  'Keep the phone near and let it listen to the imam; it shows the ayah and page he reached so you can follow in the mushaf. Experimental: from far away and with echo it will miss ayahs, and it is no substitute for your listening.',
                ),
                style: const TextStyle(height: 1.7),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (typed)
            Text(
              tr('التعرف على الصوت غير متاح هنا (يحتاج Android ونموذج الصوت).', 'Voice recognition is not available here (it needs Android and the voice model).'),
              style: TextStyle(color: colorScheme.pageNumber),
            )
          else
            Center(
              child: GestureDetector(
                onTap: _toggle,
                child: Semantics(
                  button: true,
                  label: _listening ? tr('أوقف الاستماع', 'Stop listening') : tr('ابدأ الاستماع', 'Start listening'),
                  child: Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: _listening ? Colors.red : colorScheme.gold),
                    child: Icon(_listening ? Icons.stop_rounded : Icons.hearing_rounded, color: Colors.white, size: 44),
                  ),
                ),
              ),
            ),
          if (_problem != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_problem!, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 16),
          if (now != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(tr('آخر ما التقطتُه', 'Last caught'), style: TextStyle(color: colorScheme.gold, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(
                      tr('${surahTitle(now.surah)} · الآية ${now.number} · صفحة ${now.page}', '${surahTitle(now.surah)} · ayah ${now.number} · page ${now.page}'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(now.text, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: AppTheme.secondaryFontFamily, fontSize: 24, height: 1.9)),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      icon: const Icon(Icons.menu_book_rounded),
                      label: Text(tr('افتح الصفحة', 'Open the page')),
                      onPressed: () => openQuranPage(context, now.page, isTab: true),
                    ),
                  ],
                ),
              ),
            ),
          if (_caught.length > 1) ...[
            const SizedBox(height: 8),
            Text(
              tr(
                'الليلة من ${surahTitle(_caught.first.surah)} الآية ${_caught.first.number} إلى ${surahTitle(_caught.last.surah)} الآية ${_caught.last.number}',
                'Tonight from ${surahTitle(_caught.first.surah)} ${_caught.first.number} to ${surahTitle(_caught.last.surah)} ${_caught.last.number}',
              ),
              style: TextStyle(color: colorScheme.pageNumber),
            ),
          ],
        ],
      ),
    );
  }
}
