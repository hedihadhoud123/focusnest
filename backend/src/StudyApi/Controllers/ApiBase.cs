using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using StudyApi.Models;
using StudyApi.Dtos;
using StudyApi.Services;

namespace StudyApi.Controllers;

[ApiController, Authorize]
public abstract class ApiBase : ControllerBase
{
    protected int UserId => int.Parse(User.FindFirst("sub")!.Value);
}

public static class Mappers
{
    public static UserDto ToDto(User u) => new(u.Id, u.FirstName, u.LastName, u.Nickname, u.Email,
        u.Profile?.Country, u.Profile?.AvatarUrl, u.Xp, StudyRules.Level(u.Xp));

    public static string NewCode(int length = 6)
    {
        const string alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
        return new string(Enumerable.Range(0, length)
            .Select(_ => alphabet[Random.Shared.Next(alphabet.Length)]).ToArray());
    }
}
