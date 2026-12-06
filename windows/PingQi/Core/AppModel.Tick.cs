using System;

namespace PingQi.Core;

public sealed partial class AppModel
{
    public void Refresh()
    {
        var now = DateTime.UtcNow;
        var before = RestSignature;
        Tick = now;
        var changed = false;

        if (pauseUntil is { } until && now >= until)
        {
            pauseUntil = null;
            ApplyFrozen(now);
            changed = true;
        }
        if (IsPaused)
        {
            if (changed) Persist();
            if (RestSignature != before) SyncPanel();
            Changed?.Invoke();
            return;
        }
        if (screenLocked)
        {
            foreach (var kind in Kinds.All)
            {
                var i = (int)kind;
                if (restEnds[i] is not { } end) continue;
                lockFrozenRest[i] = FrozenRemain(end, now, kind);
                restEnds[i] = null;
                changed = true;
            }
            if (changed) Persist();
            SyncPanel();
            Changed?.Invoke();
            return;
        }

        foreach (var kind in Kinds.All)
        {
            if (!IsEnabled(kind)) continue;
            var i = (int)kind;
            if (restEnds[i] is { } end)
            {
                if (now >= end && !heldRest[i]) FinishRest(kind, completed: true);
                continue;
            }
            if (IsQuiet(DateTime.Now)) continue;
            if (nextFire[i] is { } next)
            {
                if (now < next) continue;
                // 离开太久就重新计时，避免一回来就弹出。
                if ((now - next).TotalSeconds > Interval(kind))
                {
                    nextFire[i] = now.AddSeconds(Interval(kind));
                    changed = true;
                }
                else
                {
                    BeginRest(kind, userInitiated: false);
                }
            }
            else if (frozenCountdown[i] == null && frozenRest[i] == null && lockFrozenRest[i] == null)
            {
                nextFire[i] = now.AddSeconds(Interval(kind));
                changed = true;
            }
        }

        if (changed) Persist();
        if (Array.Exists(Kinds.All, IsResting) || RestSignature != before) SyncPanel();
        Changed?.Invoke();
    }

    public void SetScreenLocked(bool locked)
    {
        if (locked == screenLocked) return;
        screenLocked = locked;
        var now = DateTime.UtcNow;
        Tick = now;
        foreach (var kind in Kinds.All)
        {
            var i = (int)kind;
            if (locked && restEnds[i] is { } end)
            {
                lockFrozenRest[i] = FrozenRemain(end, now, kind);
                restEnds[i] = null;
            }
            else if (!locked && lockFrozenRest[i] is { } remain)
            {
                restEnds[i] = now.AddSeconds(remain);
                lockFrozenRest[i] = null;
            }
        }
        Persist();
        if (!locked) Refresh();
        SyncPanel();
        Changed?.Invoke();
    }
}
