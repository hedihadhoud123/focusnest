using Microsoft.EntityFrameworkCore;
using StudyApi.Models;

namespace StudyApi.Data;

public class AppDbContext(DbContextOptions<AppDbContext> options) : DbContext(options)
{
    public DbSet<User> Users => Set<User>();
    public DbSet<UserProfile> Profiles => Set<UserProfile>();
    public DbSet<Friend> Friends => Set<Friend>();
    public DbSet<Subject> Subjects => Set<Subject>();
    public DbSet<StudySession> Sessions => Set<StudySession>();
    public DbSet<TaskItem> Tasks => Set<TaskItem>();
    public DbSet<Challenge> Challenges => Set<Challenge>();
    public DbSet<ChallengeParticipant> Participants => Set<ChallengeParticipant>();
    public DbSet<Achievement> Achievements => Set<Achievement>();
    public DbSet<UserAchievement> UserAchievements => Set<UserAchievement>();
    public DbSet<StudyRoom> Rooms => Set<StudyRoom>();
    public DbSet<RoomParticipant> RoomParticipants => Set<RoomParticipant>();
    public DbSet<RoomMessage> RoomMessages => Set<RoomMessage>();
    public DbSet<Notification> Notifications => Set<Notification>();
    public DbSet<DailyStreak> DailyStreaks => Set<DailyStreak>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<User>().HasIndex(u => u.Email).IsUnique();
        b.Entity<User>().HasIndex(u => u.Nickname).IsUnique();

        b.Entity<UserProfile>().HasKey(p => p.UserId);
        b.Entity<User>().HasOne(u => u.Profile).WithOne(p => p.User)
            .HasForeignKey<UserProfile>(p => p.UserId);

        b.Entity<Friend>().HasOne(f => f.Requester).WithMany().HasForeignKey(f => f.RequesterId);
        b.Entity<Friend>().HasOne(f => f.Addressee).WithMany().HasForeignKey(f => f.AddresseeId);
        b.Entity<Friend>().HasIndex(f => new { f.RequesterId, f.AddresseeId }).IsUnique();

        b.Entity<Subject>().HasIndex(s => new { s.UserId, s.Name }).IsUnique();

        b.Entity<StudySession>().HasIndex(s => new { s.UserId, s.StartedAt });
        b.Entity<StudySession>().HasIndex(s => new { s.UserId, s.ClientRef }).IsUnique();
        b.Entity<StudySession>().HasOne(s => s.Subject).WithMany()
            .HasForeignKey(s => s.SubjectId).OnDelete(DeleteBehavior.SetNull);
        b.Entity<StudySession>().HasOne(s => s.Task).WithMany()
            .HasForeignKey(s => s.TaskId).OnDelete(DeleteBehavior.SetNull);
        b.Entity<TaskItem>().HasOne(t => t.Subject).WithMany()
            .HasForeignKey(t => t.SubjectId).OnDelete(DeleteBehavior.SetNull);

        b.Entity<Challenge>().HasIndex(c => c.Code).IsUnique();
        b.Entity<ChallengeParticipant>().HasIndex(p => new { p.ChallengeId, p.UserId }).IsUnique();
        b.Entity<StudyRoom>().HasIndex(r => r.Code).IsUnique();
        b.Entity<RoomParticipant>().HasIndex(p => new { p.RoomId, p.UserId }).IsUnique();
        b.Entity<DailyStreak>().HasIndex(d => new { d.UserId, d.Date }).IsUnique();
        b.Entity<Achievement>().HasIndex(a => a.Code).IsUnique();
        b.Entity<UserAchievement>().HasIndex(a => new { a.UserId, a.AchievementId }).IsUnique();

        // Default achievements (editable in the DB, no redeploy needed)
        b.Entity<Achievement>().HasData(
            new Achievement { Id = 1, Code = "FIRST_STEP", Name = "First Step", Description = "Complete your first session", Type = AchievementType.SessionCount, Threshold = 1, XpReward = 50 },
            new Achievement { Id = 2, Code = "FOCUS_MASTER", Name = "Focus Master", Description = "Study 10 hours in total", Type = AchievementType.TotalHours, Threshold = 10, XpReward = 200 },
            new Achievement { Id = 3, Code = "NIGHT_OWL", Name = "Night Owl", Description = "Complete 5 night sessions", Type = AchievementType.NightSessions, Threshold = 5, XpReward = 150 },
            new Achievement { Id = 4, Code = "CONSISTENCY", Name = "Consistency", Description = "Keep a 7-day streak", Type = AchievementType.StreakDays, Threshold = 7, XpReward = 300 },
            new Achievement { Id = 5, Code = "STUDY_CHAMPION", Name = "Study Champion", Description = "Study 100 hours in total", Type = AchievementType.TotalHours, Threshold = 100, XpReward = 1000 });
    }
}
