import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which reminders the user wants. Saved under `notify.*`.
class NotificationSettings extends ChangeNotifier {
  NotificationSettings(this.prefs) {
    for (final prayer in prayers) {
      _prayer[prayer] = prefs.getBool('notify.${prayer.name}') ?? true;
    }
    minutesBefore = prefs.getInt('notify.minutesBefore') ?? 0;
    morningAzkar = prefs.getBool('notify.morningAzkar') ?? true;
    eveningAzkar = prefs.getBool('notify.eveningAzkar') ?? true;
    wird = prefs.getBool('notify.wird') ?? true;
    wirdMinutes = prefs.getInt('notify.wirdMinutes') ?? 21 * 60;
    friday = prefs.getBool('notify.friday') ?? true;
    suhoor = prefs.getBool('notify.suhoor') ?? true;
    khatma = prefs.getBool('notify.khatma') ?? true;
    lastThird = prefs.getBool('notify.lastThird') ?? false;
    dailyAyah = prefs.getBool('notify.dailyAyah') ?? true;
    fasting = prefs.getBool('notify.fasting') ?? true;
    fastingWeekly = prefs.getBool('notify.fastingWeekly') ?? true;
    adhanUri = prefs.getString('notify.adhanUri');
    adhanTitle = prefs.getString('notify.adhanTitle');
  }

  /// The sound of prayer-time notifications (a URI of one of the phone's
  /// sounds), or null for the default notification sound.
  String? adhanUri;
  String? adhanTitle;

  void setAdhanSound(String? uri, String? title) {
    adhanUri = uri;
    adhanTitle = title;
    if (uri == null) {
      prefs
        ..remove('notify.adhanUri')
        ..remove('notify.adhanTitle');
    } else {
      prefs
        ..setString('notify.adhanUri', uri)
        ..setString('notify.adhanTitle', title ?? '');
    }
    notifyListeners();
  }

  static const prayers = [
    Prayer.fajr,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];
  static const beforeOptions = [0, 5, 10, 15, 30];

  final SharedPreferences prefs;
  final _prayer = <Prayer, bool>{};

  /// Minutes before each prayer for an extra reminder; 0 means none.
  late int minutesBefore;
  late bool morningAzkar;
  late bool eveningAzkar;
  late bool wird;

  /// Time of the wird reminder, in minutes after midnight.
  late int wirdMinutes;

  /// Al-Kahf in the morning and du'a in the last hour of Friday.
  late bool friday;

  /// The ayah of the day, each morning.
  late bool dailyAyah;

  void setDailyAyah(bool value) {
    dailyAyah = value;
    prefs.setBool('notify.dailyAyah', value);
    notifyListeners();
  }

  /// The evening before a recommended fast (Arafah, Ashura, the white
  /// days...), and before Mondays and Thursdays when [fastingWeekly].
  late bool fasting;
  late bool fastingWeekly;

  void setFasting(bool value) {
    fasting = value;
    prefs.setBool('notify.fasting', value);
    notifyListeners();
  }

  void setFastingWeekly(bool value) {
    fastingWeekly = value;
    prefs.setBool('notify.fastingWeekly', value);
    notifyListeners();
  }

  /// Every night, a reminder when the last third of the night begins.
  late bool lastThird;

  void setLastThird(bool value) {
    lastThird = value;
    prefs.setBool('notify.lastThird', value);
    notifyListeners();
  }

  /// In Ramadan, with a Ramadan khatma plan, a reminder after Dhuhr and
  /// after Isha of what is left of the day's reading.
  late bool khatma;

  void setKhatma(bool value) {
    khatma = value;
    prefs.setBool('notify.khatma', value);
    notifyListeners();
  }

  /// In Ramadan, a reminder to eat suhoor before Fajr.
  late bool suhoor;

  void setSuhoor(bool value) {
    suhoor = value;
    prefs.setBool('notify.suhoor', value);
    notifyListeners();
  }

  bool prayerEnabled(Prayer prayer) => _prayer[prayer] ?? false;

  void setPrayer(Prayer prayer, bool value) {
    _prayer[prayer] = value;
    prefs.setBool('notify.${prayer.name}', value);
    notifyListeners();
  }

  void setMinutesBefore(int value) {
    minutesBefore = value;
    prefs.setInt('notify.minutesBefore', value);
    notifyListeners();
  }

  void setMorningAzkar(bool value) {
    morningAzkar = value;
    prefs.setBool('notify.morningAzkar', value);
    notifyListeners();
  }

  void setEveningAzkar(bool value) {
    eveningAzkar = value;
    prefs.setBool('notify.eveningAzkar', value);
    notifyListeners();
  }

  void setWird(bool value) {
    wird = value;
    prefs.setBool('notify.wird', value);
    notifyListeners();
  }

  void setFriday(bool value) {
    friday = value;
    prefs.setBool('notify.friday', value);
    notifyListeners();
  }

  void setWirdMinutes(int value) {
    wirdMinutes = value;
    prefs.setInt('notify.wirdMinutes', value);
    notifyListeners();
  }

  /// Changes whenever anything that affects the schedule changes.
  String get signature => [
    for (final p in prayers) prayerEnabled(p) ? 1 : 0,
    minutesBefore,
    morningAzkar,
    eveningAzkar,
    wird,
    wirdMinutes,
    friday,
    suhoor,
    khatma,
    lastThird,
    dailyAyah,
    fasting,
    fastingWeekly,
    adhanUri,
  ].join(',');
}
