import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/language.dart';
import 'ramadan.dart' show dayKey;

/// The little things a child can do each day of Ramadan.
List<String> kidsRamadanTasks() => [
  tr('صلّيتُ مع أهلي', 'I prayed with my family'),
  tr('قرأتُ سورة أحفظها', 'I read a surah I know'),
  tr('قلتُ أذكار الصباح أو المساء', 'I said my morning or evening azkar'),
  tr('ساعدتُ في البيت', 'I helped at home'),
  tr('تصدّقتُ بشيء صغير', 'I gave something small'),
  tr('كنتُ لطيفًا مع إخوتي وأصدقائي', 'I was kind to my siblings and friends'),
];

const kidsTaskCount = 6;

/// A child's board for Ramadan: the tasks done each day, a star for a day
/// with at least [starAt] of them, and the parent's pledge to follow up.
class KidsRamadanBoard extends ChangeNotifier {
  KidsRamadanBoard(this.prefs) {
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        name = (j['name'] as String?) ?? '';
        pledged = (j['pledged'] as bool?) ?? false;
        _days = (j['days'] as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
      } catch (_) {}
    }
  }

  static const _key = 'ramadan.kids';

  /// Tasks that make a star.
  static const starAt = 4;

  final SharedPreferences prefs;
  var name = '';
  var pledged = false;
  var _days = <String, int>{};

  bool has(DateTime day, int task) => ((_days[dayKey(day)] ?? 0) >> task) & 1 == 1;

  int count(DateTime day) => [for (var t = 0; t < kidsTaskCount; t++) if (has(day, t)) t].length;

  bool star(DateTime day) => count(day) >= starAt;

  int stars(Iterable<DateTime> days) => days.where(star).length;

  /// Every day with a star, wherever it falls.
  int get totalStars => _days.values.where((bits) => _bitCount(bits) >= starAt).length;

  static int _bitCount(int v) {
    var n = 0;
    for (var x = v; x > 0; x >>= 1) {
      n += x & 1;
    }
    return n;
  }

  void toggle(DateTime day, int task) {
    final bits = (_days[dayKey(day)] ?? 0) ^ (1 << task);
    if (bits == 0) {
      _days.remove(dayKey(day));
    } else {
      _days[dayKey(day)] = bits;
    }
    _save();
  }

  /// The parent's pledge, with the child's name.
  void pledge(String childName) {
    name = childName.trim();
    pledged = true;
    _save();
  }

  void reset() {
    name = '';
    pledged = false;
    _days = {};
    _save();
  }

  void _save() {
    prefs.setString(_key, jsonEncode({'name': name, 'pledged': pledged, 'days': _days}));
    notifyListeners();
  }
}
