import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../utils.dart';

class CreateChallengeScreen extends StatefulWidget {
  const CreateChallengeScreen({super.key});
  @override
  State<CreateChallengeScreen> createState() => _CreateChallengeScreenState();
}

class _CreateChallengeScreenState extends State<CreateChallengeScreen> {
  final _title = TextEditingController();
  final _goal = TextEditingController(text: '300');
  ChallengeType _type = ChallengeType.timeGoal;
  DateTimeRange _range = DateTimeRange(
      start: DateTime.now(), end: DateTime.now().add(const Duration(days: 7)));
  bool _loading = false;
  String? _error;

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _range,
    );
    if (r != null) setState(() => _range = r);
  }

  Future<void> _create() async {
    final goal = int.tryParse(_goal.text) ?? 0;
    if (_title.text.trim().isEmpty || goal <= 0) {
      setState(() => _error = 'Enter a title and a valid goal');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await AppState.I
        .createChallenge(_title.text.trim(), _type, goal, _range.start, _range.end);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        _loading = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final streak = _type == ChallengeType.streak;
    return Scaffold(
      appBar: AppBar(title: const Text('New challenge')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
              controller: _title,
              decoration: const InputDecoration(
                  labelText: 'Title', border: OutlineInputBorder())),
          const SizedBox(height: 16),
          DropdownButtonFormField<ChallengeType>(
            value: _type,
            decoration: const InputDecoration(
                labelText: 'Type', border: OutlineInputBorder()),
            items: ChallengeType.values
                .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                .toList(),
            onChanged: (v) => setState(() => _type = v!),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _goal,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                labelText: streak ? 'Minimum minutes per day' : 'Goal (minutes)',
                border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickRange,
            icon: const Icon(Icons.date_range),
            label: Text('${fmtDate(_range.start)} → ${fmtDate(_range.end)}'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : _create,
            child: _loading
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Create'),
          ),
        ],
      ),
    );
  }
}
