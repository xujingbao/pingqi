using System;

namespace PingQi.Core;

public sealed partial class AppModel
{
    public void Persist()
    {
        if (suppressPersist) return;
        var s = new Snapshot
        {
            EyesEnabled = enabled[0],
            EyesIntervalMinutes = intervalMinutes[0],
            EyesRestSeconds = restSeconds[0],
            StandEnabled = enabled[1],
            StandIntervalMinutes = intervalMinutes[1],
            StandRestSeconds = restSeconds[1],
            SoundEnabled = soundEnabled,
            QuietEnabled = quietEnabled,
            QuietStartMinutes = quietStartMinutes,
            QuietEndMinutes = quietEndMinutes,
            PenaltyEnabled = penaltyEnabled,
            WallpaperKey = wallpaperKey,
            Language = Lang.Key(Lang.Choice),
            Theme = Themes.Key(theme),
            Skin = skin.Key(),
            PauseUntil = ToUnix(pauseUntil),
        };
        for (var i = 0; i < 2; i++)
        {
            s.Penalty[i] = penaltyLevel[i];
            s.Snoozes[i] = snoozeCount[i];
            s.Held[i] = heldRest[i];
            s.PromptIndex[i] = promptIndex[i];
            s.NextFire[i] = ToUnix(nextFire[i]);
            s.RestEnd[i] = ToUnix(restEnds[i]);
            s.FrozenCountdown[i] = frozenCountdown[i];
            s.FrozenRest[i] = frozenRest[i];
            s.LockRest[i] = lockFrozenRest[i];
        }
        SnapshotStore.Save(s);
    }

    private void Load()
    {
        var s = SnapshotStore.Load();
        enabled[0] = s.EyesEnabled;
        enabled[1] = s.StandEnabled;
        intervalMinutes[0] = s.EyesIntervalMinutes;
        intervalMinutes[1] = s.StandIntervalMinutes;
        restSeconds[0] = s.EyesRestSeconds;
        restSeconds[1] = s.StandRestSeconds;
        soundEnabled = s.SoundEnabled;
        quietEnabled = s.QuietEnabled;
        quietStartMinutes = s.QuietStartMinutes;
        quietEndMinutes = s.QuietEndMinutes;
        penaltyEnabled = s.PenaltyEnabled;
        wallpaperKey = Wallpapers.Normalized(s.WallpaperKey);
        Lang.Choice = Lang.Parse(s.Language);
        theme = Themes.Parse(s.Theme);
        skin = Skins.Parse(s.Skin);
        pauseUntil = FromUnix(s.PauseUntil);
        for (var i = 0; i < 2; i++)
        {
            var kind = (ReminderKind)i;
            penaltyLevel[i] = Math.Clamp(s.Penalty[i], 0, 4);
            snoozeCount[i] = Math.Clamp(s.Snoozes[i], 0, 2);
            heldRest[i] = s.Held[i];
            if (s.PromptIndex[i] is { } index)
            {
                var count = kind.Prompts().Length;
                promptIndex[i] = (index % count + count) % count;
            }
            nextFire[i] = FromUnix(s.NextFire[i]);
            restEnds[i] = FromUnix(s.RestEnd[i]);
            frozenCountdown[i] = s.FrozenCountdown[i];
            frozenRest[i] = s.FrozenRest[i];
            lockFrozenRest[i] = s.LockRest[i];
        }
    }

    private void Normalize()
    {
        var now = DateTime.UtcNow;
        for (var i = 0; i < 2; i++)
        {
            var kind = (ReminderKind)i;
            intervalMinutes[i] = Limits.Interval(kind).Clamp(intervalMinutes[i]);
            restSeconds[i] = Limits.Rest(kind).Clamp(restSeconds[i]);
        }
        quietStartMinutes = Limits.DayMinutes.Clamp(quietStartMinutes);
        quietEndMinutes = Limits.DayMinutes.Clamp(quietEndMinutes);

        if (pauseUntil is { } until && (until <= now || (until - now).TotalHours > 12))
        {
            pauseUntil = null;
            ApplyFrozen(now);
        }
        Tick = now;
        foreach (var kind in Kinds.All)
        {
            var i = (int)kind;
            if (lockFrozenRest[i] is { } remain)
            {
                restEnds[i] = now.AddSeconds(remain);
                lockFrozenRest[i] = null;
            }
            if (restEnds[i] is { } end && end <= now && !heldRest[i])
            {
                restEnds[i] = null;
                nextFire[i] ??= end.AddSeconds(Interval(kind));
            }
            if (nextFire[i] is { } next && (next - now).TotalSeconds > Interval(kind) + 5)
            {
                nextFire[i] = now.AddSeconds(Interval(kind));
            }
            if (IsEnabled(kind) && nextFire[i] == null && restEnds[i] == null && frozenCountdown[i] == null
                && frozenRest[i] == null && pauseUntil == null)
            {
                nextFire[i] = now.AddSeconds(Interval(kind));
            }
            if (pauseUntil != null && IsEnabled(kind) && frozenCountdown[i] == null && frozenRest[i] == null && nextFire[i] == null)
            {
                frozenCountdown[i] = Interval(kind);
            }
        }
    }

    private static double? ToUnix(DateTime? value) =>
        value is { } date ? (date - DateTime.UnixEpoch).TotalSeconds : null;

    private static DateTime? FromUnix(double? value) =>
        value is { } seconds ? DateTime.UnixEpoch.AddSeconds(seconds) : null;
}
