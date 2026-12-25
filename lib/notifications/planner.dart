import 'package:adhan_dart/adhan_dart.dart';

import '../hijri/hijri.dart';
import '../prayer/prayer.dart';
import '../ramadan/ramadan.dart';
import 'notification_settings.dart';
import '../core/language.dart';
import '../quran/quran.dart';
import '../quran/search.dart';

enum ReminderKind {
  prayer,
  beforePrayer,
  azkar,
  wird,
  friday,
  ramadan,
  fasting,
  daily,
}

/// How long before Fajr the suhoor reminder comes.
const suhoorBefore = Duration(minutes: 45);

/// Tapping a notification with this payload opens Surah Al-Kahf.
const openKahfPayload = 'open:kahf';

class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.time,
    required this.title,
    required this.body,
    required this.kind,
    this.payload,
  });

  final int id;

  /// Local time.
  final DateTime time;
  final String title;
  final String body;
  final ReminderKind kind;

  /// What to open when the notification is tapped.
  final String? payload;

  @override
  String toString() => '$id $time $title';
}

/// Slots per day; a notification's id is day * [_slots] + slot.
const _slots = 24;

/// The notifications to schedule for [days] days starting today, given the
/// prayer times and the user's choices. Only times after [now] are kept.
///
/// [wirdDoneToday] drops today's wird reminder once the goal is met.
List<PlannedNotification> planNotifications({
  required PrayerProvider prayer,
  required NotificationSettings settings,
  required DateTime now,
  required bool wirdDoneToday,
  int days = 7,
  int hijriOffset = 0,
  Ayah? Function(DateTime day)? ayahOfDay,
  bool khatmaActive = false,
  int khatmaLeftToday = -1,
}) {
  final planned = <PlannedNotification>[];
  final today = DateTime(now.year, now.month, now.day);

  for (var day = 0; day < days; day++) {
    final date = today.add(Duration(days: day));
    final base = day * _slots;

    if (prayer.hasLocation) {
      final times = {for (final t in prayer.timesOn(date)) t.prayer: t};

      for (final (i, p) in NotificationSettings.prayers.indexed) {
        if (!settings.prayerEnabled(p)) continue;
        final t = times[p]!;
        planned.add(
          PlannedNotification(
            id: base + i,
            time: t.time,
            title: tr(
              'حان الآن وقت صلاة ${t.name}',
              'It is time for ${t.name}',
            ),
            body: prayer.placeName == null
                ? tr('حيّ على الصلاة', 'Come to prayer')
                : tr(
                    'حيّ على الصلاة · ${prayer.placeName}',
                    'Come to prayer · ${prayer.placeName}',
                  ),
            kind: ReminderKind.prayer,
          ),
        );
        if (settings.minutesBefore > 0) {
          planned.add(
            PlannedNotification(
              id: base + 5 + i,
              time: t.time.subtract(Duration(minutes: settings.minutesBefore)),
              title: tr(
                'صلاة ${t.name} بعد ${minutesLabel(settings.minutesBefore)}',
                '${t.name} in ${minutesLabel(settings.minutesBefore)}',
              ),
              body: tr('استعد للصلاة', 'Get ready for the prayer'),
              kind: ReminderKind.beforePrayer,
            ),
          );
        }
      }

      if (settings.morningAzkar) {
        planned.add(
          PlannedNotification(
            id: base + 10,
            time: times[Prayer.fajr]!.time.add(const Duration(minutes: 20)),
            title: tr('أذكار الصباح', 'Morning azkar'),
            body: tr(
              'حصّن يومك بأذكار الصباح',
              'Begin your day with the morning azkar',
            ),
            kind: ReminderKind.azkar,
          ),
        );
      }
      if (settings.eveningAzkar) {
        planned.add(
          PlannedNotification(
            id: base + 11,
            time: times[Prayer.asr]!.time.add(const Duration(minutes: 20)),
            title: tr('أذكار المساء', 'Evening azkar'),
            body: tr('لا تنسَ أذكار المساء', 'Do not forget the evening azkar'),
            kind: ReminderKind.azkar,
          ),
        );
      }
    }

    if (settings.suhoor &&
        prayer.hasLocation &&
        isRamadan(date, offset: hijriOffset)) {
      final fajr = prayer.timesOn(date).first.time;
      planned.add(
        PlannedNotification(
          id: base + 15,
          time: fajr.subtract(suhoorBefore),
          title: tr('السحور', 'Suhoor'),
          body: tr(
            'تسحّروا فإن في السحور بركة. يبدأ الصيام عند الفجر.',
            'Eat suhoor, for in suhoor there is blessing. The fast begins at Fajr.',
          ),
          kind: ReminderKind.ramadan,
        ),
      );
    }

    // The Ramadan khatma: after Dhuhr and after Isha, what is left to read.
    if (settings.khatma &&
        khatmaActive &&
        prayer.hasLocation &&
        isRamadan(date, offset: hijriOffset) &&
        !(day == 0 && khatmaLeftToday == 0)) {
      final times = {for (final t in prayer.timesOn(date)) t.prayer: t.time};
      final left = day == 0 && khatmaLeftToday > 0 ? khatmaLeftToday : null;
      for (final (slot, p, label) in [
        (18, Prayer.dhuhr, tr('بعد الظهر', 'after Dhuhr')),
        (19, Prayer.isha, tr('بعد العشاء', 'after Isha')),
      ]) {
        planned.add(
          PlannedNotification(
            id: base + slot,
            time: times[p]!.add(const Duration(minutes: 15)),
            title: tr('ختمة رمضان', 'Ramadan khatma'),
            body: left == null
                ? tr('وِردك $label: افتح ختمتك وأكمل صفحات اليوم', 'Your reading $label: open your khatma and finish today’s pages')
                : tr('بقي من وِرد اليوم $left صفحة، $label', '$left pages of today’s reading are left, $label'),
            kind: ReminderKind.ramadan,
          ),
        );
      }
    }

    // The last third of the night, from tonight's Maghrib to tomorrow's Fajr.
    if (settings.lastThird && prayer.hasLocation) {
      final maghrib = prayer.timesOn(date).firstWhere((t) => t.prayer == Prayer.maghrib).time;
      final fajr = prayer.timesOn(date.add(const Duration(days: 1))).first.time;
      final start = maghrib.add(Duration(microseconds: fajr.difference(maghrib).inMicroseconds * 2 ~/ 3));
      planned.add(
        PlannedNotification(
          id: base + 20,
          time: start,
          title: tr('الثلث الأخير من الليل', 'The last third of the night'),
          body: tr('بدأ الآن: وقت القيام والدعاء والاستغفار', 'It has begun: a time for prayer, du‘a and seeking forgiveness'),
          kind: ReminderKind.daily,
        ),
      );
    }

    if (settings.dailyAyah && ayahOfDay != null) {
      final ayah = ayahOfDay(date);
      if (ayah != null) {
        planned.add(
          PlannedNotification(
            id: base + 17,
            time: date.add(const Duration(hours: 9)),
            title: tr('آية اليوم', 'Ayah of the day'),
            body:
                '${ayah.text} ﴿${ayah.number}﴾ — '
                '${surahTitle(ayah.surah)}',
            kind: ReminderKind.daily,
          ),
        );
      }
    }

    if (settings.fasting) {
      final tomorrow = DateTime(date.year, date.month, date.day + 1);
      final note = fastingReminderFor(
        tomorrow,
        offset: hijriOffset,
        weekly: settings.fastingWeekly,
      );
      if (note != null) {
        final isha = prayer.hasLocation
            ? prayer.timesOn(date).last.time.add(const Duration(minutes: 30))
            : null;
        planned.add(
          PlannedNotification(
            id: base + 16,
            time: isha ?? date.add(const Duration(hours: 21)),
            title: tr('صيام التطوّع', 'Voluntary fast'),
            body: note,
            kind: ReminderKind.fasting,
          ),
        );
      }
    }

    if (settings.friday && date.weekday == DateTime.friday) {
      final times = prayer.hasLocation
          ? {for (final t in prayer.timesOn(date)) t.prayer: t.time}
          : null;
      planned.add(
        PlannedNotification(
          id: base + 13,
          // Two hours after sunrise, or mid-morning without a location.
          time:
              times?[Prayer.sunrise]?.add(const Duration(hours: 2)) ??
              date.add(const Duration(hours: 10)),
          title: tr('يوم الجمعة', 'Friday'),
          body: tr(
            'من سنن يوم الجمعة قراءة سورة الكهف. اضغط لفتحها.',
            'Reading Surah Al-Kahf is a sunnah of Friday. Tap to open it.',
          ),
          kind: ReminderKind.friday,
          payload: openKahfPayload,
        ),
      );
      if (times != null) {
        planned.add(
          PlannedNotification(
            id: base + 14,
            time: times[Prayer.maghrib]!.subtract(const Duration(hours: 1)),
            title: tr('آخر ساعة من يوم الجمعة', 'The last hour of Friday'),
            body: tr(
              'أكثر من الدعاء والصلاة على النبي صلى الله عليه وسلم',
              'Make plenty of du‘a and send blessings upon the Prophet (peace be upon him)',
            ),
            kind: ReminderKind.friday,
          ),
        );
      }
    }

    if (settings.wird && !(day == 0 && wirdDoneToday)) {
      planned.add(
        PlannedNotification(
          id: base + 12,
          time: date.add(Duration(minutes: settings.wirdMinutes)),
          title: tr('وردك من القرآن', 'Your daily Quran reading'),
          body: tr(
            'لم تُتمّ وردك اليوم بعد، ولو صفحة واحدة',
            'You have not finished today’s reading yet — even one page counts',
          ),
          kind: ReminderKind.wird,
        ),
      );
    }
  }

  return [
    for (final n in planned)
      if (n.time.isAfter(now)) n,
  ]..sort((a, b) => a.time.compareTo(b.time));
}

/// "5 دقائق", "15 دقيقة".
String minutesLabel(int n) =>
    isEnglish ? '$n minutes' : (n <= 10 ? '$n دقائق' : '$n دقيقة');
