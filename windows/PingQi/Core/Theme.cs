using Microsoft.Win32;

namespace PingQi.Core;

public enum ThemeChoice
{
    System,
    Light,
    Dark,
}

public static class Themes
{
    public static readonly ThemeChoice[] All = { ThemeChoice.System, ThemeChoice.Light, ThemeChoice.Dark };

    public static string Key(ThemeChoice choice) => choice switch
    {
        ThemeChoice.Light => "light",
        ThemeChoice.Dark => "dark",
        _ => "",
    };

    public static ThemeChoice Parse(string? raw) => raw switch
    {
        "light" => ThemeChoice.Light,
        "dark" => ThemeChoice.Dark,
        _ => ThemeChoice.System,
    };

    public static string Name(ThemeChoice choice) => choice switch
    {
        ThemeChoice.Light => Lang.S("亮色", "Light"),
        ThemeChoice.Dark => Lang.S("暗色", "Dark"),
        _ => Lang.S("跟随系统", "System"),
    };

    public static bool IsDark(ThemeChoice choice) => choice switch
    {
        ThemeChoice.Dark => true,
        ThemeChoice.Light => false,
        _ => SystemPrefersDark(),
    };

    private static bool SystemPrefersDark()
    {
        using var key = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize");
        return key?.GetValue("AppsUseLightTheme") is int light && light == 0;
    }
}
