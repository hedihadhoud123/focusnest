# FocusNest

A study-timer mobile app for students: track focus time, compete in challenges, and build daily streaks.
It runs on a **local server (no cloud)**, so a school can host it on its own network.

> Inspired by the idea of study-timer apps. Own name, own code, no assets copied from any existing app.

## Screenshots

| Home | Timer | Stats | Challenges |
|---|---|---|---|
| ![Home](docs/screenshots/home.png) | ![Timer](docs/screenshots/timer.png) | ![Stats](docs/screenshots/stats.png) | ![Challenges](docs/screenshots/challenges.png) |

## Features

- **Timer:** Focus (countdown), Pomodoro (work/break cycles) and Stopwatch. Time is computed from timestamps, so it stays correct in the background.
- **Server is the source of truth:** every session is validated (no negative, too short or overlapping sessions, one active session per user).
- **Offline mode:** finished sessions are kept on the phone and synced later, without double counting.
- **Statistics:** totals (day, week, month), streak, per-subject breakdown, 90-day activity.
- **Gamification:** XP, levels, badges whose rules are stored in the database.
- **Challenges:** Time Goal, Speed Race, Ranking Battle, Streak Challenge, join by code, ranking computed by the server.
- **Privacy:** per-user visibility settings, account deletion.

## Architecture

```
Flutter app --Wi-Fi/HTTPS--> Nginx --> ASP.NET Core API --> PostgreSQL
                                  \--> SignalR hub (real-time events)
```

| Part | Technology |
|---|---|
| Mobile app | Flutter / Dart |
| Backend | ASP.NET Core 8 Web API, JWT, BCrypt |
| Database | PostgreSQL 16 (Entity Framework Core) |
| Real time | SignalR |
| Deployment | Docker Compose + Nginx (HTTPS) |
| Tests | xUnit (business rules) |

## Run it

**1. Backend** (Docker required)

```bash
cd backend
cp .env.example .env          # then edit the passwords and JWT_KEY
# create a self-signed certificate in backend/nginx/certs (see the Windows block below or backend/README.md)
docker compose up -d --build
```

On **Windows (CMD)** use these instead:

```cmd
cd backend
copy .env.example .env
notepad .env
docker run --rm -v "%cd%\nginx\certs:/certs" alpine/openssl req -x509 -newkey rsa:2048 -nodes -days 825 -keyout /certs/server.key -out /certs/server.crt -subj "/CN=focusnest.local" -addext "subjectAltName=IP:127.0.0.1,DNS:localhost"
docker compose up -d --build
```

Open `https://localhost/swagger` to try the API. Check `https://localhost/health`.

**2. Mobile app**

```bash
cd mobile
flutter pub get
flutter run
```

In the app, tap the server icon on the login screen and enter the server address
(`https://10.0.2.2` on the Android emulator, `https://<server-ip>` on a real phone, or `https://localhost:8443` over USB with `adb reverse tcp:8443 tcp:443`).

Full installation and administration guide: [backend/README.md](backend/README.md).

## Project status

| Done | In progress |
|---|---|
| Auth (JWT), timer, sessions, offline sync, statistics, badges, challenges, Docker deployment | Friends and weekly leaderboard in the app, Study Rooms and chat, Planner, local notifications, French/Arabic translations |

The API for friends, rooms, tasks and notifications already exists in the backend; the app screens are being connected.

## Development notes (not for production)

- The Android/desktop client accepts the server's **self-signed certificate** for its configured host. In production, install the school's CA on the devices and remove that line in `mobile/lib/services/http_client_io.dart`.
- CORS is open (`AllowAnyOrigin`) so the web build can be tested. Restrict it for a real deployment.
- Rotate `JWT_KEY` and the database password for every deployment. Never commit `.env`.

## Roadmap

SignalR in the app (instant rankings and room chat), push-like local notifications, AI study coach (analyze habits, suggest schedules).

## Author

Built by [hedihadhoud123](https://github.com/hedihadhoud123). Feedback and issues are welcome.
