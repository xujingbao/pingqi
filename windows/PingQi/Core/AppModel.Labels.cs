using System;
using System.Linq;

namespace PingQi.Core;

public sealed partial class AppModel
{
    public string HeaderSubtitle
    {
        get
        {
            if (IsPaused && pauseUntil is { } until)
            {
                var time = until.ToLocalTime().ToString("HH:mm");
                return Lang.Chinese ? $"暂停到 {time}" : $"Paused until {time}";
            }
            if (!IsEnabled(ReminderKind.Eyes) && !IsEnabled(ReminderKind.Stand)) return Lang.S("两个提醒都关着", "Both reminders are off");
            if (screenLocked) return Lang.S("锁屏时先不弹出", "Waiting while the screen is locked");
            if (IsQuiet(DateTime.Now)) return Lang.S("免打扰中，到点不弹出", "Do Not Disturb. Nothing pops up");
            return Lang.S("到点会弹出休息卡片", "A rest card appears when it’s time");
        }
    }

    /// <summary>托盘图标的提示文字，相当于 macOS 菜单栏上的时间。</summary>
    public string TrayText
    {
        get
        {
            var name = Lang.S("屏憩", "PingQi");
            if (!IsEnabled(ReminderKind.Eyes) && !IsEnabled(ReminderKind.Stand)) return Lang.S("屏憩 · 提醒已关闭", "PingQi · reminders off");
            if (IsPaused) return Lang.S("屏憩 · 已暂停", "PingQi · paused");
            if (RestingPriority is { } resting)
            {
                var left = ClockFormat.Menu(RestRemaining(resting), precise: true);
                return Lang.Chinese ? $"{name} · {resting.Title()}还剩 {left}" : $"{name} · {left} left in {resting.Title()}";
            }
            if (UpcomingPriority is { } upcoming)
            {
                var wait = ClockFormat.Menu(TimeUntil(upcoming), precise: false);
                return Lang.Chinese ? $"{name} · 距离{upcoming.Title()} {wait}" : $"{name} · {upcoming.Title()} in {wait}";
            }
            return name;
        }
    }

    public string PhaseLabel(ReminderKind kind)
    {
        if (!IsEnabled(kind)) return Lang.S("未开启", "Off");
        if (IsPaused) return Lang.S("已暂停", "Paused");
        if (IsResting(kind)) return Lang.S("正在休息", "Resting");
        if (screenLocked) return Lang.S("锁屏后继续", "After unlock");
        if (IsQuiet(DateTime.Now)) return Lang.S("免打扰中", "Do Not Disturb");
        return Lang.S("距离下次", "Until next");
    }

    public string PrimaryLabel(ReminderKind kind)
    {
        var i = (int)kind;
        if (!IsEnabled(kind)) return Lang.S("已关闭", "Off");
        if (IsResting(kind)) return ClockFormat.Short(RestRemaining(kind));
        if (IsPaused)
        {
            if (frozenRest[i] is { } rest) return ClockFormat.Short(rest);
            if (frozenCountdown[i] is { } count) return ClockFormat.Short(count);
            return Lang.S("暂停", "Paused");
        }
        return nextFire[i] != null ? ClockFormat.Short(TimeUntil(kind)) : "--:--";
    }

    public string ScheduleLine(ReminderKind kind)
    {
        var minutes = Math.Max(1, (int)Math.Round(EffectiveInterval(kind) / 60));
        var restWords = ClockFormat.Words((int)Math.Round(RestDuration(kind)));
        var line = Lang.Chinese
            ? $"每 {minutes} 分钟 · {kind.RestVerb()} {restWords}"
            : $"Every {minutes} min · {kind.RestVerb()} {restWords}";
        var level = penaltyLevel[(int)kind];
        if (penaltyEnabled && level > 0)
        {
            return Lang.Chinese ? $"{line} · 拖延 {level}" : $"{line} · postponed {level}";
        }
        return line;
    }

    public string? PenaltyNote(ReminderKind kind)
    {
        if (!IsResting(kind)) return null;
        if (heldRest[(int)kind] && RestRemaining(kind) <= 0) return Lang.S("时间到了，自己结束", "Time is up. End it yourself.");
        if (!penaltyEnabled) return null;
        if (!CanFinishRest(kind)) return Lang.S("过半才能结束", "End it after halfway");
        if (!CanSnooze(kind)) return Lang.S("这轮不能再稍后", "This round can’t be postponed again");
        var level = penaltyLevel[(int)kind];
        if (level > 0)
        {
            return Lang.Chinese
                ? $"拖延 {level} 次，下次更早、休息更长"
                : $"Postponed {level} time{(level == 1 ? "" : "s")}. The next one comes sooner and lasts longer.";
        }
        return Lang.S("稍后或提前结束会让下次更早、休息更长", "Postponing or ending early makes the next one sooner and longer.");
    }

    public string RestLine(ReminderKind kind)
    {
        var lines = kind.Prompts();
        if (promptIndex[(int)kind] is { } index && index >= 0 && index < lines.Length) return lines[index];
        return kind.OverlayTitle();
    }

    private ReminderKind? RestingPriority =>
        Kinds.All.Where(IsResting).OrderBy(RestRemaining).Select(k => (ReminderKind?)k).FirstOrDefault();

    private ReminderKind? UpcomingPriority =>
        Kinds.All
            .Where(k => IsEnabled(k) && !IsResting(k) && (nextFire[(int)k] != null || (IsPaused && frozenCountdown[(int)k] != null)))
            .OrderBy(TimeUntil)
            .Select(k => (ReminderKind?)k)
            .FirstOrDefault();

    private double TimeUntil(ReminderKind kind)
    {
        var i = (int)kind;
        if (IsPaused && frozenCountdown[i] is { } frozen) return frozen;
        return nextFire[i] is { } next ? Math.Max(0, (next - Tick).TotalSeconds) : 0;
    }
}
