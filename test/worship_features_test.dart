import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quranapplication/notifications/notification_settings.dart';
import 'package:quranapplication/notifications/planner.dart';
import 'package:quranapplication/prayer/prayer.dart';
import 'package:quranapplication/providers/settings_provider.dart';
import 'package:quranapplication/quran/search.dart';
import 'package:quranapplication/ramadan/kids_board.dart';
import 'package:quranapplication/ramadan/kids_screen.dart';
import 'package:quranapplication/ramadan/taraweeh_screen.dart';
import 'package:quranapplication/recite/speech_source.dart';
import 'package:quranapplication/worship/night_and_zakat.dart';
import 'package:quranapplication/worship/worship_log.dart';
import 'package:quranapplication/worship/worship_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  var now = DateTime(2027, 1, 5, 10);
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime(2027, 1, 5, 10);
  });

  group('Prayers and what is owed', () {
    test('each prayer has its own mark, and one tap goes round', () {
      final log = WorshipLog(prefs, clock: () => now);
      final d = log.today;
      log.cycle(d, Obligation.asr);
      expect(log.status(d, Obligation.asr), PrayerStatus.onTime);
      expect(log.status(d, Obligation.fajr), PrayerStatus.none);
      log.cycle(d, Obligation.asr);
      log.cycle(d, Obligation.asr);
      expect(log.status(d, Obligation.asr), PrayerStatus.missed);
      log.cycle(d, Obligation.asr);
      expect(log.status(d, Obligation.asr), PrayerStatus.none);
      // Kept.
      log.setStatus(d, Obligation.isha, PrayerStatus.late);
      expect(WorshipLog(prefs, clock: () => now).status(d, Obligation.isha), PrayerStatus.late);
    });

    test('a prayer marked missed is owed, and un-marking takes it back', () {
      final qada = QadaBook(prefs);
      final log = WorshipLog(prefs, qada: qada, clock: () => now);
      final d = log.today;
      log.setStatus(d, Obligation.fajr, PrayerStatus.missed);
      expect(qada.owed(Obligation.fajr), 1);
      log.setStatus(d, Obligation.fajr, PrayerStatus.late);
      expect(qada.owed(Obligation.fajr), 0, reason: 'it was prayed after all');
      // A count the reader set is not lost.
      qada.setOwed(Obligation.dhuhr, 40);
      log.setStatus(d, Obligation.dhuhr, PrayerStatus.missed);
      expect(qada.owed(Obligation.dhuhr), 41);
      log.setStatus(d, Obligation.dhuhr, PrayerStatus.none);
      expect(qada.owed(Obligation.dhuhr), 40);
    });

    test('streak counts days with all five, and the week shows each day', () {
      final log = WorshipLog(prefs, clock: () => now);
      for (var back = 0; back < 3; back++) {
        for (final p in Obligation.values) {
          log.setStatus(DateTime(2027, 1, 5 - back), p, back == 1 ? PrayerStatus.late : PrayerStatus.onTime);
        }
      }
      expect(log.streak, 3, reason: 'late counts as prayed');
      log.setStatus(DateTime(2027, 1, 4), Obligation.maghrib, PrayerStatus.missed);
      expect(log.streak, 1);
      expect(log.week().length, 7);
      expect(log.week().last.$2, 5);
      // Today not finished yet: yesterday’s run still shows.
      final fresh = WorshipLog(prefs, clock: () => DateTime(2027, 1, 6, 8));
      expect(fresh.streak, 1, reason: 'today has none yet, yesterday had all five, the day before a miss');
    });

    test('extras are ticked per day', () {
      final log = WorshipLog(prefs, clock: () => now);
      log.toggle(log.today, Extra.witr);
      expect(log.has(log.today, Extra.witr), isTrue);
      expect(log.has(log.today, Extra.duha), isFalse);
      expect(log.has(DateTime(2027, 1, 4), Extra.witr), isFalse);
      log.toggle(log.today, Extra.witr);
      expect(log.has(log.today, Extra.witr), isFalse);
    });

    test('what is owed is set by the reader, never below nothing, and planned', () {
      final qada = QadaBook(prefs);
      qada.setOwed(Obligation.fajr, 10);
      qada.setOwed(Obligation.dhuhr, -3);
      qada.setFasts(12);
      qada.adjust(Obligation.fajr, -20);
      expect(qada.owed(Obligation.fajr), 0);
      expect(qada.owed(Obligation.dhuhr), 0);
      qada.setOwed(Obligation.asr, 100);
      expect(qada.prayersOwed, 100);
      expect(QadaBook.daysToFinish(100, 3), 34);
      expect(QadaBook.daysToFinish(0, 3), isNull);
      expect(QadaBook.perDayFor(12, 5), 3);
      final again = QadaBook(prefs);
      expect(again.owed(Obligation.asr), 100);
      expect(again.fastsOwed, 12);
    });
  });

  group('Evening reckoning', () {
    test('answers per question, a note, and kept', () {
      final log = MuhasabaLog(prefs);
      final d = DateTime(2027, 1, 5);
      expect(log.answered(d), isFalse);
      log.setAnswer(d, 0, Answer.yes);
      log.setAnswer(d, 3, Answer.partly);
      log.setAnswer(d, 6, Answer.yes);
      expect(log.answer(d, 3), Answer.partly);
      expect(log.answer(d, 1), Answer.none);
      expect(log.yesCount(d), 2);
      log.setNote(d, '  أن أصبر  ');
      expect(MuhasabaLog(prefs).note(d), 'أن أصبر');
      log.setAnswer(d, 3, Answer.none);
      expect(log.answer(d, 3), Answer.none);
    });
  });

  group('The night and the sums', () {
    test('the last third begins two thirds of the way from Maghrib to Fajr', () {
      final night = NightThirds(DateTime(2027, 1, 5, 18), DateTime(2027, 1, 6, 5));
      expect(night.lastThirdStart, DateTime(2027, 1, 6, 1, 20));
      expect(night.middle, DateTime(2027, 1, 5, 23, 30));
      expect(night.inLastThird(DateTime(2027, 1, 6, 2)), isTrue);
      expect(night.inLastThird(DateTime(2027, 1, 6, 1)), isFalse);
      expect(night.inLastThird(DateTime(2027, 1, 6, 5)), isFalse, reason: 'Fajr ends it');
    });

    test('zakat is a rate of the wealth when it reaches the nisab the reader gives', () {
      expect(zakatDue(wealth: 10000, nisab: 5000), 250);
      expect(zakatDue(wealth: 10000, nisab: 5000, rate: 5), 500);
      expect(zakatDue(wealth: 4000, nisab: 5000), 0);
      expect(zakatDue(wealth: 10000, nisab: 0), 0, reason: 'no nisab given, no answer');
      expect(zakatDue(wealth: -1, nisab: 5), 0);
      expect(zakatAlFitr(persons: 4, pricePerSa: 12.5), 50);
      expect(zakatAlFitr(persons: 0, pricePerSa: 12.5), 0);
      expect(fidyaTotal(days: 10, mealPrice: 3), 30);
      expect(fidyaTotal(days: 10, mealPrice: 0), 0);
    });

    test('the nightly reminder is off until asked for, and then comes once a night at the same moment as the sum', () async {
      final p = await SharedPreferences.getInstance();
      final prayer = PrayerProvider(p)..setCity(cities.firstWhere((c) => c.arabicName == 'دمشق'));
      final settings = NotificationSettings(p);
      List<PlannedNotification> plan() => planNotifications(
        prayer: prayer,
        settings: settings,
        now: DateTime(2027, 1, 5, 5),
        wirdDoneToday: false,
        days: 2,
      ).where((n) => n.title == 'الثلث الأخير من الليل').toList();
      expect(plan(), isEmpty);
      settings.setLastThird(true);
      final notes = plan();
      expect(notes, hasLength(2));
      final day = DateTime(2027, 1, 5);
      final maghrib = prayer.timesOn(day).firstWhere((t) => t.prayer == Prayer.maghrib).time;
      final fajr = prayer.timesOn(DateTime(2027, 1, 6)).first.time;
      expect(notes.first.time, NightThirds(maghrib, fajr).lastThirdStart);
      expect(notes.first.time.isAfter(maghrib), isTrue);
      expect(notes.first.time.isBefore(fajr), isTrue);
      expect(notes.map((n) => n.id).toSet(), hasLength(2));
      // No clash with the other reminders of the day.
      final all = planNotifications(prayer: prayer, settings: settings, now: DateTime(2027, 1, 5, 5), wirdDoneToday: false, days: 7);
      expect(all.map((n) => n.id).toSet(), hasLength(all.length));
    });
  });

  group('Kids’ Ramadan board', () {
    test('a star for four tasks, a pledge kept', () {
      final board = KidsRamadanBoard(prefs);
      final d = DateTime(2027, 2, 9);
      for (var t = 0; t < 3; t++) {
        board.toggle(d, t);
      }
      expect(board.star(d), isFalse);
      board.toggle(d, 5);
      expect(board.count(d), 4);
      expect(board.star(d), isTrue);
      expect(board.stars([d, DateTime(2027, 2, 10)]), 1);
      expect(board.totalStars, 1);
      board.toggle(d, 5);
      expect(board.star(d), isFalse);
      board.pledge('  ليلى ');
      final again = KidsRamadanBoard(prefs);
      expect(again.pledged, isTrue);
      expect(again.name, 'ليلى');
      expect(again.has(d, 0), isTrue);
      again.reset();
      expect(KidsRamadanBoard(prefs).pledged, isFalse);
    });
  });

  group('Worship screens', () {
    Widget app(Widget home, {QadaBook? qada}) {
      final q = qada ?? QadaBook(prefs);
      return MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: q),
          ChangeNotifierProvider(create: (_) => WorshipLog(prefs, qada: q)),
          ChangeNotifierProvider(create: (_) => MuhasabaLog(prefs)),
          ChangeNotifierProvider(create: (_) => PrayerProvider(prefs)),
          ChangeNotifierProvider(create: (_) => SettingsProvider(prefs)),
          ChangeNotifierProvider(create: (_) => KidsRamadanBoard(prefs)),
        ],
        child: MaterialApp(home: home),
      );
    }

    void big(WidgetTester tester) {
      tester.view.physicalSize = const Size(900, 3200);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
    }

    testWidgets('a tap on a prayer goes round, and a missed one shows in what is owed', (tester) async {
      big(tester);
      final qada = QadaBook(prefs);
      await tester.pumpWidget(app(const WorshipScreen(), qada: qada));
      await tester.tap(find.text('الفجر'));
      await tester.pump();
      await tester.tap(find.text('الفجر'));
      await tester.pump();
      await tester.tap(find.text('الفجر'));
      await tester.pump();
      expect(qada.owed(Obligation.fajr), 1, reason: 'on time, late, missed');
      expect(find.textContaining('عليك 1 صلاة'), findsOneWidget);
      await tester.tap(find.text('القضاء'));
      await tester.pumpAndSettle();
      expect(find.text('عليك 1'), findsOneWidget);
      await tester.tap(find.byTooltip('قضيتُ واحدة').first);
      await tester.pump();
      expect(qada.owed(Obligation.fajr), 0);
    });

    testWidgets('the zakat calculators multiply what is given, and say so when it is not enough', (tester) async {
      big(tester);
      await tester.pumpWidget(app(const ZakatScreen()));
      expect(find.text('أدخل مالك والنصاب'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), '10000');
      await tester.enterText(find.byType(TextField).at(1), '5000');
      await tester.pump();
      expect(find.text('المبلغ: 250'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), '4000');
      await tester.pump();
      expect(find.textContaining('دون النصاب'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(3), '4');
      await tester.enterText(find.byType(TextField).at(4), '12.5');
      await tester.pump();
      expect(find.text('المبلغ: 50'), findsOneWidget);
    });

    testWidgets('the reckoning keeps the answer and the note', (tester) async {
      big(tester);
      await tester.pumpWidget(app(const MuhasabaScreen()));
      await tester.tap(find.text('نعم').first);
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'أن أبدأ بالفجر');
      await tester.pump();
      final log = MuhasabaLog(prefs);
      final n = DateTime.now();
      final d = DateTime(n.year, n.month, n.day);
      expect(log.answer(d, 0), Answer.yes);
      expect(log.note(d), 'أن أبدأ بالفجر');
    });

    testWidgets('the child’s board is made by a parent’s hold, then tasks and stars', (tester) async {
      big(tester);
      await tester.pumpWidget(app(const KidsRamadanScreen()));
      await tester.enterText(find.byType(TextField), 'ليلى');
      final hold = find.byIcon(Icons.fingerprint_rounded);
      await tester.ensureVisible(hold);
      await tester.pump();
      final finger = await tester.startGesture(tester.getCenter(hold));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('لوحة ليلى'), findsOneWidget);
      for (final t in kidsRamadanTasks().take(4)) {
        await tester.tap(find.text(t));
        await tester.pump();
      }
      expect(find.text('1 نجمة'), findsOneWidget);
    });
  });

  group('Taraweeh companion', () {
    testWidgets('names the ayah it hears, near where it was, and opens its page', (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      await tester.runAsync(QuranSearch.load);
      final source = _Heard();
      await tester.pumpWidget(MaterialApp(home: TaraweehCompanionScreen(source: source)));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.hearing_rounded));
      await tester.pump();
      expect(source.started, isTrue);
      source.say('قل أعوذ برب الناس ملك الناس');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump();
      expect(find.textContaining('الآية 1'), findsWidgets);
      expect(find.text('افتح الصفحة'), findsOneWidget);
      // A phrase too short to be sure of is let go.
      source.say('الله');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      expect(find.textContaining('الآية 1'), findsWidgets);
    });
  });
}

class _Heard implements SpeechSource {
  final _c = StreamController<SpeechResult>.broadcast();
  var started = false;

  void say(String text) => _c.add(SpeechResult(text, isFinal: true));

  @override
  bool get typed => false;

  @override
  Stream<SpeechResult> get results => _c.stream;

  @override
  Stream<String> get notes => const Stream.empty();

  @override
  Future<void> start() async => started = true;

  @override
  Future<void> stop() async => started = false;

  @override
  void dispose() => _c.close();
}
