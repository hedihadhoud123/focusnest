using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using StudyApi.Data;
using StudyApi.Dtos;
using StudyApi.Hubs;
using StudyApi.Models;

namespace StudyApi.Controllers;

[Route("api/friends")]
public class FriendsController(AppDbContext db) : ApiBase
{
    [HttpGet]
    public async Task<ActionResult<List<FriendDto>>> List()
    {
        var uid = UserId;
        var rows = await db.Friends.Include(f => f.Requester).ThenInclude(u => u.Profile)
            .Include(f => f.Addressee).ThenInclude(u => u.Profile)
            .Where(f => (f.RequesterId == uid || f.AddresseeId == uid) && f.Status != FriendStatus.Declined)
            .ToListAsync();
        return rows.Select(f =>
        {
            var other = f.RequesterId == uid ? f.Addressee : f.Requester;
            return new FriendDto(f.Id, other.Id, other.Nickname, other.Profile?.AvatarUrl, f.Status,
                f.Status == FriendStatus.Pending && f.AddresseeId == uid);
        }).ToList();
    }

    [HttpPost("invite")]
    public async Task<IActionResult> Invite(InviteDto dto)
    {
        var uid = UserId;
        var nick = dto.Nickname.Trim().ToLower();
        var target = await db.Users.FirstOrDefaultAsync(u => u.Nickname.ToLower() == nick);
        if (target == null) return NotFound(new { error = "User not found" });
        if (target.Id == uid) return BadRequest(new { error = "You cannot invite yourself" });
        if (await db.Friends.AnyAsync(f => (f.RequesterId == uid && f.AddresseeId == target.Id) ||
                                           (f.RequesterId == target.Id && f.AddresseeId == uid)))
            return Conflict(new { error = "Already invited or already friends" });
        var me = await db.Users.FirstAsync(u => u.Id == uid);
        db.Friends.Add(new Friend { RequesterId = uid, AddresseeId = target.Id });
        db.Notifications.Add(new Notification { UserId = target.Id, Type = "friend", Message = $"{me.Nickname} sent you a friend request" });
        await db.SaveChangesAsync();
        return Ok(new { invited = target.Nickname });
    }

    [HttpPost("{id:int}/respond")]
    public async Task<IActionResult> Respond(int id, RespondDto dto)
    {
        var uid = UserId;
        var f = await db.Friends.FirstOrDefaultAsync(x => x.Id == id && x.AddresseeId == uid && x.Status == FriendStatus.Pending);
        if (f == null) return NotFound();
        f.Status = dto.Accept ? FriendStatus.Accepted : FriendStatus.Declined;
        await db.SaveChangesAsync();
        return Ok();
    }

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Remove(int id)
    {
        var uid = UserId;
        var f = await db.Friends.FirstOrDefaultAsync(x => x.Id == id && (x.RequesterId == uid || x.AddresseeId == uid));
        if (f == null) return NotFound();
        db.Friends.Remove(f);
        await db.SaveChangesAsync();
        return NoContent();
    }
}

[Route("api/rooms")]
public class RoomsController(AppDbContext db, IHubContext<StudyHub> hub) : ApiBase
{
    [HttpPost]
    public async Task<ActionResult<RoomDto>> Create(CreateRoomDto dto)
    {
        if (string.IsNullOrWhiteSpace(dto.Name)) return BadRequest(new { error = "Name required" });
        string code;
        do { code = Mappers.NewCode(); } while (await db.Rooms.AnyAsync(r => r.Code == code));
        var room = new StudyRoom { OwnerId = UserId, Name = dto.Name.Trim(), IsPublic = dto.IsPublic, Code = code };
        room.Participants.Add(new RoomParticipant { UserId = UserId });
        db.Rooms.Add(room);
        await db.SaveChangesAsync();
        return new RoomDto(room.Id, room.Name, room.IsPublic, room.Code, 1, true);
    }

    [HttpGet]
    public async Task<ActionResult<List<RoomDto>>> List()
    {
        var uid = UserId;
        return await db.Rooms.Where(r => r.IsPublic || r.Participants.Any(p => p.UserId == uid))
            .OrderByDescending(r => r.CreatedAt).Take(100)
            .Select(r => new RoomDto(r.Id, r.Name, r.IsPublic,
                r.Participants.Any(p => p.UserId == uid) ? r.Code : null,
                r.Participants.Count, r.Participants.Any(p => p.UserId == uid))).ToListAsync();
    }

