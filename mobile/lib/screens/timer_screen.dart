import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../utils.dart';

class TimerScreen extends StatelessWidget {
  const TimerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final pending = s.tasks.where((t) => !t.done).toList();
        String label;
        switch (s.mode) {
          case TimerMode.stopwatch:
            label = 'Elapsed';
            break;
          case TimerMode.focus:
            label = 'Remaining';
            break;
          case TimerMode.pomodoro:
            label = s.onBreak ? 'Break' : 'Work';
            break;
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Study Timer')),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              SegmentedButton<TimerMode>(
                segments: const [
                  ButtonSegment(value: TimerMode.focus, label: Text('Focus')),
                  ButtonSegment(value: TimerMode.pomodoro, label: Text('Pomodoro')),
                  ButtonSegment(value: TimerMode.stopwatch, label: Text('Stopwatch')),
                ],
                selected: {s.mode},
                onSelectionChanged:
                    s.active ? null : (v) => s.setTimerOptions(m: v.first),
              ),
              const SizedBox(height: 12),
              if (s.mode == TimerMode.focus)
                Wrap(spacing: 8, children: [
                  for (final m in [25, 45, 60, 90])
                    ChoiceChip(
                      label: Text('$m min'),
                      selected: s.targetMin == m,
                      onSelected: s.active ? null : (_) => s.setTimerOptions(target: m),
                    ),
                ]),
              if (s.mode == TimerMode.pomodoro)
                Wrap(spacing: 8, children: [
                  for (final p in [[25, 5], [50, 10], [15, 3]])
                    ChoiceChip(
                      label: Text('${p[0]} / ${p[1]}'),
                      selected: s.workMin == p[0],
                      onSelected: s.active
                          ? null
                          : (_) => s.setTimerOptions(work: p[0], brk: p[1]),
                    ),
                ]),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: s.subject,
                decoration: const InputDecoration(
                    labelText: 'Subject', border: OutlineInputBorder()),
                items: s.subjects
                    .map((x) => DropdownMenuItem(value: x, child: Text(x)))
                    .toList(),
                onChanged: s.active ? null : (v) => s.setSubject(v!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                value: pending.any((t) => t.id == s.taskId) ? s.taskId : null,
                decoration: const InputDecoration(
                    labelText: 'Task (optional)', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem<String?>(
                      value: null, child: Text('No task')),
                  ...pending.map((t) =>
                      DropdownMenuItem<String?>(value: t.id, child: Text(t.title))),
                ],
                onChanged: s.active ? null : (v) => s.setTask(v),
              ),
              const SizedBox(height: 32),
              Center(
                child: SizedBox(
                  width: 260,
                  height: 260,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: s.progress,
                        strokeWidth: 12,
                        color: s.onBreak ? Colors.green : cs.primary,
                      ),
                    ),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                        fmtClock(s.displayTime),
                        style: Theme.of(context).textTheme.displayMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                      Text(label),
                    ]),
                  ]),
                ),
              ),
              const SizedBox(height: 32),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (!s.running)
                  FilledButton.icon(
                    onPressed: s.start,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(s.active ? 'Resume' : 'Start'),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: s.pause,
                    icon: const Icon(Icons.pause),
                    label: const Text('Pause'),
                  ),
                const SizedBox(width: 16),
                OutlinedButton.icon(
                  onPressed: s.active ? s.stop : null,
                  icon: const Icon(Icons.stop),
                  label: const Text('Stop'),
                ),
              ]),
              const SizedBox(height: 12),
              const Center(
                  child: Text('Time is computed from timestamps (works in background)',
                      style: TextStyle(fontSize: 12))),
            ],
          ),
        );
      },
    );
  }
}
