import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/index.dart';
import '../prayer/prayer.dart';
import '../ramadan/ramadan.dart';
import 'night_and_zakat.dart';
import 'worship_log.dart';

String obligationName(Obligation p) => switch (p) {
  Obligation.fajr => tr('الفجر', 'Fajr'),
  Obligation.dhuhr => tr('الظهر', 'Dhuhr'),
  Obligation.asr => tr('العصر', 'Asr'),
  Obligation.maghrib => tr('المغرب', 'Maghrib'),
  Obligation.isha => tr('العشاء', 'Isha'),
};

String _statusName(PrayerStatus s) => switch (s) {
  PrayerStatus.none => tr('لم تُحدَّد', 'not set'),
  PrayerStatus.onTime => tr('في وقتها', 'on time'),
  PrayerStatus.late => tr('متأخرة', 'late'),
  PrayerStatus.missed => tr('فاتت', 'missed'),
};

Color _statusColor(PrayerStatus s, ColorScheme c) => switch (s) {
  PrayerStatus.none => c.div,
  PrayerStatus.onTime => const Color(0xFF22A06B),
  PrayerStatus.late => const Color(0xFFF59E0B),
  PrayerStatus.missed => const Color(0xFFE5484D),
};

String _extraName(Extra e) => switch (e) {
  Extra.rawatib => tr('السنن الرواتب', 'Regular sunnah prayers'),
  Extra.duha => tr('صلاة الضحى', 'Duha prayer'),
  Extra.witr => tr('الوتر', 'Witr'),
  Extra.qiyam => tr('قيام الليل', 'Night prayer'),
  Extra.morningAzkar => tr('أذكار الصباح', 'Morning azkar'),
  Extra.eveningAzkar => tr('أذكار المساء', 'Evening azkar'),
  Extra.sleepAzkar => tr('أذكار النوم', 'Sleep azkar'),
  Extra.quran => tr('وِرد القرآن', 'Quran reading'),
  Extra.sadaqa => tr('صدقة اليوم', 'Charity today'),
};

/// Today's five prayers, one tap on each to say how it went: not set, on
/// time, late, missed.
class PrayerQuickRow extends StatelessWidget {
  const PrayerQuickRow({super.key});

