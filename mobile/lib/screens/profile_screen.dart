import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _goToLogin(BuildContext context) {
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  void _confirmDelete(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Delete account'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('All your data will be deleted permanently. Enter your password to confirm.'),
          TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final err = await AppState.I.deleteAccount(ctrl.text);
              if (!dctx.mounted) return;
              Navigator.pop(dctx);
              if (err == null) {
                if (context.mounted) _goToLogin(context);
              } else if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(err)));
              }
            },
            child: const Text('Delete'),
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
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Profile & settings')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
                child: CircleAvatar(
                    radius: 40,
                    child: Text(s.name.isEmpty ? '?' : s.name[0].toUpperCase(),
                        style: const TextStyle(fontSize: 32)))),
            const SizedBox(height: 8),
            Center(
                child: Text(s.name,
                    style: Theme.of(context).textTheme.titleLarge)),
            Center(child: Text(s.email)),
            const Divider(height: 32),
            const Text('Theme'),
            const SizedBox(height: 8),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: s.themeMode,
              builder: (_, m, __) => SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('System')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                ],
                selected: {m},
                onSelectionChanged: (v) => s.themeMode.value = v.first,
              ),
            ),
            const SizedBox(height: 24),
            Text('Daily goal: ${s.dailyGoalMin} min'),
            Slider(
              value: s.dailyGoalMin.toDouble().clamp(30, 360),
              min: 30,
              max: 360,
              divisions: 22,
              onChanged: (v) => s.setDailyGoal(v.round()),
            ),
            Text('Minimum per day to keep the streak: ${s.streakMinMin} min'),
            Slider(
              value: s.streakMinMin.toDouble().clamp(5, 120),
              min: 5,
              max: 120,
              divisions: 23,
              onChanged: (v) => s.setStreakMin(v.round()),
            ),
            const Divider(height: 32),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Log out'),
              onTap: () async {
                await s.logout();
                if (context.mounted) _goToLogin(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text('Delete account',
                  style: TextStyle(color: Colors.red)),
              onTap: () => _confirmDelete(context),
            ),
          ],
        ),
      ),
    );
  }
}
