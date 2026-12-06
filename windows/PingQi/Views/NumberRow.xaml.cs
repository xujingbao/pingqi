using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using PingQi.Core;

namespace PingQi.Views;

/// <summary>一行数字设置：名称、输入框、单位和加减按钮。</summary>
public partial class NumberRow : UserControl
{
    private int value;

    public NumberRow()
    {
        InitializeComponent();
    }

    public IntRange Range { get; set; } = new(0, 100);

    /// <summary>用户改了数值时触发，参数已在范围内。</summary>
    public event Action<int>? Committed;

    public void SetLabels(string title, string unit)
    {
        TitleText.Text = title;
        UnitText.Text = unit;
    }

    public void SetValue(int next)
    {
        value = next;
        if (!ValueBox.IsKeyboardFocusWithin) ValueBox.Text = next.ToString();
    }

    private void Commit(int next)
    {
        next = Range.Clamp(next);
        ValueBox.Text = next.ToString();
        if (next == value) return;
        value = next;
        Committed?.Invoke(next);
    }

    private void OnLostFocus(object sender, KeyboardFocusChangedEventArgs e) => CommitText();

    private void OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter) return;
        CommitText();
        e.Handled = true;
    }

    private void CommitText()
    {
        if (int.TryParse(ValueBox.Text.Trim(), out var parsed))
        {
            Commit(parsed);
        }
        else
        {
            ValueBox.Text = value.ToString();
        }
    }

    private void OnMinus(object sender, RoutedEventArgs e) => Commit(value - 1);

    private void OnPlus(object sender, RoutedEventArgs e) => Commit(value + 1);
}
