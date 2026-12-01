using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApi.Data;
using StudyApi.Dtos;

namespace StudyApi.Controllers;

[Route("api/users")]
public class UsersController(AppDbContext db, IConfiguration cfg) : ApiBase
{
    [HttpGet("profile")]
    public async Task<ActionResult<ProfileResponse>> Get()
    {
        var u = await db.Users.Include(x => x.Profile).FirstAsync(x => x.Id == UserId);
        var p = u.Profile!;
        return new ProfileResponse(Mappers.ToDto(u), p.TimeZoneId, p.Language, p.DailyGoalMinutes,
            p.StreakMinMinutes, p.ProfileVisibility, p.StatsVisibility, p.ActivityVisibility);
    }

    [HttpPut("profile")]
    public async Task<ActionResult<ProfileResponse>> Update(UpdateProfileDto dto)
    {
        var u = await db.Users.Include(x => x.Profile).FirstAsync(x => x.Id == UserId);
        var p = u.Profile!;
        if (dto.TimeZoneId != null)
        {
            if (!TimeZoneInfo.TryFindSystemTimeZoneById(dto.TimeZoneId, out _))
                return BadRequest(new { error = "Unknown time zone" });
            p.TimeZoneId = dto.TimeZoneId;
        }
        if (dto.DailyGoalMinutes is < 5 or > 1440 || dto.StreakMinMinutes is < 1 or > 1440)
            return BadRequest(new { error = "Invalid goal" });
        if (!string.IsNullOrWhiteSpace(dto.FirstName)) u.FirstName = dto.FirstName.Trim();
        if (!string.IsNullOrWhiteSpace(dto.LastName)) u.LastName = dto.LastName.Trim();
        if (dto.Country != null) p.Country = dto.Country;
        if (dto.Language != null) p.Language = dto.Language;
        if (dto.DailyGoalMinutes != null) p.DailyGoalMinutes = dto.DailyGoalMinutes.Value;
        if (dto.StreakMinMinutes != null) p.StreakMinMinutes = dto.StreakMinMinutes.Value;
        if (dto.ProfileVisibility != null) p.ProfileVisibility = dto.ProfileVisibility.Value;
        if (dto.StatsVisibility != null) p.StatsVisibility = dto.StatsVisibility.Value;
        if (dto.ActivityVisibility != null) p.ActivityVisibility = dto.ActivityVisibility.Value;
        await db.SaveChangesAsync();
        return await Get();
    }

    [HttpPost("avatar")]
    public async Task<IActionResult> Avatar(IFormFile file)
    {
        var ext = Path.GetExtension(file.FileName).ToLowerInvariant();
        if (ext is not (".png" or ".jpg" or ".jpeg" or ".webp")) return BadRequest(new { error = "PNG/JPG/WEBP only" });
        if (file.Length is 0 or > 2_000_000) return BadRequest(new { error = "Max 2 MB" });
        var dir = Path.GetFullPath(cfg["Storage:UploadsPath"] ?? "uploads");
        Directory.CreateDirectory(dir);
        var name = $"{UserId}_{Guid.NewGuid():N}{ext}";
        await using (var fs = System.IO.File.Create(Path.Combine(dir, name)))
            await file.CopyToAsync(fs);
        var p = await db.Profiles.FirstAsync(x => x.UserId == UserId);
        p.AvatarUrl = "/uploads/" + name;
        await db.SaveChangesAsync();
        return Ok(new { avatarUrl = p.AvatarUrl });
    }

    [HttpGet("search")]
    public async Task<ActionResult<List<UserSearchDto>>> Search(string q)
    {
        if (string.IsNullOrWhiteSpace(q) || q.Length < 2) return new List<UserSearchDto>();
        var uid = UserId;
        var lower = q.Trim().ToLower();
        return await db.Users
            .Where(u => u.Id != uid && u.Nickname.ToLower().StartsWith(lower))
            .OrderBy(u => u.Nickname).Take(10)
            .Select(u => new UserSearchDto(u.Id, u.Nickname, u.Profile!.AvatarUrl)).ToListAsync();
    }

    /// <summary>Right to erasure (RG07 / Confidentialité): deletes the account and cascades to its data.</summary>
    [HttpDelete("profile")]
    public async Task<IActionResult> Delete(DeleteAccountDto dto)
    {
        var u = await db.Users.FirstAsync(x => x.Id == UserId);
        if (!BCrypt.Net.BCrypt.Verify(dto.Password, u.PasswordHash))
            return Unauthorized(new { error = "Wrong password" });
        db.Users.Remove(u);
        await db.SaveChangesAsync();
        return NoContent();
    }
}
