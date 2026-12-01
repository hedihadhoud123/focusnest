using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using StudyApi.Data;
using StudyApi.Dtos;
using StudyApi.Hubs;
using StudyApi.Models;
using StudyApi.Services;

namespace StudyApi.Controllers;

[Route("api/sessions")]
public class SessionsController(AppDbContext db, GamificationService gami, IHubContext<StudyHub> hub) : ApiBase
{
    static int Elapsed(StudySession s, DateTime now) =>
        s.AccumulatedSeconds + (s.Status == SessionStatus.Running && s.LastResumedAt.HasValue
            ? Math.Max(0, (int)(now - s.LastResumedAt.Value).TotalSeconds) : 0);

    static SessionDto ToDto(StudySession s, DateTime now) => new(s.Id, s.Mode, s.Status, s.StartedAt,
        s.LastResumedAt, Elapsed(s, now), s.StudySeconds, s.TargetMinutes, s.WorkMinutes, s.BreakMinutes,
        s.SubjectId, s.TaskId, s.RejectReason, now);

    Task<StudySession?> ActiveAsync(int uid) => db.Sessions.FirstOrDefaultAsync(s =>
        s.UserId == uid && (s.Status == SessionStatus.Running || s.Status == SessionStatus.Paused));

    async Task PushStatusAsync(int uid, string status)
    {
        var rooms = await db.RoomParticipants.Where(p => p.UserId == uid).Select(p => p.RoomId).ToListAsync();
        foreach (var r in rooms)
            await hub.Clients.Group($"room-{r}").SendAsync("ParticipantStatus", uid, status);
    }

    /// <summary>Lets the app recover a session after it was closed or restarted.</summary>
    [HttpGet("active")]
    public async Task<ActionResult<SessionDto>> Active()
    {
        var s = await ActiveAsync(UserId);
        return s == null ? NoContent() : ToDto(s, DateTime.UtcNow);
    }

    [HttpPost("start")]
    public async Task<ActionResult<SessionDto>> Start(StartSessionDto dto)
    {
        var uid = UserId;
        if (await ActiveAsync(uid) != null)
            return Conflict(new { error = "A session is already active (RG03: no simultaneous sessions)" });
        if (dto.SubjectId != null && !await db.Subjects.AnyAsync(x => x.Id == dto.SubjectId && x.UserId == uid))
            return BadRequest(new { error = "Unknown subject" });
        if (dto.TaskId != null && !await db.Tasks.AnyAsync(x => x.Id == dto.TaskId && x.UserId == uid))
            return BadRequest(new { error = "Unknown task" });

        var now = DateTime.UtcNow;
        var s = new StudySession
        {
            UserId = uid, SubjectId = dto.SubjectId, TaskId = dto.TaskId, Mode = dto.Mode,
            Status = SessionStatus.Running, StartedAt = now, LastResumedAt = now,
            TargetMinutes = dto.Mode == TimerMode.Focus ? Math.Clamp(dto.TargetMinutes ?? 25, 1, 600) : null,
            WorkMinutes = Math.Clamp(dto.WorkMinutes ?? 25, 1, 180),
            BreakMinutes = Math.Clamp(dto.BreakMinutes ?? 5, 1, 60)
        };
        db.Sessions.Add(s);
        await db.SaveChangesAsync();
        await PushStatusAsync(uid, "studying");
        return ToDto(s, now);
    }

    [HttpPost("pause")]
    public async Task<ActionResult<SessionDto>> Pause()
    {
        var uid = UserId;
        var s = await ActiveAsync(uid);
        if (s == null || s.Status != SessionStatus.Running) return Conflict(new { error = "No running session" });
        var now = DateTime.UtcNow;
        s.AccumulatedSeconds = Elapsed(s, now);
        s.LastResumedAt = null;
        s.Status = SessionStatus.Paused;
        await db.SaveChangesAsync();
        await PushStatusAsync(uid, "paused");
        return ToDto(s, now);
    }

    [HttpPost("resume")]
    public async Task<ActionResult<SessionDto>> Resume()
    {
        var uid = UserId;
        var s = await ActiveAsync(uid);
        if (s == null || s.Status != SessionStatus.Paused) return Conflict(new { error = "No paused session" });
        var now = DateTime.UtcNow;
        s.LastResumedAt = now;
        s.Status = SessionStatus.Running;
        await db.SaveChangesAsync();
        await PushStatusAsync(uid, "studying");
        return ToDto(s, now);
    }

