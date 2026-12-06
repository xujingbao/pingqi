using System;
using System.Windows;
using System.Windows.Threading;
using Microsoft.Win32;

namespace PingQi.Core;

/// <summary>两项提醒的计时、休息与设置。只在 UI 线程上使用。</summary>
public sealed partial class AppModel
{
    public static AppModel Shared { get; } = new();

    /// <summary>每秒一次，以及状态变化时。界面据此刷新。</summary>
    public event Action? Changed;

    /// <summary>休息开始、结束或画面需要更新时调用，由界面层放上全屏卡片。</summary>
    public Action<AppModel>? SyncPanels { get; set; }

    /// <summary>定时休息开始时发系统通知。</summary>
    public Action<string, string>? Notify { get; set; }

    private readonly bool[] enabled = { true, true };
    private readonly int[] intervalMinutes = { 20, 45 };
    private readonly int[] restSeconds = { 20, 120 };
    private readonly int[] penaltyLevel = new int[2];
    private readonly int[] snoozeCount = new int[2];
    private readonly bool[] heldRest = new bool[2];
    private readonly int?[] promptIndex = new int?[2];
    private readonly DateTime?[] nextFire = new DateTime?[2];
    private readonly DateTime?[] restEnds = new DateTime?[2];
    private readonly double?[] frozenCountdown = new double?[2];
    private readonly double?[] frozenRest = new double?[2];
    private readonly double?[] lockFrozenRest = new double?[2];
    private DateTime? pauseUntil;
    private bool screenLocked;
    private bool suppressPersist = true;
    private bool started;
    private DispatcherTimer? timer;

    private bool soundEnabled = true;
    private bool quietEnabled;
    private int quietStartMinutes = 22 * 60;
    private int quietEndMinutes = 8 * 60;
    private bool penaltyEnabled = true;
    private string wallpaperKey = Wallpapers.DefaultKey;
    private ThemeChoice theme = ThemeChoice.System;
    private AppSkin skin = AppSkin.Ink;

    public DateTime Tick { get; private set; } = DateTime.UtcNow;

    private AppModel()
    {
        Load();
        Normalize();
        suppressPersist = false;
        Persist();
    }

    public bool SoundEnabled
    {
        get => soundEnabled;
        set { if (soundEnabled == value) return; soundEnabled = value; Persist(); Changed?.Invoke(); }
    }

    public bool QuietEnabled
    {
        get => quietEnabled;
        set { if (quietEnabled == value) return; quietEnabled = value; Persist(); Changed?.Invoke(); }
    }

    public int QuietStartMinutes
    {
        get => quietStartMinutes;
        set { var v = Limits.DayMinutes.Clamp(value); if (v == quietStartMinutes) return; quietStartMinutes = v; Persist(); Changed?.Invoke(); }
    }

    public int QuietEndMinutes
    {
        get => quietEndMinutes;
        set { var v = Limits.DayMinutes.Clamp(value); if (v == quietEndMinutes) return; quietEndMinutes = v; Persist(); Changed?.Invoke(); }
    }

    public bool PenaltyEnabled
    {
        get => penaltyEnabled;
        set { if (penaltyEnabled == value) return; penaltyEnabled = value; Persist(); Changed?.Invoke(); }
    }

    public string WallpaperKey
    {
        get => wallpaperKey;
        set { if (wallpaperKey == value) return; wallpaperKey = value; Persist(); Changed?.Invoke(); }
    }

    public ThemeChoice Theme
    {
        get => theme;
        set { if (theme == value) return; theme = value; Persist(); Changed?.Invoke(); }
    }

    public AppSkin Skin
    {
        get => skin;
        set { if (skin == value) return; skin = value; Persist(); Changed?.Invoke(); }
    }

    public LanguageChoice LanguageChoice
    {
        get => Lang.Choice;
        set { if (Lang.Choice == value) return; Lang.Choice = value; Persist(); Changed?.Invoke(); }
    }

    public bool IsEnabled(ReminderKind kind) => enabled[(int)kind];

    public int IntervalMinutes(ReminderKind kind) => intervalMinutes[(int)kind];

    public int RestSeconds(ReminderKind kind) => restSeconds[(int)kind];

    public void SetEnabled(ReminderKind kind, bool isOn)
    {
        var i = (int)kind;
        if (enabled[i] == isOn) return;
        enabled[i] = isOn;
        if (isOn)
        {
            if (nextFire[i] == null && restEnds[i] == null && !IsPaused)
            {
                nextFire[i] = DateTime.UtcNow.AddSeconds(Interval(kind));
            }
        }
        else
        {
            ClearRest(kind);
            nextFire[i] = null;
            frozenCountdown[i] = null;
            SyncPanel();
        }
        Persist();
        Changed?.Invoke();
    }

    public void SetIntervalMinutes(ReminderKind kind, int value)
    {
        var i = (int)kind;
        var next = Limits.Interval(kind).Clamp(value);
        if (next == intervalMinutes[i]) return;
        intervalMinutes[i] = next;
        if (nextFire[i] is { } fire && (fire - DateTime.UtcNow).TotalSeconds > Interval(kind))
        {
            nextFire[i] = DateTime.UtcNow.AddSeconds(Interval(kind));
        }
        if (frozenCountdown[i] is { } frozen && frozen > Interval(kind))
        {
            frozenCountdown[i] = Interval(kind);
        }
        Persist();
        Changed?.Invoke();
    }

    public void SetRestSeconds(ReminderKind kind, int value)
    {
        var i = (int)kind;
        var next = Limits.Rest(kind).Clamp(value);
        if (next == restSeconds[i]) return;
        restSeconds[i] = next;
        if (restEnds[i] is { } end && (end - DateTime.UtcNow).TotalSeconds > RestDuration(kind))
        {
            restEnds[i] = DateTime.UtcNow.AddSeconds(RestDuration(kind));
        }
        Persist();
        Changed?.Invoke();
    }

    public void Start()
    {
        if (started) return;
        started = true;
        SystemEvents.SessionSwitch += OnSessionSwitch;
        SystemEvents.PowerModeChanged += OnPowerModeChanged;
        timer = new DispatcherTimer(TimeSpan.FromSeconds(1), DispatcherPriority.Normal, (_, _) => Refresh(), Dispatcher.CurrentDispatcher);
        timer.Start();
        Refresh();
    }

    public void Stop()
    {
        SystemEvents.SessionSwitch -= OnSessionSwitch;
        SystemEvents.PowerModeChanged -= OnPowerModeChanged;
        timer?.Stop();
        Persist();
    }

    private void OnSessionSwitch(object? sender, SessionSwitchEventArgs e)
    {
        var locked = e.Reason switch
        {
            SessionSwitchReason.SessionLock or SessionSwitchReason.ConsoleDisconnect or SessionSwitchReason.RemoteDisconnect => true,
            SessionSwitchReason.SessionUnlock or SessionSwitchReason.ConsoleConnect or SessionSwitchReason.RemoteConnect => false,
            _ => (bool?)null,
        };
        if (locked is { } value) OnUi(() => SetScreenLocked(value));
    }

    private void OnPowerModeChanged(object? sender, PowerModeChangedEventArgs e)
    {
        if (e.Mode == PowerModes.Suspend) OnUi(Persist);
        if (e.Mode == PowerModes.Resume) OnUi(Refresh);
    }

    private static void OnUi(Action action)
    {
        Application.Current?.Dispatcher.BeginInvoke(action);
    }

    private void SyncPanel() => SyncPanels?.Invoke(this);

    private void PlayChime()
    {
        if (!soundEnabled) return;
        System.Media.SystemSounds.Asterisk.Play();
    }
}
