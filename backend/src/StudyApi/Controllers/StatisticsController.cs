using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApi.Data;
using StudyApi.Dtos;
using StudyApi.Models;
using StudyApi.Services;

namespace StudyApi.Controllers;

[Route("api/statistics")]
public class StatisticsController(AppDbContext db) : ApiBase
{
    [HttpGet("dashboard")]
    public async Task<ActionResult<DashboardDto>> Dashboard()
    {
        var uid = UserId;
        var user = await db.Users.Include(u => u.Profile).AsNoTracking().FirstAsync(u => u.Id == uid);
        var p = user.Profile!;
        var tz = StudyRules.Tz(p.TimeZoneId);

        var rows = await db.Sessions.AsNoTracking()
            .Where(s => s.UserId == uid && s.Status == SessionStatus.Completed)
            .Select(s => new { s.StartedAt, s.StudySeconds, s.SubjectId }).ToListAsync();
        var local = rows.Select(r => new
        {
            Day = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(r.StartedAt, tz)),
            r.StudySeconds, r.SubjectId
        }).ToList();

        var today = StudyRules.LocalDay(DateTime.UtcNow, p.TimeZoneId);
        var weekStart = today.AddDays(-(((int)today.DayOfWeek + 6) % 7));
        var monthStart = new DateOnly(today.Year, today.Month, 1);

        var perDay = local.GroupBy(x => x.Day).ToDictionary(g => g.Key, g => g.Sum(x => x.StudySeconds));
        var daily = Enumerable.Range(0, 90).Select(i => today.AddDays(-(89 - i)))
            .Select(d => new DayTotal(d, perDay.GetValueOrDefault(d))).ToList();

        var subjects = await db.Subjects.Where(s => s.UserId == uid).ToDictionaryAsync(s => s.Id, s => s.Name);
        var bySubject = local.GroupBy(x => x.SubjectId)
            .Select(g => new SubjectTotal(g.Key != null && subjects.TryGetValue(g.Key.Value, out var n) ? n : "Other",
                g.Sum(x => x.StudySeconds)))
            .OrderByDescending(x => x.Seconds).ToList();

        var total = local.Sum(x => x.StudySeconds);
        var qualified = await db.DailyStreaks.Where(d => d.UserId == uid && d.Qualified).Select(d => d.Date).ToListAsync();

        return new DashboardDto(
            total,
            perDay.GetValueOrDefault(today),
            local.Where(x => x.Day >= weekStart).Sum(x => x.StudySeconds),
            local.Where(x => x.Day >= monthStart).Sum(x => x.StudySeconds),
            local.Count,
            local.Count == 0 ? 0 : total / local.Count,
            StudyRules.CountStreak(qualified, today),
            user.Xp, StudyRules.Level(user.Xp), p.DailyGoalMinutes, daily, bySubject);
    }
}
