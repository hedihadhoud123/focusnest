import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../utils.dart';

class AppEvent {
  final String msg;
  AppEvent(this.msg);
}

enum TimerMode { focus, pomodoro, stopwatch }

/// Single source of truth for the UI. Sessions, stats and badges now come from the server.
/// Challenges / friends / planner are still demo data (next step).
class AppState extends ChangeNotifier {
  static final AppState I = AppState._();
  AppState._() {
    _seedDemo();
  }

  static const minSessionSeconds = 60; // same rule as the server (RG01)
  static const _codeToBadge = {
    'FIRST_STEP': 'first',
    'FOCUS_MASTER': 'focus',
    'NIGHT_OWL': 'night',
    'CONSISTENCY': 'consistency',
    'STUDY_CHAMPION': 'champion',
  };

  // ---------- user / auth ----------
  bool loggedIn = false;
  int userId = 0;
  String name = '';
  String email = '';
  final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);
  final tabIndex = ValueNotifier<int>(0);
  final event = ValueNotifier<AppEvent?>(null);
  void _say(String m) => event.value = AppEvent(m);

  SharedPreferences? _prefs;
  Future<SharedPreferences> get _p async => _prefs ??= await SharedPreferences.getInstance();

  Future<void> init() async {
    final p = await _p;
    ApiClient.I.baseUrl = p.getString('server_url') ?? ApiClient.defaultUrl;
    ApiClient.I.token = p.getString('token');
    userId = p.getInt('userId') ?? 0;
    name = p.getString('name') ?? '';
    email = p.getString('email') ?? '';
    if (ApiClient.I.token != null) {
      loggedIn = true;
      _loadPending(p);
      await refreshAll();
    }
  }

  Future<void> setServerUrl(String url) async {
    var u = url.trim();
    if (u.isEmpty) return;
    if (!u.startsWith('http')) u = 'https://$u';
    ApiClient.I.baseUrl = u.endsWith('/') ? u.substring(0, u.length - 1) : u;
    await (await _p).setString('server_url', ApiClient.I.baseUrl);
  }

  /// Returns an error message, or null on success.
  Future<String?> login(String email, String password) async {
    try {
      final r = await ApiClient.I.post('/api/auth/login', {'email': email.trim(), 'password': password});
      await _onAuth(r);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unexpected answer from the server - check the server address';
    }
  }

  Future<String?> register(String first, String last, String nick, String email, String password, String country) async {
    try {
      final r = await ApiClient.I.post('/api/auth/register', {
        'firstName': first.trim(),
        'lastName': last.trim(),
        'nickname': nick.trim(),
        'email': email.trim(),
        'password': password,
        'country': country,
      });
      await _onAuth(r);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unexpected answer from the server - check the server address';
    }
  }

  Future<void> _onAuth(dynamic r) async {
    final u = r['user'] as Map<String, dynamic>;
    ApiClient.I.token = r['token'] as String;
    userId = u['id'] as int;
    name = u['nickname'] as String;
    email = u['email'] as String;
    final p = await _p;
    await p.setString('token', ApiClient.I.token!);
    await p.setInt('userId', userId);
    await p.setString('name', name);
    await p.setString('email', email);
    loggedIn = true;
    _loadPending(p);
    await refreshAll();
  }

  Future<void> logout() async {
    _ticker?.cancel();
    _startedAt = null;
    _acc = Duration.zero;
    _sessionStart = null;
    _serverSession = false;
    _startFuture = null;
    ApiClient.I.token = null;
    final p = await _p;
    await p.remove('token');
    dash = null;
    challenges = [];
    _daily = {};
    _bySubject = {};
    unlocked.clear();
    loggedIn = false;
    notifyListeners();
  }

  Future<String?> deleteAccount(String password) async {
    try {
      await ApiClient.I.delete('/api/users/profile', {'password': password});
      final p = await _p;
      await p.remove('pending_$userId');
      pending.clear();
      await logout();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  // ---------- server data ----------
  Map<String, dynamic>? dash;
  Map<String, int> _daily = {};
  Map<String, int> _bySubject = {};
  final Set<String> unlocked = {};
  List<String> subjects = ['Math', 'Physics', 'Programming', 'English'];
  final Map<String, int> _subjectIds = {};

  Future<void> refreshAll() async {
    try {
      await _loadProfile();
      await _loadDashboard();
      await _loadSubjects();
      await _loadAchievements();
      await loadChallenges();
      await _recoverActive();
      await syncPending();
    } on ApiException catch (e) {
      if (e.status == 401) await logout();
    }
    notifyListeners();
  }

  String _key(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

  Future<void> _loadProfile() async {
    final r = await ApiClient.I.get('/api/users/profile') as Map<String, dynamic>;
    dailyGoalMin = r['dailyGoalMinutes'] as int;
    streakMinMin = r['streakMinMinutes'] as int;
  }

  Future<void> _loadDashboard() async {
    final d = await ApiClient.I.get('/api/statistics/dashboard') as Map<String, dynamic>;
    dash = d;
    _daily = {for (final e in d['daily'] as List) e['date'] as String: e['seconds'] as int};
    _bySubject = {for (final e in d['bySubject'] as List) e['subject'] as String: e['seconds'] as int};
    notifyListeners();
  }

  Future<void> _loadSubjects() async {
    final list = await ApiClient.I.get('/api/subjects') as List;
    if (list.isEmpty) return;
    _subjectIds
      ..clear()
      ..addAll({for (final s in list) s['name'] as String: s['id'] as int});
    subjects = _subjectIds.keys.toList();
    if (!subjects.contains(subject)) subject = subjects.first;
  }

  Future<void> _loadAchievements() async {
    final list = await ApiClient.I.get('/api/achievements') as List;
    unlocked
      ..clear()
      ..addAll(list.where((a) => a['unlocked'] == true).map((a) => _codeToBadge[a['code']] ?? '').where((x) => x.isNotEmpty));
  }

  int _i(String k) => (dash?[k] as num?)?.toInt() ?? 0;
  int get totalSeconds => _i('totalSeconds');
  int get weekSeconds => _i('weekSeconds');
  int get monthSeconds => _i('monthSeconds');
  int get sessionCount => _i('sessionCount');
  int get avgSeconds => _i('averageSeconds');
  int get streak => _i('streak');
  int get xp => _i('xp');
  int get level => dash == null ? 1 : _i('level');
  int get xpInLevel => xp % 500;
  int dailyGoalMin = 120;
  int streakMinMin = 15;
  int secondsOnDay(DateTime d) => _daily[_key(d)] ?? 0;
  Map<String, int> subjectTotals() => _bySubject;
  int get myWeekMinutes => weekSeconds ~/ 60;
  DateTime get weekStart {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - (n.weekday - 1));
  }

  static const allBadges = [
    BadgeDef('first', 'First Step', 'First session', Icons.flag),
    BadgeDef('focus', 'Focus Master', '10 hours studied', Icons.center_focus_strong),
    BadgeDef('night', 'Night Owl', '5 night sessions', Icons.nightlight),
    BadgeDef('consistency', 'Consistency', '7-day streak', Icons.local_fire_department),
    BadgeDef('champion', 'Study Champion', '100 hours studied', Icons.emoji_events),
  ];

  // ---------- timer (local timestamps for the UI + server as source of truth) ----------
  TimerMode mode = TimerMode.stopwatch;
  String subject = 'Math';
  String? taskId;
  int targetMin = 45, workMin = 25, breakMin = 5;
  DateTime? _startedAt, _sessionStart;
  Duration _acc = Duration.zero;
  Timer? _ticker;
  int _lastSeg = 0;
  bool _serverSession = false; // a session exists on the server
  bool _inSync = true;         // all pause/resume calls reached the server
  bool _stopping = false;
  Future<void>? _startFuture;

  bool get running => _startedAt != null;
  bool get active => running || _acc > Duration.zero;
  Duration get elapsed => running ? _acc + DateTime.now().difference(_startedAt!) : _acc;

  int get _cycle => (workMin + breakMin) * 60;
  int _segOf(int s) => (s ~/ _cycle) * 2 + ((s % _cycle) < workMin * 60 ? 0 : 1);
  bool get onBreak => mode == TimerMode.pomodoro && _segOf(elapsed.inSeconds).isOdd;

  int studySeconds(Duration e) {
    final s = e.inSeconds;
    if (mode != TimerMode.pomodoro) return s;
    return (s ~/ _cycle) * workMin * 60 + min(s % _cycle, workMin * 60);
  }

  Duration get displayTime {
    final s = elapsed.inSeconds;
    switch (mode) {
      case TimerMode.stopwatch:
        return elapsed;
      case TimerMode.focus:
        return Duration(seconds: max(0, targetMin * 60 - s));
      case TimerMode.pomodoro:
        final rem = s % _cycle;
        return Duration(seconds: rem < workMin * 60 ? workMin * 60 - rem : _cycle - rem);
    }
  }

  double get progress {
    final s = elapsed.inSeconds;
    switch (mode) {
      case TimerMode.stopwatch:
        return (s % 3600) / 3600;
      case TimerMode.focus:
        return (s / (targetMin * 60)).clamp(0.0, 1.0);
      case TimerMode.pomodoro:
        final rem = s % _cycle;
        return rem < workMin * 60 ? rem / (workMin * 60) : (rem - workMin * 60) / (breakMin * 60);
    }
  }

  void _startTicker() => _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());

  void start() {
    if (running || _stopping) return;
    final first = _sessionStart == null;
    _sessionStart ??= DateTime.now();
    _startedAt = DateTime.now();
    _startTicker();
    notifyListeners();
    if (first) {
      _inSync = true;
      _startFuture = _serverStart();
    } else {
      _afterStart('/api/sessions/resume');
    }
  }

  Future<void> _serverStart() async {
    try {
      await ApiClient.I.post('/api/sessions/start', {
        'mode': mode.name,
        'subjectId': _subjectIds[subject],
        'taskId': int.tryParse(taskId ?? ''),
        'targetMinutes': mode == TimerMode.focus ? targetMin : null,
        'workMinutes': workMin,
        'breakMinutes': breakMin,
      });
      _serverSession = true;
    } on ApiException catch (e) {
      _serverSession = false;
      if (e.status == 409) _say('Another session is active on the server - this one will sync later');
      if (e.status == 401) await logout();
    }
  }

  void _afterStart(String path) {
    (_startFuture ?? Future.value()).then((_) async {
      if (!_serverSession) return;
      try {
        await ApiClient.I.post(path);
      } on ApiException {
        _inSync = false; // server clock is now different from ours: we will use offline sync
      }
    });
  }

  void pause() {
    if (!running) return;
    _acc = elapsed;
    _startedAt = null;
    _ticker?.cancel();
    notifyListeners();
    _afterStart('/api/sessions/pause');
  }

  void _tick() {
    if (mode == TimerMode.focus && elapsed.inSeconds >= targetMin * 60) {
      _say('Target reached! Great focus.');
      unawaited(stop());
      return;
    }
    if (mode == TimerMode.pomodoro) {
      final seg = _segOf(elapsed.inSeconds);
      if (seg != _lastSeg) {
        _lastSeg = seg;
        _say(seg.isOdd ? 'Break time! Rest $breakMin min.' : 'Back to work!');
      }
    }
    notifyListeners();
  }

  Future<void> stop() async {
    if (!active || _stopping) return;
    _stopping = true;
    try {
      await _startFuture;
      final useServer = _serverSession && _inSync;
      final e = elapsed;
      var secs = studySeconds(e);
      if (mode == TimerMode.focus) secs = min(secs, targetMin * 60);
      final start = _sessionStart ?? DateTime.now().subtract(e);
      final end = DateTime.now();
      final m = mode;

      _ticker?.cancel();
      _startedAt = null;
      _acc = Duration.zero;
      _sessionStart = null;
      _lastSeg = 0;
      notifyListeners();

      if (useServer) {
        try {
          final r = await ApiClient.I.post('/api/sessions/stop') as Map<String, dynamic>;
          final s = r['session'] as Map<String, dynamic>;
          if (s['status'] == 'rejected') {
            _say('Session not counted: ${s['rejectReason']}');
          } else {
            final ach = r['newAchievements'] as List;
            _say(ach.isEmpty ? 'Session saved: ${fmtHM(s['studySeconds'] as int)}' : 'Badge unlocked: ${ach.first['name']}');
          }
          await _loadDashboard();
          await _loadAchievements();
          await syncPending();
        } on ApiException catch (ex) {
          if (ex.status == 0 && secs >= minSessionSeconds) {
            _queue(m, start, end, secs);
          } else {
            _say(ex.message);
          }
        }
      } else {
        if (_serverSession) {
          try {
            await ApiClient.I.post('/api/sessions/discard');
          } on ApiException {/* sync will refuse the overlap if it is still open */}
        }
        if (secs >= minSessionSeconds) {
          _queue(m, start, end, secs);
        } else {
          _say('Session too short - not counted');
        }
      }
    } finally {
      _stopping = false;
      _serverSession = false;
      _inSync = true;
      _startFuture = null;
      notifyListeners();
    }
  }

  Future<void> _recoverActive() async {
    if (active) return;
    final r = await ApiClient.I.get('/api/sessions/active');
    if (r == null) return;
    final m = r as Map<String, dynamic>;
    mode = TimerMode.values.firstWhere((x) => x.name == m['mode'], orElse: () => TimerMode.stopwatch);
    workMin = m['workMinutes'] as int;
    breakMin = m['breakMinutes'] as int;
    targetMin = (m['targetMinutes'] as int?) ?? targetMin;
    final sid = m['subjectId'] as int?;
    if (sid != null) {
      final entry = _subjectIds.entries.where((x) => x.value == sid);
      if (entry.isNotEmpty) subject = entry.first.key;
    }
    _sessionStart = DateTime.parse(m['startedAt'] as String).toLocal();
    _acc = Duration(seconds: m['elapsedSeconds'] as int);
    _serverSession = true;
    _inSync = true;
    _lastSeg = _segOf(_acc.inSeconds);
    if (m['status'] == 'running') {
      _startedAt = DateTime.now();
      _startTicker();
    }
    _say('Active session recovered');
  }

  // ---------- offline queue ----------
  final List<Map<String, dynamic>> pending = [];
  int get pendingCount => pending.length;
  Timer? _retryTimer;
  bool _syncing = false;

  void _loadPending(SharedPreferences p) {
    pending.clear();
    final raw = p.getString('pending_$userId');
    if (raw != null) {
      pending.addAll((jsonDecode(raw) as List).map((e) => Map<String, dynamic>.from(e as Map)));
    }
    if (pending.isNotEmpty) _startRetry();
  }

  Future<void> _savePending() async => (await _p).setString('pending_$userId', jsonEncode(pending));

  void _startRetry() => _retryTimer ??= Timer.periodic(const Duration(seconds: 30), (_) => syncPending());

  void _queue(TimerMode m, DateTime start, DateTime end, int secs) {
    pending.add({
      'clientRef': '$userId-${start.microsecondsSinceEpoch}',
      'mode': m.name,
      'startedAt': start.toUtc().toIso8601String(),
      'endedAt': end.toUtc().toIso8601String(),
      'studySeconds': secs,
      'subjectId': _subjectIds[subject],
      'taskId': int.tryParse(taskId ?? ''),
    });
    _savePending();
    _startRetry();
    _say('Saved on the phone - will sync when the server is reachable');
  }

  Future<void> syncPending() async {
    if (pending.isEmpty || _syncing) return;
    _syncing = true;
    try {
      final res = await ApiClient.I.post('/api/sessions/sync', pending) as List;
      final done = res.map((e) => e['clientRef']).toSet();
      final ok = res.where((e) => e['accepted'] == true).length;
      pending.removeWhere((p) => done.contains(p['clientRef']));
      await _savePending();
      if (ok > 0) {
        _say('$ok offline session(s) synced');
        await _loadDashboard();
        await _loadAchievements();
      }
      if (pending.isEmpty) {
        _retryTimer?.cancel();
        _retryTimer = null;
      }
      notifyListeners();
    } on ApiException catch (e) {
      if (e.status == 401) await logout();
    } finally {
      _syncing = false;
    }
  }

  // ---------- settings (saved on the server) ----------
  Future<void> _putProfile(Map<String, dynamic> body) async {
    try {
      await ApiClient.I.put('/api/users/profile', body);
    } on ApiException {/* will be retried the next time the user changes it */}
  }

  void setDailyGoal(int m) {
    dailyGoalMin = m;
    notifyListeners();
    _putProfile({'dailyGoalMinutes': m});
  }

  void setStreakMin(int m) {
    streakMinMin = m;
    notifyListeners();
    _putProfile({'streakMinMinutes': m});
  }

  void setTimerOptions({TimerMode? m, int? target, int? work, int? brk}) {
    if (active) return;
    mode = m ?? mode;
    targetMin = target ?? targetMin;
    workMin = work ?? workMin;
    breakMin = brk ?? breakMin;
    notifyListeners();
  }

  void setSubject(String s) {
    if (active) return;
    subject = s;
    notifyListeners();
  }

  void setTask(String? id) {
    if (active) return;
    taskId = id;
    if (id != null) subject = tasks.firstWhere((t) => t.id == id).subject;
    notifyListeners();
  }

  // ---------- challenges (server) ----------
  List<Challenge> challenges = [];

  Future<void> loadChallenges() async {
    try {
      final list = await ApiClient.I.get('/api/challenges') as List;
      challenges = list.map((e) => Challenge.fromJson(e as Map<String, dynamic>)).toList();
      notifyListeners();
    } on ApiException catch (e) {
      if (e.status == 401) await logout();
    }
  }

  /// Returns an error message, or null on success.
  Future<String?> createChallenge(String title, ChallengeType type, int goal, DateTime start, DateTime end) async {
    try {
      final r = await ApiClient.I.post('/api/challenges', {
        'title': title,
        'type': type.apiName,
        'startDate': DateTime.utc(start.year, start.month, start.day).toIso8601String(),
        'endDate': DateTime.utc(end.year, end.month, end.day).toIso8601String(),
        'goalMinutes': goal,
        'isPublic': true,
      }) as Map<String, dynamic>;
      await loadChallenges();
      _say('Challenge created! Share the code: ${r['code']}');
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> joinChallenge(Challenge c) async {
    try {
      await ApiClient.I.post('/api/challenges/${c.id}/join');
      await loadChallenges();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> joinByCode(String code) async {
    try {
      await ApiClient.I.post('/api/challenges/join-by-code', {'code': code.trim()});
      await loadChallenges();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Ranking computed by the server from validated sessions (RG04). Throws ApiException.
  Future<List<RankingEntry>> fetchRanking(String challengeId) async {
    final list = await ApiClient.I.get('/api/challenges/$challengeId/ranking') as List;
    return list.map((e) => RankingEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Quick estimate for the list (from the daily totals of the last 90 days).
  int myScore(Challenge c) {
    final from = DateTime(c.start.year, c.start.month, c.start.day);
    final to = DateTime(c.end.year, c.end.month, c.end.day);
    var total = 0, days = 0;
    for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) {
      final s = secondsOnDay(d);
      total += s;
      if (s >= c.goalMinutes * 60) days++;
    }
    return c.type == ChallengeType.streak ? days : total ~/ 60;
  }

  // ======= STILL DEMO DATA (friends + planner: connected in the next step) =======
  final List<StudyTask> tasks = [];
  final Map<String, int> friends = {};

  void addTask(StudyTask t) { tasks.add(t); notifyListeners(); }
  void toggleTask(StudyTask t) { t.done = !t.done; notifyListeners(); }
  void deleteTask(StudyTask t) { tasks.remove(t); notifyListeners(); }
  void addFriend(String n) { if (n.trim().isEmpty) return; friends[n.trim()] = 0; notifyListeners(); }
  void removeFriend(String n) { friends.remove(n); notifyListeners(); }

  void _seedDemo() {
    final d0 = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    friends.addAll({'Maram': 540, 'Aziz': 420, 'Sarra': 310});
    tasks.addAll([
      StudyTask(id: 't1', title: 'Math exercises', subject: 'Math', due: d0.subtract(const Duration(days: 1)), priority: 2),
      StudyTask(id: 't2', title: 'Finish Flutter timer screen', subject: 'Programming', due: d0.add(const Duration(days: 1)), estMinutes: 90),
    ]);
  }
}
