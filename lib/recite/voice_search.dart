import 'dart:math';

import '../quran/search.dart';
import 'matcher.dart';

/// An ayah that fits what was heard, and how well.
class AyahMatch {
  const AyahMatch({required this.ayah, required this.matched, required this.score});

  final Ayah ayah;

  /// How many of the heard words follow each other in the ayah.
  final int matched;

  /// 0 to 1.
  final double score;
}

/// Finds which ayah a few spoken words belong to ("search by voice"). The
/// words come from the recogniser, which may mis-hear a word, so a match
/// is judged by how long a run of the heard words fits the ayah, with the
/// same room for a mis-heard letter as the recitation check gives.
class VoiceSearchIndex {
  VoiceSearchIndex._(this._ayahs, this._words, this._exact, this._prefix, this._weight);

  static VoiceSearchIndex? _shared;

  /// Built once from the Quran text and kept.
  static VoiceSearchIndex of(QuranSearch quran) => _shared ??= VoiceSearchIndex.build(quran);

  factory VoiceSearchIndex.build(QuranSearch quran) {
    final ayahs = <Ayah>[];
    for (var surah = 1; surah <= 114; surah++) {
      ayahs.addAll(quran.ayahsOfSurah(surah));
    }
    final words = [for (final a in ayahs) heardWords(a.text)];
    final exact = <String, List<int>>{};
    final prefix = <String, List<int>>{};
    for (final (i, ws) in words.indexed) {
      for (final w in ws.toSet()) {
        (exact[w] ??= []).add(i);
        if (w.length >= 3) (prefix[w.substring(0, 3)] ??= []).add(i);
      }
    }
    // Rare words say more: a word in few ayahs weighs more than "min".
    final weight = {for (final e in exact.entries) e.key: log(ayahs.length / e.value.length)};
    return VoiceSearchIndex._(ayahs, words, exact, prefix, weight);
  }

  final List<Ayah> _ayahs;
  final List<List<String>> _words;
  final Map<String, List<int>> _exact;
  final Map<String, List<int>> _prefix;
  final Map<String, double> _weight;

  /// The ayahs that best fit [heard], best first. Needs two words at least,
  /// and the best must fit more than half of what was heard.
  List<AyahMatch> find(List<String> heard, {int limit = 5}) {
    if (heard.length < 2) return const [];
    // Candidates: ayahs sharing words (or the first three letters of one).
    final candidate = <int, double>{};
    for (final w in heard.toSet()) {
      final weight = _weight[w] ?? 1.0;
      for (final i in _exact[w] ?? const <int>[]) {
        candidate[i] = (candidate[i] ?? 0) + weight;
      }
      if (w.length >= 3) {
        for (final i in _prefix[w.substring(0, 3)] ?? const <int>[]) {
          candidate[i] = (candidate[i] ?? 0) + 0.3 * weight;
        }
      }
    }
    final top = (candidate.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(400);
    final found = <AyahMatch>[];
    for (final c in top) {
      final run = _longestRun(heard, _words[c.key]);
      if (run.$1 < 2) continue;
      final share = run.$1 / heard.length;
      if (share <= 0.5) continue;
      // An ayah that starts with what was heard is the likelier one.
      final score = min(1.0, share + (run.$2 == 0 ? 0.05 : 0));
      found.add(AyahMatch(ayah: _ayahs[c.key], matched: run.$1, score: score));
    }
    found.sort((a, b) {
      final s = b.score.compareTo(a.score);
      if (s != 0) return s;
      final m = b.matched.compareTo(a.matched);
      if (m != 0) return m;
      // The same words in several places: in the order of the mushaf.
      return _ayahs.indexOf(a.ayah).compareTo(_ayahs.indexOf(b.ayah));
    });
    return found.take(limit).toList();
  }

  /// The longest run of [heard] words that follow each other in [ayah], and
  /// where in the ayah it starts.
  (int, int) _longestRun(List<String> heard, List<String> ayah) {
    var best = 0, bestAt = 0;
    var prev = List<int>.filled(ayah.length + 1, 0);
    for (var j = 1; j <= heard.length; j++) {
      final row = List<int>.filled(ayah.length + 1, 0);
      for (var i = 1; i <= ayah.length; i++) {
        if (wordsMatch(ayah[i - 1], heard[j - 1])) {
          row[i] = prev[i - 1] + 1;
          if (row[i] > best) {
            best = row[i];
            bestAt = i - best;
          }
        }
      }
      prev = row;
    }
    return (best, bestAt);
  }
}
