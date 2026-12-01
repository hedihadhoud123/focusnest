# FocusNest backend (ASP.NET Core 8 + PostgreSQL, local server, no cloud)

## 1. Architecture
```
Phone (Flutter) --Wi-Fi--> Nginx (HTTPS, :443) --> ASP.NET Core API (:8080) --> PostgreSQL
                                   \--> /hubs/study (SignalR WebSocket)
Avatars: Docker volume "uploads" (or a NAS mount)
```
Everything runs in Docker Compose on one machine inside the school network. No Google/Apple login,
no cloud push: notifications are stored in the DB, pushed through SignalR, and shown as local notifications by the app.

## 2. Installation (server)
Requirements: Linux server (4 cores, 8 GB RAM, 256 GB SSD recommended), Docker + Docker Compose, fixed IP.

1. `cp .env.example .env` then edit the passwords and `JWT_KEY` (min 32 random chars: `openssl rand -base64 48`).
2. `./scripts/gen-cert.sh <SERVER_IP>` creates the TLS certificate in `nginx/certs/`.
3. `docker compose up -d --build`  (the first build needs Internet to download NuGet/Docker images; after that the server runs fully offline).
4. Open `https://<SERVER_IP>/swagger` to see and test the API (OpenAPI/Swagger). Health check: `https://<SERVER_IP>/health`.
5. Install `nginx/certs/server.crt` on the phones (or sign it with the school CA) so HTTPS is trusted.

Firewall: allow only the school network on ports 80/443. PostgreSQL has no published port. For access from outside,
use a VPN managed by the school, never expose the ports to the Internet.

## 3. Database migrations
By default the schema is created at start-up (`EnsureCreated`). For the final delivery generate real migrations:
```
cd src/StudyApi
dotnet tool install --global dotnet-ef
dotnet ef migrations add InitialCreate
```
Then set `USE_MIGRATIONS=true` in `.env` (start from an empty database: `docker compose down -v` once) and rebuild.
For each later change: `dotnet ef migrations add <Name>`; migrations are applied automatically at start-up.

Tables (17 entities of the cahier): Users, UserProfiles, Friends, Subjects, StudySessions, Tasks, Challenges,
ChallengeParticipants, Achievements, UserAchievements, StudyRooms, RoomParticipants, RoomMessages, Notifications,
DailyStreaks. Leaderboards and UserStatistics are computed on the fly from validated sessions (RG04), so they can never be inconsistent.

## 4. REST API (all routes except /api/auth/* need `Authorization: Bearer <JWT>`)
| Method | Endpoint | Function |
|---|---|---|
| POST | /api/auth/register, /api/auth/login | Sign up / log in (JWT) |
| GET/PUT | /api/users/profile | Profile and settings (goal, time zone, privacy) |
| POST | /api/users/avatar | Upload profile photo (local disk) |
| GET | /api/users/search?q= | Find a student by nickname |
| DELETE | /api/users/profile | Delete account and data |
| GET | /api/sessions/active | Recover a running/paused session after app restart |
| POST | /api/sessions/start, pause, resume, stop | Session life cycle (server computes time) |
| GET | /api/sessions/history | History |
| POST | /api/sessions/sync | Upload sessions recorded offline |
| GET | /api/statistics/dashboard | Totals, streak, XP, 90-day heatmap, per-subject |
| POST/GET | /api/challenges | Create / list challenges |
| POST | /api/challenges/{id}/join, /api/challenges/join-by-code | Join |
| GET | /api/challenges/{id}/ranking | Ranking |
| GET | /api/leaderboard/{weekly\|monthly\|all}?scope=friends\|global | Rankings |
| GET/POST | /api/friends, /api/friends/invite | Friends; POST /{id}/respond, DELETE /{id} |
| POST/GET | /api/rooms | Study rooms; /{id}/join, /join-by-code, /{id}/leave, /{id}/members, /{id}/messages |
| GET/POST/PUT/DELETE | /api/tasks | Planner; POST /{id}/complete |
| GET/POST | /api/subjects | Subjects |
| GET | /api/achievements | Badges (conditions stored in the `Achievements` table) |
| GET/POST | /api/notifications | Notifications; /{id}/read, /read-all |

SignalR hub: `/hubs/study?access_token=<JWT>`. Methods: JoinRoom, LeaveRoom, JoinChallenge, LeaveChallenge.
Events pushed by the server: ParticipantStatus, ParticipantJoined, ParticipantLeft, NewMessage, RankingUpdated.

## 5. Business rules implemented
- RG01/RG03: the server validates every session (no negative/too short (<60 s)/too long (>12 h) duration, study time <= elapsed time),
  only one active session per user, sync is idempotent (`ClientRef`) and refuses overlapping sessions.
- RG02: the server computes time from its own timestamps. Pomodoro breaks are not counted.
- RG04: rankings are computed from validated sessions in the period.
- RG05: streaks use the user's time zone (`DailyStreaks`).
- RG06: no joining a challenge after `JoinDeadline`.
- RG07: three visibility settings (profile, stats, activity). Leaderboards hide users who set stats to Private.
- Badges/XP are data (`Achievements` table): change thresholds with SQL, no redeploy.

## 6. Tests
`dotnet test tests/StudyApi.Tests` (unit tests of the business rules). Also test the API from Swagger.

## 7. Administration guide
- Start/stop: `docker compose up -d` / `docker compose down` (never `down -v`, it deletes the data).
- Logs: `docker compose logs -f api`.
- Supervision: `./scripts/health.sh` (containers, DB health, disk, CPU/RAM).
- Backup: `./scripts/backup.sh` (DB + avatars, keeps 14 days, copies to `NAS_DIR`). Cron: `0 2 * * * cd /opt/focusnest && ./scripts/backup.sh >> backups/backup.log 2>&1`.
- Restore: `./scripts/restore.sh backups/db_<date>.sql.gz`. Test a restore every month on a spare machine.
- Update: `git pull && docker compose up -d --build`.
- Change a badge rule: `UPDATE "Achievements" SET "Threshold" = 20 WHERE "Code" = 'FOCUS_MASTER';`

## 8. Not included yet (next steps)
Redis cache (optional for the MVP), ChallengeInvitations table, activity feed (reactions/comments), AI coach (V3).
