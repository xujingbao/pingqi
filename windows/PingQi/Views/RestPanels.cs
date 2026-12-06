using System.Collections.Generic;
using System.Linq;
using Microsoft.Win32;
using PingQi.Core;
using Forms = System.Windows.Forms;

namespace PingQi.Views;

/// <summary>每块屏幕各放一张休息卡片。屏幕变化时重新铺。</summary>
public sealed class RestPanels
{
    private readonly List<RestWindow> windows = new();
    private AppModel? model;

    public RestPanels()
    {
        SystemEvents.DisplaySettingsChanged += (_, _) =>
            System.Windows.Application.Current?.Dispatcher.BeginInvoke(ScreensChanged);
    }

    public void Sync(AppModel source)
    {
        model = source;
        if (!Kinds.All.Any(source.IsResting))
        {
            Hide();
            return;
        }
        var fresh = Ensure(source);
        foreach (var window in windows) window.Refresh();
        if (!fresh) return;
        foreach (var window in windows.OrderBy(w => w.IsPrimary)) window.Present();
    }

    public void Hide()
    {
        foreach (var window in windows) window.Close();
        windows.Clear();
    }

    private bool Ensure(AppModel source)
    {
        var screens = Forms.Screen.AllScreens;
        if (windows.Count == screens.Length && windows.Select(w => w.DeviceName).SequenceEqual(screens.Select(s => s.DeviceName)))
        {
            return false;
        }
        Hide();
        windows.AddRange(screens.Select(screen => new RestWindow(source, screen)));
        return true;
    }

    private void ScreensChanged()
    {
        if (windows.Count == 0 || model == null) return;
        Hide();
        Sync(model);
    }
}
