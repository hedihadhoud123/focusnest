using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using StudyApi.Data;

namespace StudyApi.Hubs;

/// <summary>
/// Real-time events (cahier 5.1). Client connects to /hubs/study?access_token=JWT then calls
/// JoinRoom / JoinChallenge. Server pushes: ParticipantStatus, NewMessage, RankingUpdated, ParticipantJoined, ParticipantLeft.
/// </summary>
[Authorize]
public class StudyHub(AppDbContext db) : Hub
{
    int Uid => int.Parse(Context.User!.FindFirst("sub")!.Value);

    public async Task JoinRoom(int roomId)
    {
        var uid = Uid;
        if (!await db.RoomParticipants.AnyAsync(p => p.RoomId == roomId && p.UserId == uid))
            throw new HubException("Not a member of this room");
        await Groups.AddToGroupAsync(Context.ConnectionId, $"room-{roomId}");
    }

    public Task LeaveRoom(int roomId) =>
        Groups.RemoveFromGroupAsync(Context.ConnectionId, $"room-{roomId}");

    public async Task JoinChallenge(int challengeId)
    {
        var uid = Uid;
        if (!await db.Participants.AnyAsync(p => p.ChallengeId == challengeId && p.UserId == uid))
            throw new HubException("Not a participant of this challenge");
        await Groups.AddToGroupAsync(Context.ConnectionId, $"challenge-{challengeId}");
    }

    public Task LeaveChallenge(int challengeId) =>
        Groups.RemoveFromGroupAsync(Context.ConnectionId, $"challenge-{challengeId}");
}
