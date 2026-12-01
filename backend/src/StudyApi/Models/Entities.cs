namespace StudyApi.Models;

public enum Visibility { Private = 0, Friends = 1, Public = 2 }
public enum TimerMode { Focus, Pomodoro, Stopwatch }
public enum SessionStatus { Running, Paused, Completed, Rejected }
public enum ChallengeType { TimeGoal, SpeedRace, RankingBattle, StreakChallenge }
public enum FriendStatus { Pending, Accepted, Declined }
public enum AchievementType { TotalHours, SessionCount, NightSessions, StreakDays }

// Table: Users
public class User
{
    public int Id { get; set; }
    public string FirstName { get; set; } = "";
    public string LastName { get; set; } = "";
    public string Nickname { get; set; } = "";
    public string Email { get; set; } = "";
    public string PasswordHash { get; set; } = "";
    public int Xp { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public UserProfile? Profile { get; set; }
}

// Table: UserProfiles (preferences + privacy, RG07)
public class UserProfile
{
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public string? Country { get; set; }
    public string? AvatarUrl { get; set; }
    public string TimeZoneId { get; set; } = "Africa/Tunis";
    public string Language { get; set; } = "fr";
    public int DailyGoalMinutes { get; set; } = 120;
    public int StreakMinMinutes { get; set; } = 15;
    public Visibility ProfileVisibility { get; set; } = Visibility.Friends;
    public Visibility StatsVisibility { get; set; } = Visibility.Friends;
    public Visibility ActivityVisibility { get; set; } = Visibility.Friends;
}

// Table: Friends
public class Friend
{
    public int Id { get; set; }
    public int RequesterId { get; set; }
    public User Requester { get; set; } = null!;
    public int AddresseeId { get; set; }
    public User Addressee { get; set; } = null!;
    public FriendStatus Status { get; set; } = FriendStatus.Pending;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

// Table: Subjects
public class Subject
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public string Name { get; set; } = "";
}

// Table: StudySessions (server = source of truth, RG02)
public class StudySession
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public int? SubjectId { get; set; }
    public Subject? Subject { get; set; }
    public int? TaskId { get; set; }
    public TaskItem? Task { get; set; }
    public TimerMode Mode { get; set; }
    public SessionStatus Status { get; set; }
    public DateTime StartedAt { get; set; }
    public DateTime? LastResumedAt { get; set; }
    public DateTime? EndedAt { get; set; }
    public int AccumulatedSeconds { get; set; } // wall-clock time already counted
    public int StudySeconds { get; set; }       // validated study time (breaks excluded)
    public int? TargetMinutes { get; set; }
    public int WorkMinutes { get; set; } = 25;
    public int BreakMinutes { get; set; } = 5;
    public string? RejectReason { get; set; }
    public string? ClientRef { get; set; }      // idempotency key for offline sync (anti double count)
}

// Table: Tasks
public class TaskItem
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public int? SubjectId { get; set; }
    public Subject? Subject { get; set; }
    public string Title { get; set; } = "";
    public DateTime? DueAt { get; set; }
    public int EstimatedMinutes { get; set; } = 30;
    public int Priority { get; set; } = 1; // 0 low, 1 medium, 2 high
    public bool IsDone { get; set; }
}

// Table: Challenges
public class Challenge
{
    public int Id { get; set; }
    public int CreatorId { get; set; }
    public User Creator { get; set; } = null!;
    public string Title { get; set; } = "";
    public ChallengeType Type { get; set; }
    public DateTime StartDate { get; set; }
    public DateTime EndDate { get; set; }
    public DateTime JoinDeadline { get; set; } // RG06
    public int GoalMinutes { get; set; }       // StreakChallenge: minimum minutes per day
    public string Code { get; set; } = "";
    public bool IsPublic { get; set; }
    public List<ChallengeParticipant> Participants { get; set; } = new();
}

// Table: ChallengeParticipants
public class ChallengeParticipant
{
    public int Id { get; set; }
    public int ChallengeId { get; set; }
    public Challenge Challenge { get; set; } = null!;
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public DateTime JoinedAt { get; set; } = DateTime.UtcNow;
}

// Table: Achievements (conditions configurable from the DB)
public class Achievement
{
    public int Id { get; set; }
    public string Code { get; set; } = "";
    public string Name { get; set; } = "";
    public string Description { get; set; } = "";
    public AchievementType Type { get; set; }
    public int Threshold { get; set; }
    public int XpReward { get; set; }
}

// Table: UserAchievements
public class UserAchievement
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public int AchievementId { get; set; }
    public Achievement Achievement { get; set; } = null!;
    public DateTime UnlockedAt { get; set; } = DateTime.UtcNow;
}

// Table: StudyRooms
public class StudyRoom
{
    public int Id { get; set; }
    public int OwnerId { get; set; }
    public User Owner { get; set; } = null!;
    public string Name { get; set; } = "";
    public bool IsPublic { get; set; }
    public string Code { get; set; } = "";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public List<RoomParticipant> Participants { get; set; } = new();
}

// Table: RoomParticipants
public class RoomParticipant
{
    public int Id { get; set; }
    public int RoomId { get; set; }
    public StudyRoom Room { get; set; } = null!;
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public DateTime JoinedAt { get; set; } = DateTime.UtcNow;
}

// Table: RoomMessages
public class RoomMessage
{
    public int Id { get; set; }
    public int RoomId { get; set; }
    public StudyRoom Room { get; set; } = null!;
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public string Text { get; set; } = "";
    public DateTime SentAt { get; set; } = DateTime.UtcNow;
}

// Table: Notifications
public class Notification
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public string Type { get; set; } = "";
    public string Message { get; set; } = "";
    public bool IsRead { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

// Table: DailyStreaks (one row per user per local day, RG05)
public class DailyStreak
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public User User { get; set; } = null!;
    public DateOnly Date { get; set; }
    public int Seconds { get; set; }
    public bool Qualified { get; set; }
}
