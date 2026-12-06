using System;
using System.IO;
using System.Text.Json;

namespace PingQi.Core;

/// <summary>写进 %APPDATA%\PingQi\settings.json 的全部状态。时间点是 Unix 秒。</summary>
public sealed class Snapshot
{
    public bool EyesEnabled { get; set; } = true;
    public int EyesIntervalMinutes { get; set; } = 20;
    public int EyesRestSeconds { get; set; } = 20;
    public bool StandEnabled { get; set; } = true;
    public int StandIntervalMinutes { get; set; } = 45;
    public int StandRestSeconds { get; set; } = 120;
    public bool SoundEnabled { get; set; } = true;
    public bool QuietEnabled { get; set; }
    public int QuietStartMinutes { get; set; } = 22 * 60;
    public int QuietEndMinutes { get; set; } = 8 * 60;
    public bool PenaltyEnabled { get; set; } = true;
    public string WallpaperKey { get; set; } = Wallpapers.DefaultKey;
    public string Language { get; set; } = "";
    public string Theme { get; set; } = "";
    public string Skin { get; set; } = "";

    public int[] Penalty { get; set; } = new int[2];
    public int[] Snoozes { get; set; } = new int[2];
    public bool[] Held { get; set; } = new bool[2];
    public int?[] PromptIndex { get; set; } = new int?[2];
    public double?[] NextFire { get; set; } = new double?[2];
    public double?[] RestEnd { get; set; } = new double?[2];
    public double?[] FrozenCountdown { get; set; } = new double?[2];
    public double?[] FrozenRest { get; set; } = new double?[2];
    public double?[] LockRest { get; set; } = new double?[2];
    public double? PauseUntil { get; set; }
}

public static class SnapshotStore
{
    private static readonly JsonSerializerOptions Options = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        WriteIndented = true,
    };

    public static string Folder => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "PingQi");

    private static string FilePath => Path.Combine(Folder, "settings.json");

    public static Snapshot Load()
    {
        try
        {
            if (!File.Exists(FilePath)) return new Snapshot();
            var snapshot = JsonSerializer.Deserialize<Snapshot>(File.ReadAllText(FilePath), Options) ?? new Snapshot();
            Repair(snapshot);
            return snapshot;
        }
        catch (Exception error) when (error is IOException or JsonException or UnauthorizedAccessException)
        {
            return new Snapshot();
        }
    }

    public static void Save(Snapshot snapshot)
    {
        try
        {
            Directory.CreateDirectory(Folder);
            var temp = FilePath + ".tmp";
            File.WriteAllText(temp, JsonSerializer.Serialize(snapshot, Options));
            File.Move(temp, FilePath, true);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            // 写不进去就保留内存里的状态，下次再写。
        }
    }

    private static void Repair(Snapshot s)
    {
        s.Penalty = Fit(s.Penalty);
        s.Snoozes = Fit(s.Snoozes);
        s.Held = Fit(s.Held);
        s.PromptIndex = Fit(s.PromptIndex);
        s.NextFire = Fit(s.NextFire);
        s.RestEnd = Fit(s.RestEnd);
        s.FrozenCountdown = Fit(s.FrozenCountdown);
        s.FrozenRest = Fit(s.FrozenRest);
        s.LockRest = Fit(s.LockRest);
        s.WallpaperKey ??= Wallpapers.DefaultKey;
        s.Language ??= "";
        s.Theme ??= "";
        s.Skin ??= "";
    }

    private static T[] Fit<T>(T[]? values)
    {
        var fixedValues = new T[2];
        if (values == null) return fixedValues;
        for (var i = 0; i < Math.Min(2, values.Length); i++) fixedValues[i] = values[i];
        return fixedValues;
    }
}
