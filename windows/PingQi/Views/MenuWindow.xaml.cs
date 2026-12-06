using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using PingQi.Core;
using PingQi.Platform;
using Forms = System.Windows.Forms;

namespace PingQi.Views;

/// <summary>点托盘图标弹出的面板，相当于 macOS 菜单栏里的窗口。</summary>
public partial class MenuWindow : Window
{
    private readonly AppModel model;
    private readonly Action openSettings;
    private readonly Action quit;
    private DateTime hiddenAt = DateTime.MinValue;

    public MenuWindow(AppModel model, Action openSettings, Action quit)
    {
        InitializeComponent();
        this.model = model;
        this.openSettings = openSettings;
        this.quit = quit;
        EyesCard.Bind(model, ReminderKind.Eyes);
        StandCard.Bind(model, ReminderKind.Stand);
        Palette.Apply(this, model.Theme);
        SourceInitialized += (_, _) => Native.HideFromAltTab(this);
    }

    /// <summary>托盘左键：没开就在图标附近打开，开着就收起。</summary>
    public void Toggle()
    {
        if (IsVisible)
        {
            Hide();
            return;
        }
        if ((DateTime.UtcNow - hiddenAt).TotalMilliseconds < 300) return;
        Palette.Apply(this, model.Theme);
        Refresh();
        Show();
        UpdateLayout();
        PlaceNearCursor();
        Activate();
        Native.ForceForeground(this);
    }

    public void Refresh()
    {
        if (!IsVisible && IsLoaded) return;
        TitleText.Text = Lang.S("屏憩", "PingQi");
        SubtitleText.Text = model.HeaderSubtitle;
        PauseButton.Content = model.IsPaused ? Lang.S("继续", "Resume") : Lang.S("暂停 ▾", "Pause ▾");
        Pause15.Header = Lang.S("15 分钟", "15 minutes");
        Pause30.Header = Lang.S("30 分钟", "30 minutes");
        Pause60.Header = Lang.S("1 小时", "1 hour");
        Pause120.Header = Lang.S("2 小时", "2 hours");
        EyesCard.Refresh();
        StandCard.Refresh();

        var updates = UpdateCenter.Shared;
        if (updates.State == UpdateState.Available)
        {
            UpdateButton.Content = Lang.Chinese ? $"有新版本 {updates.LatestVersion}" : $"Version {updates.LatestVersion} is available";
            UpdateButton.Visibility = Visibility.Visible;
        }
        else
        {
            UpdateButton.Visibility = Visibility.Collapsed;
        }
        SettingsButton.Content = Lang.S("设置…", "Settings…");
        HintText.Text = Lang.Chinese ? $"{HotKey.Label} 休息" : $"{HotKey.Label} rest";
        HintText.ToolTip = Lang.S("立刻开始休息", "Start a rest now");
        QuitButton.Content = Lang.S("退出", "Quit");
    }

    public void ApplyTheme() => Palette.Apply(this, model.Theme);

    private void PlaceNearCursor()
    {
        var cursor = Forms.Cursor.Position;
        var area = Forms.Screen.FromPoint(cursor).WorkingArea;
        var dpi = VisualTreeHelper.GetDpi(this);
        var width = (int)Math.Ceiling(ActualWidth * dpi.DpiScaleX);
        var height = (int)Math.Ceiling(ActualHeight * dpi.DpiScaleY);
        const int gap = 8;
        var x = Math.Clamp(cursor.X - width / 2, area.Left + gap, Math.Max(area.Left + gap, area.Right - width - gap));
        var y = cursor.Y > area.Top + area.Height / 2 ? area.Bottom - height - gap : area.Top + gap;
        Native.Place(this, x, y, width, height);
    }

    private void OnDeactivated(object? sender, EventArgs e)
    {
        if (PauseMenu.IsOpen) return;
        hiddenAt = DateTime.UtcNow;
        Hide();
    }

    private void OnPause(object sender, RoutedEventArgs e)
    {
        if (model.IsPaused)
        {
            model.Resume();
            return;
        }
        PauseMenu.PlacementTarget = PauseButton;
        PauseMenu.Placement = System.Windows.Controls.Primitives.PlacementMode.Bottom;
        PauseMenu.IsOpen = true;
    }

    private void OnPauseChoice(object sender, RoutedEventArgs e)
    {
        if (sender is MenuItem { Tag: string raw } && int.TryParse(raw, out var minutes)) model.Pause(minutes);
    }

    private void OnUpdate(object sender, RoutedEventArgs e) => UpdateCenter.Shared.OpenDownload();

    private void OnSettings(object sender, RoutedEventArgs e)
    {
        Hide();
        openSettings();
    }

    private void OnQuit(object sender, RoutedEventArgs e) => quit();
}
