import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/index.dart';
import '../providers/settings_provider.dart';
import '../widgets/hold_to_commit.dart';
import 'kids_board.dart';
import 'ramadan.dart';

/// The child's Ramadan board: a few small tasks a day, a star for a good
/// day, and the parent's pledge, made by holding the button.
class KidsRamadanScreen extends StatefulWidget {
  const KidsRamadanScreen({super.key});

  @override
  State<KidsRamadanScreen> createState() => _KidsRamadanScreenState();
}

class _KidsRamadanScreenState extends State<KidsRamadanScreen> {
  final _name = TextEditingController();
  DateTime? _selected;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final board = Provider.of<KidsRamadanBoard>(context);
    final offset = Provider.of<SettingsProvider>(context).hijriOffset;
    final colorScheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = ramadanDays(today, offset: offset);
    final selected = _selected ?? today;
    final tasks = kidsRamadanTasks();
    return Scaffold(
      appBar: AppBar(title: Text(tr('رمضان الصغار', 'Kids’ Ramadan'))),
      body: !board.pledged
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Icon(Icons.child_care_rounded, size: 56, color: colorScheme.gold),
                const SizedBox(height: 12),
                Text(
                  tr(
                    'لوحة ثلاثين يومًا لطفلك: ست مهام صغيرة كل يوم، ونجمة لليوم الذي يُنجز فيه أربعًا منها. يتعاهد الأب أو الأم على متابعته، بالضغط المستمر على الزر.',
                    'A thirty-day board for your child: six small tasks each day, and a star for a day with four of them done. A parent commits to follow up by holding the button.',
                  ),
                  style: const TextStyle(height: 1.8),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _name,
                  decoration: InputDecoration(labelText: tr('اسم الطفل', 'Child’s name'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 28),
                Center(
                  child: HoldToCommitButton(
                    label: tr('اضغط باستمرار لتتعاهد على متابعته', 'Press and hold to commit to following up'),
                    onCommitted: () => board.pledge(_name.text),
                  ),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: colorScheme.gold.withValues(alpha: 0.14),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          board.name.isEmpty ? tr('رمضان الصغار', 'Kids’ Ramadan') : tr('لوحة ${board.name}', '${board.name}’s board'),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.star_rounded, color: colorScheme.gold),
                            const SizedBox(width: 6),
                            Text(tr('${board.totalStars} نجمة', '${board.totalStars} stars'), style: const TextStyle(fontSize: 18)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(dayKey(selected) == dayKey(today) ? tr('اليوم', 'Today') : dayKey(selected), style: Theme.of(context).textTheme.titleMedium),
                for (var t = 0; t < tasks.length; t++)
                  CheckboxListTile(
                    title: Text(tasks[t]),
                    value: board.has(selected, t),
                    onChanged: (_) => board.toggle(selected, t),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (i, d) in days.indexed)
                      InkWell(
                        onTap: d.isAfter(today) ? null : () => setState(() => _selected = d),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: board.star(d) ? colorScheme.gold : colorScheme.div.withValues(alpha: 0.25),
                            border: dayKey(d) == dayKey(selected) ? Border.all(color: colorScheme.primary, width: 2.5) : null,
                          ),
                          child: board.star(d)
                              ? const Icon(Icons.star_rounded, color: Colors.white)
                              : Text('${i + 1}', style: TextStyle(color: d.isAfter(today) ? colorScheme.pageNumber : null)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}
