import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/language.dart';
import '../quran/quran.dart';
import '../recite/matcher.dart';

/// A word the student got wrong in a homework, for the report.
class HomeworkMistake {
  const HomeworkMistake({required this.ayah, required this.number, required this.text, required this.heard, required this.skipped});

  final int ayah;
  final int number;
  final String text;
  final String heard;
  final bool skipped;

  Map<String, Object> toJson() => {'a': ayah, 'n': number, 't': text, 'h': heard, 'k': skipped};

  factory HomeworkMistake.fromJson(Map<String, dynamic> j) => HomeworkMistake(
    ayah: j['a'] as int,
    number: j['n'] as int,
    text: j['t'] as String,
    heard: j['h'] as String,
    skipped: j['k'] as bool,
  );
}

/// A recitation homework: ayahs [from] to [to] of [surah], to be done by
/// [due], given by [teacher]. It travels as a message (WhatsApp, Telegram…)
/// with a code in it, so neither side needs an account or a server.
class Homework {
  const Homework({
    required this.id,
    required this.surah,
    required this.from,
    required this.to,
    this.due,
    this.teacher = '',
    required this.received,
    this.doneAt,
    this.mistakes = const [],
  });

  final String id;
  final int surah;
  final int from;
  final int to;
  final DateTime? due;
  final String teacher;
  final DateTime received;
  final DateTime? doneAt;
  final List<HomeworkMistake> mistakes;

  bool get done => doneAt != null;

  bool overdue(DateTime now) =>
      !done && due != null && DateTime(now.year, now.month, now.day).isAfter(due!);

  Homework copyWith({DateTime? doneAt, List<HomeworkMistake>? mistakes}) => Homework(
    id: id,
    surah: surah,
    from: from,
    to: to,
    due: due,
    teacher: teacher,
    received: received,
    doneAt: doneAt ?? this.doneAt,
    mistakes: mistakes ?? this.mistakes,
  );

  /// The same homework (what was set), whoever holds it.
  bool sameAs(Homework o) => surah == o.surah && from == o.from && to == o.to && due == o.due && teacher == o.teacher;

  Map<String, Object> toJson() => {
    'id': id,
    's': surah,
    'f': from,
    't': to,
    if (due != null) 'd': _date(due!),
    'te': teacher,
    'r': received.millisecondsSinceEpoch,
    if (doneAt != null) 'x': doneAt!.millisecondsSinceEpoch,
    'm': [for (final m in mistakes) m.toJson()],
  };

  static Homework? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return Homework(
        id: j['id'] as String,
        surah: j['s'] as int,
        from: j['f'] as int,
        to: j['t'] as int,
        due: j['d'] == null ? null : _parseDate(j['d'] as String),
        teacher: j['te'] as String,
        received: DateTime.fromMillisecondsSinceEpoch(j['r'] as int),
        doneAt: j['x'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['x'] as int),
        mistakes: [for (final m in j['m'] as List) HomeworkMistake.fromJson(m as Map<String, dynamic>)],
      );
    } catch (_) {
      return null;
    }
  }
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

DateTime? _parseDate(String s) {
  if (s.length != 8) return null;
  final y = int.tryParse(s.substring(0, 4)), m = int.tryParse(s.substring(4, 6)), d = int.tryParse(s.substring(6));
  if (y == null || m == null || d == null || m < 1 || m > 12 || d < 1 || d > 31) return null;
  return DateTime(y, m, d);
}

/// "2027-01-05".
String homeworkDate(DateTime d) => '${_date(d).substring(0, 4)}-${_date(d).substring(4, 6)}-${_date(d).substring(6)}';

const _prefix = 'MH1';

/// The code that carries a homework inside a message.
String homeworkCode(int surah, int from, int to, {DateTime? due, String teacher = ''}) {
  final name = base64Url.encode(utf8.encode(teacher.trim())).replaceAll('=', '');
  return '$_prefix-$surah-$from-$to-${due == null ? '0' : _date(due)}${name.isEmpty ? '' : '-$name'}';
}

final _codePattern = RegExp('$_prefix-(\\d{1,3})-(\\d{1,3})-(\\d{1,3})-(\\d{8}|0)(?:-([A-Za-z0-9_-]+))?');

/// Finds the homework in a message (any text around the code is ignored),
/// or null when there is none, or when it does not fit the Quran: a
/// surah that is not there, or ayahs past its end. [ayahCount] gives the
/// number of ayahs of a surah.
Homework? parseHomework(String message, {required int Function(int surah) ayahCount, DateTime? now}) {
  final m = _codePattern.firstMatch(message);
  if (m == null) return null;
  final surah = int.parse(m.group(1)!), from = int.parse(m.group(2)!), to = int.parse(m.group(3)!);
  if (surah < 1 || surah > 114 || from < 1 || to < from || to > ayahCount(surah)) return null;
  var teacher = '';
  final enc = m.group(5);
  if (enc != null) {
    try {
      teacher = utf8.decode(base64Url.decode(base64Url.normalize(enc)));
    } catch (_) {}
  }
  final stamp = now ?? DateTime.now();
  return Homework(
    id: '${stamp.microsecondsSinceEpoch}',
    surah: surah,
    from: from,
    to: to,
    due: m.group(4) == '0' ? null : _parseDate(m.group(4)!),
    teacher: teacher,
    received: stamp,
  );
}

