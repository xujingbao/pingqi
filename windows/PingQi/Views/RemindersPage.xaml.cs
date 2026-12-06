using System;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using PingQi.Core;
using PingQi.Platform;

namespace PingQi.Views;

/// <summary>设置里的「提醒」页。</summary>
public partial class RemindersPage : UserControl
{
    private static readonly LanguageChoice[] Languages = { LanguageChoice.System, LanguageChoice.Zh, LanguageChoice.En };

    private AppModel? model;
    private bool updating;
    private bool? chinese;
    private string? skinSignature;
    private string? presetSignature;

    public RemindersPage()
    {
        InitializeComponent();
        foreach (var box in new[] { StartHour, EndHour }) box.ItemsSource = Enumerable.Range(0, 24).Select(h => h.ToString("00")).ToList();
        foreach (var box in new[] { StartMinute, EndMinute }) box.ItemsSource = Enumerable.Range(0, 60).Select(m => m.ToString("00")).ToList();
    }

    public void Bind(AppModel source)
    {
        model = source;
        EyesInterval.Range = Limits.EyesInterval;
        EyesRest.Range = Limits.EyesRest;
        StandInterval.Range = Limits.StandInterval;
        StandRest.Range = Limits.StandRest;
        EyesInterval.Committed += v => source.SetIntervalMinutes(ReminderKind.Eyes, v);
        EyesRest.Committed += v => source.SetRestSeconds(ReminderKind.Eyes, v);
        StandInterval.Committed += v => source.SetIntervalMinutes(ReminderKind.Stand, v);
        StandRest.Committed += v => source.SetRestSeconds(ReminderKind.Stand, v);
    }

    public void Refresh()
    {
        if (model == null) return;
        updating = true;
        if (chinese != Lang.Chinese)
        {
            chinese = Lang.Chinese;
            Localize();
        }
        LanguageBox.SelectedIndex = Array.IndexOf(Languages, model.LanguageChoice);
        ThemeBox.SelectedIndex = Array.IndexOf(Themes.All, model.Theme);
        BuildSkins();

        var eyesOn = model.IsEnabled(ReminderKind.Eyes);
        var standOn = model.IsEnabled(ReminderKind.Stand);
        EyesEnabled.IsChecked = eyesOn;
        EyesInterval.SetValue(model.IntervalMinutes(ReminderKind.Eyes));
        EyesRest.SetValue(model.RestSeconds(ReminderKind.Eyes));
        EyesInterval.IsEnabled = EyesRest.IsEnabled = eyesOn;
        EyesPreview.IsEnabled = eyesOn && !model.IsPaused;
        StandEnabled.IsChecked = standOn;
        StandInterval.SetValue(model.IntervalMinutes(ReminderKind.Stand));
        StandRest.SetValue(model.RestSeconds(ReminderKind.Stand));
        StandInterval.IsEnabled = StandRest.IsEnabled = standOn;
        StandPreview.IsEnabled = standOn && !model.IsPaused;

        PenaltyBox.IsChecked = model.PenaltyEnabled;
        PenaltyNote.Visibility = model.PenaltyEnabled ? Visibility.Visible : Visibility.Collapsed;
        SoundBox.IsChecked = model.SoundEnabled;
        QuietBox.IsChecked = model.QuietEnabled;
        QuietRows.Visibility = model.QuietEnabled ? Visibility.Visible : Visibility.Collapsed;
        StartHour.SelectedIndex = model.QuietStartMinutes / 60;
        StartMinute.SelectedIndex = model.QuietStartMinutes % 60;
        EndHour.SelectedIndex = model.QuietEndMinutes / 60;
        EndMinute.SelectedIndex = model.QuietEndMinutes % 60;
        QuietSameNote.Visibility = model.QuietStartMinutes == model.QuietEndMinutes ? Visibility.Visible : Visibility.Collapsed;
        LoginBox.IsChecked = LoginItem.IsEnabled;
        LoginNote.Text = LoginItem.LastError ?? "";
        LoginNote.Visibility = LoginItem.LastError == null ? Visibility.Collapsed : Visibility.Visible;
        BuildPresets();
        updating = false;
    }

