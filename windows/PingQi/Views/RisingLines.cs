using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;

namespace PingQi.Views;

/// <summary>关于页的意义。一句一行，太长就在逗号或冒号处断开，再匀速慢慢上移。可以拖动，松开后从停下处继续。</summary>
public sealed class RisingLines : FrameworkElement
{
    private const double Spacing = 16;
    private const double Speed = 10;
    private const double Viewport = 156;
    private const double FontSize = 13;

    private string[] paragraphs = Array.Empty<string>();
    private List<FormattedText> rows = new();
    private double laidOutWidth = -1;
    private double blockHeight;
    private DateTime started = DateTime.UtcNow;
    private DateTime? pausedAt;
    private double drag;
    private double dragOrigin;
    private Brush foreground = Brushes.Gray;

    public RisingLines()
    {
        Height = Viewport;
        Cursor = Cursors.Hand;
        ClipToBounds = true;
        OpacityMask = new LinearGradientBrush(
            new GradientStopCollection
            {
                new(Colors.Black, 0),
                new(Colors.Black, 0.84),
                new(Colors.Transparent, 1),
            },
            new Point(0, 0),
            new Point(0, 1));
        Loaded += (_, _) => CompositionTarget.Rendering += OnFrame;
        Unloaded += (_, _) => CompositionTarget.Rendering -= OnFrame;
    }

    public void SetText(string[] next, Brush brush)
    {
        paragraphs = next;
        foreground = brush;
        laidOutWidth = -1;
        Restart();
    }

    public void Restart()
    {
        started = DateTime.UtcNow;
        pausedAt = null;
        drag = 0;
        InvalidateVisual();
    }

    protected override void OnRender(DrawingContext context)
    {
        var width = ActualWidth;
        if (width <= 0) return;
        context.DrawRectangle(Brushes.Transparent, null, new Rect(0, 0, width, ActualHeight));
        if (Math.Abs(width - laidOutWidth) > 0.5) Layout(width);
        var period = blockHeight + Spacing;
        if (period <= 1) return;
        var y = Wrap(Offset(pausedAt ?? DateTime.UtcNow, period) + drag, period);
        for (var copy = 0; copy < 2; copy++)
        {
            var top = y + copy * period + Math.Max(0, Viewport / 2 - Spacing);
            foreach (var row in rows)
            {
                top += Spacing;
                if (top + row.Height >= 0 && top <= ActualHeight) context.DrawText(row, new Point(0, top));
                top += row.Height;
            }
        }
    }

    protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e)
    {
        pausedAt ??= DateTime.UtcNow;
        dragOrigin = e.GetPosition(this).Y - drag;
        CaptureMouse();
        e.Handled = true;
    }

    protected override void OnMouseMove(MouseEventArgs e)
    {
        if (!IsMouseCaptured) return;
        drag = e.GetPosition(this).Y - dragOrigin;
        InvalidateVisual();
    }

    protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e)
    {
        if (!IsMouseCaptured) return;
        ReleaseMouseCapture();
        var period = blockHeight + Spacing;
        if (period > 1)
        {
            var visual = Wrap(Offset(pausedAt ?? DateTime.UtcNow, period) + drag, period);
            var traveled = -visual % period;
            if (traveled < 0) traveled += period;
            started = DateTime.UtcNow.AddSeconds(-traveled / Speed);
        }
        pausedAt = null;
        drag = 0;
    }

    private void OnFrame(object? sender, EventArgs e)
    {
        if (pausedAt == null && IsVisible) InvalidateVisual();
    }

    private double Offset(DateTime at, double period)
    {
        var traveled = Math.Max(0, (at - started).TotalSeconds) * Speed;
        return -(traveled % period);
    }

    private static double Wrap(double value, double period)
    {
        var wrapped = value % period;
        if (wrapped > 0) wrapped -= period;
        return wrapped;
    }

    private void Layout(double width)
    {
        laidOutWidth = width;
        var limit = Math.Max(120, width * 0.7);
        var dpi = VisualTreeHelper.GetDpi(this).PixelsPerDip;
        rows = paragraphs
            .SelectMany(Sentences)
            .SelectMany(sentence => WrapSentence(sentence, limit, dpi))
            .Select(line => Text(line, dpi, width))
            .ToList();
        blockHeight = Math.Max(0, Viewport / 2 - Spacing) + rows.Sum(row => row.Height + Spacing);
    }

    private FormattedText Text(string line, double dpi, double width)
    {
        var text = new FormattedText(line, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, Typeface(), FontSize, foreground, dpi)
        {
            MaxTextWidth = width,
            TextAlignment = TextAlignment.Center,
            LineHeight = FontSize + 8,
        };
        return text;
    }

    private static Typeface Typeface() => new(new FontFamily("Microsoft YaHei UI, Segoe UI"), FontStyles.Normal, FontWeights.Normal, FontStretches.Normal);

    private static IEnumerable<string> Sentences(string paragraph)
    {
        var current = "";
        foreach (var character in paragraph)
        {
            current += character;
            if ("。！？".IndexOf(character) < 0) continue;
            if (current.Trim().Length > 0) yield return current.Trim();
            current = "";
        }
        if (current.Trim().Length > 0) yield return current.Trim();
    }

    private IEnumerable<string> WrapSentence(string sentence, double limit, double dpi)
    {
        if (Fits(sentence, limit, dpi)) return new[] { sentence };
        var parts = Clauses(sentence);
        if (parts.Count <= 1) return new[] { sentence };
        var lines = new List<string>();
        var line = "";
        foreach (var part in parts)
        {
            if (line.Length == 0 || Fits(line + part, limit, dpi))
            {
                line += part;
            }
            else
            {
                lines.Add(line);
                line = part;
            }
        }
        if (line.Length > 0) lines.Add(line);
        return lines;
    }

    private static List<string> Clauses(string sentence)
    {
        var parts = new List<string>();
        var current = "";
        var depth = 0;
        foreach (var character in sentence)
        {
            if ("「『（《".IndexOf(character) >= 0) depth += 1;
            current += character;
            if ("」』）》".IndexOf(character) >= 0) depth = Math.Max(0, depth - 1);
            if (depth != 0 || "，：".IndexOf(character) < 0) continue;
            parts.Add(current);
            current = "";
        }
        if (current.Length > 0) parts.Add(current);
        return parts;
    }

    private bool Fits(string text, double limit, double dpi) =>
        new FormattedText(text, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, Typeface(), FontSize, foreground, dpi).Width <= limit;
}
