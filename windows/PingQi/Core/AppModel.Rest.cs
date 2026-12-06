using System;

namespace PingQi.Core;

public sealed partial class AppModel
{
    public bool IsPaused => pauseUntil is { } until && until > Tick;

    public bool IsResting(ReminderKind kind)
    {
        var i = (int)kind;
        if (restEnds[i] is not { } end) return false;
        return heldRest[i] || end > Tick;
    }

    public double RestRemaining(ReminderKind kind) =>
        restEnds[(int)kind] is { } end ? Math.Max(0, (end - Tick).TotalSeconds) : 0;

    public double RestDuration(ReminderKind kind)
    {
        double baseSeconds = restSeconds[(int)kind];
        if (!penaltyEnabled) return baseSeconds;
        var level = Math.Min(4, penaltyLevel[(int)kind]);
        return Math.Min(Limits.Rest(kind).Max, baseSeconds * (1 + 0.5 * level));
    }

    public bool CanFinishRest(ReminderKind kind)
    {
        if (!IsResting(kind) || !penaltyEnabled) return true;
        var total = RestDuration(kind);
        if (total <= 0) return true;
        return total - RestRemaining(kind) + 0.2 >= total * 0.5;
    }

    public bool CanSnooze(ReminderKind kind) => !penaltyEnabled || snoozeCount[(int)kind] < 2;

    public bool Matches(BreakPreset preset)
    {
        foreach (var kind in Kinds.All)
        {
            if (!IsEnabled(kind) || IntervalMinutes(kind) != preset.Interval(kind) || RestSeconds(kind) != preset.Rest(kind)) return false;
        }
        return true;
    }

    public void Apply(BreakPreset preset)
    {
        var now = DateTime.UtcNow;
        foreach (var kind in Kinds.All)
        {
            var i = (int)kind;
            enabled[i] = true;
            intervalMinutes[i] = preset.Interval(kind);
            restSeconds[i] = preset.Rest(kind);
            restEnds[i] = null;
            heldRest[i] = false;
            frozenRest[i] = null;
            lockFrozenRest[i] = null;
            if (IsPaused)
            {
                frozenCountdown[i] = Interval(kind);
                nextFire[i] = null;
            }
            else
            {
                frozenCountdown[i] = null;
                nextFire[i] = now.AddSeconds(Interval(kind));
            }
        }
        Tick = now;
        Persist();
        SyncPanel();
        Changed?.Invoke();
    }

    public void Pause(int minutes)
    {
        if (minutes <= 0) return;
        var now = DateTime.UtcNow;
        foreach (var kind in Kinds.All)
        {
            var i = (int)kind;
            if (restEnds[i] is { } end)
            {
                frozenRest[i] = FrozenRemain(end, now, kind);
                restEnds[i] = null;
            }
            else if (lockFrozenRest[i] is { } remain)
            {
                frozenRest[i] = remain;
                lockFrozenRest[i] = null;
            }
            else if (nextFire[i] is { } next)
            {
                frozenCountdown[i] = Math.Max(0, (next - now).TotalSeconds);
                nextFire[i] = null;
            }
        }
        pauseUntil = now.AddMinutes(minutes);
        Tick = now;
        Persist();
        SyncPanel();
        Changed?.Invoke();
    }

    public void Resume()
    {
        pauseUntil = null;
        ApplyFrozen(DateTime.UtcNow);
        Refresh();
        SyncPanel();
    }

    public void Reset(ReminderKind kind)
    {
        var i = (int)kind;
        var resting = IsResting(kind);
        ClearRest(kind);
        snoozeCount[i] = 0;
        if (penaltyEnabled && resting) RecordDodge(kind);
        ScheduleNext(kind, EffectiveInterval(kind));
        Tick = DateTime.UtcNow;
        Persist();
        SyncPanel();
        Changed?.Invoke();
    }

    /// <summary>热键：优先开始眼睛休息，眼睛关着时改为站立。已在休息则不动。到点不自动结束。</summary>
    public void BeginQuickRest()
    {
        var kind = IsEnabled(ReminderKind.Eyes) ? ReminderKind.Eyes : ReminderKind.Stand;
        if (!IsEnabled(kind) || IsResting(kind)) return;
        BeginRest(kind, userInitiated: true, holdsOpen: true);
    }