String _what(int surah, int from, int to) => from == to
    ? tr('سورة ${getSurahNameArabic(surah)}، الآية $from', '${surahNameOf(surah)}, ayah $from')
    : tr('سورة ${getSurahNameArabic(surah)}، من الآية $from إلى $to', '${surahNameOf(surah)}, ayah $from to $to');

String homeworkWhat(Homework h) => _what(h.surah, h.from, h.to);

/// The message a teacher sends: readable, with the code at the end.
String homeworkMessage(int surah, int from, int to, {DateTime? due, String teacher = ''}) => [
  tr('📖 واجب تسميع (منهج حياة)', '📖 Recitation homework (Manhaj Hayah)'),
  _what(surah, from, to),
  if (due != null) tr('الموعد: ${homeworkDate(due)}', 'Due: ${homeworkDate(due)}'),
  if (teacher.trim().isNotEmpty) tr('من: ${teacher.trim()}', 'From: ${teacher.trim()}'),
  '',
  tr(
    'في التطبيق: التلاوة ثم واجبات الحلقة ثم «استورد واجبًا»، والصق هذه الرسالة.',
    'In the app: Recitation, then Circle homework, then "Import a homework", and paste this message.',
  ),
  tr('رمز الواجب: ', 'Homework code: ') + homeworkCode(surah, from, to, due: due, teacher: teacher),
].join('\n');

/// The report a student sends back: the result and every word that went
/// wrong, with what was said instead.
String homeworkReport(Homework h) => [
  tr('📋 تقرير تسميع (منهج حياة)', '📋 Recitation report (Manhaj Hayah)'),
  homeworkWhat(h),
  h.mistakes.isEmpty
      ? tr('النتيجة: بلا أخطاء ✅', 'Result: no mistakes ✅')
      : tr('النتيجة: ${h.mistakes.length} من الأخطاء', 'Result: ${h.mistakes.length} mistakes'),
  if (h.doneAt != null) tr('التاريخ: ${homeworkDate(h.doneAt!)}', 'Date: ${homeworkDate(h.doneAt!)}'),
  for (final m in h.mistakes)
    tr(
      '- الآية ${m.ayah}، الكلمة ${m.number} «${m.text}»: ${m.skipped ? 'فاتتني' : 'قلتُ «${m.heard}»'}',
      '- Ayah ${m.ayah}, word ${m.number} "${m.text}": ${m.skipped ? 'left out' : 'said "${m.heard}"'}',
    ),
].join('\n');

/// The mistakes of a finished recitation, as kept in a homework.
List<HomeworkMistake> mistakesOf(List<ReciteMistake> list) => [
  for (final m in list)
    HomeworkMistake(
      ayah: m.word.ayah,
      number: m.word.number,
      text: m.word.text,
      heard: m.heard,
      skipped: m.kind == MistakeKind.skipped,
    ),
];

typedef TextSharer = Future<void> Function(String text);

Future<void> shareText(String text) => SharePlus.instance.share(ShareParams(text: text));

/// The homeworks of this phone: given, received or done.
class HomeworkBook extends ChangeNotifier {
  HomeworkBook(this.prefs, {TextSharer? sharer, DateTime Function()? clock})
    : _sharer = sharer ?? shareText,
      _clock = clock ?? DateTime.now {
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        for (final j in jsonDecode(raw) as List) {
          final h = Homework.fromJson(j);
          if (h != null) _items.add(h);
        }
      } catch (_) {}
    }
  }

  static const _key = 'homework.v1';
  static const _teacherKey = 'homework.teacher';

  final SharedPreferences prefs;
  final TextSharer _sharer;
  final DateTime Function() _clock;
  final _items = <Homework>[];

  DateTime get now => _clock();

  /// What is still to do (soonest due first), then what is done (latest
  /// first).
  List<Homework> get items {
    final todo = [for (final h in _items) if (!h.done) h]
      ..sort((a, b) {
        if (a.due == null && b.due == null) return b.received.compareTo(a.received);
        if (a.due == null) return 1;
        if (b.due == null) return -1;
        return a.due!.compareTo(b.due!);
      });
    final done = [for (final h in _items) if (h.done) h]..sort((a, b) => b.doneAt!.compareTo(a.doneAt!));
    return [...todo, ...done];
  }

  int get pending => _items.where((h) => !h.done).length;

  /// The name a teacher signs homeworks with, remembered.
  String get teacherName => prefs.getString(_teacherKey) ?? '';
  set teacherName(String v) => prefs.setString(_teacherKey, v.trim());

  /// Adds a received homework; the same one received twice is kept once
  /// (and returned as it already was).
  Homework add(Homework h) {
    for (final e in _items) {
      if (e.sameAs(h) && !e.done) return e;
    }
    _items.add(h);
    _save();
    return h;
  }

  /// Marks [id] done, with the mistakes of the recitation.
  void complete(String id, List<HomeworkMistake> mistakes) {
    final i = _items.indexWhere((h) => h.id == id);
    if (i < 0) return;
    _items[i] = _items[i].copyWith(doneAt: _clock(), mistakes: mistakes);
    _save();
  }

  void remove(String id) {
    _items.removeWhere((h) => h.id == id);
    _save();
  }

  Homework? byId(String id) {
    for (final h in _items) {
      if (h.id == id) return h;
    }
    return null;
  }

  Future<void> send(String text) => _sharer(text);

  void _save() {
    prefs.setString(_key, jsonEncode([for (final h in _items) h.toJson()]));
    notifyListeners();
  }
}
