using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using PingQi.Core;

namespace PingQi.Views;

/// <summary>面板里的一项提醒：开关、剩余时间、现在开始与重置。</summary>
public partial class ReminderCard : UserControl
{
    private AppModel? model;
    private ReminderKind kind;

    public ReminderCard()
    {
        InitializeComponent();
    }

    public void Bind(AppModel source, ReminderKind reminder)
    {
        model = source;
        kind = reminder;
        IconPath.Data = KindIcon.For(reminder);
        Refresh();
    }

    public void Refresh()
    {
        if (model == null) return;
        var on = model.IsEnabled(kind);
        var resting = model.IsResting(kind);
        var accent = model.Skin.Brush(kind);

        Root.Background = model.Skin.Brush(kind, on ? 0.09 : 0.04);
        IconBack.Fill = model.Skin.Brush(kind, 0.16);
        IconPath.Stroke = accent;
        TitleText.Text = kind.Title();
        ScheduleText.Text = model.ScheduleLine(kind);
        EnabledBox.IsChecked = on;
        EnabledBox.ToolTip = kind.Title();
        PhaseText.Text = model.PhaseLabel(kind);
        PrimaryText.Text = model.PrimaryLabel(kind);
        PrimaryText.FontSize = on ? 26 : 17;
        if (resting)
        {
            PrimaryText.Foreground = accent;
        }
        else
        {
            PrimaryText.SetResourceReference(TextBlock.ForegroundProperty, "PqText");
        }

        MainButton.Content = resting
            ? (model.CanFinishRest(kind) ? Lang.S("结束", "End") : Lang.S("未过半", "Not halfway"))
            : Lang.S("现在开始", "Start now");
        MainButton.IsEnabled = on && !model.IsPaused && (!resting || model.CanFinishRest(kind));
        MainButton.Foreground = accent;
        ResetButton.Content = Lang.S("重置", "Reset");
        ResetButton.IsEnabled = on;
        ResetButton.Foreground = accent;
    }

    private void OnToggle(object sender, RoutedEventArgs e)
    {
        model?.SetEnabled(kind, EnabledBox.IsChecked == true);
    }

    private void OnMain(object sender, RoutedEventArgs e)
    {
        if (model == null) return;
        if (model.IsResting(kind))
        {
            model.FinishRest(kind);
        }
        else
        {
            model.BeginRest(kind, userInitiated: true, holdsOpen: true);
        }
    }

    private void OnReset(object sender, RoutedEventArgs e) => model?.Reset(kind);
}