  @override
  Widget build(BuildContext context) {
    final log = Provider.of<WorshipLog>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final today = log.today;
    return Row(
      children: [
        for (final p in Obligation.values)
          Expanded(
            child: Semantics(
              button: true,
              label: '${obligationName(p)}: ${_statusName(log.status(today, p))}',
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => log.cycle(today, p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _statusColor(log.status(today, p), colorScheme).withValues(
                            alpha: log.status(today, p) == PrayerStatus.none ? 0.3 : 1,
                          ),
                        ),
                        child: Icon(
                          switch (log.status(today, p)) {
                            PrayerStatus.none => Icons.circle_outlined,
                            PrayerStatus.onTime => Icons.check_rounded,
                            PrayerStatus.late => Icons.schedule_rounded,
                            PrayerStatus.missed => Icons.close_rounded,
                          },
                          color: log.status(today, p) == PrayerStatus.none ? colorScheme.pageNumber : Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(obligationName(p), style: const TextStyle(fontSize: 12.5)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The card on the prayer tab: today's prayers to tick, and the way into
/// the rest.
class WorshipCard extends StatelessWidget {
  const WorshipCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.checklist_rounded, color: colorScheme.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(tr('صلواتي اليوم', 'My prayers today'), style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const WorshipScreen())),
                  child: Text(tr('عبادتي ومتابعتي', 'More')),
                ),
              ],
            ),
            const PrayerQuickRow(),
            Text(
              tr('اضغط على الصلاة: في وقتها ← متأخرة ← فاتت', 'Tap a prayer: on time, late, missed'),
              style: TextStyle(fontSize: 11.5, color: colorScheme.pageNumber),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

/// Everything about one's own worship: prayers, extras, and the rest.
class WorshipScreen extends StatelessWidget {
  const WorshipScreen({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (context) => screen));

  @override
  Widget build(BuildContext context) {
    final log = Provider.of<WorshipLog>(context);
    final qada = Provider.of<QadaBook>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final today = log.today;
    return Scaffold(
      appBar: AppBar(title: Text(tr('عبادتي', 'My worship'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Text(tr('صلواتي اليوم', 'My prayers today'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  const PrayerQuickRow(),
                  const SizedBox(height: 10),
                  Text(
                    tr('${log.streak} يوم متتالٍ بالصلوات الخمس', '${log.streak} days in a row with all five prayers'),
                    style: TextStyle(color: colorScheme.pageNumber),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final (d, n) in log.week())
                        Column(
                          children: [
                            Container(
                              width: 26,
                              height: 12.0 + 8 * n,
                              decoration: BoxDecoration(
                                color: colorScheme.primary.withValues(alpha: n == 0 ? 0.15 : 0.35 + 0.13 * n),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text('${d.day}', style: const TextStyle(fontSize: 11)),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(tr('النوافل والأذكار اليوم', 'Extras today'), style: Theme.of(context).textTheme.titleMedium),
          for (final e in Extra.values)
            CheckboxListTile(
              dense: true,
              title: Text(_extraName(e)),
              value: log.has(today, e),
              onChanged: (_) => log.toggle(today, e),
            ),
          const SizedBox(height: 8),
          _Tile(
            icon: Icons.history_rounded,
            title: tr('القضاء', 'Making up'),
            text: qada.prayersOwed + qada.fastsOwed == 0
                ? tr('صلوات وصيام فائت تقضيه بخطة', 'Prayers and fasts to make up, with a plan')
                : tr('عليك ${qada.prayersOwed} صلاة و${qada.fastsOwed} يوم صيام', '${qada.prayersOwed} prayers and ${qada.fastsOwed} fasts owed'),
            onTap: () => _open(context, const QadaScreen()),
          ),
          _Tile(
            icon: Icons.nights_stay_rounded,
            title: tr('الثلث الأخير من الليل', 'The last third of the night'),
            text: tr('وقت بدايته عندك، وتذكير اختياري', 'When it begins where you are, with an optional reminder'),
            onTap: () => _open(context, const LastThirdScreen()),
          ),
          _Tile(
            icon: Icons.edit_note_rounded,
            title: tr('محاسبة النفس', 'Evening reckoning'),
            text: tr('دقيقة قبل النوم بأسئلة قصيرة، خاصة بك وحدك', 'A minute before sleep, a few short questions, for you alone'),
            onTap: () => _open(context, const MuhasabaScreen()),
          ),
          _Tile(
            icon: Icons.calculate_rounded,
            title: tr('حاسبات الزكاة والفدية', 'Zakat and fidya calculators'),
            text: tr('أنت تُدخل الأرقام وهو يحسب', 'You give the figures, it works out the sum'),
            onTap: () => _open(context, const ZakatScreen()),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.text, required this.onTap});

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.gold),
      title: Text(title),
      subtitle: Text(text),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: onTap,
    ),
  );
}

// ------------------------------------------------------------------ qada

class QadaScreen extends StatefulWidget {
  const QadaScreen({super.key});

  @override
  State<QadaScreen> createState() => _QadaScreenState();
}

class _QadaScreenState extends State<QadaScreen> {
  var _perDay = 5;

  @override
  Widget build(BuildContext context) {
    final qada = Provider.of<QadaBook>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final days = QadaBook.daysToFinish(qada.prayersOwed, _perDay);
    final left = daysUntilRamadan(DateTime.now()) ?? ramadanDays(DateTime.now()).first.difference(DateTime.now()).inDays;
    return Scaffold(
      appBar: AppBar(title: Text(tr('القضاء', 'Making up'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr(
              'أنت وحدك تعرف ما عليك، فاكتب العدد التقريبي. وما تعلّمه «فاتت» في صلواتك اليومية يُضاف هنا تلقائيًا. وفي أمر عدد ما يجب قضاؤه وكيفيته اسأل من تثق بعلمه.',
              'Only you know what you owe, so enter an estimate. A prayer you mark missed is added here by itself. For how much must be made up, and how, ask someone whose knowledge you trust.',
            ),
            style: TextStyle(height: 1.7, color: colorScheme.pageNumber),
          ),
          const SizedBox(height: 12),
          for (final p in Obligation.values)
            Card(
              child: ListTile(
                title: Text(obligationName(p)),
                subtitle: Text(tr('عليك ${qada.owed(p)}', '${qada.owed(p)} owed')),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: tr('قضيتُ واحدة', 'Made one up'),
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      onPressed: qada.owed(p) == 0 ? null : () => qada.adjust(p, -1),
                    ),
                    IconButton(
                      tooltip: tr('تعديل العدد', 'Set the number'),
                      icon: const Icon(Icons.edit_rounded),
                      onPressed: () => _ask(context, obligationName(p), qada.owed(p), (n) => qada.setOwed(p, n)),
                    ),
                  ],
                ),
              ),
            ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.no_food_rounded),
              title: Text(tr('أيام صيام فائتة', 'Missed fasts')),
              subtitle: Text(tr('عليك ${qada.fastsOwed}', '${qada.fastsOwed} owed')),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: tr('قضيتُ يومًا', 'Made one up'),
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    onPressed: qada.fastsOwed == 0 ? null : () => qada.adjustFasts(-1),
                  ),
                  IconButton(
                    tooltip: tr('تعديل العدد', 'Set the number'),
                    icon: const Icon(Icons.edit_rounded),
                    onPressed: () => _ask(context, tr('أيام الصيام', 'Fasts'), qada.fastsOwed, qada.setFasts),
                  ),
                ],
              ),
            ),
          ),
          if (qada.fastsOwed > 0 && left > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                tr(
                  'يبقى على رمضان القادم نحو $left يوم؛ ولإتمام ${qada.fastsOwed} يومًا قبله تحتاج نحو ${QadaBook.perDayFor(qada.fastsOwed, left)} يوم صيام كل ${(left / qada.fastsOwed).floor().clamp(1, 365)} يومًا.',
                  'About $left days remain to next Ramadan; to finish ${qada.fastsOwed} fasts before it you would fast one day in about every ${(left / qada.fastsOwed).floor().clamp(1, 365)} days.',
                ),
                style: const TextStyle(height: 1.6),
              ),
            ),
          const SizedBox(height: 8),
          Text(tr('خطة الصلوات', 'Plan for the prayers'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final n in const [1, 2, 3, 5, 10])
                ChoiceChip(
                  label: Text(tr('$n في اليوم', '$n a day')),
                  selected: _perDay == n,
                  onSelected: (_) => setState(() => _perDay = n),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            days == null
                ? tr('لا صلوات مسجَّلة عليك.', 'No prayers owed.')
                : tr('بهذا الإيقاع تنتهي في نحو $days يوم.', 'At this pace you finish in about $days days.'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Future<void> _ask(BuildContext context, String title, int current, void Function(int) save) async {
    final box = TextEditingController(text: '$current');
    final n = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: box, keyboardType: TextInputType.number, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, int.tryParse(box.text.trim())), child: Text(tr('حفظ', 'Save'))),
        ],
      ),
    );
    if (n != null) save(n);
  }
}

// ------------------------------------------------------------ last third

class LastThirdScreen extends StatelessWidget {
  const LastThirdScreen({super.key});

  String _t(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final prayer = Provider.of<PrayerProvider>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    NightThirds? night;
    if (prayer.hasLocation) {
      // After Fajr the night that matters is the one that ended; before
      // Maghrib it is tonight's.
      var day = DateTime(now.year, now.month, now.day);
      var fastToday = fastingTimes(prayer, day);
      if (now.isBefore(fastToday.fajr)) {
        day = DateTime(day.year, day.month, day.day - 1);
      }
      night = NightThirds(fastingTimes(prayer, day).maghrib, fastingTimes(prayer, DateTime(day.year, day.month, day.day + 1)).fajr);
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr('الثلث الأخير من الليل', 'The last third of the night'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (night == null)
            Text(tr('حدّد موقعك في تبويب الصلاة أولًا.', 'Set your location in the prayer tab first.'))
          else ...[
            Card(
              color: colorScheme.gold.withValues(alpha: 0.14),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.nights_stay_rounded, size: 40, color: colorScheme.gold),
                    const SizedBox(height: 8),
                    Text(
                      tr('يبدأ الثلث الأخير الساعة ${_t(night.lastThirdStart)}', 'The last third begins at ${_t(night.lastThirdStart)}'),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr('وينتهي بالفجر ${_t(night.fajr)}', 'and ends at Fajr, ${_t(night.fajr)}'),
                      style: TextStyle(color: colorScheme.pageNumber),
                    ),
                    if (night.inLastThird(now)) ...[
                      const SizedBox(height: 10),
                      Text(tr('أنت الآن في الثلث الأخير.', 'You are in the last third now.'), style: TextStyle(color: colorScheme.primary, fontWeight: FontWeight.bold)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr(
                'يُحسب الليل من المغرب (${_t(night.maghrib)}) إلى الفجر، ويُقسَّم ثلاثة أقسام متساوية. منتصف الليل عندك ${_t(night.middle)}.',
                'The night runs from Maghrib (${_t(night.maghrib)}) to Fajr, in three equal parts. Midnight for you is ${_t(night.middle)}.',
              ),
              style: TextStyle(height: 1.7, color: colorScheme.pageNumber),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            tr('لتفعيل التذكير كل ليلة: إعدادات التنبيهات ثم «الثلث الأخير من الليل».', 'For a reminder every night: notification settings, then "The last third of the night".'),
            style: TextStyle(color: colorScheme.pageNumber),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- muhasaba

/// The questions: short ones, in the reader's own terms.
List<String> muhasabaTexts() => [
  tr('صليتُ الصلوات في وقتها؟', 'Did I pray on time?'),
  tr('قرأتُ من القرآن اليوم؟', 'Did I read some Quran?'),
  tr('قلتُ أذكاري؟', 'Did I say my azkar?'),
  tr('حفظتُ لساني من الغيبة والكذب؟', 'Did I guard my tongue?'),
  tr('أحسنتُ إلى أهلي ومن حولي؟', 'Was I good to my family and those around me?'),
  tr('ضبطتُ غضبي؟', 'Did I keep my temper?'),
  tr('شكرتُ الله على نعمه؟', 'Did I give thanks?'),
];

class MuhasabaScreen extends StatefulWidget {
  const MuhasabaScreen({super.key});

  @override
  State<MuhasabaScreen> createState() => _MuhasabaScreenState();
}

class _MuhasabaScreenState extends State<MuhasabaScreen> {
  late final TextEditingController _note = TextEditingController(
    text: Provider.of<MuhasabaLog>(context, listen: false).note(_today),
  );

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final log = Provider.of<MuhasabaLog>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final questions = muhasabaTexts();
    return Scaffold(
      appBar: AppBar(title: Text(tr('محاسبة النفس', 'Evening reckoning'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr('أسئلة قصيرة لنفسك قبل النوم. تبقى على هاتفك وحدك.', 'A few short questions to yourself before sleep. They stay on your phone alone.'),
            style: TextStyle(color: colorScheme.pageNumber),
          ),
          const SizedBox(height: 8),
          for (var q = 0; q < questions.length; q++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(questions[q], style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 6),
                    SegmentedButton<Answer>(
                      showSelectedIcon: false,
                      emptySelectionAllowed: true,
                      segments: [
                        ButtonSegment(value: Answer.yes, label: Text(tr('نعم', 'Yes'))),
                        ButtonSegment(value: Answer.partly, label: Text(tr('بعضًا', 'Partly'))),
                        ButtonSegment(value: Answer.no, label: Text(tr('لا', 'No'))),
                      ],
                      selected: {if (log.answer(_today, q) != Answer.none) log.answer(_today, q)},
                      onSelectionChanged: (v) => log.setAnswer(_today, q, v.isEmpty ? Answer.none : v.first),
                    ),
                  ],
                ),
              ),
            ),
          TextField(
            controller: _note,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: tr('ما أريد أن أتذكره غدًا', 'What I want to remember tomorrow'),
              border: const OutlineInputBorder(),
            ),
            onChanged: (t) => log.setNote(_today, t),
          ),
          const SizedBox(height: 12),
          Text(
            log.answered(_today)
              ? tr('${log.yesCount(_today)} من ${questions.length} «نعم» اليوم. نسأل الله القبول والعفو.', '${log.yesCount(_today)} of ${questions.length} yes today.')
              : '',
            textAlign: TextAlign.center,
            style: TextStyle(color: colorScheme.pageNumber),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- zakat

class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});

  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends State<ZakatScreen> {
  final _wealth = TextEditingController();
  final _nisab = TextEditingController();
  final _rate = TextEditingController(text: '2.5');
  final _persons = TextEditingController();
  final _sa = TextEditingController();
  final _days = TextEditingController();
  final _meal = TextEditingController();

  @override
  void dispose() {
    for (final c in [_wealth, _nisab, _rate, _persons, _sa, _days, _meal]) {
      c.dispose();
    }
    super.dispose();
  }

  double _d(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  String _money(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Widget _field(TextEditingController c, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      onChanged: (_) => setState(() {}),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final due = zakatDue(wealth: _d(_wealth), nisab: _d(_nisab), rate: _d(_rate));
    final fitr = zakatAlFitr(persons: _d(_persons).toInt(), pricePerSa: _d(_sa));
    final fidya = fidyaTotal(days: _d(_days).toInt(), mealPrice: _d(_meal));
    Widget result(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Text(text, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: colorScheme.primary)),
    );
    return Scaffold(
      appBar: AppBar(title: Text(tr('حاسبات الزكاة والفدية', 'Zakat and fidya'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: colorScheme.gold.withValues(alpha: 0.14),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                tr(
                  'هذه حاسبات حساب فقط: أنت تُدخل الأرقام (النصاب في بلدك، وأسعار اليوم) وهي تضربها. لا تقول لك ما يجب عليك. المقادير والأحكام اسأل فيها من تثق بعلمه أو دار الإفتاء في بلدك.',
                  'These only do arithmetic: you give the figures (the nisab where you live, today’s prices) and they multiply. They do not say what is required of you. For the amounts and rulings ask someone whose knowledge you trust, or your country’s fatwa house.',
                ),
                style: const TextStyle(height: 1.7),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(tr('زكاة المال', 'Zakat on wealth'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _field(_wealth, tr('مجموع مالك الذي حال عليه الحول', 'Your wealth held for the year')),
          _field(_nisab, tr('النصاب بعملتك (من جهة الفتوى)', 'The nisab in your currency (from your fatwa source)')),
          _field(_rate, tr('النسبة ٪ (المعتادة 2.5)', 'Rate % (usually 2.5)')),
          result(
            _d(_wealth) <= 0 || _d(_nisab) <= 0
                ? tr('أدخل مالك والنصاب', 'Enter your wealth and the nisab')
                : due == 0
                ? tr('مالك دون النصاب الذي أدخلتَه: لا شيء بحسابك', 'Below the nisab you entered: nothing by this sum')
                : tr('المبلغ: ${_money(due)}', 'Amount: ${_money(due)}'),
          ),
          Text(tr('زكاة الفطر', 'Zakat al-fitr'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _field(_persons, tr('عدد الأشخاص', 'Number of people')),
          _field(_sa, tr('سعر الصاع الواحد بعملتك (من جهة الفتوى)', 'Price of one measure in your currency (from your fatwa source)')),
          result(fitr == 0 ? tr('أدخل العدد والسعر', 'Enter the number and the price') : tr('المبلغ: ${_money(fitr)}', 'Amount: ${_money(fitr)}')),
          Text(tr('فدية الصيام', 'Fidya for fasts'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _field(_days, tr('عدد الأيام', 'Number of days')),
          _field(_meal, tr('سعر وجبة مسكين بعملتك', 'Price of a poor person’s meal')),
          result(fidya == 0 ? tr('أدخل الأيام والسعر', 'Enter the days and the price') : tr('المبلغ: ${_money(fidya)}', 'Amount: ${_money(fidya)}')),
        ],
      ),
    );
  }
}
