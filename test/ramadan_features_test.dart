import 'package:flutter_test/flutter_test.dart';
import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:quranapplication/hifz/hifz.dart';
import 'package:quranapplication/hifz/plan.dart';
import 'package:quranapplication/hijri/hijri.dart';
import 'package:quranapplication/notifications/notification_settings.dart';
import 'package:quranapplication/notifications/planner.dart';
import 'package:quranapplication/prayer/prayer.dart';
import 'package:quranapplication/providers/settings_provider.dart';
import 'package:quranapplication/quran/search.dart';
import 'package:quranapplication/ramadan/ramadan_screens.dart';
import 'package:quranapplication/recite/mistake_log.dart';
import 'package:quranapplication/recite/speech_model.dart';
import 'package:quranapplication/ramadan/khatma.dart';
import 'package:quranapplication/ramadan/last_ten_texts.dart';
import 'package:quranapplication/ramadan/ramadan.dart';
import 'package:quranapplication/ramadan/ramadan_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  var now = DateTime(2027, 2, 9, 10);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime(2027, 2, 9, 10);
  });

  group('Ramadan khatma', () {
    RamadanKhatma make() => RamadanKhatma(prefs, clock: () => now);

    test('shares the Quran over the days and the day over the five prayers', () {
      final k = make()..create(khatmas: 1, days: 30);
      expect(k.todayTarget, 21); // 604 / 30, rounded up
      final slots = k.slots;
      expect(slots.map((s) => s.pages), [5, 4, 4, 4, 4], reason: 'the first takes the extra page');
      expect(slots.first.firstPage, 1);
      expect(slots.first.lastPage, 5);
      expect(slots[1].firstPage, 6);
      expect(slots.last.lastPage, 21);
    });

    test('a tick moves the reading on, and taking it back undoes it', () {
      final k = make()..create(khatmas: 1, days: 30);
      k.toggleSlot(0);
      expect(k.read, 5);
      expect(k.readToday, 5);
      expect(k.todayTarget, 21, reason: 'the day’s share does not shrink as it is read');
      expect(k.slots.first.done, isTrue);
      k.toggleSlot(0);
      expect(k.read, 0);
      expect(k.slots.first.done, isFalse);
    });

    test('a day missed is shared out over the days left', () {
      final k = make()..create(khatmas: 1, days: 30);
      now = now.add(const Duration(days: 1));
      expect(k.dayIndex, 1);
      expect(k.todayTarget, 21, reason: '604 over 29 days');
      now = now.add(const Duration(days: 9)); // day 10, nothing read yet
      expect(k.todayTarget, 31, reason: '604 over 20 days, rounded up');
      expect(k.firstPageToday, 1);
    });

    test('reading ahead lowers what is asked later', () {
      final k = make()..create(khatmas: 1, days: 30);
      k.addPages(60);
      now = now.add(const Duration(days: 1));
      expect(k.todayTarget, 19, reason: '544 over 29 days, rounded up');
      expect(k.firstPageToday, 61);
    });

    test('two khatmas go round the mushaf again, and the end is the end', () {
      final k = make()..create(khatmas: 2, days: 30);
      k.addPages(600);
      now = now.add(const Duration(days: 1));
      // Page 601 on; a sitting crosses the end back to page 1.
      expect(k.firstPageToday, 601);
      expect(k.slots.any((s) => s.lastPage < s.firstPage), isTrue);
      k.addPages(608);
      expect(k.finished, isTrue);
      expect(k.todayTarget, 0);
      expect(k.reminderText, isNull);
    });

    test('is kept, and can be dropped', () {
      make()
        ..create(khatmas: 1, days: 29)
        ..toggleSlot(1);
      final again = make();
      expect(again.active, isTrue);
      expect(again.days, 29);
      expect(again.read, 4);
      expect(again.slots[1].done, isTrue);
      again.reset();
      expect(make().active, isFalse);
    });

    test('the reminder says how many pages of today are left', () {
      final k = make()..create(khatmas: 1, days: 30);
      expect(k.reminderText, '21');
      k.toggleSlot(0);
      expect(k.reminderText, '16');
    });
  });

  group('Ramadan days and nights', () {
    test('the day of Ramadan, the season and the night', () {
      final days = ramadanDays(DateTime(2027, 1, 1));
      final first = days.first;
      expect(ramadanDayOf(first), 1);
      expect(ramadanDayOf(days[9]), 10);
      expect(ramadanDayOf(first.subtract(const Duration(days: 1))), isNull);
      expect(ramadanSeason(first.subtract(const Duration(days: 12))), isTrue, reason: 'Sha’ban');
      expect(ramadanSeason(first.subtract(const Duration(days: 80))), isFalse);
      expect(ramadanSeason(days.last.add(const Duration(days: 2))), isTrue, reason: 'Eid days');
      expect(ramadanSeason(days.last.add(const Duration(days: 12))), isFalse);
      final maghrib = DateTime(2027, 3, 5, 18);
      expect(tonightOf(DateTime(2027, 3, 5, 12), 25, maghrib), 25, reason: 'before Maghrib it is still the night of day 25');
      expect(tonightOf(DateTime(2027, 3, 5, 19), 25, maghrib), 26, reason: 'after Maghrib the next night began');
    });
  });

  group('Ramadan tracker', () {
    test('ticks, counts and streaks', () {
      final t = RamadanTracker(prefs, clock: () => now);
      final d = DateTime(2027, 2, 9);
      expect(t.has(d, RamadanItem.fast), isFalse);
      t.toggle(d, RamadanItem.fast);
      t.toggle(d, RamadanItem.azkar);
      expect(t.has(d, RamadanItem.fast), isTrue);
      expect(t.has(d, RamadanItem.azkar), isTrue);
      expect(t.has(d, RamadanItem.taraweeh), isFalse);
      // Three days in a row, the last being today.
      t.set(DateTime(2027, 2, 8), RamadanItem.fast, true);
      t.set(DateTime(2027, 2, 7), RamadanItem.fast, true);
      expect(t.streak(RamadanItem.fast), 3);
      // A gap ends it.
      t.set(DateTime(2027, 2, 8), RamadanItem.fast, false);
      expect(t.streak(RamadanItem.fast), 1);
      expect(t.count([for (var i = 5; i <= 9; i++) DateTime(2027, 2, i)], RamadanItem.fast), 2);
      // Today not yet ticked: the streak up to yesterday still counts.
      t.set(d, RamadanItem.fast, false);
      t.set(DateTime(2027, 2, 8), RamadanItem.fast, true);
      expect(t.streak(RamadanItem.fast), 2);
    });

    test('is kept', () {
      RamadanTracker(prefs, clock: () => now).toggle(DateTime(2027, 2, 9), RamadanItem.sadaqa);
      expect(RamadanTracker(prefs, clock: () => now).has(DateTime(2027, 2, 9), RamadanItem.sadaqa), isTrue);
    });
  });

  group('Last ten nights', () {
    test('nights from the 21st, odd ones marked', () {
      expect(lastTenNights(30), [21, 22, 23, 24, 25, 26, 27, 28, 29, 30]);
      expect(lastTenNights(29).last, 29);
      expect([for (final n in lastTenNights(30)) if (isOddNight(n)) n], [21, 23, 25, 27, 29]);
    });

    test('what was done each night, per year, and kept', () {
      final log = LastTenLog(prefs);
      log.toggle(1448, 27, NightItem.qiyam);
      log.toggle(1448, 27, NightItem.dua);
      expect(log.done(1448, 27), 2);
      expect(log.done(1449, 27), 0);
      log.toggle(1448, 27, NightItem.dua);
      expect(log.has(1448, 27, NightItem.dua), isFalse);
      expect(LastTenLog(prefs).has(1448, 27, NightItem.qiyam), isTrue);
    });
  });

  test('the last ten nights texts come word for word from Riyad as-Salihin', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final texts = await loadLastTenTexts();
    expect(texts.length, 3);
    expect(texts[0].text, contains('أحيا'));
    expect(texts[1].text, contains('الوتر'));
    expect(texts[2].text, contains('اللهم إنك عفو تحب العفو'));
    for (final t in texts) {
      expect(t.source, contains('رياض الصالحين'));
      // Each carries who reported it, as printed in the book.
      expect(t.text, contains('(('));
    }
    final raw = await rootBundle.loadString(riyadAsset);
    // Verbatim: the exact text is in the book.
    for (final t in texts) {
      expect(raw.contains(t.text.replaceAll('\n', '\\n').replaceAll('"', '\\"')), isTrue);
    }
  });

  group('Ramadan screens', () {
    setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

    Widget app(Widget home, {RamadanKhatma? khatma, RamadanTracker? tracker}) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => khatma ?? RamadanKhatma(prefs)),
        ChangeNotifierProvider(create: (_) => tracker ?? RamadanTracker(prefs)),
        ChangeNotifierProvider(create: (_) => LastTenLog(prefs)),
        ChangeNotifierProvider(create: (_) => SettingsProvider(prefs)),
        ChangeNotifierProvider(create: (_) => PrayerProvider(prefs)),
        ChangeNotifierProvider(create: (_) => MistakeLog(prefs)),
        ChangeNotifierProvider(create: (_) => HifzProvider(prefs)),
        ChangeNotifierProvider(create: (_) => HifzPlanProvider(prefs, ayahCounts: [for (var i = 0; i < 114; i++) 10])),
        ChangeNotifierProvider(create: (_) => SpeechModel(folder: Future.value(null))),
      ],
      child: MaterialApp(home: home),
    );

    testWidgets('the khatma is only made by holding, then its sittings can be ticked', (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      final khatma = RamadanKhatma(prefs);
      await tester.pumpWidget(app(const KhatmaScreen(), khatma: khatma));
      expect(find.text('معاينة الخطة'), findsOneWidget);
      final hold = find.byIcon(Icons.fingerprint_rounded);
      await tester.ensureVisible(hold);
      await tester.pump();
      var finger = await tester.startGesture(tester.getCenter(hold));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await finger.up();
      await tester.pumpAndSettle();
      expect(khatma.active, isFalse, reason: 'let go too soon');
      finger = await tester.startGesture(tester.getCenter(hold));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));
      await finger.up();
      await tester.pumpAndSettle();
      expect(khatma.active, isTrue);
      // Five sittings after the prayers, the first one ticked off.
      expect(find.text('بعد الفجر'), findsOneWidget);
      expect(find.text('بعد العشاء'), findsOneWidget);
      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();
      expect(khatma.read, khatma.slots.first.pages);
      expect(find.textContaining('وِرد اليوم'), findsOneWidget);
    });

    testWidgets('the last ten nights: the texts from Riyad as-Salihin, and the nights to tick', (tester) async {
      tester.view.physicalSize = const Size(900, 3200);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => rootBundle.loadString(riyadAsset));
      await tester.pumpWidget(app(const LastTenScreen()));
      // The file is read outside the test clock; let that finish.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.textContaining('تحب العفو'), findsOneWidget);
      expect(find.textContaining('رياض الصالحين'), findsWidgets);
      expect(find.text('الليلة 21 · وتر'), findsOneWidget);
      expect(find.text('الليلة 22'), findsOneWidget);
      await tester.ensureVisible(find.text('الليلة 27 · وتر'));
      await tester.pump();
      await tester.tap(find.text('الليلة 27 · وتر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('قيام الليل'));
      await tester.pump();
      final first = ramadanDays(DateTime.now()).first;
      final log = Provider.of<LastTenLog>(tester.element(find.byType(LastTenScreen)), listen: false);
      expect(log.has(hijriOf(first).year, 27, NightItem.qiyam), isTrue);
    });

    testWidgets('the tracker ticks today and shows the days', (tester) async {
      tester.view.physicalSize = const Size(900, 2800);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      final tracker = RamadanTracker(prefs);
      await tester.pumpWidget(app(const RamadanTrackerScreen(), tracker: tracker));
      expect(find.text('اليوم'), findsOneWidget);
      await tester.tap(find.text('الصيام'));
      await tester.pump();
      expect(tracker.has(tracker.today, RamadanItem.fast), isTrue);
      expect(find.text('سلسلة الصيام'), findsOneWidget);
      // One dot for each day of the month.
      expect(find.text('29'), findsOneWidget);
    });

    testWidgets('tonight’s recitation: the plan’s portion, and finishing it is ticked', (tester) async {
      tester.view.physicalSize = const Size(900, 2800);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      await tester.runAsync(QuranSearch.load);
      final quran = QuranSearch.loaded!;
      final tracker = RamadanTracker(prefs);
      final plan = HifzPlanProvider(prefs, ayahCounts: [for (var s = 1; s <= 114; s++) quran.ayahsOfSurah(s).length])
        ..create(surahs: surahsOf(PlanScope.juzAmmaBackwards), perDay: 3);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: plan),
            ChangeNotifierProvider(create: (_) => HifzProvider(prefs)),
            ChangeNotifierProvider(create: (_) => MistakeLog(prefs)),
            ChangeNotifierProvider.value(value: tracker),
            ChangeNotifierProvider(create: (_) => SpeechModel(folder: Future.value(null))),
          ],
          child: const MaterialApp(home: NightRecitationScreen()),
        ),
      );
      expect(find.text('من خطة حفظك'), findsOneWidget);
      expect(tracker.has(tracker.today, RamadanItem.tasmee), isFalse);
      await tester.tap(find.text('سمّع'));
      await tester.pumpAndSettle();
      // The portion is the first three ayahs of An-Nas, nothing more.
      final ayahs = quran.ayahsOfSurah(114);
      await tester.enterText(find.byType(TextField), [for (final a in ayahs.take(3)) a.text].join(' '));
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      expect(tracker.has(tracker.today, RamadanItem.tasmee), isTrue);
    });
  });

  group('Ramadan khatma reminders', () {
    Future<(PrayerProvider, NotificationSettings)> setup() async {
      final p = await SharedPreferences.getInstance();
      final prayer = PrayerProvider(p)..setCity(cities.firstWhere((c) => c.arabicName == 'دمشق'));
      return (prayer, NotificationSettings(p));
    }

    List<PlannedNotification> plan(PrayerProvider prayer, NotificationSettings settings, {bool active = true, int left = 7}) =>
        planNotifications(
          prayer: prayer,
          settings: settings,
          now: DateTime(2027, 2, 10, 5),
          wirdDoneToday: false,
          days: 2,
          khatmaActive: active,
          khatmaLeftToday: left,
        ).where((n) => n.title == 'ختمة رمضان').toList();

    test('after Dhuhr and Isha on the days of Ramadan, with what is left today', () async {
      final (prayer, settings) = await setup();
      final notes = plan(prayer, settings);
      expect(notes, hasLength(4));
      expect(notes.first.body, contains('7 صفحة'));
      expect(notes.first.body, contains('بعد الظهر'));
      expect(notes.last.body, isNot(contains('7')), reason: 'tomorrow’s is general');
      final times = {for (final t in prayer.timesOn(DateTime(2027, 2, 10))) t.prayer: t.time};
      expect(notes.first.time, times[Prayer.dhuhr]!.add(const Duration(minutes: 15)));
    });

    test('none without a plan, when switched off, when today is done, or outside Ramadan', () async {
      final (prayer, settings) = await setup();
      expect(plan(prayer, settings, active: false), isEmpty);
      expect(plan(prayer, settings, left: 0), hasLength(2), reason: 'only tomorrow’s');
      settings.setKhatma(false);
      expect(plan(prayer, settings), isEmpty);
      settings.setKhatma(true);
      final outside = planNotifications(
        prayer: prayer,
        settings: settings,
        now: DateTime(2026, 12, 10, 5),
        wirdDoneToday: false,
        days: 2,
        khatmaActive: true,
        khatmaLeftToday: 7,
      );
      expect(outside.where((n) => n.title == 'ختمة رمضان'), isEmpty);
    });
  });
}
