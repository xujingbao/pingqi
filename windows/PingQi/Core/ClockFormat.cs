using System;

namespace PingQi.Core;

public static class ClockFormat
{
    public static string Short(double seconds)
    {
        var total = Math.Max(0, (int)Math.Floor(seconds));
        var hours = total / 3600;
        var minutes = total % 3600 / 60;
        var rest = total % 60;
        return hours > 0 ? $"{hours}:{minutes:00}:{rest:00}" : $"{minutes}:{rest:00}";
    }

    public static string Menu(double seconds, bool precise)
    {
        var total = Math.Max(0, (int)Math.Floor(seconds));
        if (precise || total < 10 * 60)
        {
            return $"{total / 60}:{total % 60:00}";
        }
        var hours = total / 3600;
        var minutes = total % 3600 / 60;
        if (hours > 0)
        {
            return Lang.Chinese ? $"{hours}时{minutes}分" : $"{hours}h {minutes}m";
        }
        return Lang.Chinese ? $"{minutes}分" : $"{minutes}m";
    }

    public static string Words(int seconds)
    {
        seconds = Math.Max(0, seconds);
        var zh = Lang.Chinese;
        if (seconds >= 60 && seconds % 60 == 0)
        {
            var minutes = seconds / 60;
            if (zh) return $"{minutes} 分钟";
            return minutes == 1 ? "1 minute" : $"{minutes} minutes";
        }
        if (seconds > 60)
        {
            return zh ? $"{seconds / 60} 分 {seconds % 60} 秒" : $"{seconds / 60} min {seconds % 60} sec";
        }
        if (zh) return $"{seconds} 秒";
        return seconds == 1 ? "1 second" : $"{seconds} seconds";
    }
}
