using System.Windows;
using System.Windows.Controls;
using PingQi.Core;

namespace PingQi.Views;

/// <summary>休息卡片上的按钮：休息好了、稍后 5 分钟、稍后 10 分钟，以及拖延提示。</summary>
public partial class RestActions : UserControl
{
    private AppModel? model;

    public RestActions()
    {
        InitializeComponent();
    }

    public ReminderKind Kind { get; private set; }

    public void Refresh(AppModel source, ReminderKind kind, bool isDefault)
    {
        model = source;
        Kind = kind;
        var canFinish = source.CanFinishRest(kind);
        var canSnooze = source.CanSnooze(kind);
        DoneButton.Content = canFinish ? Lang.S("休息好了", "Done") : Lang.S("未过半", "Not halfway");
        DoneButton.IsEnabled = canFinish;
        DoneButton.IsDefault = isDefault && canFinish;
        Later5.Content = Lang.S("稍后 5 分钟", "Later, 5 min");
        Later10.Content = Lang.S("稍后 10 分钟", "Later, 10 min");
        Later5.IsEnabled = canSnooze;
        Later10.IsEnabled = canSnooze;
        var note = source.PenaltyNote(kind);
        NoteText.Text = note ?? "";
        NoteText.Visibility = note == null ? Visibility.Collapsed : Visibility.Visible;
    }

    private void OnDone(object sender, RoutedEventArgs e) => model?.FinishRest(Kind);

    private void OnLater5(object sender, RoutedEventArgs e) => model?.Snooze(Kind, 5);

    private void OnLater10(object sender, RoutedEventArgs e) => model?.Snooze(Kind, 10);
}
