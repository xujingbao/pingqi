using System.Threading;
using System.Windows;
using Microsoft.Win32;
using PingQi.Core;
using PingQi.Platform;
using PingQi.Views;

namespace PingQi;

/// <summary>托盘应用入口：没有主窗口，只有通知区域图标、面板、设置和休息卡片。</summary>
public partial class App : Application
{
    private Mutex? single;
    private TrayIcon? tray;
    private HotKey? hotKey;
    private MenuWindow? menu;
    private SettingsWindow? settings;
    private readonly RestPanels panels = new();

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        single = new Mutex(true, @"Local\PingQi.Windows", out var first);
        if (!first)
        {
            Shutdown();
            return;
        }

        var model = AppModel.Shared;
        model.SyncPanels = panels.Sync;
        menu = new MenuWindow(model, OpenSettings, Quit);
        tray = new TrayIcon(model, () => menu.Toggle(), OpenSettings, Quit);
        model.Notify = (title, body) => tray.ShowNotice(title, body);
        model.Changed += OnModelChanged;
        UpdateCenter.Shared.Changed += OnModelChanged;
        SystemEvents.UserPreferenceChanged += OnPreferenceChanged;

        model.Start();
        hotKey = new HotKey(model.BeginQuickRest);
        hotKey.Install();
        UpdateCenter.Shared.Check(reportFailure: false);
    }

    protected override void OnExit(ExitEventArgs e)
    {
        SystemEvents.UserPreferenceChanged -= OnPreferenceChanged;
        hotKey?.Dispose();
        tray?.Dispose();
        AppModel.Shared.Stop();
        single?.Dispose();
        base.OnExit(e);
    }

    private void OnModelChanged()
    {
        tray?.Update();
        if (menu is { IsVisible: true }) menu.Refresh();
        settings?.Refresh();
    }

    private void OnPreferenceChanged(object sender, UserPreferenceChangedEventArgs e)
    {
        if (e.Category != UserPreferenceCategory.General) return;
        Dispatcher.BeginInvoke(() =>
        {
            menu?.ApplyTheme();
            settings?.ApplyTheme();
        });
    }

    private void OpenSettings()
    {
        if (settings == null)
        {
            settings = new SettingsWindow(AppModel.Shared);
            settings.Closed += (_, _) => settings = null;
        }
        settings.Show();
        if (settings.WindowState == WindowState.Minimized) settings.WindowState = WindowState.Normal;
        settings.Activate();
    }

    private void Quit()
    {
        panels.Hide();
        Shutdown();
    }
}
