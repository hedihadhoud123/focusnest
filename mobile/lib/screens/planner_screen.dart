import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../utils.dart';

class PlannerScreen extends StatelessWidget {
  const PlannerScreen({super.key});

  void _add(BuildContext context) {
    final s = AppState.I;
    final title = TextEditingController();
    final est = TextEditingController(text: '30');
    var subject = s.subjects.first;
    var priority = 1;
    var due = DateTime.now();
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          title: const Text('New task'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Title')),
              DropdownButtonFormField<String>(
                value: subject,
                decoration: const InputDecoration(labelText: 'Subject'),
                items: s.subjects
                    .map((x) => DropdownMenuItem(value: x, child: Text(x)))
                    .toList(),
                onChanged: (v) => setS(() => subject = v!),
              ),
              DropdownButtonFormField<int>(
                value: priority,
                decoration: const InputDecoration(labelText: 'Priority'),
                items: const [
                  DropdownMenuItem(value: 0, child: Text('Low')),
                  DropdownMenuItem(value: 1, child: Text('Medium')),
                  DropdownMenuItem(value: 2, child: Text('High')),
                ],
                onChanged: (v) => setS(() => priority = v!),
              ),
              TextField(
                  controller: est,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Estimated minutes')),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(fmtDate(due)),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: due,
                    firstDate: DateTime.now().subtract(const Duration(days: 30)),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (d != null) setS(() => due = d);
                },
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (title.text.trim().isEmpty) return;
                s.addTask(StudyTask(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  title: title.text.trim(),
                  subject: subject,
                  due: DateTime(due.year, due.month, due.day),
                  estMinutes: int.tryParse(est.text) ?? 30,
                  priority: priority,
                ));
                Navigator.pop(context);
              },
              child: const Text('Add'),
            ),
          ],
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
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final list = [...s.tasks]..sort((a, b) {
            if (a.done != b.done) return a.done ? 1 : -1;
            return a.due.compareTo(b.due);
          });
        const prio = ['Low', 'Medium', 'High'];
        return Scaffold(
          appBar: AppBar(title: const Text('Study Planner')),
          floatingActionButton: FloatingActionButton(
              onPressed: () => _add(context), child: const Icon(Icons.add)),
          body: list.isEmpty
              ? const Center(child: Text('No tasks yet'))
              : ListView(children: [
                  for (final t in list)
                    Dismissible(
                      key: ValueKey(t.id),
                      onDismissed: (_) => s.deleteTask(t),
                      background: Container(color: Colors.red),
                      child: CheckboxListTile(
                        value: t.done,
                        onChanged: (_) => s.toggleTask(t),
                        title: Text(t.title,
                            style: TextStyle(
                                decoration:
                                    t.done ? TextDecoration.lineThrough : null)),
                        subtitle: Text(
                            '${t.subject} • ${prio[t.priority]} • ${t.estMinutes} min • ${fmtDate(t.due)}'
                            '${!t.done && t.due.isBefore(today) ? '  ⚠ OVERDUE' : ''}',
                            style: TextStyle(
                                color: !t.done && t.due.isBefore(today)
                                    ? Colors.red
                                    : null)),
                      ),
                    ),
                ]),
        );
      },
    );
  }
}
