import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/index.dart';
import '../hifz/hifz.dart';
import '../hifz/plan.dart';
import '../hifz/plan_screens.dart';
import '../hijri/hijri.dart';
import '../prayer/prayer.dart';
import '../providers/settings_provider.dart';
import '../quran/quran.dart';
import '../recite/mistake_log.dart';
import '../recite/recite_screens.dart';
import '../recite/sherpa_source.dart';
import '../recite/speech_model.dart';
import '../screens/index_screen.dart';
import '../share/share_card.dart';
import '../widgets/hold_to_commit.dart';
import '../worship/worship_screens.dart';
import 'kids_screen.dart';
import 'khatma.dart';
import 'taraweeh_screen.dart';
import 'last_ten_texts.dart';
import 'ramadan.dart';
import 'ramadan_log.dart';

String _prayerName(int i) => switch (khatmaPrayers[i]) {
  'fajr' => tr('الفجر', 'Fajr'),
  'dhuhr' => tr('الظهر', 'Dhuhr'),
  'asr' => tr('العصر', 'Asr'),
  'maghrib' => tr('المغرب', 'Maghrib'),
  _ => tr('العشاء', 'Isha'),
};

String _itemName(RamadanItem item) => switch (item) {
  RamadanItem.fast => tr('الصيام', 'Fasting'),
  RamadanItem.taraweeh => tr('التراويح / القيام', 'Taraweeh / night prayer'),
  RamadanItem.azkar => tr('الأذكار', 'Azkar'),
  RamadanItem.quran => tr('وِرد القرآن', 'Quran reading'),
  RamadanItem.sadaqa => tr('صدقة', 'Charity'),
  RamadanItem.family => tr('صلة رحم', 'Time with family'),
  RamadanItem.tasmee => tr('تسميع الليلة', 'Recitation check'),
};

IconData _itemIcon(RamadanItem item) => switch (item) {
  RamadanItem.fast => Icons.no_food_rounded,
  RamadanItem.taraweeh => Icons.nights_stay_rounded,
  RamadanItem.azkar => Icons.favorite_rounded,
  RamadanItem.quran => Icons.menu_book_rounded,
  RamadanItem.sadaqa => Icons.volunteer_activism_rounded,
  RamadanItem.family => Icons.diversity_3_rounded,
  RamadanItem.tasmee => Icons.record_voice_over_rounded,
};

String _nightItemName(NightItem item) => switch (item) {
  NightItem.qiyam => tr('قيام الليل', 'Night prayer'),
  NightItem.dua => tr('الدعاء', 'Du‘a'),
  NightItem.istighfar => tr('الاستغفار', 'Seeking forgiveness'),
  NightItem.sadaqa => tr('صدقة', 'Charity'),
  NightItem.quran => tr('قراءة القرآن', 'Quran reading'),
};

/// The Ramadan home: where in Ramadan it is, and the four tools.
class RamadanScreen extends StatelessWidget {
  const RamadanScreen({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (context) => screen));

