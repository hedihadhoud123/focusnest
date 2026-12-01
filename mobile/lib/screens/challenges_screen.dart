import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'challenge_detail_screen.dart';
import 'create_challenge_screen.dart';

class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key});

  void _toast(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  void _joinDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Join with a code'),
        content: TextField(
            controller: ctrl,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: 'e.g. K7M2QX')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final err = await AppState.I.joinByCode(ctrl.text);
              if (dctx.mounted) Navigator.pop(dctx);
              if (context.mounted) _toast(context, err ?? 'Challenge joined!');
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Challenges'),
            actions: [
              IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                  onPressed: s.loadChallenges),
              IconButton(
                  icon: const Icon(Icons.vpn_key_outlined),
                  tooltip: 'Join with code',
                  onPressed: () => _joinDialog(context)),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const CreateChallengeScreen())),
            icon: const Icon(Icons.add),
            label: const Text('New'),
          ),
          body: RefreshIndicator(
            onRefresh: s.loadChallenges,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (s.challenges.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(
                        child: Text('No challenge yet.\nCreate one or join with a code.',
                            textAlign: TextAlign.center)),
                  ),
                for (final c in s.challenges)
                  Card(
                    child: ListTile(
                      leading: Icon(c.joined
                          ? Icons.emoji_events
                          : Icons.emoji_events_outlined),
                      title: Text(c.title),
                      subtitle: Text(
                          '${c.type.label} • goal ${c.targetValue} ${c.unit} • ${c.participants} participant(s)'),
                      trailing: c.joined
                          ? Text('${s.myScore(c)}/${c.targetValue}')
                          : FilledButton.tonal(
                              onPressed: () async {
                                final err = await s.joinChallenge(c);
                                if (err != null && context.mounted) _toast(context, err);
                              },
                              child: const Text('Join')),
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => ChallengeDetailScreen(c))),
                    ),
                  ),
                const SizedBox(height: 80),
              ],
            ),
          ),
        );
      },
    );
  }
}
