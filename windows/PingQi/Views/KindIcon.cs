using System.Windows.Media;
using PingQi.Core;

namespace PingQi.Views;

/// <summary>两项提醒的线条图标，画在 16×16 的格子里。</summary>
public static class KindIcon
{
    private static readonly Geometry Eye = Geometry.Parse(
        "M1,8 C4,2.5 12,2.5 15,8 C12,13.5 4,13.5 1,8 Z M10.5,8 A2.5,2.5 0 1 1 5.5,8 A2.5,2.5 0 1 1 10.5,8 Z");

    private static readonly Geometry Walk = Geometry.Parse(
        "M10.5,2.5 A1.5,1.5 0 1 1 7.5,2.5 A1.5,1.5 0 1 1 10.5,2.5 Z M8.6,5.2 L7,10 L9.5,12.5 L10,15.5 M7,10 L5.5,15.5 M8.3,6 L5.5,8.5 M8.3,6 L10.5,8.5 L12.5,9");

    public static Geometry For(ReminderKind kind) => kind == ReminderKind.Eyes ? Eye : Walk;
}