  @override
  Widget build(BuildContext context) {
    final khatma = Provider.of<RamadanKhatma>(context);
    final tracker = Provider.of<RamadanTracker>(context);
    final offset = Provider.of<SettingsProvider>(context).hijriOffset;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = ramadanDayOf(today, offset: offset);
    final days = ramadanDays(today, offset: offset);
    final until = days.first.difference(today).inDays;
    final done = [for (final i in RamadanItem.values) if (tracker.has(today, i)) i].length;
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('رمضان', 'Ramadan'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _RamadanHeader(day: day, until: until, length: days.length),
          const SizedBox(height: 12),
          _HubCard(
            icon: Icons.auto_stories_rounded,
            title: tr('ختمة رمضان', 'Ramadan khatma'),
            text: !khatma.active
                ? tr('وزّع ختمتك على أيام الشهر وعلى الصلوات، وتعاهد عليها.', 'Spread your khatma over the days and the prayers, and commit to it.')
                : khatma.finished
                ? tr('ما شاء الله، أتممتَ الختمة!', 'Mashallah, the khatma is complete!')
                : tr(
                    'اليوم ${khatma.readToday} من ${khatma.todayTarget} صفحة · أنجزتَ ${(khatma.progress * 100).round()}٪',
                    'Today ${khatma.readToday} of ${khatma.todayTarget} pages · ${(khatma.progress * 100).round()}% done',
                  ),
            onTap: () => _open(context, const KhatmaScreen()),
          ),
          _HubCard(
            icon: Icons.star_rounded,
            title: tr('العشر الأواخر وليلة القدر', 'The last ten nights'),
            text: tr('ليلة بليلة: قيام ودعاء واستغفار، والليالي الوترية بارزة.', 'Night by night, the odd nights marked.'),
            onTap: () => _open(context, const LastTenScreen()),
          ),
          _HubCard(
            icon: Icons.checklist_rounded,
            title: tr('متتبّع رمضان', 'Ramadan tracker'),
            text: tr('اليوم $done من ${RamadanItem.values.length} · سلسلة الصيام ${tracker.streak(RamadanItem.fast)} يوم', 'Today $done of ${RamadanItem.values.length} · fasting streak ${tracker.streak(RamadanItem.fast)} days'),
            onTap: () => _open(context, const RamadanTrackerScreen()),
          ),
          _HubCard(
            icon: Icons.record_voice_over_rounded,
            title: tr('تسميع الليلة', 'Tonight’s recitation'),
            text: tr('سمّع وِردك المحفوظ بصوتك، وتُجمع أخطاؤك لتراجعها.', 'Recite your memorised portion aloud; mistakes are kept to review.'),
            onTap: () => _open(context, const NightRecitationScreen()),
          ),
          _HubCard(
            icon: Icons.child_care_rounded,
            title: tr('رمضان الصغار', 'Kids’ Ramadan'),
            text: tr('لوحة ثلاثين يومًا لطفلك بمهام صغيرة ونجوم، ويتعاهد الأب أو الأم على متابعته.', 'A thirty-day board for your child with small tasks and stars; a parent commits to follow up.'),
            onTap: () => _open(context, const KidsRamadanScreen()),
          ),
          _HubCard(
            icon: Icons.history_rounded,
            title: tr('قضاء الصيام والفدية', 'Making up fasts and fidya'),
            text: tr('أيام فائتة تقضيها قبل رمضان القادم، مع حاسبة الفدية.', 'Missed days to make up before next Ramadan, with a fidya calculator.'),
            onTap: () => _open(context, const QadaScreen()),
          ),
          _HubCard(
            icon: Icons.hearing_rounded,
            title: tr('رفيق التراويح (تجريبي)', 'Taraweeh companion (experimental)'),
            text: tr('يستمع إلى الإمام ويُريك الآية والصفحة التي وصل إليها.', 'Listens to the imam and shows the ayah and page he reached.'),
            onTap: () => _open(context, const TaraweehCompanionScreen()),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              'مواعيد رمضان من التقويم الهجري (أم القرى) وتتأثر بتعديل الأيام في الإعدادات إن بدأ الشهر عندكم بالرؤية.',
              'Dates follow the Umm al-Qura calendar and the day adjustment in Settings if the month starts by sighting where you are.',
            ),
            style: TextStyle(fontSize: 12.5, color: colorScheme.pageNumber),
          ),
        ],
      ),
    );
  }
}

class _RamadanHeader extends StatelessWidget {
  const _RamadanHeader({required this.day, required this.until, required this.length});

