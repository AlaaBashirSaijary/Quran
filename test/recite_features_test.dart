import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:quranapplication/audio/recitation.dart';
import 'package:quranapplication/homework/homework.dart';
import 'package:quranapplication/homework/homework_screens.dart';
import 'package:quranapplication/quran/search.dart';
import 'package:quranapplication/recite/listen_button.dart';
import 'package:quranapplication/recite/matcher.dart';
import 'package:quranapplication/recite/mistake_log.dart';
import 'package:quranapplication/recite/recite_screens.dart';
import 'package:quranapplication/recite/speech_model.dart';
import 'package:quranapplication/recite/voice_search.dart';
import 'package:quranapplication/recite/voice_search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late QuranSearch quran;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    quran = await QuranSearch.load();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  int count(int s) => quran.ayahsOfSurah(s).length;

  /// What awaits the Quran text finishes outside the test clock.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
  }

  group('Pen marks in the mistake log', () {
    test('a mark is a word to remember, and a second mark clears it', () {
      final log = MistakeLog(prefs);
      log.toggleMark(2, 255, 4, 'كلمة');
      expect(log.has(2, 255, 4), isTrue);
      expect(log.wordsOf(2, 255), {4});
      expect(log.all.single.manual, isTrue);
      expect(log.all.single.count, 1);
      // Kept, and still known as the pen’s.
      expect(MistakeLog(prefs).all.single.manual, isTrue);
      log.toggleMark(2, 255, 4, 'كلمة');
      expect(log.isEmpty, isTrue);
    });

    test('a word that went wrong in a recitation is shown too, and a mark never turns into one', () {
      final log = MistakeLog(prefs);
      final word = ReciteWord(surah: 112, ayah: 1, number: 3, text: 'ٱللَّهُ', norm: 'لله');
      log.record(ReciteMistake(word: word, heard: 'اله', kind: MistakeKind.wrong));
      expect(log.wordsOf(112, 1), {3});
      expect(log.all.single.manual, isFalse);
    });
  });

  group('Voice search', () {
    test('finds the ayah from its first words, even with a mis-heard letter', () {
      final index = VoiceSearchIndex.build(quran);
      final all = [for (var s = 1; s <= 114; s++) ...quran.ayahsOfSurah(s)];
      final rnd = Random(7);
      var total = 0, found = 0;
      for (var t = 0; t < 120; t++) {
        final a = all[rnd.nextInt(all.length)];
        final words = heardWords(a.text);
        if (words.length < 4) continue;
        total++;
        final heard = words.take(4).toList();
        final k = heard.indexWhere((w) => w.length >= 5);
        if (k >= 0) heard[k] = heard[k].substring(0, 2) + heard[k].substring(3);
        final res = index.find(heard);
        // Right, or another ayah that begins with the same four words.
        if (res.any((m) => heardWords(m.ayah.text).take(4).join(' ') == words.take(4).join(' '))) found++;
      }
      expect(found, greaterThanOrEqualTo((total * 0.97).floor()));
    });

    test('one word, or nothing like it, finds nothing', () {
      final index = VoiceSearchIndex.build(quran);
      expect(index.find(['الله']), isEmpty);
      expect(index.find(['زززز', 'ططططط', 'ككككك']), isEmpty);
    });

    testWidgets('typed in, it lists the ayah and the way to open or recite it', (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      await tester.runAsync(QuranSearch.load);
      await tester.pumpWidget(const MaterialApp(home: VoiceSearchScreen()));
      await tester.pump();
      expect(find.byIcon(Icons.mic_rounded), findsNothing, reason: 'no recogniser here: the box is typed in');
      await tester.enterText(find.byType(TextField), 'قل أعوذ برب الناس');
      await tester.tap(find.byIcon(Icons.search_rounded));
      await settle(tester);
      expect(find.textContaining('الآية 1'), findsWidgets);
      expect(find.text('افتح في المصحف'), findsWidgets);
      expect(find.text('سمّع من هنا'), findsWidgets);
    });
  });

  group('Listen to the right ayah', () {
    testWidgets('has a button, and says so when the audio cannot be had', (tester) async {
      final player = RecitationProvider(prefs, client: MockClient((_) async => http.Response('', 404)));
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: player,
          child: const MaterialApp(home: Scaffold(body: ListenAyahButton(surah: 112, ayah: 1))),
        ),
      );
      expect(find.text('استمع للآية الصحيحة'), findsOneWidget);
      await tester.tap(find.text('استمع للآية الصحيحة'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(player.status, RecitationStatus.error);
      expect(find.textContaining('تعذّر التشغيل'), findsOneWidget);
    });

    testWidgets('is simply absent where there is no recitation player', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ListenAyahButton(surah: 112, ayah: 1))));
      expect(find.text('استمع للآية الصحيحة'), findsNothing);
    });
  });

  group('Circle homework', () {
    final due = DateTime(2027, 1, 5);

    test('the code carries the homework, name and all', () {
      final code = homeworkCode(114, 1, 6, due: due, teacher: 'الأستاذ أحمد');
      final h = parseHomework('رسالة المعلّم\n$code\nشكرًا', ayahCount: count)!;
      expect([h.surah, h.from, h.to], [114, 1, 6]);
      expect(h.due, due);
      expect(h.teacher, 'الأستاذ أحمد');
      final plain = parseHomework(homeworkCode(112, 1, 4), ayahCount: count)!;
      expect(plain.due, isNull);
      expect(plain.teacher, isEmpty);
    });

    test('a code that does not fit the Quran is not a homework', () {
      expect(parseHomework('hello', ayahCount: count), isNull);
      expect(parseHomework('MH1-115-1-2-0', ayahCount: count), isNull, reason: 'no such surah');
      expect(parseHomework('MH1-114-1-7-0', ayahCount: count), isNull, reason: 'past the end');
      expect(parseHomework('MH1-114-4-2-0', ayahCount: count), isNull, reason: 'backwards');
      expect(parseHomework('MH1-114-1-6-20271399', ayahCount: count)!.due, isNull, reason: 'a day that is not one is dropped');
    });

    test('the message is readable and ends with the code', () {
      final m = homeworkMessage(114, 1, 6, due: due, teacher: 'أحمد');
      expect(m, contains('سورة الناس'));
      expect(m, contains('من الآية 1 إلى 6'));
      expect(m, contains('2027-01-05'));
      expect(m, contains('من: أحمد'));
      expect(m, contains('MH1-114-1-6-20270105'));
      expect(parseHomework(m, ayahCount: count)!.teacher, 'أحمد');
    });

    test('the book keeps one copy, orders by the day, and keeps what was done', () {
      var now = DateTime(2027, 1, 3, 10);
      final book = HomeworkBook(prefs, clock: () => now);
      Homework make(int s, int to, DateTime? d) => parseHomework(homeworkCode(s, 1, to, due: d), ayahCount: count, now: now)!;
      final a = book.add(make(114, 6, DateTime(2027, 1, 9)));
      final again = book.add(make(114, 6, DateTime(2027, 1, 9)));
      expect(again.id, a.id, reason: 'received twice, kept once');
      book.add(make(112, 4, DateTime(2027, 1, 5)));
      book.add(make(113, 5, null));
      expect(book.items.map((h) => h.surah), [112, 114, 113], reason: 'soonest first, no date last');
      expect(book.pending, 3);
      now = DateTime(2027, 1, 6);
      expect(book.items.first.overdue(now), isTrue);
      expect(a.overdue(now), isFalse);
      book.complete(a.id, [const HomeworkMistake(ayah: 2, number: 3, text: 'ٱلنَّاسِ', heard: 'ناس', skipped: false)]);
      expect(book.items.last.id, a.id, reason: 'what is done goes below');
      expect(book.pending, 2);
      final again2 = HomeworkBook(prefs);
      expect(again2.byId(a.id)!.done, isTrue);
      expect(again2.byId(a.id)!.mistakes.single.text, 'ٱلنَّاسِ');
    });

    test('the report says the result and each word', () {
      final h = Homework(
        id: '1',
        surah: 114,
        from: 1,
        to: 6,
        received: DateTime(2027, 1, 3),
        doneAt: DateTime(2027, 1, 4),
        mistakes: const [
          HomeworkMistake(ayah: 2, number: 3, text: 'ٱلنَّاسِ', heard: 'ناس', skipped: false),
          HomeworkMistake(ayah: 4, number: 1, text: 'مِن', heard: '', skipped: true),
        ],
      );
      final r = homeworkReport(h);
      expect(r, contains('2 من الأخطاء'));
      expect(r, contains('الآية 2، الكلمة 3'));
      expect(r, contains('قلتُ «ناس»'));
      expect(r, contains('فاتتني'));
      expect(homeworkReport(h.copyWith(mistakes: const [])), contains('بلا أخطاء'));
    });

    Future<HomeworkBook> pump(WidgetTester tester, List<String> sent) async {
      tester.view.physicalSize = const Size(900, 2800);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      await tester.runAsync(QuranSearch.load);
      final book = HomeworkBook(prefs, sharer: (t) async => sent.add(t));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: book),
            ChangeNotifierProvider(create: (_) => MistakeLog(prefs)),
            ChangeNotifierProvider(create: (_) => SpeechModel(folder: Future.value(null))),
          ],
          child: const MaterialApp(home: HomeworkScreen()),
        ),
      );
      await tester.pump();
      return book;
    }

    testWidgets('a student imports the message, recites it, and sends the report', (tester) async {
      final sent = <String>[];
      final book = await pump(tester, sent);
      expect(find.text('لا واجبات بعد.'), findsOneWidget);
      await tester.tap(find.text('استورد واجبًا'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'السلام عليكم\n${homeworkMessage(114, 1, 3, teacher: 'أحمد')}');
      await tester.tap(find.text('استورد').last);
      await settle(tester);
      expect(book.items, hasLength(1));
      expect(find.textContaining('من الآية 1 إلى 3'), findsOneWidget);
      // A message with no code says so (once the first snack bar is gone).
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('استورد واجبًا'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ما في رمز هنا');
      await tester.tap(find.text('استورد').last);
      await settle(tester);
      expect(find.text('لم أجد رمز واجب في هذه الرسالة.'), findsOneWidget);
      expect(book.items, hasLength(1));
      // Recite it (typed): the first three ayahs, one word wrong.
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.text('سمّع'));
      await tester.pumpAndSettle();
      final ayahs = quran.ayahsOfSurah(114).take(3).toList();
      final right = [for (final a in ayahs) a.text].join(' ').split(' ');
      final text = [...right]..[5] = 'خخخخخ';
      await tester.enterText(find.byType(TextField), text.join(' '));
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      expect(book.items.single.done, isFalse, reason: 'it stopped at the mistake');
      await tester.tap(find.text('تابع من هذه الكلمة'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), right.skip(5).join(' '));
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      expect(book.items.single.done, isTrue);
      expect(book.items.single.mistakes, hasLength(1));
      // Back on the list, the report goes out as a message.
      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('أرسل التقرير'));
      await tester.pump();
      expect(sent.single, contains('تقرير تسميع'));
      expect(sent.single, contains('1 من الأخطاء'));
    });

    testWidgets('a teacher chooses the ayahs and sends the message', (tester) async {
      final sent = <String>[];
      await pump(tester, sent);
      await tester.tap(find.text('أنشئ واجبًا'));
      await tester.pumpAndSettle();
      // The surah starts as An-Nas, all six ayahs; narrow it to 2-4.
      await tester.enterText(find.byType(TextField).at(0), '2');
      await tester.enterText(find.byType(TextField).at(1), '4');
      await tester.enterText(find.byType(TextField).at(2), 'الأستاذة سارة');
      await tester.tap(find.text('أرسل الواجب'));
      await tester.pump();
      final h = parseHomework(sent.single, ayahCount: count)!;
      expect([h.surah, h.from, h.to], [114, 2, 4]);
      expect(h.teacher, 'الأستاذة سارة');
      // Past the end of the surah is refused, and nothing is sent.
      await tester.enterText(find.byType(TextField).at(1), '9');
      await tester.tap(find.text('أرسل الواجب'));
      await tester.pump();
      expect(find.textContaining('الآيات من 1 إلى 6'), findsOneWidget);
      expect(sent, hasLength(1));
    });
  });

  group('The recitation screen', () {
    Future<MistakeLog> open(WidgetTester tester, {int surah = 112}) async {
      tester.view.physicalSize = const Size(900, 2800);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      await tester.runAsync(QuranSearch.load);
      final log = MistakeLog(prefs);
      await tester.pumpWidget(
        MultiProvider(
          providers: [ChangeNotifierProvider.value(value: log)],
          child: MaterialApp(home: ReciteScreen(surah: surah)),
        ),
      );
      await tester.pump();
      await tester.pump();
      return log;
    }

    Future<void> say(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
    }

    testWidgets('a click or a made-up word does not stop the recitation', (tester) async {
      final log = await open(tester);
      await say(tester, 'شكرا');
      await say(tester, 'اشتركوا بالقناة');
      expect(find.text('توقفتُ هنا'), findsNothing);
      expect(log.isEmpty, isTrue);
      // It carries on as if nothing was said.
      await say(tester, quran.ayahsOfSurah(112).first.text);
      expect(find.text('توقفتُ هنا'), findsNothing);
      expect(find.textContaining('الآية 2 من 4'), findsOneWidget);
    });

    testWidgets('“I said it right” takes the stop and the mistake back, and goes on', (tester) async {
      final log = await open(tester);
      final ayahs = quran.ayahsOfSurah(112);
      final words = ayahs.first.text.split(' ');
      words[2] = 'خخخخخ';
      await say(tester, words.join(' '));
      expect(find.text('توقفتُ هنا'), findsOneWidget);
      expect(log.total, 1);
      await tester.ensureVisible(find.text('قلتُها صحيحة'));
      await tester.tap(find.text('قلتُها صحيحة'));
      await tester.pumpAndSettle();
      expect(find.text('توقفتُ هنا'), findsNothing);
      expect(log.isEmpty, isTrue, reason: 'the log takes it back too');
      // The word counts as said: the rest of the surah finishes it with none.
      await say(tester, [words[3], for (final a in ayahs.skip(1)) a.text].join(' '));
      expect(find.text('ما شاء الله! أتممتَها بلا خطأ'), findsOneWidget);
      expect(prefs.getInt('recite.falseStops'), 1);
    });

    testWidgets('in a long ayah the list follows the word, not the start of the ayah', (tester) async {
      tester.view.physicalSize = const Size(900, 2800);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      await tester.runAsync(QuranSearch.load);
      // The longest ayah of the Quran (Al-Baqarah 282), from its start.
      final ayah = quran.ayahsOfSurah(2).firstWhere((a) => a.number == 282);
      final words = ayah.text.split(' ');
      expect(words.length, greaterThan(100));
      await tester.pumpWidget(
        MultiProvider(
          providers: [ChangeNotifierProvider(create: (_) => MistakeLog(prefs))],
          child: const MaterialApp(home: ReciteScreen(surah: 2, fromAyah: 282, toAyah: 282)),
        ),
      );
      await tester.pump();
      await tester.pump();
      final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
      Future<double> top() async {
        await tester.pumpAndSettle();
        return tester.getTopLeft(find.byKey(const ValueKey('word-now'))).dy;
      }

      expect(await top(), lessThan(screen));
      // Say three quarters of the ayah: the word to say next is on screen,
      // above the panel at the bottom.
      await say(tester, words.take(80).join(' '));
      final y = await top();
      expect(y, greaterThan(0));
      expect(y, lessThan(screen * 0.8));
      // And a little further, the same.
      await say(tester, words.skip(80).take(15).join(' '));
      final y2 = await top();
      expect(y2, greaterThan(0));
      expect(y2, lessThan(screen * 0.8));
    });

    testWidgets('a tap on a word goes on from it', (tester) async {
      final log = await open(tester);
      final ayahs = quran.ayahsOfSurah(112);
      // Straight to the second word of the second ayah, without reciting the rest.
      await tester.tap(find.text(ayahs[1].text.split(' ')[1]));
      await tester.pumpAndSettle();
      expect(find.textContaining('الآية 2 من 4'), findsOneWidget);
      await say(tester, [ayahs[1].text.split(' ')[1], for (final a in ayahs.skip(2)) a.text].join(' '));
      expect(find.text('ما شاء الله! أتممتَها بلا خطأ'), findsOneWidget);
      expect(log.isEmpty, isTrue);
    });

    testWidgets('the strictness is chosen in the settings and kept', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('إعدادات التسميع'));
      await tester.pumpAndSettle();
      expect(find.text('حساسية الخطأ'), findsOneWidget);
      await tester.tap(find.text('دقيق'));
      await tester.pumpAndSettle();
      expect(prefs.getInt('recite.level'), 2);
      expect(find.textContaining('حرفية'), findsOneWidget);
    });
  });
}
