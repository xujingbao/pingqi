using System;
using System.Security;
using Microsoft.Win32;
using PingQi.Core;

namespace PingQi.Platform;

/// <summary>登录时启动：写在 HKCU\...\Run 下，值是当前 exe 的路径。</summary>
public static class LoginItem
{
    private const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string ValueName = "PingQi";

    public static string? LastError { get; private set; }

    public static bool IsEnabled
    {
        get
        {
            using var key = Registry.CurrentUser.OpenSubKey(RunKey);
            return key?.GetValue(ValueName) is string command && command.Contains(ExePath, StringComparison.OrdinalIgnoreCase);
        }
    }

    public static void Set(bool enabled)
    {
        try
        {
            using var key = Registry.CurrentUser.CreateSubKey(RunKey, true);
            if (enabled)
            {
                key.SetValue(ValueName, $"\"{ExePath}\"");
            }
            else
            {
                key.DeleteValue(ValueName, false);
            }
            LastError = null;
        }
        catch (Exception error) when (error is UnauthorizedAccessException or SecurityException or System.IO.IOException)
        {
            LastError = Lang.S("没能更新登录项。", "The login item could not be changed.");
        }
    }

    private static string ExePath => Environment.ProcessPath ?? AppContext.BaseDirectory;
}
