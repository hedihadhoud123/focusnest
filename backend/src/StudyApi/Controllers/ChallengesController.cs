using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApi.Data;
using StudyApi.Dtos;
using StudyApi.Models;
using StudyApi.Services;

namespace StudyApi.Controllers;

[Route("api/challenges")]
public class ChallengesController(AppDbContext db) : ApiBase
{
    static string Unit(Challenge c) => c.Type == ChallengeType.StreakChallenge ? "days" : "min";

    ChallengeDto ToDto(Challenge c, int uid) => new(c.Id, c.Title, c.Type, c.StartDate, c.EndDate, c.JoinDeadline,
        c.GoalMinutes, c.Code, c.IsPublic, c.Participants.Count, c.Participants.Any(p => p.UserId == uid), c.Creator.Nickname);

    [HttpPost]
    public async Task<ActionResult<ChallengeDto>> Create(CreateChallengeDto dto)
    {
        var uid = UserId;
        if (string.IsNullOrWhiteSpace(dto.Title) || dto.GoalMinutes <= 0)
            return BadRequest(new { error = "Title and positive goal required" });
        var start = StudyRules.AsUtc(dto.StartDate).Date;
        var end = StudyRules.AsUtc(dto.EndDate).Date;
        start = DateTime.SpecifyKind(start, DateTimeKind.Utc);
        end = DateTime.SpecifyKind(end, DateTimeKind.Utc);
        if (end < start) return BadRequest(new { error = "End date must be after start date" });

        string code;
        do { code = Mappers.NewCode(); } while (await db.Challenges.AnyAsync(c => c.Code == code));

        var deadline = dto.JoinDeadline != null ? StudyRules.AsUtc(dto.JoinDeadline.Value) : end.AddDays(1);
        var c = new Challenge
        {
            CreatorId = uid, Title = dto.Title.Trim(), Type = dto.Type, StartDate = start, EndDate = end,
            JoinDeadline = deadline, GoalMinutes = dto.GoalMinutes, Code = code, IsPublic = dto.IsPublic
        };
        c.Participants.Add(new ChallengeParticipant { UserId = uid });
        db.Challenges.Add(c);
        await db.SaveChangesAsync();
        await db.Entry(c).Reference(x => x.Creator).LoadAsync();
        return ToDto(c, uid);
    }

    [HttpGet]
    public async Task<ActionResult<List<ChallengeDto>>> List(bool mine = false)
    {
        var uid = UserId;
        var q = db.Challenges.Include(c => c.Participants).Include(c => c.Creator).AsQueryable();
        q = mine ? q.Where(c => c.Participants.Any(p => p.UserId == uid))
                 : q.Where(c => c.IsPublic || c.Participants.Any(p => p.UserId == uid));
        var list = await q.OrderByDescending(c => c.StartDate).Take(100).ToListAsync();
        return list.Select(c => ToDto(c, uid)).ToList();
    }

    async Task<ActionResult> JoinAsync(Challenge? c, int uid)
    {
        if (c == null) return NotFound(new { error = "Challenge not found" });
        if (c.Participants.Any(p => p.UserId == uid)) return Conflict(new { error = "Already joined" });
        if (DateTime.UtcNow > c.JoinDeadline) // RG06
            return BadRequest(new { error = "Registration deadline passed (RG06)" });
        db.Participants.Add(new ChallengeParticipant { ChallengeId = c.Id, UserId = uid });
        db.Notifications.Add(new Notification { UserId = c.CreatorId, Type = "challenge", Message = $"A new participant joined \"{c.Title}\"" });
        await db.SaveChangesAsync();
        return Ok(new { joined = true, challengeId = c.Id });
    }

    [HttpPost("{id:int}/join")]
    public async Task<ActionResult> Join(int id) =>
        await JoinAsync(await db.Challenges.Include(c => c.Participants).FirstOrDefaultAsync(c => c.Id == id), UserId);

    [HttpPost("join-by-code")]
    public async Task<ActionResult> JoinByCode(JoinByCodeDto dto)
    {
        var code = dto.Code.Trim().ToUpperInvariant();
        return await JoinAsync(await db.Challenges.Include(c => c.Participants).FirstOrDefaultAsync(c => c.Code == code), UserId);
    }

