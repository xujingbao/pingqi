using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace PingQi.Core;

public sealed record WallpaperItem(string Key, string ZhTitle, string EnTitle)
{
    public string Title => Lang.S(ZhTitle, EnTitle);
}

/// <summary>休息画面的背景：应用里的山水插画，或这台电脑当前的桌面壁纸。</summary>
public static class Wallpapers
{
    public const string DefaultKey = "builtin:mist";
    public const string DesktopKey = "desktop";

    public static readonly WallpaperItem[] Paintings =
    {
        new("builtin:mist", "云山", "Cloud mountain"),
        new("builtin:river", "江岸", "River bank"),
        new("builtin:snow", "雪峰", "Snow peak"),
        new("builtin:dusk", "暮色", "Dusk"),
    };

    public static readonly WallpaperItem Desktop = new(DesktopKey, "桌面壁纸", "Desktop wallpaper");

    public static string Normalized(string? key)
    {
        if (key == DesktopKey) return key;
        return Array.Exists(Paintings, item => item.Key == key) ? key! : DefaultKey;
    }

    /// <summary>读出背景图。decodeWidth 为 0 时按原尺寸解码。读不到时退回云山。</summary>
    public static ImageSource Load(string key, int decodeWidth)
    {
        if (key == DesktopKey && DesktopPath() is { } path && TryLoadFile(path, decodeWidth) is { } desktop)
        {
            return desktop;
        }
        var name = Array.Exists(Paintings, item => item.Key == key) ? key["builtin:".Length..] : "mist";
        var image = new BitmapImage();
        image.BeginInit();
        image.UriSource = new Uri($"pack://application:,,,/Assets/{name}.jpg");
        image.CacheOption = BitmapCacheOption.OnLoad;
        if (decodeWidth > 0) image.DecodePixelWidth = decodeWidth;
        image.EndInit();
        image.Freeze();
        return image;
    }

    public static bool HasDesktop => DesktopPath() != null;

    private static ImageSource? TryLoadFile(string path, int decodeWidth)
    {
        try
        {
            using var stream = File.OpenRead(path);
            var image = new BitmapImage();
            image.BeginInit();
            image.StreamSource = stream;
            image.CacheOption = BitmapCacheOption.OnLoad;
            if (decodeWidth > 0) image.DecodePixelWidth = decodeWidth;
            image.EndInit();
            image.Freeze();
            return image;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or NotSupportedException or FileFormatException)
        {
            return null;
        }
    }

    private static string? DesktopPath()
    {
        var buffer = new StringBuilder(520);
        if (SystemParametersInfo(SpiGetDeskWallpaper, (uint)buffer.Capacity, buffer, 0))
        {
            var path = buffer.ToString();
            if (!string.IsNullOrWhiteSpace(path) && File.Exists(path)) return path;
        }
        var transcoded = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
            "Microsoft", "Windows", "Themes", "TranscodedWallpaper");
        return File.Exists(transcoded) ? transcoded : null;
    }

    private const uint SpiGetDeskWallpaper = 0x0073;

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool SystemParametersInfo(uint action, uint param, StringBuilder value, uint winIni);
}
