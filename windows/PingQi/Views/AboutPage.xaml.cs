using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using PingQi.Core;

namespace PingQi.Views;

/// <summary>设置里的「关于」页：版本、检查更新和屏憩的意义。</summary>
public partial class AboutPage : UserControl
{
    private static readonly string[] ChineseMeaning =
    {
        "《素问》里写着五劳所伤：久视伤血，久坐伤肉。眼睛停在一处太久，人坐在椅子上太久，都是劳。",
        "屏憩只做这两下。看远处，让眼睛换一个距离。站起来走一走，让人离开椅子。不计数，也不评分。停完再继续。",
        "工作越来越在屏幕里完成，人却更难从屏幕前走开。到点这一憩，是把眼睛和人先请开一会儿。",
    };

    private static readonly string[] EnglishMeaning =
    {
        "The Suwen names five strains: looking too long wears the blood, sitting too long wears the flesh. Eyes held on one place, a person left in a chair — both are strain.",
        "PingQi does only these two things. Look far, so the eyes change distance. Stand up and walk, so you leave the chair. No count, and no score. Stop, then go on.",
        "More of the work is finished on a screen, and it gets harder to walk away. When the time comes, this rest asks the eyes and the person to step away for a while.",
    };

    public AboutPage()
    {
        InitializeComponent();
    }

    /// <summary>进入关于页或换语言时，从滚动区中间重新开始。</summary>
    public void Restart()
    {
        var brush = TryFindResource("PqSecondary") as Brush ?? Brushes.Gray;
        Meaning.SetText(Lang.Chinese ? ChineseMeaning : EnglishMeaning, brush);
    }

    public void Refresh()
    {
        var version = UpdateCenter.CurrentVersion;
        NameText.Text = Lang.S("屏憩", "PingQi");
        VersionText.Text = Lang.Chinese ? $"版本 {version}" : $"Version {version}";
        TaglineText.Text = Lang.S("到点提醒你看远处，站起来走一走。", "When it’s time, look far, then stand and walk.");

        var updates = UpdateCenter.Shared;
        var checking = updates.State == UpdateState.Checking;
        CheckButton.Content = checking ? Lang.S("正在检查…", "Checking…") : Lang.S("检查更新", "Check for Updates");
        CheckButton.IsEnabled = !checking;
        var available = updates.State == UpdateState.Available;
        DownloadButton.Visibility = available ? Visibility.Visible : Visibility.Collapsed;
        DownloadButton.Content = Lang.Chinese ? $"下载 {updates.LatestVersion}" : $"Download {updates.LatestVersion}";
        string? note = updates.State switch
        {
            UpdateState.Current => Lang.S("已是最新版本。", "This is the latest version."),
            UpdateState.Available => Lang.Chinese ? $"有新版本 {updates.LatestVersion}。" : $"Version {updates.LatestVersion} is available.",
            UpdateState.Failed => Lang.S("没能连上。", "Couldn't connect."),
            _ => null,
        };
        UpdateNote.Text = note ?? "";
        UpdateNote.Visibility = note == null ? Visibility.Collapsed : Visibility.Visible;
    }

    private void OnCheck(object sender, RoutedEventArgs e) => UpdateCenter.Shared.Check(reportFailure: true);

    private void OnDownload(object sender, RoutedEventArgs e) => UpdateCenter.Shared.OpenDownload();
}
