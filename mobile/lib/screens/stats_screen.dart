import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../utils.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  Widget _tile(BuildContext context, String label, String value) {
    return SizedBox(
      width: 105,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Text(value,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final week = s.weekSeconds;
        final month = s.monthSeconds;
        final days = List.generate(7, (i) {
          final d = DateTime(today.year, today.month, today.day - (6 - i));
          return MapEntry(d, s.secondsOnDay(d));
        });
        final maxDay = days.fold<int>(1, (m, e) => e.value > m ? e.value : m);
        final subj = s.subjectTotals().entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final totalSubj = subj.fold<int>(1, (a, e) => a + e.value);

        return Scaffold(
          appBar: AppBar(title: const Text('Statistics')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(spacing: 8, runSpacing: 4, children: [
                _tile(context, 'Today', fmtHM(s.secondsOnDay(today))),
                _tile(context, 'This week', fmtHM(week)),
                _tile(context, 'This month', fmtHM(month)),
                _tile(context, 'Total', fmtHM(s.totalSeconds)),
                _tile(context, 'Sessions', '${s.sessionCount}'),
                _tile(context, 'Avg session', fmtHM(s.avgSeconds)),
                _tile(context, 'Streak', '${s.streak} d'),
                _tile(context, 'Level', '${s.level}'),
              ]),
              const SizedBox(height: 16),
              Text('Last 7 days',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              SizedBox(
                height: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final e in days)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(e.value == 0 ? '' : fmtHM(e.value),
                                style: const TextStyle(fontSize: 10)),
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              height: 100 * e.value / maxDay + 2,
                              decoration: BoxDecoration(
                                  color: cs.primary,
                                  borderRadius: BorderRadius.circular(4)),
                            ),
                            const SizedBox(height: 4),
                            Text(
                                const ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su']
                                    [e.key.weekday - 1],
                                style: const TextStyle(fontSize: 11)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text('By subject', style: Theme.of(context).textTheme.titleMedium),
              for (final e in subj)
                ListTile(
                  dense: true,
                  title: Text(e.key),
                  subtitle: LinearProgressIndicator(value: e.value / totalSubj),
                  trailing: Text(fmtHM(e.value)),
                ),
              const SizedBox(height: 16),
              Text('Activity (last 28 days)',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                children: [
                  for (var i = 27; i >= 0; i--)
                    Builder(builder: (_) {
                      final d = DateTime(today.year, today.month, today.day - i);
                      final v = s.secondsOnDay(d);
                      final f = (v / (s.dailyGoalMin * 60)).clamp(0.0, 1.0);
                      return Container(
                        decoration: BoxDecoration(
                          color: v == 0
                              ? cs.surfaceContainerHighest
                              : cs.primary.withOpacity(0.2 + 0.8 * f),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                ],
              ),
              const SizedBox(height: 16),
              Text('Badges', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in AppState.allBadges)
                  Tooltip(
                    message: b.desc,
                    child: Chip(
                      avatar: Icon(b.icon,
                          size: 18,
                          color: s.unlocked.contains(b.id)
                              ? Colors.amber
                              : Colors.grey),
                      label: Text(b.name),
                      backgroundColor: s.unlocked.contains(b.id)
                          ? cs.primaryContainer
                          : null,
                    ),
                  ),
              ]),
            ],
          ),
        );
      },
    );
  }
}
