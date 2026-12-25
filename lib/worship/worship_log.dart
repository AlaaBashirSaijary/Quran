import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ramadan/ramadan.dart' show dayKey;

/// The five prayers of the day.
enum Obligation { fajr, dhuhr, asr, maghrib, isha }

/// How a prayer went, by the reader's own account.
enum PrayerStatus { none, onTime, late, missed }

/// What else can be ticked for a day.
enum Extra { rawatib, duha, witr, qiyam, morningAzkar, eveningAzkar, sleepAzkar, quran, sadaqa }

/// The prayers and the other acts of worship of each day, ticked by the
/// reader. A prayer marked missed is added to what is owed to make up (see
/// [QadaBook]); changing the mark takes it back.
class WorshipLog extends ChangeNotifier {
  WorshipLog(this.prefs, {this.qada, DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        _days = (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
      } catch (_) {}
    }
  }

  static const _key = 'worship.days';

  final SharedPreferences prefs;
  final QadaBook? qada;
  final DateTime Function() _clock;
  var _days = <String, int>{};

  DateTime get today {
    final n = _clock();
    return DateTime(n.year, n.month, n.day);
  }

  // A day is two bits for each prayer (the status), then a bit for each Extra.
  int _bits(DateTime day) => _days[dayKey(day)] ?? 0;

  PrayerStatus status(DateTime day, Obligation p) => PrayerStatus.values[(_bits(day) >> (p.index * 2)) & 3];

  /// Sets a prayer's status. A prayer made missed adds one to what is owed
  /// of that prayer; one that stops being missed takes it off again.
  void setStatus(DateTime day, Obligation p, PrayerStatus s) {
    final before = status(day, p);
    if (before == s) return;
    final bits = (_bits(day) & ~(3 << (p.index * 2))) | (s.index << (p.index * 2));
    _store(day, bits);
    if (before == PrayerStatus.missed) qada?.adjust(p, -1);
    if (s == PrayerStatus.missed) qada?.adjust(p, 1);
    notifyListeners();
  }

  /// none → on time → late → missed → none, for one tap per prayer.
  void cycle(DateTime day, Obligation p) {
    final next = PrayerStatus.values[(status(day, p).index + 1) % PrayerStatus.values.length];
    setStatus(day, p, next);
  }

  bool has(DateTime day, Extra e) => (_bits(day) >> (10 + e.index)) & 1 == 1;

  void toggle(DateTime day, Extra e) {
    _store(day, _bits(day) ^ (1 << (10 + e.index)));
    notifyListeners();
  }

  void _store(DateTime day, int bits) {
    if (bits == 0) {
      _days.remove(dayKey(day));
    } else {
      _days[dayKey(day)] = bits;
    }
    prefs.setString(_key, jsonEncode(_days));
  }

  /// How many of the five prayers of [day] were prayed on time.
  int onTimeCount(DateTime day) => Obligation.values.where((p) => status(day, p) == PrayerStatus.onTime).length;

  /// How many prayers of [day] were prayed at all (on time or late).
  int prayedCount(DateTime day) => Obligation.values
      .where((p) => status(day, p) == PrayerStatus.onTime || status(day, p) == PrayerStatus.late)
      .length;

  /// Days in a row, ending today (or yesterday while today has none yet),
  /// on which all five prayers were prayed.
  int get streak {
    var day = today;
    if (prayedCount(day) < 5) day = DateTime(day.year, day.month, day.day - 1);
    var n = 0;
    while (prayedCount(day) == 5) {
      n++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return n;
  }

  /// The last [days] days (oldest first) with how many prayers were prayed.
  List<(DateTime, int)> week({int days = 7}) {
    final t = today;
    return [
      for (var i = days - 1; i >= 0; i--) (DateTime(t.year, t.month, t.day - i), prayedCount(DateTime(t.year, t.month, t.day - i))),
    ];
  }
}

/// What is owed to make up: prayers of each kind, and fasts. The reader
/// sets the count (only they know it); each made-up prayer takes one off.
class QadaBook extends ChangeNotifier {
  QadaBook(this.prefs) {
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        for (final p in Obligation.values) {
          _prayers[p] = (j[p.name] as int?) ?? 0;
        }
        _fasts = (j['fasts'] as int?) ?? 0;
      } catch (_) {}
    }
  }

  static const _key = 'worship.qada';

  final SharedPreferences prefs;
  final _prayers = {for (final p in Obligation.values) p: 0};
  var _fasts = 0;

  int owed(Obligation p) => _prayers[p]!;
  int get prayersOwed => _prayers.values.fold(0, (a, b) => a + b);
  int get fastsOwed => _fasts;

  void setOwed(Obligation p, int n) {
    _prayers[p] = n < 0 ? 0 : n;
    _save();
  }

  void setFasts(int n) {
    _fasts = n < 0 ? 0 : n;
    _save();
  }

  /// +1 or -1, never below zero.
  void adjust(Obligation p, int delta) => setOwed(p, owed(p) + delta);

  void adjustFasts(int delta) => setFasts(_fasts + delta);

  /// Days to finish [owed] at [perDay] a day (rounded up); null when
  /// nothing is owed or [perDay] is not positive.
  static int? daysToFinish(int owed, int perDay) => owed <= 0 || perDay <= 0 ? null : (owed / perDay).ceil();

  /// What to do a day to be done in [days] days (rounded up).
  static int perDayFor(int owed, int days) => owed <= 0 || days <= 0 ? 0 : (owed / days).ceil();

  void _save() {
    prefs.setString(_key, jsonEncode({for (final e in _prayers.entries) e.key.name: e.value, 'fasts': _fasts}));
    notifyListeners();
  }
}

/// The nightly questions to ask oneself, answered yes / partly / no, with a
/// note. Kept on the phone only.
const muhasabaQuestions = 7;

enum Answer { none, yes, partly, no }

class MuhasabaLog extends ChangeNotifier {
  MuhasabaLog(this.prefs) {
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        _answers = (j['a'] as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
        _notes = (j['n'] as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String));
      } catch (_) {}
    }
  }

  static const _key = 'worship.muhasaba';

  final SharedPreferences prefs;
  var _answers = <String, int>{};
  var _notes = <String, String>{};

  // Two bits for each question.
  Answer answer(DateTime day, int question) => Answer.values[((_answers[dayKey(day)] ?? 0) >> (question * 2)) & 3];

  void setAnswer(DateTime day, int question, Answer a) {
    final bits = ((_answers[dayKey(day)] ?? 0) & ~(3 << (question * 2))) | (a.index << (question * 2));
    if (bits == 0) {
      _answers.remove(dayKey(day));
    } else {
      _answers[dayKey(day)] = bits;
    }
    _save();
  }

  String note(DateTime day) => _notes[dayKey(day)] ?? '';

  void setNote(DateTime day, String text) {
    final t = text.trim();
    if (t.isEmpty) {
      _notes.remove(dayKey(day));
    } else {
      _notes[dayKey(day)] = t;
    }
    _save();
  }

  /// Questions answered "yes" on [day].
  int yesCount(DateTime day) => [for (var q = 0; q < muhasabaQuestions; q++) if (answer(day, q) == Answer.yes) q].length;

  bool answered(DateTime day) => _answers.containsKey(dayKey(day));

  void _save() {
    prefs.setString(_key, jsonEncode({'a': _answers, 'n': _notes}));
    notifyListeners();
  }
}
