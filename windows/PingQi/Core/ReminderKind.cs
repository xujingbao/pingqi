namespace PingQi.Core;

public enum ReminderKind
{
    Eyes = 0,
    Stand = 1,
}

public static class Kinds
{
    public static readonly ReminderKind[] All = { ReminderKind.Eyes, ReminderKind.Stand };

    private static readonly string[] EyesZh =
    {
        "眼睛该休息了", "看远处一会儿", "让眼睛歇一歇", "屏幕先放一放", "目光离开屏幕", "眼睛需要远眺",
        "停一下看远处", "给眼睛歇二十秒", "视线放到远处", "先别盯着屏幕", "眼睛也透透气", "把焦点放远些",
        "休息片刻再看", "眼睛累了就停", "先看看远处", "让眼睛松一下", "这一眼看向远处", "眨眨眼再远眺",
    };

    private static readonly string[] EyesEn =
    {
        "Time for the eyes", "Look far for a moment", "Let the eyes rest", "Set the screen down",
        "Look away from the screen", "The eyes need a far view", "Stop and look far", "Give the eyes twenty seconds",
        "Put your gaze far away", "Don’t keep staring", "Let the eyes breathe", "Move the focus farther",
        "Rest a moment, then look", "If the eyes are tired, stop", "Look into the distance", "Let the eyes loosen",
        "This glance goes far", "Blink, then look far",
    };

    private static readonly string[] StandZh =
    {
        "站起来活动一下", "离开椅子走走", "起来活动一会儿", "坐久了，站一站", "起来转一转", "让身体动一动",
        "站起来舒展一下", "该起来走走了", "别一直坐着", "起身活动片刻", "站直，走几步", "给腰背松一松",
        "起来倒杯水吧", "离开座位一会儿", "起来伸个懒腰", "走两步再坐下",
    };

    private static readonly string[] StandEn =
    {
        "Stand up and move", "Leave the chair and walk", "Get up for a moment", "You’ve sat a while. Stand.",
        "Get up and turn", "Let the body move", "Stand and stretch", "Time to get up and walk",
        "Don’t stay seated", "Stand and move a little", "Stand straight and take a few steps", "Ease the back",
        "Get up and pour some water", "Leave the seat for a moment", "Stand up and stretch", "Walk a little, then sit",
    };

    public static string Key(this ReminderKind kind) => kind == ReminderKind.Eyes ? "eyes" : "stand";

    public static string Title(this ReminderKind kind) => kind == ReminderKind.Eyes
        ? Lang.S("眼睛休息", "Eye rest")
        : Lang.S("站起来活动", "Stand and move");

    public static string[] Prompts(this ReminderKind kind) => kind == ReminderKind.Eyes
        ? (Lang.Chinese ? EyesZh : EyesEn)
        : (Lang.Chinese ? StandZh : StandEn);

    public static string OverlayTitle(this ReminderKind kind) => kind.Prompts()[0];

    public static string Instruction(this ReminderKind kind) => kind == ReminderKind.Eyes
        ? Lang.S("看向约 6 米外，让眼睛放松", "Look about 6 meters away and let the eyes rest")
        : Lang.S("离开椅子，站立走动一下", "Leave the chair, stand, and walk");

    public static string RestVerb(this ReminderKind kind) => kind == ReminderKind.Eyes
        ? Lang.S("放松", "rest")
        : Lang.S("活动", "move");
}

public readonly record struct IntRange(int Min, int Max)
{
    public int Clamp(int value) => value < Min ? Min : value > Max ? Max : value;
}

public static class Limits
{
    public static readonly IntRange EyesInterval = new(1, 180);
    public static readonly IntRange EyesRest = new(5, 300);
    public static readonly IntRange StandInterval = new(1, 240);
    public static readonly IntRange StandRest = new(15, 900);
    public static readonly IntRange DayMinutes = new(0, 1439);

    public static IntRange Interval(ReminderKind kind) => kind == ReminderKind.Eyes ? EyesInterval : StandInterval;

    public static IntRange Rest(ReminderKind kind) => kind == ReminderKind.Eyes ? EyesRest : StandRest;
}

public enum BreakPreset
{
    Office,
    Intense,
    Relaxed,
}

public static class Presets
{
    public static readonly BreakPreset[] All = { BreakPreset.Office, BreakPreset.Intense, BreakPreset.Relaxed };

    public static string Title(this BreakPreset preset) => preset switch
    {
        BreakPreset.Office => Lang.S("标准办公", "Office"),
        BreakPreset.Intense => Lang.S("密集用眼", "Heavy screen"),
        _ => Lang.S("宽松", "Easy"),
    };

    public static string Detail(this BreakPreset preset) => preset switch
    {
        BreakPreset.Office => Lang.S("眼睛 20 分钟，站立 45 分钟", "Eyes 20 min, standing 45 min"),
        BreakPreset.Intense => Lang.S("眼睛 15 分钟，站立 30 分钟", "Eyes 15 min, standing 30 min"),
        _ => Lang.S("眼睛 30 分钟，站立 60 分钟", "Eyes 30 min, standing 60 min"),
    };

    public static int Interval(this BreakPreset preset, ReminderKind kind) => (preset, kind) switch
    {
        (BreakPreset.Office, ReminderKind.Eyes) => 20,
        (BreakPreset.Intense, ReminderKind.Eyes) => 15,
        (BreakPreset.Relaxed, ReminderKind.Eyes) => 30,
        (BreakPreset.Office, _) => 45,
        (BreakPreset.Intense, _) => 30,
        _ => 60,
    };

    public static int Rest(this BreakPreset preset, ReminderKind kind) => (preset, kind) switch
    {
        (_, ReminderKind.Eyes) => 20,
        (BreakPreset.Intense, _) => 180,
        _ => 120,
    };
}
