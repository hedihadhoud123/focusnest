import 'package:flutter/material.dart';

enum ChallengeType { timeGoal, speedRace, rankingBattle, streak }

extension ChallengeTypeX on ChallengeType {
  String get label {
    switch (this) {
      case ChallengeType.timeGoal:
        return 'Time Goal';
      case ChallengeType.speedRace:
        return 'Speed Race';
      case ChallengeType.rankingBattle:
        return 'Ranking Battle';
      case ChallengeType.streak:
        return 'Streak Challenge';
    }
  }

  /// Name used by the API (JSON, camelCase)
  String get apiName => this == ChallengeType.streak ? 'streakChallenge' : name;
}

ChallengeType challengeTypeFromApi(String s) => s == 'streakChallenge'
    ? ChallengeType.streak
    : ChallengeType.values
        .firstWhere((t) => t.name == s, orElse: () => ChallengeType.timeGoal);

class Session {
  final String id, subject, mode;
  final String? taskId;
  final DateTime start, end;
  final int seconds;
  Session({
    required this.id,
    required this.subject,
    required this.mode,
    required this.start,
    required this.end,
    required this.seconds,
    this.taskId,
  });
}

class StudyTask {
  final String id;
  String title, subject;
  DateTime due;
  int estMinutes;
  int priority; // 0 low, 1 medium, 2 high
  bool done;
  StudyTask({
    required this.id,
    required this.title,
    required this.subject,
    required this.due,
    this.estMinutes = 30,
    this.priority = 1,
    this.done = false,
  });
}

DateTime _day(String iso) {
  final u = DateTime.parse(iso).toUtc();
  return DateTime(u.year, u.month, u.day); // keep the calendar day, ignore the time zone
}

class Challenge {
  final String id, title, code, creator;
  final ChallengeType type;
  final DateTime start, end, joinDeadline;
  final int goalMinutes; // for streak = minimum minutes per day
  final int participants;
  final bool isPublic;
  bool joined;
  Challenge({
    required this.id,
    required this.title,
    required this.code,
    required this.creator,
    required this.type,
    required this.start,
    required this.end,
    required this.joinDeadline,
    required this.goalMinutes,
    required this.participants,
    required this.isPublic,
    required this.joined,
  });

  factory Challenge.fromJson(Map<String, dynamic> j) => Challenge(
        id: '${j['id']}',
        title: j['title'] as String,
        code: j['code'] as String,
        creator: (j['creator'] ?? '') as String,
        type: challengeTypeFromApi(j['type'] as String),
        start: _day(j['startDate'] as String),
        end: _day(j['endDate'] as String),
        joinDeadline: DateTime.parse(j['joinDeadline'] as String).toLocal(),
        goalMinutes: j['goalMinutes'] as int,
        participants: j['participants'] as int,
        isPublic: j['isPublic'] as bool,
        joined: j['joined'] as bool,
      );

  int get targetValue => type == ChallengeType.streak
      ? end.difference(start).inDays + 1
      : goalMinutes;
  String get unit => type == ChallengeType.streak ? 'days' : 'min';
}

class RankingEntry {
  final int rank, userId, score;
  final String nickname, unit;
  final DateTime? finishedAt;
  RankingEntry(this.rank, this.userId, this.nickname, this.score, this.unit, this.finishedAt);

  factory RankingEntry.fromJson(Map<String, dynamic> j) => RankingEntry(
        j['rank'] as int,
        j['userId'] as int,
        j['nickname'] as String,
        j['score'] as int,
        j['unit'] as String,
        j['finishedAt'] == null ? null : DateTime.parse(j['finishedAt'] as String).toLocal(),
      );
}

class BadgeDef {
  final String id, name, desc;
  final IconData icon;
  const BadgeDef(this.id, this.name, this.desc, this.icon);
}
