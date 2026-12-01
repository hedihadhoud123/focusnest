using System.ComponentModel.DataAnnotations;
using StudyApi.Models;

namespace StudyApi.Dtos;

// ---- Auth / users ----
public class RegisterDto
{
    [Required, StringLength(60)] public string FirstName { get; set; } = "";
    [Required, StringLength(60)] public string LastName { get; set; } = "";
    [Required, StringLength(30, MinimumLength = 3)] public string Nickname { get; set; } = "";
    [Required, EmailAddress] public string Email { get; set; } = "";
    [Required, MinLength(8)] public string Password { get; set; } = "";
    public string? Country { get; set; }
}
public class LoginDto
{
    [Required, EmailAddress] public string Email { get; set; } = "";
    [Required] public string Password { get; set; } = "";
}
public record UserDto(int Id, string FirstName, string LastName, string Nickname, string Email,
    string? Country, string? AvatarUrl, int Xp, int Level);
public record AuthResponse(string Token, UserDto User);
public record ProfileResponse(UserDto User, string TimeZoneId, string Language, int DailyGoalMinutes,
    int StreakMinMinutes, Visibility ProfileVisibility, Visibility StatsVisibility, Visibility ActivityVisibility);
public class UpdateProfileDto
{
    public string? FirstName { get; set; }
    public string? LastName { get; set; }
    public string? Country { get; set; }
    public string? TimeZoneId { get; set; }
    public string? Language { get; set; }
    public int? DailyGoalMinutes { get; set; }
    public int? StreakMinMinutes { get; set; }
    public Visibility? ProfileVisibility { get; set; }
    public Visibility? StatsVisibility { get; set; }
    public Visibility? ActivityVisibility { get; set; }
}
public record DeleteAccountDto(string Password);
public record UserSearchDto(int Id, string Nickname, string? AvatarUrl);

// ---- Sessions ----
public record StartSessionDto(TimerMode Mode, int? SubjectId, int? TaskId, int? TargetMinutes, int? WorkMinutes, int? BreakMinutes);
public record SessionDto(int Id, TimerMode Mode, SessionStatus Status, DateTime StartedAt, DateTime? LastResumedAt,
    int ElapsedSeconds, int StudySeconds, int? TargetMinutes, int WorkMinutes, int BreakMinutes,
    int? SubjectId, int? TaskId, string? RejectReason, DateTime ServerTime);
public record AchievementDto(int Id, string Code, string Name, string Description, int Threshold, int XpReward,
    bool Unlocked, DateTime? UnlockedAt);
public record StopResponse(SessionDto Session, List<AchievementDto> NewAchievements, int Xp, int Level);
public record SyncItemDto(string ClientRef, TimerMode Mode, DateTime StartedAt, DateTime EndedAt, int StudySeconds, int? SubjectId, int? TaskId);
public record SyncResultDto(string ClientRef, bool Accepted, string? Reason);

// ---- Statistics ----
public record DayTotal(DateOnly Date, int Seconds);
public record SubjectTotal(string Subject, int Seconds);
public record DashboardDto(int TotalSeconds, int TodaySeconds, int WeekSeconds, int MonthSeconds, int SessionCount,
    int AverageSeconds, int Streak, int Xp, int Level, int DailyGoalMinutes, List<DayTotal> Daily, List<SubjectTotal> BySubject);
public record LeaderboardEntryDto(int Rank, int UserId, string Nickname, string? AvatarUrl, int Seconds, bool IsMe);

// ---- Challenges ----
public record CreateChallengeDto(string Title, ChallengeType Type, DateTime StartDate, DateTime EndDate,
    int GoalMinutes, DateTime? JoinDeadline, bool IsPublic);
public record ChallengeDto(int Id, string Title, ChallengeType Type, DateTime StartDate, DateTime EndDate,
    DateTime JoinDeadline, int GoalMinutes, string Code, bool IsPublic, int Participants, bool Joined, string Creator);
public record RankingEntryDto(int Rank, int UserId, string Nickname, string? AvatarUrl, int Score, string Unit, DateTime? FinishedAt);
public record JoinByCodeDto(string Code);

// ---- Social ----
public record InviteDto(string Nickname);
public record RespondDto(bool Accept);
public record FriendDto(int FriendRowId, int UserId, string Nickname, string? AvatarUrl, FriendStatus Status, bool IncomingRequest);
public record CreateRoomDto(string Name, bool IsPublic);
public record RoomDto(int Id, string Name, bool IsPublic, string? Code, int Participants, bool Joined);
public record RoomMemberDto(int UserId, string Nickname, string Status, int TodaySeconds);
public record MessageDto(int Id, int UserId, string Nickname, string Text, DateTime SentAt);
public record SendMessageDto(string Text);

// ---- Planner / misc ----
public record TaskDto(int Id, string Title, int? SubjectId, string? Subject, DateTime? DueAt, int EstimatedMinutes,
    int Priority, bool IsDone, bool IsOverdue);
public record SaveTaskDto(string Title, int? SubjectId, DateTime? DueAt, int EstimatedMinutes, int Priority);
public record SubjectDto(int Id, string Name);
public record SaveSubjectDto(string Name);
public record NotificationDto(int Id, string Type, string Message, bool IsRead, DateTime CreatedAt);
