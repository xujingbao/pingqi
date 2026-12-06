using System;
using System.Runtime.InteropServices;
using System.Windows.Interop;
using System.Windows.Threading;

namespace PingQi.Platform;

/// <summary>全局 Ctrl+Alt+L。挂在一个只收消息的窗口上，注册失败最多重试 8 次，间隔 0.4 秒。</summary>
public sealed class HotKey : IDisposable
{
    public const string Label = "Ctrl+Alt+L";

    private const int HotKeyId = 0x7071;
    private const int WmHotKey = 0x0312;
    private const uint ModAlt = 0x0001;
    private const uint ModControl = 0x0002;
    private const uint ModNoRepeat = 0x4000;
    private const uint VkL = 0x4C;
    private const int MaxAttempts = 8;

    private readonly Action pressed;
    private readonly HwndSource source;
    private DispatcherTimer? retry;
    private int attempts;
    private bool registered;

    public HotKey(Action pressed)
    {
        this.pressed = pressed;
        var parameters = new HwndSourceParameters("PingQiHotKey") { ParentWindow = new IntPtr(-3), WindowStyle = 0 };
        source = new HwndSource(parameters);
        source.AddHook(Hook);
    }

    public void Install()
    {
        attempts = 0;
        TryRegister();
    }

    public void Dispose()
    {
        retry?.Stop();
        if (registered) UnregisterHotKey(source.Handle, HotKeyId);
        registered = false;
        source.RemoveHook(Hook);
        source.Dispose();
    }

    private void TryRegister()
    {
        attempts += 1;
        registered = RegisterHotKey(source.Handle, HotKeyId, ModControl | ModAlt | ModNoRepeat, VkL);
        if (registered || attempts >= MaxAttempts) return;
        retry ??= new DispatcherTimer { Interval = TimeSpan.FromSeconds(0.4) };
        retry.Tick -= OnRetry;
        retry.Tick += OnRetry;
        retry.Start();
    }

    private void OnRetry(object? sender, EventArgs e)
    {
        retry?.Stop();
        TryRegister();
    }

    private IntPtr Hook(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled)
    {
        if (msg == WmHotKey && wParam.ToInt32() == HotKeyId)
        {
            handled = true;
            pressed();
        }
        return IntPtr.Zero;
    }

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool UnregisterHotKey(IntPtr hWnd, int id);
}
