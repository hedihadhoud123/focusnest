import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';
import '../utils.dart';

class ChallengeDetailScreen extends StatefulWidget {
  final Challenge c;
  const ChallengeDetailScreen(this.c, {super.key});
  @override
  State<ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends State<ChallengeDetailScreen> {
  List<RankingEntry> _rank = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;
  Challenge get c => widget.c;

  @override
  void initState() {
    super.initState();
    _load();
    // simple live update: refresh the ranking every 15 s (SignalR can replace this later)
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final r = await AppState.I.fetchRanking(c.id);
      if (!mounted) return;
      setState(() {
        _rank = r;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  Future<void> _join() async {
    final err = await AppState.I.joinChallenge(c);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      setState(() => c.joined = true);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = AppState.I.userId;
    final mine = _rank.where((r) => r.userId == me);
    final my = mine.isEmpty ? 0 : mine.first.score;
    return Scaffold(
      appBar: AppBar(title: Text(c.title), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
      ]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.type.label, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('${fmtDate(c.start)} → ${fmtDate(c.end)}'),
                Text('Created by ${c.creator}'),
                const SizedBox(height: 12),
                Row(children: [
                  Text('Code: ${c.code}'),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: c.code));
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('Code copied')));
                    },
                  ),
                ]),
                if (c.joined) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                      value: (my / c.targetValue).clamp(0.0, 1.0)),
                  const SizedBox(height: 4),
                  Text('You: $my / ${c.targetValue} ${c.unit}'),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FilledButton(
                        onPressed: _join, child: const Text('Join this challenge')),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Text('Ranking', style: Theme.of(context).textTheme.titleMedium),
          if (_loading) const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator())),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (!_loading && _error == null && _rank.isEmpty)
            const ListTile(title: Text('No participants yet')),
          for (final r in _rank)
            ListTile(
              leading: CircleAvatar(
                child: Text(r.rank == 1 ? '🥇' : r.rank == 2 ? '🥈' : r.rank == 3 ? '🥉' : '${r.rank}'),
              ),
              title: Text(r.nickname,
                  style: TextStyle(
                      fontWeight: r.userId == me ? FontWeight.bold : FontWeight.normal)),
              subtitle: r.finishedAt == null
                  ? null
                  : Text('Finished ${two(r.finishedAt!.hour)}:${two(r.finishedAt!.minute)} on ${fmtDate(r.finishedAt!)}'),
              trailing: Text('${r.score} ${r.unit}'),
            ),
        ],
      ),
    );
  }
}