    [HttpPost("stop")]
    public async Task<ActionResult<StopResponse>> Stop()
    {
        var uid = UserId;
        var s = await ActiveAsync(uid);
        if (s == null) return Conflict(new { error = "No active session" });

        var now = DateTime.UtcNow;
        var elapsed = Elapsed(s, now);
        s.AccumulatedSeconds = elapsed;
        s.LastResumedAt = null;
        s.EndedAt = now;
        s.StudySeconds = StudyRules.ComputeStudySeconds(s.Mode, elapsed, s.TargetMinutes, s.WorkMinutes, s.BreakMinutes);
        var (ok, reason) = StudyRules.Validate(s.StudySeconds, elapsed); // RG01 + RG03
        s.Status = ok ? SessionStatus.Completed : SessionStatus.Rejected;
        s.RejectReason = reason;
        await db.SaveChangesAsync();

        var unlocked = new List<Achievement>();
        if (ok)
        {
            unlocked = await gami.RecordAsync(uid, s);
            var challengeIds = await db.Participants.Where(p => p.UserId == uid).Select(p => p.ChallengeId).ToListAsync();
            foreach (var cid in challengeIds)
                await hub.Clients.Group($"challenge-{cid}").SendAsync("RankingUpdated", cid);
        }
        await PushStatusAsync(uid, "offline");

        var user = await db.Users.AsNoTracking().FirstAsync(u => u.Id == uid);
        var unlockedIds = unlocked.Select(x => x.Id).ToList();
        var owned = await db.UserAchievements.Where(a => a.UserId == uid && unlockedIds.Contains(a.AchievementId))
            .ToListAsync();
        var newAch = unlocked.Select(a => new AchievementDto(a.Id, a.Code, a.Name, a.Description, a.Threshold,
            a.XpReward, true, owned.FirstOrDefault(o => o.AchievementId == a.Id)?.UnlockedAt)).ToList();
        return new StopResponse(ToDto(s, now), newAch, user.Xp, StudyRules.Level(user.Xp));
    }
        [HttpPost("discard")]
    public async Task<IActionResult> Discard()
    {
        var uid = UserId;
        var s = await ActiveAsync(uid);
        if (s == null) return NoContent();
        s.Status = SessionStatus.Rejected;
        s.RejectReason = "Discarded by client";
        s.EndedAt = DateTime.UtcNow;
        await db.SaveChangesAsync();
        await PushStatusAsync(uid, "offline");
        return NoContent();
    }

    [HttpGet("history")]
    public async Task<ActionResult<List<SessionDto>>> History(DateTime? from, DateTime? to, int page = 1, int pageSize = 30)
    {
        var uid = UserId;
        var q = db.Sessions.Where(s => s.UserId == uid && s.Status == SessionStatus.Completed);
        if (from != null) { var f = StudyRules.AsUtc(from.Value); q = q.Where(s => s.StartedAt >= f); }
        if (to != null) { var t = StudyRules.AsUtc(to.Value); q = q.Where(s => s.StartedAt <= t); }
        pageSize = Math.Clamp(pageSize, 1, 100);
        var now = DateTime.UtcNow;
        var list = await q.OrderByDescending(s => s.StartedAt).Skip((Math.Max(page, 1) - 1) * pageSize).Take(pageSize).ToListAsync();
        return list.Select(s => ToDto(s, now)).ToList();
    }

    /// <summary>
    /// Offline sync: the app keeps finished sessions locally during a Wi-Fi outage, then uploads them here.
    /// The server re-validates everything (timestamps, overlap, duplicates) before counting them.
    /// </summary>
    [HttpPost("sync")]
    public async Task<ActionResult<List<SyncResultDto>>> Sync(List<SyncItemDto> items)
    {
        var uid = UserId;
        var now = DateTime.UtcNow;
        var results = new List<SyncResultDto>();
        foreach (var it in items.Take(200))
        {
            if (string.IsNullOrWhiteSpace(it.ClientRef)) { results.Add(new(it.ClientRef ?? "", false, "Missing ClientRef")); continue; }
            var start = StudyRules.AsUtc(it.StartedAt);
            var end = StudyRules.AsUtc(it.EndedAt);
            var wall = (int)(end - start).TotalSeconds;

            if (await db.Sessions.AnyAsync(s => s.UserId == uid && s.ClientRef == it.ClientRef))
            { results.Add(new(it.ClientRef, false, "Duplicate (already counted)")); continue; }
            if (end <= start || end > now.AddMinutes(2))
            { results.Add(new(it.ClientRef, false, "Inconsistent timestamps")); continue; }
            var (ok, reason) = StudyRules.Validate(it.StudySeconds, wall);
            if (!ok) { results.Add(new(it.ClientRef, false, reason)); continue; }
            var overlap = await db.Sessions.AnyAsync(s => s.UserId == uid && s.Status != SessionStatus.Rejected &&
                s.StartedAt < end && (s.EndedAt ?? now) > start);
            if (overlap) { results.Add(new(it.ClientRef, false, "Overlaps another session")); continue; }

            var session = new StudySession
            {
                UserId = uid, Mode = it.Mode, Status = SessionStatus.Completed, StartedAt = start, EndedAt = end,
                AccumulatedSeconds = wall, StudySeconds = it.StudySeconds, ClientRef = it.ClientRef,
                SubjectId = it.SubjectId != null && await db.Subjects.AnyAsync(x => x.Id == it.SubjectId && x.UserId == uid) ? it.SubjectId : null,
                TaskId = it.TaskId != null && await db.Tasks.AnyAsync(x => x.Id == it.TaskId && x.UserId == uid) ? it.TaskId : null
            };
            db.Sessions.Add(session);
            await db.SaveChangesAsync();
            await gami.RecordAsync(uid, session);
            results.Add(new(it.ClientRef, true, null));
        }
        return results;
    }
}
