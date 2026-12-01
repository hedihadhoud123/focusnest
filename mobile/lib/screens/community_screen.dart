import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../utils.dart';

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  void _addDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add a friend'),
        content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(hintText: 'Nickname')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              AppState.I.addFriend(ctrl.text);
              Navigator.pop(context);
            },
            child: const Text('Invite'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Community'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Weekly ranking'),
            Tab(text: 'Friends'),
          ]),
        ),
        body: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final board = <MapEntry<String, int>>[
              ...s.friends.entries,
              MapEntry(s.name, s.myWeekMinutes),
            ]..sort((a, b) => b.value.compareTo(a.value));
            return TabBarView(children: [
              ListView(children: [
                for (var i = 0; i < board.length; i++)
                  ListTile(
                    leading: CircleAvatar(child: Text('${i + 1}')),
                    title: Text(board[i].key,
                        style: TextStyle(
                            fontWeight: board[i].key == s.name
                                ? FontWeight.bold
                                : FontWeight.normal)),
                    trailing: Text(fmtHM(board[i].value * 60)),
                  ),
              ]),
              ListView(children: [
                ListTile(
                  leading: const Icon(Icons.person_add),
                  title: const Text('Add a friend'),
                  onTap: () => _addDialog(context),
                ),
                for (final e in s.friends.entries)
                  ListTile(
                    leading: CircleAvatar(child: Text(e.key[0])),
                    title: Text(e.key),
                    subtitle: Text('This week: ${fmtHM(e.value * 60)}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.person_remove_outlined),
                      onPressed: () => s.removeFriend(e.key),
                    ),
                  ),
              ]),
            ]);
          },
        ),
      ),
    );
  }
}
