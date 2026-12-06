using System.Windows.Media;

namespace PingQi.Core;

public enum AppSkin
{
    Ink,
    Split,
    Violet,
    Teal,
    Amber,
    Moss,
}

public static class Skins
{
    public static readonly AppSkin[] All =
    {
        AppSkin.Ink, AppSkin.Split, AppSkin.Violet, AppSkin.Teal, AppSkin.Amber, AppSkin.Moss,
    };

    public static string Key(this AppSkin skin) => skin switch
    {
        AppSkin.Split => "split",
        AppSkin.Violet => "violet",
        AppSkin.Teal => "teal",
        AppSkin.Amber => "amber",
        AppSkin.Moss => "moss",
        _ => "",
    };

    public static AppSkin Parse(string? raw) => raw switch
    {
        "split" => AppSkin.Split,
        "violet" => AppSkin.Violet,
        "teal" => AppSkin.Teal,
        "amber" => AppSkin.Amber,
        "moss" => AppSkin.Moss,
        _ => AppSkin.Ink,
    };

    public static string Name(this AppSkin skin) => skin switch
    {
        AppSkin.Split => Lang.S("青暖", "Teal & amber"),
        AppSkin.Violet => Lang.S("紫", "Violet"),
        AppSkin.Teal => Lang.S("青", "Teal"),
        AppSkin.Amber => Lang.S("暖", "Amber"),
        AppSkin.Moss => Lang.S("苔", "Moss"),
        _ => Lang.S("墨", "Ink"),
    };

    public static Color Accent(this AppSkin skin, ReminderKind kind) => (skin, kind) switch
    {
        (AppSkin.Split, ReminderKind.Eyes) => Rgb(0.12, 0.55, 0.52),
        (AppSkin.Split, _) => Rgb(0.86, 0.46, 0.20),
        (AppSkin.Violet, ReminderKind.Eyes) => Rgb(0.48, 0.30, 0.86),
        (AppSkin.Violet, _) => Rgb(0.66, 0.36, 0.72),
        (AppSkin.Teal, ReminderKind.Eyes) => Rgb(0.12, 0.55, 0.52),
        (AppSkin.Teal, _) => Rgb(0.18, 0.50, 0.40),
        (AppSkin.Amber, ReminderKind.Eyes) => Rgb(0.86, 0.50, 0.22),
        (AppSkin.Amber, _) => Rgb(0.74, 0.34, 0.24),
        (AppSkin.Moss, ReminderKind.Eyes) => Rgb(0.28, 0.54, 0.32),
        (AppSkin.Moss, _) => Rgb(0.46, 0.50, 0.22),
        (_, ReminderKind.Eyes) => Rgb(0.20, 0.36, 0.52),
        _ => Rgb(0.32, 0.42, 0.50),
    };

    public static SolidColorBrush Brush(this AppSkin skin, ReminderKind kind, double opacity = 1)
    {
        var brush = new SolidColorBrush(skin.Accent(kind)) { Opacity = opacity };
        brush.Freeze();
        return brush;
    }

    private static Color Rgb(double r, double g, double b) =>
        Color.FromRgb((byte)(r * 255 + 0.5), (byte)(g * 255 + 0.5), (byte)(b * 255 + 0.5));
}