    async Task<IActionResult> JoinAsync(StudyRoom? room)
    {
        var uid = UserId;
        if (room == null) return NotFound(new { error = "Room not found" });
        if (await db.RoomParticipants.AnyAsync(p => p.RoomId == room.Id && p.UserId == uid))
            return Conflict(new { error = "Already in this room" });
        db.RoomParticipants.Add(new RoomParticipant { RoomId = room.Id, UserId = uid });
        await db.SaveChangesAsync();
        await hub.Clients.Group($"room-{room.Id}").SendAsync("ParticipantJoined", uid);
        return Ok(new { joined = true, roomId = room.Id });
    }

    [HttpPost("{id:int}/join")]
    public async Task<IActionResult> Join(int id)
    {
        var room = await db.Rooms.FirstOrDefaultAsync(r => r.Id == id);
        if (room != null && !room.IsPublic) return Forbid(); // private rooms: code required
        return await JoinAsync(room);
    }

    [HttpPost("join-by-code")]
    public async Task<IActionResult> JoinByCode(JoinByCodeDto dto)
    {
        var code = dto.Code.Trim().ToUpperInvariant();
        return await JoinAsync(await db.Rooms.FirstOrDefaultAsync(r => r.Code == code));
    }

    [HttpPost("{id:int}/leave")]
    public async Task<IActionResult> Leave(int id)
    {
        var uid = UserId;
        var p = await db.RoomParticipants.FirstOrDefaultAsync(x => x.RoomId == id && x.UserId == uid);
        if (p == null) return NotFound();
        db.RoomParticipants.Remove(p);
        await db.SaveChangesAsync();
        await hub.Clients.Group($"room-{id}").SendAsync("ParticipantLeft", uid);
        return NoContent();
    }

    /// <summary>Participants with status (studying / paused / offline) and today's study time.</summary>
    [HttpGet("{id:int}/members")]
    public async Task<ActionResult<List<RoomMemberDto>>> Members(int id)
    {
        var uid = UserId;
        if (!await db.RoomParticipants.AnyAsync(p => p.RoomId == id && p.UserId == uid)) return Forbid();
        var ids = await db.RoomParticipants.Where(p => p.RoomId == id).Select(p => p.UserId).ToListAsync();
        var users = await db.Users.Where(u => ids.Contains(u.Id)).Select(u => new { u.Id, u.Nickname }).ToListAsync();
        var active = await db.Sessions
            .Where(s => ids.Contains(s.UserId) && (s.Status == SessionStatus.Running || s.Status == SessionStatus.Paused))
            .Select(s => new { s.UserId, s.Status }).ToListAsync();
        var dayStart = DateTime.UtcNow.Date;
        var today = await db.Sessions
            .Where(s => ids.Contains(s.UserId) && s.Status == SessionStatus.Completed && s.StartedAt >= dayStart)
            .GroupBy(s => s.UserId).Select(g => new { UserId = g.Key, Sec = g.Sum(x => x.StudySeconds) }).ToListAsync();
        return users.Select(u =>
        {
            var a = active.FirstOrDefault(x => x.UserId == u.Id);
            var status = a == null ? "offline" : a.Status == SessionStatus.Running ? "studying" : "paused";
            return new RoomMemberDto(u.Id, u.Nickname, status, today.FirstOrDefault(t => t.UserId == u.Id)?.Sec ?? 0);
        }).ToList();
    }

    [HttpGet("{id:int}/messages")]
    public async Task<ActionResult<List<MessageDto>>> Messages(int id, int after = 0)
    {
        var uid = UserId;
        if (!await db.RoomParticipants.AnyAsync(p => p.RoomId == id && p.UserId == uid)) return Forbid();
        var msgs = await db.RoomMessages.Where(m => m.RoomId == id && m.Id > after)
            .OrderByDescending(m => m.Id).Take(50).Select(m => new MessageDto(m.Id, m.UserId, m.User.Nickname, m.Text, m.SentAt))
            .ToListAsync();
        msgs.Reverse();
        return msgs;
    }

    [HttpPost("{id:int}/messages")]
    public async Task<ActionResult<MessageDto>> Send(int id, SendMessageDto dto)
    {
        var uid = UserId;
        if (!await db.RoomParticipants.AnyAsync(p => p.RoomId == id && p.UserId == uid)) return Forbid();
        var text = dto.Text?.Trim() ?? "";
        if (text.Length is 0 or > 500) return BadRequest(new { error = "1 to 500 characters" });
        var m = new RoomMessage { RoomId = id, UserId = uid, Text = text };
        db.RoomMessages.Add(m);
        await db.SaveChangesAsync();
        var nick = await db.Users.Where(u => u.Id == uid).Select(u => u.Nickname).FirstAsync();
        var msg = new MessageDto(m.Id, uid, nick, m.Text, m.SentAt);
        await hub.Clients.Group($"room-{id}").SendAsync("NewMessage", msg);
        return msg;
    }
}
