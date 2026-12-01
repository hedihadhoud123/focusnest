using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApi.Data;
using StudyApi.Dtos;
using StudyApi.Models;
using StudyApi.Services;

namespace StudyApi.Controllers;

[Route("api/tasks")]
public class TasksController(AppDbContext db) : ApiBase
{
    static TaskDto ToDto(TaskItem t) => new(t.Id, t.Title, t.SubjectId, t.Subject?.Name, t.DueAt, t.EstimatedMinutes,
        t.Priority, t.IsDone, !t.IsDone && t.DueAt != null && t.DueAt < DateTime.UtcNow);

    [HttpGet]
    public async Task<ActionResult<List<TaskDto>>> List(bool overdue = false)
    {
        var uid = UserId;
        var list = await db.Tasks.Include(t => t.Subject).Where(t => t.UserId == uid)
            .OrderBy(t => t.IsDone).ThenBy(t => t.DueAt).ToListAsync();
        var dtos = list.Select(ToDto);
        return (overdue ? dtos.Where(t => t.IsOverdue) : dtos).ToList();
    }

    [HttpPost]
    public async Task<ActionResult<TaskDto>> Create(SaveTaskDto dto)
    {
        var uid = UserId;
        if (string.IsNullOrWhiteSpace(dto.Title)) return BadRequest(new { error = "Title required" });
        if (dto.SubjectId != null && !await db.Subjects.AnyAsync(s => s.Id == dto.SubjectId && s.UserId == uid))
            return BadRequest(new { error = "Unknown subject" });
        var t = new TaskItem
        {
            UserId = uid, Title = dto.Title.Trim(), SubjectId = dto.SubjectId,
            DueAt = dto.DueAt == null ? null : StudyRules.AsUtc(dto.DueAt.Value),
            EstimatedMinutes = Math.Clamp(dto.EstimatedMinutes, 1, 1440), Priority = Math.Clamp(dto.Priority, 0, 2)
        };
        db.Tasks.Add(t);
        await db.SaveChangesAsync();
        await db.Entry(t).Reference(x => x.Subject).LoadAsync();
        return ToDto(t);
    }

    [HttpPut("{id:int}")]
    public async Task<ActionResult<TaskDto>> Update(int id, SaveTaskDto dto)
    {
        var uid = UserId;
        var t = await db.Tasks.Include(x => x.Subject).FirstOrDefaultAsync(x => x.Id == id && x.UserId == uid);
        if (t == null) return NotFound();
        if (!string.IsNullOrWhiteSpace(dto.Title)) t.Title = dto.Title.Trim();
        t.SubjectId = dto.SubjectId;
        t.DueAt = dto.DueAt == null ? null : StudyRules.AsUtc(dto.DueAt.Value);
        t.EstimatedMinutes = Math.Clamp(dto.EstimatedMinutes, 1, 1440);
        t.Priority = Math.Clamp(dto.Priority, 0, 2);
        await db.SaveChangesAsync();
        return ToDto(t);
    }

    [HttpPost("{id:int}/complete")]
    public async Task<ActionResult<TaskDto>> Complete(int id)
    {
        var uid = UserId;
        var t = await db.Tasks.Include(x => x.Subject).FirstOrDefaultAsync(x => x.Id == id && x.UserId == uid);
        if (t == null) return NotFound();
        t.IsDone = !t.IsDone;
        await db.SaveChangesAsync();
        return ToDto(t);
    }

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id)
    {
        var uid = UserId;
        var t = await db.Tasks.FirstOrDefaultAsync(x => x.Id == id && x.UserId == uid);
        if (t == null) return NotFound();
        db.Tasks.Remove(t);
        await db.SaveChangesAsync();
        return NoContent();
    }
}

[Route("api/subjects")]
public class SubjectsController(AppDbContext db) : ApiBase
{
    [HttpGet]
    public async Task<ActionResult<List<SubjectDto>>> List() =>
        await db.Subjects.Where(s => s.UserId == UserId).OrderBy(s => s.Name).Select(s => new SubjectDto(s.Id, s.Name)).ToListAsync();

    [HttpPost]
    public async Task<ActionResult<SubjectDto>> Create(SaveSubjectDto dto)
    {
        var uid = UserId;
        var name = dto.Name?.Trim() ?? "";
        if (name.Length is 0 or > 40) return BadRequest(new { error = "1 to 40 characters" });
        if (await db.Subjects.AnyAsync(s => s.UserId == uid && s.Name == name)) return Conflict(new { error = "Already exists" });
        var s = new Subject { UserId = uid, Name = name };
        db.Subjects.Add(s);
        await db.SaveChangesAsync();
        return new SubjectDto(s.Id, s.Name);
    }
}

[Route("api/achievements")]
public class AchievementsController(AppDbContext db) : ApiBase
{
    [HttpGet]
    public async Task<ActionResult<List<AchievementDto>>> List()
    {
        var uid = UserId;
        var mine = await db.UserAchievements.Where(u => u.UserId == uid).ToListAsync();
        return (await db.Achievements.OrderBy(a => a.Id).ToListAsync()).Select(a =>
        {
            var m = mine.FirstOrDefault(x => x.AchievementId == a.Id);
            return new AchievementDto(a.Id, a.Code, a.Name, a.Description, a.Threshold, a.XpReward, m != null, m?.UnlockedAt);
        }).ToList();
    }
}

[Route("api/notifications")]
public class NotificationsController(AppDbContext db) : ApiBase
{
    [HttpGet]
    public async Task<ActionResult<List<NotificationDto>>> List(bool unreadOnly = false)
    {
        var uid = UserId;
        var q = db.Notifications.Where(n => n.UserId == uid);
        if (unreadOnly) q = q.Where(n => !n.IsRead);
        return await q.OrderByDescending(n => n.CreatedAt).Take(50)
            .Select(n => new NotificationDto(n.Id, n.Type, n.Message, n.IsRead, n.CreatedAt)).ToListAsync();
    }

    [HttpPost("{id:int}/read")]
    public async Task<IActionResult> Read(int id)
    {
        var uid = UserId;
        var n = await db.Notifications.FirstOrDefaultAsync(x => x.Id == id && x.UserId == uid);
        if (n == null) return NotFound();
        n.IsRead = true;
        await db.SaveChangesAsync();
        return NoContent();
    }

    [HttpPost("read-all")]
    public async Task<IActionResult> ReadAll()
    {
        var uid = UserId;
        await db.Notifications.Where(n => n.UserId == uid && !n.IsRead).ExecuteUpdateAsync(s => s.SetProperty(n => n.IsRead, true));
        return NoContent();
    }
}
