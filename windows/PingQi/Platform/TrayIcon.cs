using System;
using System.Drawing;
using PingQi.Core;
using Forms = System.Windows.Forms;

namespace PingQi.Platform;

/// <summary>任务栏通知区域里的屏憩。左键开面板，右键开菜单。</summary>
public sealed class TrayIcon : IDisposable
{
    private readonly Forms.NotifyIcon icon;
    private readonly Forms.ContextMenuStrip menu = new();
    private readonly AppModel model;
    private readonly Action openPanel;
    private readonly Action openSettings;
    private readonly Action quit;

    public TrayIcon(AppModel model, Action openPanel, Action openSettings, Action quit)
    {
        this.model = model;
        this.openPanel = openPanel;
        this.openSettings = openSettings;
        this.quit = quit;
        icon = new Forms.NotifyIcon
        {
            Icon = LoadIcon(),
            Text = Lang.S("屏憩", "PingQi"),
            ContextMenuStrip = menu,
            Visible = true,
        };
        icon.MouseClick += (_, e) =>
        {
            if (e.Button == Forms.MouseButtons.Left) this.openPanel();
        };
        menu.Opening += (_, _) => BuildMenu();
        BuildMenu();
    }

    public void Update()
    {
        var text = model.TrayText;
        if (text.Length > 63) text = text[..63];
        if (icon.Text != text) icon.Text = text;
    }

    public void ShowNotice(string title, string body)
    {
        icon.ShowBalloonTip(6000, title, body, Forms.ToolTipIcon.None);
    }

    public void Dispose()
    {
        icon.Visible = false;
        icon.Dispose();
        menu.Dispose();
    }

    private void BuildMenu()
    {
        menu.Items.Clear();
        var rest = new Forms.ToolStripMenuItem(Lang.S("现在休息", "Rest now"), null, (_, _) => model.BeginQuickRest())
        {
            ShortcutKeyDisplayString = HotKey.Label,
            Enabled = !model.IsPaused && (model.IsEnabled(ReminderKind.Eyes) || model.IsEnabled(ReminderKind.Stand)),
        };
        menu.Items.Add(rest);
        if (model.IsPaused)
        {
            menu.Items.Add(Lang.S("继续", "Resume"), null, (_, _) => model.Resume());
        }
        else
        {
            var pause = new Forms.ToolStripMenuItem(Lang.S("暂停", "Pause"));
            pause.DropDownItems.Add(Lang.S("15 分钟", "15 minutes"), null, (_, _) => model.Pause(15));
            pause.DropDownItems.Add(Lang.S("30 分钟", "30 minutes"), null, (_, _) => model.Pause(30));
            pause.DropDownItems.Add(Lang.S("1 小时", "1 hour"), null, (_, _) => model.Pause(60));
            pause.DropDownItems.Add(Lang.S("2 小时", "2 hours"), null, (_, _) => model.Pause(120));
            menu.Items.Add(pause);
        }
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add(Lang.S("打开面板", "Open panel"), null, (_, _) => openPanel());
        menu.Items.Add(Lang.S("设置…", "Settings…"), null, (_, _) => openSettings());
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add(Lang.S("退出", "Quit"), null, (_, _) => quit());
    }

    private static Icon LoadIcon()
    {
        var resource = System.Windows.Application.GetResourceStream(new Uri("pack://application:,,,/Assets/PingQi.ico"));
        if (resource == null) return SystemIcons.Application;
        using var stream = resource.Stream;
        return new Icon(stream, Forms.SystemInformation.SmallIconSize);
    }
}