    public void BeginRest(ReminderKind kind, bool userInitiated, bool holdsOpen = false)
    {
        var i = (int)kind;
        if (!IsEnabled(kind) || IsPaused) return;
        if (!userInitiated && (screenLocked || IsQuiet(DateTime.Now))) return;
        if (!userInitiated && restEnds[i] != null) return;
        RotatePrompt(kind);
        var now = DateTime.UtcNow;
        restEnds[i] = now.AddSeconds(RestDuration(kind));
        nextFire[i] = null;
        frozenCountdown[i] = null;
        frozenRest[i] = null;
        lockFrozenRest[i] = null;
        heldRest[i] = holdsOpen;
        Tick = now;
        if (!userInitiated)
        {
            Notify?.Invoke(RestLine(kind), kind.Instruction());
            PlayChime();
        }
        Persist();
        SyncPanel();
        Changed?.Invoke();
    }

    public void FinishRest(ReminderKind kind, bool completed = false)
    {
        var i = (int)kind;
        var didFull = completed || (restEnds[i] != null && RestRemaining(kind) <= 0.2);
        if (penaltyEnabled)
        {
            if (didFull)
            {
                penaltyLevel[i] = 0;
            }
            else
            {
                if (!CanFinishRest(kind)) return;
                RecordDodge(kind);
            }
            snoozeCount[i] = 0;
        }
        ClearRest(kind);
        ScheduleNext(kind, EffectiveInterval(kind));
        Tick = DateTime.UtcNow;
        Persist();
        SyncPanel();
        Changed?.Invoke();
    }

    public void Snooze(ReminderKind kind, int minutes)
    {
        var i = (int)kind;
        if (!IsResting(kind)) return;
        if (penaltyEnabled)
        {
            if (!CanSnooze(kind)) return;
            snoozeCount[i] += 1;
            RecordDodge(kind);
        }
        ClearRest(kind);
        ScheduleNext(kind, Math.Max(1, minutes) * 60);
        Tick = DateTime.UtcNow;
        Persist();
        SyncPanel();
        Changed?.Invoke();
    }

    private double Interval(ReminderKind kind) => intervalMinutes[(int)kind] * 60.0;

    private double EffectiveInterval(ReminderKind kind)
    {
        var baseSeconds = Interval(kind);
        if (!penaltyEnabled) return baseSeconds;
        var level = Math.Min(4, penaltyLevel[(int)kind]);
        return Math.Max(60, baseSeconds * (1 - 0.2 * level));
    }

    private void RecordDodge(ReminderKind kind) => penaltyLevel[(int)kind] = Math.Min(4, penaltyLevel[(int)kind] + 1);

    private void ScheduleNext(ReminderKind kind, double delay)
    {
        var i = (int)kind;
        if (IsPaused)
        {
            frozenCountdown[i] = delay;
            nextFire[i] = null;
        }
        else
        {
            frozenCountdown[i] = null;
            nextFire[i] = DateTime.UtcNow.AddSeconds(delay);
        }
    }

    private void ClearRest(ReminderKind kind)
    {
        var i = (int)kind;
        restEnds[i] = null;
        heldRest[i] = false;
        frozenRest[i] = null;
        lockFrozenRest[i] = null;
    }

    private void RotatePrompt(ReminderKind kind)
    {
        var count = kind.Prompts().Length;
        var i = (int)kind;
        promptIndex[i] = promptIndex[i] is { } current ? (current + 1) % count : 0;
    }

    private double FrozenRemain(DateTime end, DateTime now, ReminderKind kind)
    {
        var remain = (end - now).TotalSeconds;
        return heldRest[(int)kind] ? Math.Max(0, remain) : Math.Max(1, remain);
    }

    private void ApplyFrozen(DateTime now)
    {
        foreach (var kind in Kinds.All)
        {
            var i = (int)kind;
            if (frozenRest[i] is { } rest)
            {
                restEnds[i] = now.AddSeconds(rest);
                frozenRest[i] = null;
            }
            else if (frozenCountdown[i] is { } count)
            {
                nextFire[i] = now.AddSeconds(count);
                frozenCountdown[i] = null;
            }
        }
    }

    private string RestSignature =>
        string.Join("|", Array.ConvertAll(Kinds.All, k => restEnds[(int)k] == null ? k.Key() + ":-" : k.Key() + ":rest"));

    private bool IsQuiet(DateTime local)
    {
        if (!quietEnabled || quietStartMinutes == quietEndMinutes) return false;
        var minute = local.Hour * 60 + local.Minute;
        if (quietStartMinutes < quietEndMinutes) return minute >= quietStartMinutes && minute < quietEndMinutes;
        return minute >= quietStartMinutes || minute < quietEndMinutes;
    }
}
