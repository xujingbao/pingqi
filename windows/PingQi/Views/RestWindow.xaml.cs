using System;
using System.Linq;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using PingQi.Core;
using PingQi.Platform;
using Forms = System.Windows.Forms;

namespace PingQi.Views;

/// <summary>一块屏幕上的全屏休息卡片。两项同时出现时共用一个倒计时，取还剩更久的那一项。</summary>
public partial class RestWindow : Window
{
    private const double RingSize = 240;
    private const double RingRadius = (RingSize - 3) / 2;

    private readonly AppModel model;
    private readonly System.Drawing.Rectangle bounds;
    private string? wallpaperKey;

    public RestWindow(AppModel model, Forms.Screen screen)
    {
        InitializeComponent();
        this.model = model;
        bounds = screen.Bounds;
        DeviceName = screen.DeviceName;
        IsPrimary = screen.Primary;
        Left = bounds.Left;
        Top = bounds.Top;
        SourceInitialized += (_, _) =>
        {
            Native.HideFromAltTab(this);
            Cover();
        };
        Loaded += (_, _) => Cover();
        DpiChanged += (_, _) => Dispatcher.BeginInvoke(Cover);
    }

    public string DeviceName { get; }

    public bool IsPrimary { get; }

    public void Cover() => Native.PlaceTopmost(this, bounds.Left, bounds.Top, bounds.Width, bounds.Height);

    public void Refresh()
    {
        var active = Kinds.All.Where(model.IsResting).ToArray();
        if (active.Length == 0) return;
        if (wallpaperKey != model.WallpaperKey)
        {
            wallpaperKey = model.WallpaperKey;
            Backdrop.Source = Wallpapers.Load(wallpaperKey, Math.Min(3840, bounds.Width));
        }
        BrandText.Text = string.Join("\u2009\u2009", Lang.S("屏憩", "PingQi").ToCharArray());

        var combined = active.Length > 1;
        var clockKind = active.OrderByDescending(model.RestRemaining).First();
        SingleTitle.Visibility = combined ? Visibility.Collapsed : Visibility.Visible;
        SingleBottom.Visibility = combined ? Visibility.Collapsed : Visibility.Visible;
        LeftScene.Visibility = combined ? Visibility.Visible : Visibility.Collapsed;
        RightScene.Visibility = combined ? Visibility.Visible : Visibility.Collapsed;

        if (combined)
        {
            Scene(active[0], LeftTitle, LeftInstruction, LeftActions);
            Scene(active[1], RightTitle, RightInstruction, RightActions);
        }
        else
        {
            var kind = active[0];
            SingleTitle.Text = model.RestLine(kind);
            SingleInstruction.Text = kind.Instruction();
            SingleActions.Refresh(model, kind, isDefault: true);
        }

        var remain = model.RestRemaining(clockKind);
        var total = model.RestDuration(clockKind);
        ClockText.Text = ClockFormat.Short(remain);
        Ring.Data = RingGeometry(total > 0 ? Math.Clamp(remain / total, 0, 1) : 0);
        var names = string.Join(Lang.Chinese ? "、" : ", ", active.Select(k => k.Title()));
        var words = ClockFormat.Words((int)remain);
        System.Windows.Automation.AutomationProperties.SetName(ClockText, Lang.Chinese ? $"{names}还剩 {words}" : $"{words} left for {names}");
    }

    public void Present()
    {
        Show();
        Cover();
        if (!IsPrimary) return;
        Activate();
        Native.ForceForeground(this);
        Focus();
    }

    private void Scene(ReminderKind kind, System.Windows.Controls.TextBlock title, System.Windows.Controls.TextBlock instruction, RestActions actions)
    {
        title.Text = model.RestLine(kind);
        instruction.Text = kind.Instruction();
        actions.Refresh(model, kind, isDefault: false);
    }

    private static Geometry? RingGeometry(double fraction)
    {
        var center = new Point(RingSize / 2, RingSize / 2);
        if (fraction <= 0.0001) return null;
        if (fraction >= 0.9999) return new EllipseGeometry(center, RingRadius, RingRadius);
        var angle = fraction * 2 * Math.PI;
        var start = new Point(center.X, center.Y - RingRadius);
        var end = new Point(center.X + RingRadius * Math.Sin(angle), center.Y - RingRadius * Math.Cos(angle));
        var figure = new PathFigure { StartPoint = start, IsClosed = false, IsFilled = false };
        figure.Segments.Add(new ArcSegment(end, new Size(RingRadius, RingRadius), 0, fraction > 0.5, SweepDirection.Clockwise, true));
        var geometry = new PathGeometry();
        geometry.Figures.Add(figure);
        geometry.Freeze();
        return geometry;
    }

    private void OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Escape) return;
        foreach (var kind in Kinds.All.Where(model.IsResting).ToArray())
        {
            model.Snooze(kind, 5);
        }
        e.Handled = true;
    }
}
