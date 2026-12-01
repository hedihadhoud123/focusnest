using StudyApi.Models;

namespace StudyApi.Services;

/// <summary>Pure business rules (RG01-RG05). No database, so they are easy to unit test.</summary>
public static class StudyRules
{
    public const int MinSessionSeconds = 60;
    public const int MaxSessionSeconds = 12 * 3600;

    public static DateTime AsUtc(DateTime d) => d.Kind switch
    {
        DateTimeKind.Utc => d,
        DateTimeKind.Local => d.ToUniversalTime(),
        _ => DateTime.SpecifyKind(d, DateTimeKind.Utc)
    };

    public static TimeZoneInfo Tz(string? id)
    {
        try { return TimeZoneInfo.FindSystemTimeZoneById(id ?? "UTC"); }
        catch { return TimeZoneInfo.Utc; }
    }

    public static DateOnly LocalDay(DateTime utc, string? tzId) =>
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(AsUtc(utc), Tz(tzId)));

    /// <summary>Pomodoro: only the work part of each cycle counts as study time.</summary>
    public static int PomodoroStudySeconds(int elapsed, int workMin, int breakMin)
    {
        var cycle = (workMin + breakMin) * 60;
        return elapsed / cycle * workMin * 60 + Math.Min(elapsed % cycle, workMin * 60);
    }

    public static int ComputeStudySeconds(TimerMode mode, int elapsed, int? targetMin, int workMin, int breakMin) =>
        mode switch
        {
            TimerMode.Pomodoro => PomodoroStudySeconds(elapsed, workMin, breakMin),
            TimerMode.Focus when targetMin is > 0 => Math.Min(elapsed, targetMin.Value * 60),
            _ => elapsed
        };

    /// <summary>RG01 / RG03: negative, too short, too long or inconsistent durations are refused.</summary>
    public static (bool Ok, string? Reason) Validate(int studySeconds, int elapsedSeconds)
    {
        if (studySeconds < 0 || elapsedSeconds < 0) return (false, "Negative duration");
        if (studySeconds > elapsedSeconds + 5) return (false, "Study time greater than elapsed time");
        if (studySeconds < MinSessionSeconds) return (false, "Session too short");
        if (studySeconds > MaxSessionSeconds) return (false, "Session too long");
        return (true, null);
    }

    /// <summary>RG05: consecutive qualified days ending today (or yesterday if today is not done yet).</summary>
    public static int CountStreak(IEnumerable<DateOnly> qualifiedDays, DateOnly today)
    {
        var set = qualifiedDays.ToHashSet();
        var d = set.Contains(today) ? today : today.AddDays(-1);
        var count = 0;
        while (set.Contains(d)) { count++; d = d.AddDays(-1); }
        return count;
    }

    public static int XpFor(int studySeconds) => studySeconds / 60 * 10;
    public static int Level(int xp) => xp / 500 + 1;
}
