import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'home_screen.dart';
import 'timer_screen.dart';
import 'challenges_screen.dart';
import 'stats_screen.dart';
import 'community_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final _pages = const [
    HomeScreen(),
    TimerScreen(),
    ChallengesScreen(),
    StatsScreen(),
    CommunityScreen(),
  ];

  @override
  void initState() {
    super.initState();
    AppState.I.event.addListener(_onEvent);
  }

  @override
  void dispose() {
    AppState.I.event.removeListener(_onEvent);
    super.dispose();
  }

  // Shows timer / badge messages on every tab
  void _onEvent() {
    final e = AppState.I.event.value;
    if (e == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.msg)));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppState.I.tabIndex,
      builder: (_, i, __) => Scaffold(
        body: IndexedStack(index: i, children: _pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => AppState.I.tabIndex.value = v,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.timer_outlined), label: 'Timer'),
            NavigationDestination(icon: Icon(Icons.emoji_events_outlined), label: 'Challenges'),
            NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Stats'),
            NavigationDestination(icon: Icon(Icons.people_outline), label: 'Community'),
          ],
        ),
      ),
    );
  }
}