  final int? day;
  final int until;
  final int length;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final prayer = Provider.of<PrayerProvider>(context);
    final offset = Provider.of<SettingsProvider>(context).hijriOffset;
    String? moment;
    if (day != null && prayer.hasLocation) {
      final next = nextFastingMoment(prayer, DateTime.now(), offset: offset);
      if (next != null) {
        final left = next.$2.difference(DateTime.now());
        final h = left.inHours, m = left.inMinutes % 60;
        moment = next.$1 == FastingMoment.iftar
            ? tr('يتبقى على الإفطار $h:${m.toString().padLeft(2, '0')}', 'Iftar in $h:${m.toString().padLeft(2, '0')}')
            : tr('يتبقى على السحور $h:${m.toString().padLeft(2, '0')}', 'Suhoor ends in $h:${m.toString().padLeft(2, '0')}');
      }
    }
    return Card(
      color: colorScheme.gold.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Icon(Icons.nights_stay_rounded, size: 40, color: colorScheme.gold),
            const SizedBox(height: 8),
            Text(
              day != null
                  ? tr('اليوم $day من رمضان', 'Day $day of Ramadan')
                  : until > 0
                  ? tr('يبدأ رمضان بعد $until يوم', 'Ramadan begins in $until days')
                  : tr('رمضان', 'Ramadan'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            if (moment != null) ...[
              const SizedBox(height: 4),
              Text(moment, style: TextStyle(color: colorScheme.pageNumber)),
            ],
          ],
        ),
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({required this.icon, required this.title, required this.text, required this.onTap});

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, size: 32, color: colorScheme.gold),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 3),
                    Text(text, style: TextStyle(height: 1.5, color: colorScheme.pageNumber)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- khatma

class KhatmaScreen extends StatefulWidget {
  const KhatmaScreen({super.key});

  @override
  State<KhatmaScreen> createState() => _KhatmaScreenState();
}

class _KhatmaScreenState extends State<KhatmaScreen> {
  var _khatmas = 1;
  int? _days;

  @override
  Widget build(BuildContext context) {
    final khatma = Provider.of<RamadanKhatma>(context);
    final offset = Provider.of<SettingsProvider>(context).hijriOffset;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final length = ramadanDays(today, offset: offset).length;
    // In Ramadan the plan covers the days left; before it, the whole month.
    final left = ramadanDayOf(today, offset: offset) == null ? length : length - ramadanDayOf(today, offset: offset)! + 1;
    final days = _days ?? left;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('ختمة رمضان', 'Ramadan khatma')),
        actions: [
          if (khatma.active)
            IconButton(
              tooltip: tr('إلغاء الخطة', 'Drop the plan'),
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    content: Text(tr('إلغاء خطة الختمة وما سُجّل فيها؟', 'Drop the khatma plan and what was recorded in it?')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('رجوع', 'Back'))),
                      FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('إلغاء الخطة', 'Drop it'))),
                    ],
                  ),
                );
                if (ok == true) khatma.reset();
              },
            ),
        ],
      ),
      body: khatma.active ? _active(context, khatma) : _setup(context, khatma, days),
    );
  }

  Widget _setup(BuildContext context, RamadanKhatma khatma, int days) {
    final colorScheme = Theme.of(context).colorScheme;
    final perDay = ((_khatmas * mushafPages) / days).ceil();
    final perPrayer = (perDay / 5).ceil();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('كم ختمة تريد في رمضان؟', 'How many khatmas this Ramadan?'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final n in const [1, 2, 3])
              ChoiceChip(label: Text('$n'), selected: _khatmas == n, onSelected: (_) => setState(() => _khatmas = n)),
          ],
        ),
        const SizedBox(height: 16),
        Text(tr('على كم يوم؟', 'Over how many days?'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final n in {days, 29, 30, 20, 10}.where((n) => n >= 1).toList()..sort((a, b) => b.compareTo(a)))
              ChoiceChip(label: Text(tr('$n يوم', '$n days')), selected: days == n, onSelected: (_) => setState(() => _days = n)),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(tr('معاينة الخطة', 'Plan preview'), style: TextStyle(color: colorScheme.gold, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(tr('$perDay صفحة في اليوم', '$perDay pages a day'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(tr('نحو $perPrayer صفحات بعد كل فريضة', 'about $perPrayer pages after each prayer')),
                const SizedBox(height: 4),
                Text(
                  tr('وما فاتك يوزَّع تلقائيًا على الأيام الباقية.', 'What you miss is shared out over the days left.'),
                  style: TextStyle(color: colorScheme.pageNumber),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        Center(
          child: HoldToCommitButton(
            label: tr('اضغط باستمرار للتعاهد على الختمة', 'Press and hold to commit to the khatma'),
            onCommitted: () => khatma.create(khatmas: _khatmas, days: days),
          ),
        ),
      ],
    );
  }

  Widget _active(BuildContext context, RamadanKhatma khatma) {
    final colorScheme = Theme.of(context).colorScheme;
    final slots = khatma.slots;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  khatma.finished
                      ? tr('ما شاء الله، أتممتَ الختمة', 'Mashallah, the khatma is complete')
                      : tr('${khatma.read} من ${khatma.total} صفحة', '${khatma.read} of ${khatma.total} pages'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: khatma.progress, minHeight: 8, borderRadius: BorderRadius.circular(8)),
                const SizedBox(height: 8),
                Text(
                  tr(
                    'بقي ${khatma.daysLeft} يوم · وِرد اليوم ${khatma.todayTarget} صفحة · قرأتَ ${khatma.readToday}',
                    '${khatma.daysLeft} days left · today ${khatma.todayTarget} pages · read ${khatma.readToday}',
                  ),
                  style: TextStyle(color: colorScheme.pageNumber),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        if (!khatma.finished)
          for (final slot in slots)
            if (slot.pages > 0)
              Card(
                child: ListTile(
                  leading: Checkbox(value: slot.done, onChanged: (_) => khatma.toggleSlot(slot.prayer)),
                  title: Text(tr('بعد ${_prayerName(slot.prayer)}', 'After ${_prayerName(slot.prayer)}')),
                  subtitle: Text(
                    slot.pages == 1
                        ? tr('الصفحة ${slot.firstPage}', 'Page ${slot.firstPage}')
                        : tr('من صفحة ${slot.firstPage} إلى ${slot.lastPage}', 'Page ${slot.firstPage} to ${slot.lastPage}'),
                  ),
                  trailing: IconButton(
                    tooltip: tr('افتح في المصحف', 'Open in the mushaf'),
                    icon: const Icon(Icons.menu_book_rounded),
                    onPressed: () => openQuranPage(context, slot.firstPage, isTab: true),
                  ),
                ),
              ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            Text(tr('قرأتُ خارج المواعيد:', 'Read outside the sittings:'), style: TextStyle(color: colorScheme.pageNumber)),
            for (final n in const [1, 5, 10])
              ActionChip(label: Text('+$n'), onPressed: khatma.finished ? null : () => khatma.addPages(n)),
          ],
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- last ten

class LastTenScreen extends StatefulWidget {
  const LastTenScreen({super.key});

  @override
  State<LastTenScreen> createState() => _LastTenScreenState();
}

class _LastTenScreenState extends State<LastTenScreen> {
  late final Future<List<SourcedText>> _texts = loadLastTenTexts();

  @override
  Widget build(BuildContext context) {
    final log = Provider.of<LastTenLog>(context);
    final prayer = Provider.of<PrayerProvider>(context);
    final offset = Provider.of<SettingsProvider>(context).hijriOffset;
    final colorScheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = ramadanDays(today, offset: offset);
    final year = hijriOf(days.first, offset: offset).year;
    final nights = lastTenNights(days.length);
    final day = ramadanDayOf(today, offset: offset);
    final tonight = day == null
        ? null
        : tonightOf(now, day, prayer.hasLocation ? fastingTimes(prayer, today).maghrib : DateTime(now.year, now.month, now.day, 18));
    return Scaffold(
      appBar: AppBar(title: Text(tr('العشر الأواخر', 'The last ten nights'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (tonight != null && nights.contains(tonight))
            Card(
              color: colorScheme.gold.withValues(alpha: 0.14),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  tr('الليلة هي الليلة $tonight${isOddNight(tonight) ? ' (وتر)' : ''}', 'Tonight is night $tonight${isOddNight(tonight) ? ' (an odd night)' : ''}'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          FutureBuilder<List<SourcedText>>(
            future: _texts,
            builder: (context, snap) {
              final texts = snap.data ?? const <SourcedText>[];
              return Column(
                children: [
                  for (final t in texts)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.text, textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 16, height: 1.9)),
                            const SizedBox(height: 6),
                            Text(t.source, style: TextStyle(fontSize: 12, color: colorScheme.pageNumber)),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Text(tr('ليالي العشر', 'The nights'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          for (final n in nights)
            Card(
              color: n == tonight ? colorScheme.gold.withValues(alpha: 0.12) : null,
              child: ExpansionTile(
                initiallyExpanded: n == tonight,
                leading: Icon(isOddNight(n) ? Icons.star_rounded : Icons.star_border_rounded, color: colorScheme.gold),
                title: Text(tr('الليلة $n${isOddNight(n) ? ' · وتر' : ''}', 'Night $n${isOddNight(n) ? ' · odd' : ''}')),
                subtitle: Text(tr('${log.done(year, n)} من ${NightItem.values.length}', '${log.done(year, n)} of ${NightItem.values.length}')),
                children: [
                  for (final item in NightItem.values)
                    CheckboxListTile(
                      dense: true,
                      title: Text(_nightItemName(item)),
                      value: log.has(year, n, item),
                      onChanged: (_) => log.toggle(year, n, item),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- tracker

class RamadanTrackerScreen extends StatefulWidget {
  const RamadanTrackerScreen({super.key});

  @override
  State<RamadanTrackerScreen> createState() => _RamadanTrackerScreenState();
}

class _RamadanTrackerScreenState extends State<RamadanTrackerScreen> {
  DateTime? _selected;

  @override
  Widget build(BuildContext context) {
    final tracker = Provider.of<RamadanTracker>(context);
    final offset = Provider.of<SettingsProvider>(context).hijriOffset;
    final colorScheme = Theme.of(context).colorScheme;
    final today = tracker.today;
    final days = ramadanDays(today, offset: offset);
    final selected = _selected ?? today;
    final upTo = days.where((d) => !d.isAfter(today)).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('متتبّع رمضان', 'Ramadan tracker')),
        actions: [
          IconButton(
            tooltip: tr('شارك حصادك', 'Share your harvest'),
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => shareAsImage(
              context,
              text: tr(
                'صمتُ ${tracker.count(upTo, RamadanItem.fast)} يومًا، وقمتُ ${tracker.count(upTo, RamadanItem.taraweeh)} ليلة، '
                    'وقرأتُ وِرد القرآن ${tracker.count(upTo, RamadanItem.quran)} يومًا، وتصدّقتُ ${tracker.count(upTo, RamadanItem.sadaqa)} يومًا. '
                    'تقبّل الله منّا ومنكم.',
                'I fasted ${tracker.count(upTo, RamadanItem.fast)} days, prayed ${tracker.count(upTo, RamadanItem.taraweeh)} nights, read Quran ${tracker.count(upTo, RamadanItem.quran)} days and gave charity ${tracker.count(upTo, RamadanItem.sadaqa)} days. May Allah accept from us and you.',
              ),
              reference: tr('حصادي في رمضان · منهج حياة', 'My Ramadan harvest · Manhaj Hayah'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _Stat(label: tr('أيام الصيام', 'Days fasted'), value: '${tracker.count(upTo, RamadanItem.fast)}'),
                  _Stat(label: tr('سلسلة الصيام', 'Fasting streak'), value: '${tracker.streak(RamadanItem.fast)}'),
                  _Stat(label: tr('ليالي القيام', 'Nights of prayer'), value: '${tracker.count(upTo, RamadanItem.taraweeh)}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _selected == null || _selected == today ? tr('اليوم', 'Today') : dayKey(selected),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final item in RamadanItem.values)
            CheckboxListTile(
              secondary: Icon(_itemIcon(item), color: colorScheme.gold),
              title: Text(_itemName(item)),
              value: tracker.has(selected, item),
              onChanged: (_) => tracker.toggle(selected, item),
            ),
          const SizedBox(height: 8),
          Text(tr('أيام الشهر', 'The days'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (i, d) in days.indexed)
                _DayDot(
                  number: i + 1,
                  done: [for (final it in RamadanItem.values) if (tracker.has(d, it)) it].length,
                  of: RamadanItem.values.length,
                  selected: dayKey(d) == dayKey(selected),
                  enabled: !d.isAfter(today),
                  onTap: () => setState(() => _selected = d),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.pageNumber)),
    ],
  );
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.number, required this.done, required this.of, required this.selected, required this.enabled, required this.onTap});

  final int number;
  final int done;
  final int of;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: enabled ? onTap : null,
      customBorder: const CircleBorder(),
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colorScheme.primary.withValues(alpha: enabled ? 0.12 + 0.6 * done / of : 0.04),
          border: selected ? Border.all(color: colorScheme.gold, width: 2.5) : null,
        ),
        child: Text('$number', style: TextStyle(fontWeight: FontWeight.bold, color: enabled ? null : colorScheme.pageNumber)),
      ),
    );
  }
}

// ----------------------------------------------------- night recitation

/// The night's recitation: the portion the memorisation plan has next, or a
/// surah being reviewed, said aloud and checked.
class NightRecitationScreen extends StatelessWidget {
  const NightRecitationScreen({super.key});

  void _recite(BuildContext context, {required int surah, int from = 1, int? to}) {
    final tracker = Provider.of<RamadanTracker>(context, listen: false);
    final model = Provider.of<SpeechModel>(context, listen: false);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReciteScreen(
          surah: surah,
          fromAyah: from,
          toAyah: to,
          source: createSherpaSource(model),
          onFinished: (_) => tracker.set(tracker.today, RamadanItem.tasmee, true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = Provider.of<HifzPlanProvider>(context);
    final hifz = Provider.of<HifzProvider>(context);
    final log = Provider.of<MistakeLog>(context);
    final tracker = Provider.of<RamadanTracker>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final portion = plan.next;
    final due = hifz.due;
    final doneTonight = tracker.has(tracker.today, RamadanItem.tasmee);
    return Scaffold(
      appBar: AppBar(title: Text(tr('تسميع الليلة', 'Tonight’s recitation'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (doneTonight)
            Card(
              color: colorScheme.primary.withValues(alpha: 0.14),
              child: ListTile(
                leading: Icon(Icons.check_circle_rounded, color: colorScheme.primary),
                title: Text(tr('سمّعتَ الليلة، تقبّل الله منك', 'You recited tonight, may Allah accept it')),
              ),
            ),
          if (portion != null)
            _Portion(
              title: tr('من خطة حفظك', 'From your memorisation plan'),
              subtitle: portionLabel(portion),
              onTap: () => _recite(context, surah: portion.surah, from: portion.from, to: portion.to),
            ),
          for (final e in due.take(3))
            _Portion(
              title: tr('مراجعة مستحقّة', 'Review due'),
              subtitle: tr('سورة ${getSurahNameArabic(e.surah)}', surahNameOf(e.surah)),
              onTap: () => _recite(context, surah: e.surah),
            ),
          if (portion == null && due.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('لا وِرد محفوظ لليلة بعد.', 'No portion for tonight yet.'), style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(
                      tr(
                        'ابدأ خطة حفظ، مثل جزء عمّ في رمضان، فتظهر هنا حصة كل ليلة. أو اختر أي سورة للتسميع.',
                        'Start a memorisation plan, such as Juz Amma this Ramadan, and each night’s portion shows here. Or pick any surah to recite.',
                      ),
                      style: TextStyle(color: colorScheme.pageNumber, height: 1.6),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      icon: const Icon(Icons.flag_rounded),
                      label: Text(tr('ابدأ خطة حفظ', 'Start a plan')),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PlanSetupScreen())),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            icon: const Icon(Icons.list_rounded),
            label: Text(tr('اختر سورة أخرى', 'Pick another surah')),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ReciteSetupScreen())),
          ),
          if (!log.isEmpty) ...[
            const SizedBox(height: 4),
            OutlinedButton.icon(
              icon: const Icon(Icons.fact_check_rounded),
              label: Text(tr('أخطاء تحتاج مراجعة (${log.total})', 'Mistakes to review (${log.total})')),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const MistakesScreen())),
            ),
          ],
        ],
      ),
    );
  }
}

class _Portion extends StatelessWidget {
  const _Portion({required this.title, required this.subtitle, required this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(Icons.mic_rounded, color: Theme.of(context).colorScheme.gold),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: FilledButton(onPressed: onTap, child: Text(tr('سمّع', 'Recite'))),
    ),
  );
}
