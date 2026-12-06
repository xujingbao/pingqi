using System.Windows;
using System.Windows.Media;
using PingQi.Core;

namespace PingQi.Views;

/// <summary>面板与设置窗口的颜色。控件用 Fluent 主题，其余颜色放在窗口资源里，按主题切换。</summary>
public static class Palette
{
    public static void Apply(Window window, ThemeChoice choice)
    {
        window.ThemeMode = choice switch
        {
            ThemeChoice.Light => ThemeMode.Light,
            ThemeChoice.Dark => ThemeMode.Dark,
            _ => ThemeMode.System,
        };
        var dark = Themes.IsDark(choice);
        Set(window, "PqBackground", dark ? 0x202020 : 0xF3F3F3);
        Set(window, "PqSurface", dark ? 0x2B2B2B : 0xFBFBFB);
        Set(window, "PqSection", dark ? 0x2D2D2D : 0xFFFFFF);
        Set(window, "PqText", dark ? 0xFFFFFF : 0x1B1B1B);
        Set(window, "PqSecondary", dark ? 0xC8C8C8 : 0x5C5C5C);
        Set(window, "PqTertiary", dark ? 0x8C8C8C : 0x8E8E8E);
        Set(window, "PqDivider", dark ? 0x3D3D3D : 0xE3E3E3);
        Set(window, "PqHover", dark ? 0x383838 : 0xF0F0F0);
    }

    private static void Set(Window window, string key, int rgb)
    {
        var brush = new SolidColorBrush(Color.FromRgb((byte)(rgb >> 16), (byte)(rgb >> 8), (byte)rgb));
        brush.Freeze();
        window.Resources[key] = brush;
    }
}
