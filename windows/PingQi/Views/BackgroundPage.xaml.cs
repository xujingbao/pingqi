using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using PingQi.Core;

namespace PingQi.Views;

/// <summary>设置里的「背景」页：山水插画，或这台电脑的桌面壁纸。</summary>
public partial class BackgroundPage : UserControl
{
    private const double ThumbWidth = 180;
    private const double ThumbHeight = 112;

    private readonly Dictionary<string, ImageSource> thumbs = new();
    private AppModel? model;
    private string? signature;

    public BackgroundPage()
    {
        InitializeComponent();
    }

    public void Bind(AppModel source) => model = source;

    public void Refresh()
    {
        if (model == null) return;
        var next = $"{model.WallpaperKey}|{model.Skin}|{Lang.Chinese}";
        if (next == signature) return;
        signature = next;

        IntroText.Text = Lang.S("休息时全屏卡片后面的画面。", "The picture behind the full-screen rest card.");
        PaintingHeader.Text = Lang.S("山水插画", "Ink landscapes");
        DesktopHeader.Text = Lang.S("这台电脑", "This PC");
        PaintingList.Children.Clear();
        foreach (var item in Wallpapers.Paintings) PaintingList.Children.Add(Tile(item));
        DesktopList.Children.Clear();
        DesktopList.Children.Add(Tile(Wallpapers.Desktop));
    }

    private Button Tile(WallpaperItem item)
    {
        var selected = model!.WallpaperKey == item.Key;
        var image = new Border
        {
            Width = ThumbWidth,
            Height = ThumbHeight,
            CornerRadius = new CornerRadius(8),
            BorderThickness = new Thickness(selected ? 3 : 1),
            Background = new ImageBrush(Thumb(item.Key)) { Stretch = Stretch.UniformToFill },
        };
        if (selected) image.BorderBrush = model.Skin.Brush(ReminderKind.Eyes);
        else image.SetResourceReference(Border.BorderBrushProperty, "PqDivider");

        var title = new TextBlock { Text = item.Title, Margin = new Thickness(2, 6, 0, 0), FontWeight = selected ? FontWeights.SemiBold : FontWeights.Normal };
        title.SetResourceReference(TextBlock.ForegroundProperty, "PqText");
        var stack = new StackPanel();
        stack.Children.Add(image);
        stack.Children.Add(title);

        var button = new Button
        {
            Content = stack,
            Padding = new Thickness(4),
            Margin = new Thickness(0, 0, 8, 8),
            Background = Brushes.Transparent,
            BorderThickness = new Thickness(0),
            Cursor = System.Windows.Input.Cursors.Hand,
        };
        button.Click += (_, _) => model.WallpaperKey = item.Key;
        return button;
    }

    private ImageSource Thumb(string key)
    {
        if (!thumbs.TryGetValue(key, out var image))
        {
            image = Wallpapers.Load(key, 360);
            thumbs[key] = image;
        }
        return image;
    }
}
