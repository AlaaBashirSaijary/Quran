import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ramadan.dart';

const mushafPages = 604;

/// The five prayers the day's reading is spread over.
const khatmaPrayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

/// One sitting of the day's reading: [pages] pages from [firstPage].
class KhatmaSlot {
  const KhatmaSlot({required this.prayer, required this.pages, required this.firstPage, required this.done});

  /// Index in [khatmaPrayers].
  final int prayer;
  final int pages;
  final int firstPage;
  final bool done;

  /// The last page of the sitting (the Quran starts again after page 604).
  int get lastPage => (firstPage - 1 + pages - 1) % mushafPages + 1;
}

/// A khatma, or more, over the days of Ramadan: how many pages today, spread
/// over the five prayers, and what is left over the days that remain. A day
/// missed is not lost: what was not read is shared out again.
class RamadanKhatma extends ChangeNotifier {
  RamadanKhatma(this.prefs, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _load();
  }

  static const _key = 'ramadan.khatma';

  final SharedPreferences prefs;
  final DateTime Function() _clock;

  var _khatmas = 0;
  var _days = 30;
  DateTime? _start;
  var _read = 0;
  var _daily = <String, int>{};
  var _slots = <String, Set<int>>{};

  DateTime get _today {
    final n = _clock();
    return DateTime(n.year, n.month, n.day);
  }

  bool get active => _khatmas > 0 && _start != null;
  int get khatmas => _khatmas;
  int get days => _days;
  int get total => _khatmas * mushafPages;
  int get read => _read;
  bool get finished => active && _read >= total;
  int get remaining => active ? (total - _read).clamp(0, total) : 0;
  double get progress => active ? (_read / total).clamp(0.0, 1.0) : 0;

  /// Days since the plan began (0 on its first day).
  int get dayIndex {
    final start = _start;
    if (start == null) return 0;
    final d = _today.difference(DateTime(start.year, start.month, start.day)).inDays;
    return d < 0 ? 0 : d;
  }

  /// Days left including today; never less than one, so the last day (or a
  /// late one) is asked for whatever remains.
  int get daysLeft => (_days - dayIndex).clamp(1, _days);

  int get readToday => _daily[dayKey(_today)] ?? 0;
  int readOn(DateTime day) => _daily[dayKey(day)] ?? 0;

  int get _readBeforeToday => _read - readToday;

  /// Pages to read today: what was left this morning, shared over the days
  /// that remain. It does not shrink as the day's pages are read.
  int get todayTarget {
    if (!active || finished || _readBeforeToday >= total) return 0;
    return ((total - _readBeforeToday) / daysLeft).ceil();
  }

  /// The page the day's reading starts at.
  int get firstPageToday => _readBeforeToday % mushafPages + 1;

  /// Today's reading as sittings after the five prayers, as even as can be
  /// (the first ones take the extra page).
  List<KhatmaSlot> get slots {
    if (!active) return const [];
    final target = todayTarget;
    final done = _slots[dayKey(_today)] ?? const <int>{};
    final base = target ~/ 5;
    final extra = target % 5;
    var page = firstPageToday - 1;
    final list = <KhatmaSlot>[];
    for (var i = 0; i < 5; i++) {
      final pages = base + (i < extra ? 1 : 0);
      list.add(KhatmaSlot(prayer: i, pages: pages, firstPage: page % mushafPages + 1, done: done.contains(i)));
      page += pages;
    }
    return list;
  }

  /// Starts a plan of [khatmas] khatmas over [days] days from today.
  void create({required int khatmas, required int days}) {
    assert(khatmas >= 1 && days >= 1);
    _khatmas = khatmas;
    _days = days;
    _start = _today;
    _read = 0;
    _daily = {};
    _slots = {};
    _save();
  }

  void reset() {
    _khatmas = 0;
    _start = null;
    _read = 0;
    _daily = {};
    _slots = {};
    _save();
  }

  /// Ticks a sitting of today as read (or takes the tick back).
  void toggleSlot(int prayer) {
    if (!active) return;
    final slot = slots.firstWhere((s) => s.prayer == prayer);
    final key = dayKey(_today);
    final done = {...(_slots[key] ?? const <int>{})};
    if (done.remove(prayer)) {
      _add(-slot.pages);
    } else {
      done.add(prayer);
      _add(slot.pages);
    }
    _slots[key] = done;
    _save();
  }

  /// Pages read outside the sittings.
  void addPages(int n) {
    if (!active || n <= 0) return;
    _add(n);
    _save();
  }

  void _add(int n) {
    final key = dayKey(_today);
    final today = ((_daily[key] ?? 0) + n).clamp(0, 1 << 30);
    final delta = today - (_daily[key] ?? 0);
    _daily[key] = today;
    _read = (_read + delta).clamp(0, 1 << 30);
  }

  /// A line for a reminder: what is left of today's reading, or null when
  /// there is no plan or it is done for the day.
  String? get reminderText {
    if (!active || finished) return null;
    final left = todayTarget - readToday;
    return left > 0 ? '$left' : null;
  }

  void _load() {
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _khatmas = j['k'] as int;
      _days = j['d'] as int;
      final s = (j['s'] as String).split('-').map(int.parse).toList();
      _start = DateTime(s[0], s[1], s[2]);
      _read = j['r'] as int;
      _daily = (j['daily'] as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
      _slots = (j['slots'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, {for (final i in v as List) i as int}),
      );
    } catch (_) {
      reset();
    }
  }

  void _save() {
    final start = _start;
    if (start == null) {
      prefs.remove(_key);
    } else {
      prefs.setString(
        _key,
        jsonEncode({
          'k': _khatmas,
          'd': _days,
          's': dayKey(start),
          'r': _read,
          'daily': _daily,
          'slots': {for (final e in _slots.entries) e.key: e.value.toList()},
        }),
      );
    }
    notifyListeners();
  }
}
