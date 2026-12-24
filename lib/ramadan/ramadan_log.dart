import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ramadan.dart';

/// What a Ramadan day can hold, ticked by the user.
enum RamadanItem { fast, taraweeh, azkar, quran, sadaqa, family, tasmee }

/// The days of Ramadan, and what was done in each.
class RamadanTracker extends ChangeNotifier {
  RamadanTracker(this.prefs, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        _days = (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
      } catch (_) {}
    }
  }

  static const _key = 'ramadan.tracker';

  final SharedPreferences prefs;
  final DateTime Function() _clock;
  var _days = <String, int>{};

  DateTime get today {
    final n = _clock();
    return DateTime(n.year, n.month, n.day);
  }

  bool has(DateTime day, RamadanItem item) => (_days[dayKey(day)] ?? 0) & (1 << item.index) != 0;

  void set(DateTime day, RamadanItem item, bool value) {
    final key = dayKey(day);
    final bit = 1 << item.index;
    final now = _days[key] ?? 0;
    final next = value ? now | bit : now & ~bit;
    if (next == now) return;
    if (next == 0) {
      _days.remove(key);
    } else {
      _days[key] = next;
    }
    prefs.setString(_key, jsonEncode(_days));
    notifyListeners();
  }

  void toggle(DateTime day, RamadanItem item) => set(day, item, !has(day, item));

  /// How many of [days] have [item] ticked.
  int count(Iterable<DateTime> days, RamadanItem item) => days.where((d) => has(d, item)).length;

  /// Days in a row with [item] ticked, ending today (or yesterday while
  /// today is not yet ticked, so a streak does not look broken in the
  /// morning).
  int streak(RamadanItem item) {
    var day = today;
    if (!has(day, item)) day = DateTime(day.year, day.month, day.day - 1);
    var n = 0;
    while (has(day, item)) {
      n++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return n;
  }
}

/// What can be ticked for a night of the last ten.
enum NightItem { qiyam, dua, istighfar, sadaqa, quran }

/// The nights of the last ten of Ramadan and what was done in each, by
/// Hijri year so one Ramadan does not spill into the next.
class LastTenLog extends ChangeNotifier {
  LastTenLog(this.prefs) {
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        _nights = (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
      } catch (_) {}
    }
  }

  static const _key = 'ramadan.lastTen';

  final SharedPreferences prefs;
  var _nights = <String, int>{};

  String _k(int year, int night) => '$year:$night';

  bool has(int year, int night, NightItem item) => (_nights[_k(year, night)] ?? 0) & (1 << item.index) != 0;

  void toggle(int year, int night, NightItem item) {
    final key = _k(year, night);
    final now = _nights[key] ?? 0;
    final next = now ^ (1 << item.index);
    if (next == 0) {
      _nights.remove(key);
    } else {
      _nights[key] = next;
    }
    prefs.setString(_key, jsonEncode(_nights));
    notifyListeners();
  }

  /// How many things were done on [night].
  int done(int year, int night) {
    var n = 0;
    for (final item in NightItem.values) {
      if (has(year, night, item)) n++;
    }
    return n;
  }
}

/// The nights of the last ten of a Ramadan of [length] days: from the 21st
/// to the last. The odd ones are the nights the Prophet pointed to.
List<int> lastTenNights(int length) => [for (var n = 21; n <= length; n++) n];

bool isOddNight(int night) => night.isOdd;
