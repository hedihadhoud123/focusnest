using Microsoft.EntityFrameworkCore;
using StudyApi.Data;
using StudyApi.Models;

namespace StudyApi.Services;

/// <summary>After a validated session: XP, daily streak (RG05) and achievements.</summary>
public class GamificationService(AppDbContext db)
{
    public async Task<List<Achievement>> RecordAsync(int userId, StudySession s)
    {
        var user = await db.Users.Include(u => u.Profile).FirstAsync(u => u.Id == userId);
        var profile = user.Profile!;

        var date = StudyRules.LocalDay(s.StartedAt, profile.TimeZoneId);
        var day = await db.DailyStreaks.FirstOrDefaultAsync(d => d.UserId == userId && d.Date == date);
        if (day == null)
        {
            day = new DailyStreak { UserId = userId, Date = date };
            db.DailyStreaks.Add(day);
        }
        day.Seconds += s.StudySeconds;
        day.Qualified = day.Seconds >= profile.StreakMinMinutes * 60;
        user.Xp += StudyRules.XpFor(s.StudySeconds);
        await db.SaveChangesAsync();

        var sessions = await db.Sessions
            .Where(x => x.UserId == userId && x.Status == SessionStatus.Completed)
            .Select(x => new { x.StartedAt, x.StudySeconds }).ToListAsync();
        var totalSeconds = sessions.Sum(x => x.StudySeconds);
        var tz = StudyRules.Tz(profile.TimeZoneId);
        var nights = sessions.Count(x =>
        {
            var h = TimeZoneInfo.ConvertTimeFromUtc(x.StartedAt, tz).Hour;
            return h >= 22 || h < 5;
        });
        var qualified = await db.DailyStreaks.Where(d => d.UserId == userId && d.Qualified)
            .Select(d => d.Date).ToListAsync();
        var streak = StudyRules.CountStreak(qualified, StudyRules.LocalDay(DateTime.UtcNow, profile.TimeZoneId));

        var earned = await db.UserAchievements.Where(u => u.UserId == userId)
            .Select(u => u.AchievementId).ToListAsync();
        var unlocked = new List<Achievement>();
        foreach (var a in await db.Achievements.Where(a => !earned.Contains(a.Id)).ToListAsync())
        {
            double metric = a.Type switch
            {
                AchievementType.TotalHours => totalSeconds / 3600.0,
                AchievementType.SessionCount => sessions.Count,
                AchievementType.NightSessions => nights,
                AchievementType.StreakDays => streak,
                _ => 0
            };
            if (metric < a.Threshold) continue;
            db.UserAchievements.Add(new UserAchievement { UserId = userId, AchievementId = a.Id });
            db.Notifications.Add(new Notification
            {
                UserId = userId, Type = "achievement", Message = $"Badge unlocked: {a.Name}"
            });
            user.Xp += a.XpReward;
            unlocked.Add(a);
        }
        await db.SaveChangesAsync();
        return unlocked;
    }
}
