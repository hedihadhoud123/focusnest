using StudyApi.Models;
using StudyApi.Services;
using Xunit;

namespace StudyApi.Tests;

public class StudyRulesTests
{
    [Fact] public void Pomodoro_counts_only_work_time() =>
        Assert.Equal(1500, StudyRules.PomodoroStudySeconds(1650, 25, 5)); // 25 min work, then 2 min of break

    [Fact] public void Pomodoro_two_full_cycles() =>
        Assert.Equal(3000, StudyRules.PomodoroStudySeconds(3600, 25, 5));

    [Fact] public void Pomodoro_inside_first_work_phase() =>
        Assert.Equal(600, StudyRules.PomodoroStudySeconds(600, 25, 5));

    [Fact] public void Focus_is_capped_to_target() =>
        Assert.Equal(2700, StudyRules.ComputeStudySeconds(TimerMode.Focus, 4000, 45, 25, 5));

    [Fact] public void Stopwatch_counts_everything() =>
        Assert.Equal(900, StudyRules.ComputeStudySeconds(TimerMode.Stopwatch, 900, null, 25, 5));

    [Fact] public void Valid_session_is_accepted() =>
        Assert.True(StudyRules.Validate(1800, 1800).Ok);

    [Fact] public void Too_short_session_is_rejected() =>
        Assert.False(StudyRules.Validate(30, 30).Ok);

    [Fact] public void Negative_duration_is_rejected() =>
        Assert.False(StudyRules.Validate(-10, 100).Ok);

    [Fact] public void Study_time_greater_than_elapsed_is_rejected() =>
        Assert.False(StudyRules.Validate(1000, 500).Ok);

    [Fact] public void Session_over_12h_is_rejected() =>
        Assert.False(StudyRules.Validate(13 * 3600, 13 * 3600).Ok);

    [Fact] public void Streak_counts_consecutive_days_until_today()
    {
        var today = new DateOnly(2026, 11, 27);
        var days = new[] { today, today.AddDays(-1), today.AddDays(-2) };
        Assert.Equal(3, StudyRules.CountStreak(days, today));
    }

    [Fact] public void Streak_survives_if_today_not_done_yet()
    {
        var today = new DateOnly(2026, 11, 27);
        var days = new[] { today.AddDays(-1), today.AddDays(-2) };
        Assert.Equal(2, StudyRules.CountStreak(days, today));
    }

    [Fact] public void Streak_breaks_on_a_gap()
    {
        var today = new DateOnly(2026, 11, 27);
        var days = new[] { today, today.AddDays(-2), today.AddDays(-3) };
        Assert.Equal(1, StudyRules.CountStreak(days, today));
    }

    [Fact] public void Level_and_xp() { Assert.Equal(3, StudyRules.Level(1200)); Assert.Equal(300, StudyRules.XpFor(1800)); }

    [Fact] public void Local_day_uses_the_time_zone()
    {
        // 23:30 UTC on the 27th is already the 28th in Tunis (UTC+1)
        var utc = new DateTime(2026, 11, 27, 23, 30, 0, DateTimeKind.Utc);
        Assert.Equal(new DateOnly(2026, 11, 28), StudyRules.LocalDay(utc, "Africa/Tunis"));
    }
}
