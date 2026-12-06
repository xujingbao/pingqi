using System;
using System.Diagnostics;
using System.Net.Http;
using System.Reflection;
using System.Text.Json;
using System.Threading.Tasks;

namespace PingQi.Core;

public enum UpdateState
{
    Idle,
    Checking,
    Current,
    Available,
    Failed,
}

/// <summary>读 https://uecstudio.com/pingqi/version.json 里的 windows 字段检查更新。</summary>
public sealed class UpdateCenter
{
    public static UpdateCenter Shared { get; } = new();

    private const string Feed = "https://uecstudio.com/pingqi/version.json";
    private static readonly HttpClient Http = CreateClient();

    public event Action? Changed;

    public UpdateState State { get; private set; } = UpdateState.Idle;

    public string? LatestVersion { get; private set; }

    public string? DownloadUrl { get; private set; }

    public static string CurrentVersion
    {
        get
        {
            var version = Assembly.GetExecutingAssembly().GetName().Version;
            return version == null ? "1.0.0" : $"{version.Major}.{version.Minor}.{Math.Max(0, version.Build)}";
        }
    }

    public async void Check(bool reportFailure)
    {
        if (State == UpdateState.Checking) return;
        var previous = State;
        State = UpdateState.Checking;
        Changed?.Invoke();
        var next = await Fetch();
        State = next == UpdateState.Failed && !reportFailure ? previous : next;
        Changed?.Invoke();
    }

    public void OpenDownload()
    {
        if (DownloadUrl != null) Open(DownloadUrl);
    }

    public static void Open(string url)
    {
        Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
    }

    private async Task<UpdateState> Fetch()
    {
        try
        {
            var text = await Http.GetStringAsync(Feed);
            using var document = JsonDocument.Parse(text);
            if (!document.RootElement.TryGetProperty("windows", out var windows)) return UpdateState.Current;
            var version = windows.GetProperty("version").GetString();
            var url = windows.GetProperty("url").GetString();
            if (string.IsNullOrEmpty(version) || !Uri.TryCreate(url, UriKind.Absolute, out var uri) || uri.Scheme != Uri.UriSchemeHttps)
            {
                return UpdateState.Failed;
            }
            if (!IsNewer(version, CurrentVersion)) return UpdateState.Current;
            LatestVersion = version;
            DownloadUrl = uri.ToString();
            return UpdateState.Available;
        }
        catch (Exception error) when (error is HttpRequestException or TaskCanceledException or JsonException
                                          or InvalidOperationException or System.Collections.Generic.KeyNotFoundException)
        {
            return UpdateState.Failed;
        }
    }

    private static bool IsNewer(string latest, string current)
    {
        var next = Parts(latest);
        var now = Parts(current);
        for (var i = 0; i < Math.Max(next.Length, now.Length); i++)
        {
            var left = i < next.Length ? next[i] : 0;
            var right = i < now.Length ? now[i] : 0;
            if (left != right) return left > right;
        }
        return false;
    }

    private static int[] Parts(string version) =>
        Array.ConvertAll(version.Split('.'), part => int.TryParse(part, out var value) ? value : 0);

    private static HttpClient CreateClient()
    {
        var client = new HttpClient { Timeout = TimeSpan.FromSeconds(8) };
        client.DefaultRequestHeaders.UserAgent.ParseAdd("PingQi-Windows");
        client.DefaultRequestHeaders.CacheControl = new System.Net.Http.Headers.CacheControlHeaderValue { NoCache = true };
        return client;
    }
}
