import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/index.dart';
import '../quran/quran.dart';
import '../quran/search.dart';
import '../widgets/surah_number.dart';
import 'recordings.dart';

String _clock(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
}

/// "My recordings": record your voice, listen back, rename, delete, and
/// send a recording to other apps.
class RecordingsScreen extends StatelessWidget {
  const RecordingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final recordings = Provider.of<Recordings>(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('تسجيلاتي', 'My recordings'))),
      body: Column(
        children: [
          _RecordPanel(recordings: recordings),
          ListTile(
            leading: Icon(Icons.menu_book_rounded, color: colorScheme.gold),
            title: Text(tr('سجّل وأنت تقرأ من سورة', 'Record while reading a surah')),
            subtitle: Text(tr('يظهر نص السورة أمامك أثناء التسجيل', 'The text of the surah stays in front of you')),
            trailing: const Icon(Icons.chevron_left_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const RecordSurahPickerScreen()),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: recordings.items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        tr(
                          'لا تسجيلات بعد. اضغط الزر وسجّل تلاوتك أو ما تريد، ثم استمع إليه أو شاركه.',
                          'No recordings yet. Press the button and record your recitation or anything else, then listen or share it.',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colorScheme.pageNumber, height: 1.7),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [for (final r in recordings.items) _RecordingTile(recording: r)],
                  ),
          ),
        ],
      ),
    );
  }
}

class _RecordPanel extends StatelessWidget {
  const _RecordPanel({required this.recordings, this.surah, this.compact = false});

  final Recordings recordings;

  /// The surah being read, when the text is on screen.
  final int? surah;

  /// A smaller panel for the screen that shows the text.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final on = recordings.recording;
    return Padding(
      padding: EdgeInsets.all(compact ? 10 : 20),
      child: Column(
        children: [
          Text(
            _clock(recordings.elapsed),
            style: TextStyle(fontSize: compact ? 28 : 40, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          SizedBox(height: compact ? 6 : 12),
          GestureDetector(
            onTap: !recordings.supported
                ? null
                : () async {
                    if (on) {
                      final r = await recordings.stop(
                        surah: surah,
                        title: surah == null
                            ? null
                            : tr('تلاوة سورة ${getSurahNameArabic(surah!)}', 'Recitation of ${surahNameOf(surah!)}'),
                      );
                      if (r == null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(tr('التسجيل قصير جداً فلم يُحفظ', 'Too short, not saved'))),
                        );
                      }
                    } else {
                      await recordings.start();
                    }
                  },
            child: Semantics(
              button: true,
              label: on ? tr('أوقف التسجيل', 'Stop recording') : tr('ابدأ التسجيل', 'Start recording'),
              child: Container(
                width: compact ? 64 : 84,
                height: compact ? 64 : 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? Colors.red : colorScheme.gold,
                ),
                child: Icon(on ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: compact ? 32 : 40),
              ),
            ),
          ),
          SizedBox(height: compact ? 6 : 10),
          Text(
            on ? tr('جارٍ التسجيل… اضغط للإيقاف', 'Recording… press to stop') : tr('اضغط للتسجيل', 'Press to record'),
            style: TextStyle(color: colorScheme.pageNumber),
          ),
          if (recordings.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(recordings.error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}

class _RecordingTile extends StatelessWidget {
  const _RecordingTile({required this.recording});

  final Recording recording;

  Future<void> _rename(BuildContext context, Recordings recordings) async {
    final box = TextEditingController(text: recording.title);
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('اسم التسجيل', 'Recording name')),
        content: TextField(controller: box, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, box.text), child: Text(tr('حفظ', 'Save'))),
        ],
      ),
    );
    if (title != null) await recordings.rename(recording, title);
  }

  Future<void> _delete(BuildContext context, Recordings recordings) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(tr('حذف هذا التسجيل؟', 'Delete this recording?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('حذف', 'Delete'))),
        ],
      ),
    );
    if (ok == true) await recordings.delete(recording);
  }

  @override
  Widget build(BuildContext context) {
    final recordings = Provider.of<Recordings>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final here = recordings.playingFile == recording.file;
    final playing = here && recordings.playing;
    return ListTile(
      leading: IconButton.filledTonal(
        tooltip: playing ? tr('إيقاف مؤقت', 'Pause') : tr('تشغيل', 'Play'),
        icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
        onPressed: () => recordings.toggle(recording),
      ),
      title: Text(recording.title),
      subtitle: Text(
        recording.surah == null
            ? _clock(recording.length)
            : '${_clock(recording.length)} · ${tr('سورة ${getSurahNameArabic(recording.surah!)}', surahNameOf(recording.surah!))}',
        style: TextStyle(color: colorScheme.pageNumber),
      ),
      onTap: () => _rename(context, recordings),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: tr('مشاركة', 'Share'),
            icon: const Icon(Icons.share_rounded),
            onPressed: () async {
              final ok = await recordings.share(recording);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(tr('تعذّرت المشاركة', 'Could not share'))),
                );
              }
            },
          ),
          IconButton(
            tooltip: tr('حذف', 'Delete'),
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(context, recordings),
          ),
        ],
      ),
    );
  }
}

/// Pick the surah to record while reading.
class RecordSurahPickerScreen extends StatelessWidget {
  const RecordSurahPickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('اختر السورة', 'Choose the surah'))),
      body: ListView(
        children: [
          for (var surah = 1; surah <= 114; surah++)
            ListTile(
              leading: SurahNumber(number: surah),
              title: Text(surahTitle(surah)),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => RecordSurahScreen(surah: surah)),
              ),
            ),
        ],
      ),
    );
  }
}

/// The text of a surah with the recorder under it: read and record at once.
class RecordSurahScreen extends StatelessWidget {
  const RecordSurahScreen({super.key, required this.surah});

  final int surah;

  @override
  Widget build(BuildContext context) {
    final recordings = Provider.of<Recordings>(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('تسجيل سورة ${getSurahNameArabic(surah)}', 'Record ${surahNameOf(surah)}'))),
      body: FutureBuilder<QuranSearch>(
        future: QuranSearch.load(),
        initialData: QuranSearch.loaded,
        builder: (context, snap) {
          final quran = snap.data;
          return Column(
            children: [
              Expanded(
                child: quran == null
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colorScheme.div.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  for (final a in quran.ayahsOfSurah(surah)) TextSpan(text: '${a.text} \u06DD ',),
                                ],
                              ),
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(fontFamily: AppTheme.secondaryFontFamily, fontSize: 26, height: 2.1),
                            ),
                          ),
                        ],
                      ),
              ),
              const Divider(height: 1),
              SafeArea(top: false, child: _RecordPanel(recordings: recordings, surah: surah, compact: true)),
            ],
          );
        },
      ),
    );
  }
}
