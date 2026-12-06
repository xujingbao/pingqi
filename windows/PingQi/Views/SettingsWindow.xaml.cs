using System.Windows;
using System.Windows.Controls;
using PingQi.Core;

namespace PingQi.Views;

/// <summary>屏憩设置：提醒、背景、关于。</summary>
public partial class SettingsWindow : Window
{
    private readonly AppModel model;
    private bool? chinese;
    private ThemeChoice? theme;

    public SettingsWindow(AppModel model)
    {
        InitializeComponent();
        this.model = model;
        RemindersPage.Bind(model);
        BackgroundPage.Bind(model);
        Refresh();
    }

    public void Refresh()
    {
        if (theme != model.Theme)
        {
            theme = model.Theme;
            Palette.Apply(this, model.Theme);
            AboutPage.Restart();
        }
        if (chinese != Lang.Chinese)
        {
            chinese = Lang.Chinese;
            Title = Lang.S("屏憩设置", "PingQi Settings");
            RemindersTab.Header = Lang.S("提醒", "Reminders");
            BackgroundTab.Header = Lang.S("背景", "Background");
            AboutTab.Header = Lang.S("关于", "About");
            AboutPage.Restart();
        }
        RemindersPage.Refresh();
        BackgroundPage.Refresh();
        AboutPage.Refresh();
    }

    public void ApplyTheme() => Palette.Apply(this, model.Theme);

    private void OnTabChanged(object sender, SelectionChangedEventArgs e)
    {
        if (e.OriginalSource == Tabs && Tabs.SelectedItem == AboutTab) AboutPage.Restart();
    }
}
