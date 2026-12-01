using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApi.Data;
using StudyApi.Dtos;
using StudyApi.Models;
using StudyApi.Services;

namespace StudyApi.Controllers;

[ApiController, Route("api/auth")]
public class AuthController(AppDbContext db, TokenService tokens) : ControllerBase
{
    [HttpPost("register")]
    public async Task<ActionResult<AuthResponse>> Register(RegisterDto dto)
    {
        var email = dto.Email.Trim().ToLowerInvariant();
        var nick = dto.Nickname.Trim();
        if (await db.Users.AnyAsync(u => u.Email == email))
            return Conflict(new { error = "Email already in use" });
        if (await db.Users.AnyAsync(u => u.Nickname.ToLower() == nick.ToLower()))
            return Conflict(new { error = "Nickname already in use" });

        var user = new User
        {
            FirstName = dto.FirstName.Trim(), LastName = dto.LastName.Trim(),
            Nickname = nick, Email = email,
            PasswordHash = BCrypt.Net.BCrypt.HashPassword(dto.Password), // hashed, never stored in clear
            Profile = new UserProfile { Country = dto.Country }
        };
        foreach (var n in new[] { "Math", "Physics", "Programming", "English" })
            db.Subjects.Add(new Subject { User = user, Name = n });
        db.Users.Add(user);
        await db.SaveChangesAsync();
        return Ok(new AuthResponse(tokens.Create(user), Mappers.ToDto(user)));
    }

    [HttpPost("login")]
    public async Task<ActionResult<AuthResponse>> Login(LoginDto dto)
    {
        var email = dto.Email.Trim().ToLowerInvariant();
        var user = await db.Users.Include(u => u.Profile).FirstOrDefaultAsync(u => u.Email == email);
        if (user == null || !BCrypt.Net.BCrypt.Verify(dto.Password, user.PasswordHash))
            return Unauthorized(new { error = "Invalid email or password" });
        return Ok(new AuthResponse(tokens.Create(user), Mappers.ToDto(user)));
    }
}