    /// <summary>RG04: ranking computed from validated sessions inside the challenge period.</summary>
    [HttpGet("{id:int}/ranking")]
    public async Task<ActionResult<List<RankingEntryDto>>> Ranking(int id)
    {
        var uid = UserId;
        var c = await db.Challenges.FirstOrDefaultAsync(x => x.Id == id);
        if (c == null) return NotFound();
        if (!c.IsPublic && !await db.Participants.AnyAsync(p => p.ChallengeId == id && p.UserId == uid))
            return Forbid();

        var ids = await db.Participants.Where(p => p.ChallengeId == id).Select(p => p.UserId).ToListAsync();
        var from = c.StartDate;
        var to = c.EndDate.AddDays(1);
        var users = await db.Users.Include(u => u.Profile).Where(u => ids.Contains(u.Id)).ToListAsync();
        var sessions = await db.Sessions
            .Where(s => ids.Contains(s.UserId) && s.Status == SessionStatus.Completed && s.StartedAt >= from && s.StartedAt < to)
            .OrderBy(s => s.StartedAt)
            .Select(s => new { s.UserId, s.StartedAt, s.EndedAt, s.StudySeconds }).ToListAsync();

        var rows = new List<(User U, int Score, DateTime? Finished)>();
        foreach (var u in users)
        {
            var mine = sessions.Where(s => s.UserId == u.Id).ToList();
            int score;
            DateTime? finished = null;
            if (c.Type == ChallengeType.StreakChallenge)
            {
                var tz = StudyRules.Tz(u.Profile?.TimeZoneId);
                score = mine.GroupBy(s => DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(s.StartedAt, tz)))
                    .Count(g => g.Sum(x => x.StudySeconds) >= c.GoalMinutes * 60);
            }
            else
            {
                score = mine.Sum(x => x.StudySeconds) / 60;
                if (c.Type == ChallengeType.SpeedRace)
                {
                    var cumulative = 0;
                    foreach (var s in mine)
                    {
                        cumulative += s.StudySeconds;
                        if (cumulative >= c.GoalMinutes * 60) { finished = s.EndedAt ?? s.StartedAt; break; }
                    }
                }
            }
            rows.Add((u, score, finished));
        }

        var ordered = c.Type == ChallengeType.SpeedRace
            ? rows.OrderBy(r => r.Finished == null ? 1 : 0).ThenBy(r => r.Finished).ThenByDescending(r => r.Score).ToList()
            : rows.OrderByDescending(r => r.Score).ToList();
        return ordered.Select((r, i) => new RankingEntryDto(i + 1, r.U.Id, r.U.Nickname,
            r.U.Profile?.AvatarUrl, r.Score, Unit(c), r.Finished)).ToList();
    }
}

[Route("api/leaderboard")]
public class LeaderboardController(AppDbContext db) : ApiBase
{
    /// <summary>period = weekly | monthly | all ; scope = friends | global (RG04 + RG07 privacy)</summary>
    [HttpGet("{period}")]
    public async Task<ActionResult<List<LeaderboardEntryDto>>> Get(string period, string scope = "friends")
    {
        if (period is not ("weekly" or "monthly" or "all")) return BadRequest(new { error = "period: weekly|monthly|all" });
        var uid = UserId;
        var me = await db.Users.Include(u => u.Profile).AsNoTracking().FirstAsync(u => u.Id == uid);
        var tz = StudyRules.Tz(me.Profile!.TimeZoneId);
        var nowLocal = TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, tz);

        DateTime? fromUtc = null;
        if (period != "all")
        {
            var localStart = period == "weekly"
                ? nowLocal.Date.AddDays(-(((int)nowLocal.DayOfWeek + 6) % 7))
                : new DateTime(nowLocal.Year, nowLocal.Month, 1);
            fromUtc = TimeZoneInfo.ConvertTimeToUtc(DateTime.SpecifyKind(localStart, DateTimeKind.Unspecified), tz);
        }

        List<int> ids;
        if (scope == "global")
            ids = await db.Users.Where(u => u.Profile!.StatsVisibility == Visibility.Public).Select(u => u.Id).ToListAsync();
        else
        {
            var friendIds = await db.Friends
                .Where(f => f.Status == FriendStatus.Accepted && (f.RequesterId == uid || f.AddresseeId == uid))
                .Select(f => f.RequesterId == uid ? f.AddresseeId : f.RequesterId).ToListAsync();
            ids = await db.Users.Where(u => friendIds.Contains(u.Id) && u.Profile!.StatsVisibility != Visibility.Private)
                .Select(u => u.Id).ToListAsync();
        }
        if (!ids.Contains(uid)) ids.Add(uid);

        var q = db.Sessions.Where(s => ids.Contains(s.UserId) && s.Status == SessionStatus.Completed);
        if (fromUtc != null) q = q.Where(s => s.StartedAt >= fromUtc.Value);
        var sums = await q.GroupBy(s => s.UserId).Select(g => new { UserId = g.Key, Sec = g.Sum(x => x.StudySeconds) }).ToListAsync();
        var users = await db.Users.Where(u => ids.Contains(u.Id))
            .Select(u => new { u.Id, u.Nickname, Avatar = u.Profile!.AvatarUrl }).ToListAsync();

        return users.Select(u => new { u, Sec = sums.FirstOrDefault(s => s.UserId == u.Id)?.Sec ?? 0 })
            .OrderByDescending(x => x.Sec).Take(50)
            .Select((x, i) => new LeaderboardEntryDto(i + 1, x.u.Id, x.u.Nickname, x.u.Avatar, x.Sec, x.u.Id == uid)).ToList();
    }
}
