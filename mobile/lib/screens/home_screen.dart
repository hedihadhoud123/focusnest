import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../utils.dart';
import 'planner_screen.dart';
import 'profile_screen.dart';
import 'challenge_detail_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final today = s.secondsOnDay(DateTime.now());
        final goal = s.dailyGoalMin * 60;
        final p = (today / goal).clamp(0.0, 1.0);
        final joined = s.challenges.where((c) => c.joined).toList();
        return Scaffold(
          appBar: AppBar(
            title: const Text('FocusNest'),
            actions: [
              IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                  onPressed: s.refreshAll),
              IconButton(
                  icon: const Icon(Icons.checklist),
                  tooltip: 'Planner',
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PlannerScreen()))),
              IconButton(
                  icon: const Icon(Icons.person_outline),
                  tooltip: 'Profile',
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen()))),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Hello, ${s.name} 👋',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              if (s.pendingCount > 0)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.sync),
                    title: Text('${s.pendingCount} session(s) waiting to sync'),
                    trailing: TextButton(
                        onPressed: s.syncPending, child: const Text('Sync now')),
                  ),
                ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    SizedBox(
                      width: 90,
                      height: 90,
                      child: Stack(alignment: Alignment.center, children: [
                        SizedBox.expand(
                            child: CircularProgressIndicator(
                                value: p, strokeWidth: 8)),
                        Text('${(p * 100).round()}%'),
                      ]),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Today'),
                            Text(fmtHM(today),
                                style:
                                    Theme.of(context).textTheme.headlineMedium),
                            Text('Goal: ${s.dailyGoalMin} min'),
                          ]),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.local_fire_department,
                          color: Colors.orange),
                      title: Text('${s.streak} days'),
                      subtitle: const Text('Streak'),
                    ),
                  ),
                ),
                Expanded(
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.star, color: Colors.amber),
                      title: Text('Level ${s.level}'),
                      subtitle: Text('${s.xp} XP'),
                    ),
                  ),
                ),
              ]),
              LinearProgressIndicator(value: s.xpInLevel / 500),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => s.tabIndex.value = 1,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start studying'),
                ),
              ),
              const SizedBox(height: 16),
              Text('Current challenge',
                  style: Theme.of(context).textTheme.titleMedium),
              if (joined.isEmpty)
                const Card(
                    child: ListTile(title: Text('No active challenge yet')))
              else
                Builder(builder: (_) {
                  final c = joined.first;
                  final v = s.myScore(c);
                  return Card(
                    child: ListTile(
                      title: Text(c.title),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(
                            value: (v / c.targetValue).clamp(0.0, 1.0)),
                      ),
                      trailing: Text('$v/${c.targetValue} ${c.unit}'),
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => ChallengeDetailScreen(c))),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
