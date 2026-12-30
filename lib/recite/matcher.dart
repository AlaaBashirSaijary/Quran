import '../kids/word_games.dart' show wordsOf;
import '../quran/search.dart';

/// A word of the passage being recited.
class ReciteWord {
  const ReciteWord({
    required this.surah,
    required this.ayah,
    required this.number,
    required this.text,
    required this.norm,
  });

  final int surah;
  final int ayah;

  /// Counted from 1 in the ayah.
  final int number;

  /// As written in the mushaf.
  final String text;

  /// The bare form used to compare with what was heard.
  final String norm;
}

/// The words of [ayahs], in order.
List<ReciteWord> reciteWords(List<Ayah> ayahs) => [
  for (final a in ayahs)
    for (final (i, w) in wordsOf(a.text).indexed)
      ReciteWord(
        surah: a.surah,
        ayah: a.number,
        number: i + 1,
        text: w,
        norm: normalizeArabic(w),
      ),
];

/// What was heard, as bare words.
List<String> heardWords(String text) => [
  for (final w in wordsOf(text))
    if (normalizeArabic(w).isNotEmpty) normalizeArabic(w),
];

int _distance(String a, String b) {
  if (a == b) return 0;
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final row = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      row[j] = [
        previous[j] + 1,
        row[j - 1] + 1,
        previous[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    previous = row;
  }
  return previous[b.length];
}

/// How much room a heard word gets before it counts as another word. A
/// speech model mis-hears: it drops the article, cuts the end of a word,
/// mixes a letter or a long vowel. The more room, the fewer false stops
/// and the more real slips go by.
enum MatchLevel {
  /// Generous: a word is right when it is close, or when its consonants
  /// are the same, or it is the start of the word (cut off at a pause).
  lenient,

  /// The usual.
  normal,

  /// Close to exact: one letter off in a long word.
  strict,
}

/// The word without the article. The alef is dropped when words are
/// normalised, so "ال" has become a lone "ل".
String _core(String w) => w.length >= 4 && w.startsWith('\u0644') ? w.substring(1) : w;

/// A word without its long vowels and hamza: what is left is the skeleton
/// of consonants, which a recogniser keeps more faithfully than the vowels.
String _skeleton(String w) => w.replaceAll(RegExp('[\u0627\u0648\u064A\u0621\u0649]'), '');

/// Whether the heard word is the expected one. Words of three letters or
/// less must be exact: one letter makes another word.
bool wordsMatch(String expected, String heard, {MatchLevel level = MatchLevel.normal}) {
  if (expected == heard) return true;
  final a = _core(expected);
  final b = _core(heard);
  if (a == b) return true;
  final shortest = a.length < b.length ? a.length : b.length;
  final longest = a.length > b.length ? a.length : b.length;
  if (shortest < 3 || longest < 4) return false;
  final allowed = switch (level) {
    MatchLevel.strict => longest >= 9 ? 2 : 1,
    MatchLevel.normal => (longest * 0.3).floor().clamp(1, 4),
    MatchLevel.lenient => (longest * 0.4).floor().clamp(1, 5),
  };
  if (_distance(a, b) <= allowed) return true;
  if (level == MatchLevel.lenient) {
    // Cut off at a pause: the start of the word, most of it.
    final cut = a.length > b.length ? b : a;
    final whole = a.length > b.length ? a : b;
    if (cut.length >= 3 && cut.length * 10 >= whole.length * 6 && whole.startsWith(cut)) return true;
    // The same consonants.
    final sa = _skeleton(a), sb = _skeleton(b);
    if (sa.length >= 3 && sb.length >= 3 && _distance(sa, sb) <= (sa.length >= 5 ? 1 : 0)) return true;
  }
  return false;
}

enum MistakeKind {
  /// Another word was said instead.
  wrong,

  /// The word was left out.
  skipped,
}

class ReciteMistake {
  const ReciteMistake({required this.word, required this.heard, required this.kind});

  final ReciteWord word;

  /// The word heard in its place (empty when it was left out).
  final String heard;
  final MistakeKind kind;
}

enum _Op { match, wrong, skipped, extra }

class _Step {
  const _Step(this.op, this.expected, this.heard);

  final _Op op;

  /// Index in the expected window, or -1 for an extra word.
  final int expected;

  /// Index of the heard word, or -1 for a skipped word.
  final int heard;
}

class _Alignment {
  const _Alignment(this.reached, this.steps);

  /// How many expected words the heard words get to.
  final int reached;
  final List<_Step> steps;
}

// A word that fits nothing is more likely a wrong word than noise, so an
// extra word costs more than a wrong one (but less than a wrong word plus
// a left-out one).
const _extraCost = 1.4;

/// Lines up what was heard with the expected words from the start of the
/// window. The end of the window is free: the reciter is not done yet.
_Alignment _align(List<String> heard, List<ReciteWord> expected, MatchLevel level) {
  final n = heard.length;
  final m = expected.length;
  final inf = 1e9;
  final cost = List.generate(n + 1, (_) => List<double>.filled(m + 1, inf));
  final back = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  cost[0][0] = 0;
  // back: 1 match/wrong, 2 skipped, 3 extra, 4 two heard for one expected,
  // 5 one heard for two expected
  for (var i = 0; i <= n; i++) {
    for (var j = 0; j <= m; j++) {
      final here = cost[i][j];
      if (here >= inf) continue;
      void go(int ni, int nj, double c, int how) {
        if (ni > n || nj > m) return;
        if (here + c < cost[ni][nj] - 1e-9) {
          cost[ni][nj] = here + c;
          back[ni][nj] = how;
        }
      }

      if (i < n && j < m) {
        go(i + 1, j + 1, wordsMatch(expected[j].norm, heard[i], level: level) ? 0 : 1, 1);
      }
      if (j < m) go(i, j + 1, 1, 2);
      if (i < n) go(i + 1, j, _extraCost, 3);
      // Two heard words for one expected, or one for two: only when they
      // put together exactly (with the generous levels a short word would
      // swallow its neighbour).
      if (i + 1 < n && j < m && wordsMatch(expected[j].norm, heard[i] + heard[i + 1], level: MatchLevel.strict)) {
        go(i + 2, j + 1, 0, 4);
      }
      if (i < n && j + 1 < m && wordsMatch(expected[j].norm + expected[j + 1].norm, heard[i], level: MatchLevel.strict)) {
        go(i + 1, j + 2, 0, 5);
      }
    }
  }
  var end = 0;
  for (var j = 0; j <= m; j++) {
    if (cost[n][j] < cost[n][end] - 1e-9) end = j;
  }
  final steps = <_Step>[];
  var i = n;
  var j = end;
  while (i > 0 || j > 0) {
    switch (back[i][j]) {
      case 1:
        steps.add(_Step(wordsMatch(expected[j - 1].norm, heard[i - 1], level: level) ? _Op.match : _Op.wrong, j - 1, i - 1));
        i--;
        j--;
      case 2:
        steps.add(_Step(_Op.skipped, j - 1, -1));
        j--;
      case 3:
        steps.add(_Step(_Op.extra, -1, i - 1));
        i--;
      case 4:
        steps.add(_Step(_Op.match, j - 1, i - 2));
        i -= 2;
        j--;
      case 5:
        steps.add(_Step(_Op.match, j - 1, i - 1));
        steps.add(_Step(_Op.match, j - 2, i - 1));
        i--;
        j -= 2;
      default:
        i = 0;
        j = 0;
    }
  }
  return _Alignment(end, steps.reversed.toList());
}

/// A recitation in progress: follows what is heard along the words, and
/// stops at the first mistake until the reciter goes on.
///
/// A speech model gets words wrong now and then, and a stop that was not the
/// reciter's mistake costs more trust than a slip that goes by. So:
/// only a phrase that is finished (after a pause) can stop the recitation, a
/// guess made from half a phrase only moves the position on; a phrase in
/// which no word fits is noise (a click, a cough, words made up from
/// silence), not a mistake, unless it is long; and the reciter can say the
/// app was wrong ([dismiss]).
class ReciteSession {
  ReciteSession(this.words, {this.basmala = const [], this.level = MatchLevel.normal});

  final List<ReciteWord> words;

  /// The words of the basmala, which may open a surah without being part of
  /// it. Empty when the passage does not begin with a surah.
  final List<String> basmala;

  /// How close a heard word has to be to count as right. The reciter can
  /// change it while reciting.
  MatchLevel level;

  /// Every word before this one has been recited right.
  int position = 0;

  /// The mistake the recitation stopped at, until [resume] or [dismiss].
  ReciteMistake? pending;

  /// Every mistake of this session, in order.
  final mistakes = <ReciteMistake>[];

  int _base = 0;
  static const _lookAhead = 8;

  /// How many mistakes were added with [pending] (it, and the words left
  /// out right after it).
  var _pendingGroup = 0;

  /// A phrase of fewer words than this, in which none fits, is noise.
  int get _noiseWords => switch (level) {
    MatchLevel.lenient => 5,
    MatchLevel.normal => 4,
    MatchLevel.strict => 3,
  };

  bool get finished => position >= words.length;

  /// How many words were recited right.
  int get recited => position;

  /// Takes what the recogniser has heard in the current utterance (all of
  /// it since the last pause). Until the phrase is final it only moves the
  /// position on: the last word may still change, and a guess from half a
  /// phrase is often wrong.
  void hear(List<String> heard, {required bool isFinal}) {
    if (pending != null || finished) return;
    var tokens = isFinal || heard.isEmpty ? heard : heard.sublist(0, heard.length - 1);
    if (_base == 0 && basmala.isNotEmpty) tokens = _withoutBasmala(tokens);
    if (tokens.isEmpty) {
      if (isFinal) _base = position;
      return;
    }
    final end = (_base + tokens.length + _lookAhead).clamp(0, words.length);
    final window = words.sublist(_base, end);
    final a = _align(tokens, window, level);
    final firstBad = a.steps.indexWhere((s) => s.op == _Op.wrong || s.op == _Op.skipped);
    if (!isFinal) {
      final reach = _base + (firstBad >= 0 ? a.steps[firstBad].expected : a.reached);
      if (reach > position) position = reach;
      return;
    }
    if (firstBad >= 0) {
      final matched = a.steps.where((s) => s.op == _Op.match).length;
      if (matched == 0 && tokens.length < _noiseWords) {
        // Nothing of what was heard is in the passage: noise, let it go.
        _base = position;
        return;
      }
      final bad = a.steps[firstBad];
      position = _base + bad.expected;
      final wrongOne = bad.op == _Op.wrong;
      pending = ReciteMistake(
        word: window[bad.expected],
        heard: wrongOne ? tokens[bad.heard] : '',
        kind: wrongOne ? MistakeKind.wrong : MistakeKind.skipped,
      );
      mistakes.add(pending!);
      _pendingGroup = 1;
      // The other words left out in a row are mistakes as well.
      for (final s in a.steps.skip(firstBad + 1)) {
        if (s.op != _Op.skipped) break;
        mistakes.add(ReciteMistake(word: window[s.expected], heard: '', kind: MistakeKind.skipped));
        _pendingGroup++;
      }
      return;
    }
    position = _base + a.reached;
    _base = position;
  }

  /// How far the words heard so far reach, counting the last, unsettled one
  /// too, without judging anything or changing the session. For showing
  /// progress at once while the real decision waits.
  int preview(List<String> heard) {
    if (pending != null || finished || heard.isEmpty) return position;
    var tokens = heard;
    if (_base == 0 && basmala.isNotEmpty) tokens = _withoutBasmala(tokens);
    if (tokens.isEmpty) return position;
    final end = (_base + tokens.length + _lookAhead).clamp(0, words.length);
    final a = _align(tokens, words.sublist(_base, end), level);
    final firstBad = a.steps.indexWhere((s) => s.op == _Op.wrong || s.op == _Op.skipped);
    final reach = _base + (firstBad >= 0 ? a.steps[firstBad].expected : a.reached);
    return reach > position ? reach : position;
  }

  /// The mistakes that came with [pending]: it, and the words left out right
  /// after it. Empty when nothing is pending.
  List<ReciteMistake> get pendingGroup =>
      pending == null ? const [] : mistakes.sublist(mistakes.length - _pendingGroup);

  /// The reciter goes on from the word where it stopped.
  void resume() {
    pending = null;
    _pendingGroup = 0;
    _base = position;
  }

  /// The reciter chooses where to go on from (a tap on a word): the words
  /// before it count as said, a stop is cleared, and what comes next is
  /// judged from there. Mistakes already made stay.
  void jumpTo(int index) {
    final i = index.clamp(0, words.length);
    pending = null;
    _pendingGroup = 0;
    position = i;
    _base = i;
  }

  /// The reciter says it was right and the app was wrong: the mistake (and
  /// the words left out with it) is taken back, the words count as said,
  /// and the recitation goes on after them. Returns the mistakes taken back.
  int dismiss() {
    if (pending == null) return 0;
    final group = _pendingGroup;
    mistakes.removeRange(mistakes.length - group, mistakes.length);
    position = (position + group).clamp(0, words.length);
    pending = null;
    _pendingGroup = 0;
    _base = position;
    return group;
  }

  List<String> _withoutBasmala(List<String> tokens) {
    var k = 0;
    while (k < tokens.length && k < basmala.length && wordsMatch(basmala[k], tokens[k], level: level)) {
      k++;
    }
    return tokens.sublist(k);
  }
}