    private void Localize()
    {
        LanguageLabel.Text = Lang.S("语言", "Language");
        LanguageBox.ItemsSource = new[] { Lang.S("跟随系统", "System"), "中文", "English" };
        ThemeLabel.Text = Lang.S("主题", "Theme");
        ThemeBox.ItemsSource = Themes.All.Select(Themes.Name).ToList();
        SkinLabel.Text = Lang.S("皮肤", "Skin");
        IntroText.Text = Lang.S(
            $"通知区域里的屏憩按你设的间隔提醒。眼睛看远处，人站起来走一走。按 {HotKey.Label} 立刻开始休息，到点不会自己关掉。",
            $"PingQi in the notification area reminds you on the intervals you set. Look far, then stand and walk. {HotKey.Label} starts a rest now, and it does not close itself when time is up.");

        EyesHeader.Text = Lang.S("眼睛休息", "Eye rest");
        EyesEnabled.Content = Lang.S("开启眼睛休息", "Eye rest");
        EyesInterval.SetLabels(Lang.S("间隔", "Interval"), Lang.S("分钟", "min"));
        EyesRest.SetLabels(Lang.S("放松", "Rest"), Lang.S("秒", "sec"));
        EyesPreview.Content = Lang.S("现在预览", "Preview now");
        EyesFooter.Text = Lang.S("看向约 6 米外。默认 20 分钟一次，放松 20 秒。", "Look about 6 meters away. Every 20 minutes, rest for 20 seconds.");

        StandHeader.Text = Lang.S("站起来活动", "Stand and move");
        StandEnabled.Content = Lang.S("开启站立活动", "Stand and move");
        StandInterval.SetLabels(Lang.S("间隔", "Interval"), Lang.S("分钟", "min"));
        StandRest.SetLabels(Lang.S("活动", "Move"), Lang.S("秒", "sec"));
        StandPreview.Content = Lang.S("现在预览", "Preview now");
        StandFooter.Text = Lang.S("离开椅子走动。默认 45 分钟一次，活动 2 分钟。", "Leave the chair and walk. Every 45 minutes, move for 2 minutes.");

        RemindHeader.Text = Lang.S("提醒", "Reminders");
        PenaltyBox.Content = Lang.S("拖延惩罚", "Postponement");
        PenaltyNote.Text = Lang.S(
            "休息没过半不能结束。稍后最多两次。每躲一次，下次更早响起，休息更长。做满一次就清零。",
            "You can’t end before halfway. Postpone at most twice. Each dodge makes the next one sooner and longer. Finish one and it clears.");
        SoundBox.Content = Lang.S("提示音", "Sound");
        QuietBox.Content = Lang.S("免打扰", "Do Not Disturb");
        QuietStartLabel.Text = Lang.S("开始", "Start");
        QuietEndLabel.Text = Lang.S("结束", "End");
        QuietSameNote.Text = Lang.S("开始和结束相同，不会进入免打扰。", "Start and end are the same, so Do Not Disturb stays off.");
        LoginBox.Content = Lang.S("登录时启动", "Open at login");
        RemindFooter.Text = Lang.S(
            "免打扰期间不弹出。结束后如果刚过点会补一次，隔太久就重新计时。",
            "Nothing appears during Do Not Disturb. If the time just passed, it catches up once. If it has been too long, the timer starts over.");

        PresetHeader.Text = Lang.S("预设", "Presets");
        PresetFooter.Text = Lang.S("选用预设会打开两项提醒，并重新开始这一轮计时。", "A preset turns both reminders on and starts the timers over.");
    }

    private void BuildSkins()
    {
        if (model == null) return;
        var signature = $"{model.Skin}|{Lang.Chinese}";
        if (signature == skinSignature) return;
        skinSignature = signature;
        SkinRow.Children.Clear();
        foreach (var skin in Skins.All)
        {
            var selected = model.Skin == skin;
            var ring = new Border
            {
                Width = 24,
                Height = 24,
                CornerRadius = new CornerRadius(12),
                BorderThickness = new Thickness(1.5),
                Padding = new Thickness(3),
                Child = new Ellipse { Fill = skin.Brush(ReminderKind.Eyes) },
            };
            if (selected) ring.SetResourceReference(Border.BorderBrushProperty, "PqText");
            else ring.BorderBrush = Brushes.Transparent;
            var button = new Button
            {
                Content = ring,
                Padding = new Thickness(0),
                Margin = new Thickness(4, 0, 0, 0),
                Background = Brushes.Transparent,
                BorderThickness = new Thickness(0),
                MinWidth = 0,
                MinHeight = 0,
                ToolTip = skin.Name(),
                Cursor = System.Windows.Input.Cursors.Hand,
            };
            button.Click += (_, _) => model.Skin = skin;
            SkinRow.Children.Add(button);
        }
    }

    private void BuildPresets()
    {
        if (model == null) return;
        var signature = $"{model.Skin}|{Lang.Chinese}|" + string.Join(",", Presets.All.Select(p => model.Matches(p)));
        if (signature == presetSignature) return;
        presetSignature = signature;
        PresetList.Children.Clear();
        foreach (var preset in Presets.All)
        {
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var text = new StackPanel();
            var title = new TextBlock { Text = preset.Title() };
            title.SetResourceReference(TextBlock.ForegroundProperty, "PqText");
            var detail = new TextBlock { Text = preset.Detail(), FontSize = 11.5, Margin = new Thickness(0, 2, 0, 0) };
            detail.SetResourceReference(TextBlock.ForegroundProperty, "PqSecondary");
            text.Children.Add(title);
            text.Children.Add(detail);
            grid.Children.Add(text);
            if (model.Matches(preset))
            {
                var check = new TextBlock { Text = "✓", FontSize = 16, VerticalAlignment = VerticalAlignment.Center, Foreground = model.Skin.Brush(ReminderKind.Eyes) };
                Grid.SetColumn(check, 1);
                grid.Children.Add(check);
            }
            var button = new Button
            {
                Content = grid,
                HorizontalAlignment = HorizontalAlignment.Stretch,
                HorizontalContentAlignment = HorizontalAlignment.Stretch,
                Padding = new Thickness(10, 8, 10, 8),
                Background = Brushes.Transparent,
                BorderThickness = new Thickness(0),
            };
            button.Click += (_, _) => model.Apply(preset);
            PresetList.Children.Add(button);
        }
    }

    private void OnLanguage(object sender, SelectionChangedEventArgs e)
    {
        if (updating || model == null || LanguageBox.SelectedIndex < 0) return;
        model.LanguageChoice = Languages[LanguageBox.SelectedIndex];
    }

    private void OnTheme(object sender, SelectionChangedEventArgs e)
    {
        if (updating || model == null || ThemeBox.SelectedIndex < 0) return;
        model.Theme = Themes.All[ThemeBox.SelectedIndex];
    }

    private void OnEyesEnabled(object sender, RoutedEventArgs e) => model?.SetEnabled(ReminderKind.Eyes, EyesEnabled.IsChecked == true);

    private void OnStandEnabled(object sender, RoutedEventArgs e) => model?.SetEnabled(ReminderKind.Stand, StandEnabled.IsChecked == true);

    private void OnEyesPreview(object sender, RoutedEventArgs e) => model?.BeginRest(ReminderKind.Eyes, userInitiated: true);

    private void OnStandPreview(object sender, RoutedEventArgs e) => model?.BeginRest(ReminderKind.Stand, userInitiated: true);

    private void OnPenalty(object sender, RoutedEventArgs e)
    {
        if (model != null) model.PenaltyEnabled = PenaltyBox.IsChecked == true;
    }

    private void OnSound(object sender, RoutedEventArgs e)
    {
        if (model != null) model.SoundEnabled = SoundBox.IsChecked == true;
    }

    private void OnQuiet(object sender, RoutedEventArgs e)
    {
        if (model != null) model.QuietEnabled = QuietBox.IsChecked == true;
    }

    private void OnQuietTime(object sender, SelectionChangedEventArgs e)
    {
        if (updating || model == null) return;
        if (StartHour.SelectedIndex >= 0 && StartMinute.SelectedIndex >= 0)
        {
            model.QuietStartMinutes = StartHour.SelectedIndex * 60 + StartMinute.SelectedIndex;
        }
        if (EndHour.SelectedIndex >= 0 && EndMinute.SelectedIndex >= 0)
        {
            model.QuietEndMinutes = EndHour.SelectedIndex * 60 + EndMinute.SelectedIndex;
        }
    }

    private void OnLogin(object sender, RoutedEventArgs e)
    {
        LoginItem.Set(LoginBox.IsChecked == true);
        Refresh();
    }
}
