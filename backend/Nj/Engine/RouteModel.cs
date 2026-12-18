namespace JobworkDispatch.Nj.Engine;

/// <summary>ตั้งค่ากฎเส้นทาง (ค่าเริ่มต้นตามระบบเดิม DEFAULTS.routes ใน app.js)</summary>
public sealed record RouteSettings(int MinSupport = 5, double AutoThreshold = 0.7);

/// <summary>หนึ่งแถวของ routes.sql: model = live | train | rlive · cur = ขั้นปัจจุบัน (JobNum) · mask = บิตของขั้นที่ Lot เริ่มทำแล้ว (2^JobNum) · nxt = ขั้นถัดไป (0 = จบ → Packing) · n = จำนวนครั้ง</summary>
public sealed record RouteTransition(string Model, int Cur, long Mask, int Nxt, int N);

public sealed record NextOption(int Nxt, int N, double P);

/// <summary>ผลทำนายขั้นถัดไป · Source: "รูปแบบเดียวกัน" | "ขั้นปัจจุบันเท่านั้น" | "ไม่มีประวัติ"</summary>
public sealed record RoutePrediction(IReadOnlyList<NextOption> Opts, NextOption? Top, double Conf, int Support, string Source, bool Auto);

/// <summary>
/// เส้นทางผลิตที่เรียนรู้: (ขั้นปัจจุบัน, ขั้นที่ทำแล้ว) → ขั้นถัดไป · ตรรกะล้วน ไม่แตะ SQL
/// พอร์ตจาก DispatchBrain/web/app.js (buildRouteModel, predictNext, predictChain, bit/hasBit/withBit/withoutBit)
/// ยังไม่รวมส่วน "สอนระบบ" (applyTeach/taughtPred) ซึ่งใช้ข้อมูลกลุ่ม B
/// </summary>
public sealed class RouteModel
{
    public const string SourceSame = "รูปแบบเดียวกัน";
    public const string SourceCurOnly = "ขั้นปัจจุบันเท่านั้น";
    public const string SourceNone = "ไม่มีประวัติ";

    private sealed class Entry { public int Total; public readonly List<KeyValuePair<int, int>> Opts = new(); }   // เรียงตามลำดับที่พบครั้งแรก (เหมือน Map ของ JS)

    private readonly Dictionary<(int, long), Entry> _bySig = new();
    private readonly Dictionary<int, Entry> _byCur = new();
    private readonly RouteSettings _cfg;

    public RouteModel(IEnumerable<RouteTransition> transitions, string model, RouteSettings? settings = null)
    {
        _cfg = settings ?? new RouteSettings();
        foreach (var t in transitions)
        {
            if (t.Model != model) continue;
            Add(_bySig, (t.Cur, t.Mask), t.Nxt, t.N);
            Add(_byCur, t.Cur, t.Nxt, t.N);
        }
    }

    private static void Add<TKey>(Dictionary<TKey, Entry> map, TKey key, int nxt, int n) where TKey : notnull
    {
        if (!map.TryGetValue(key, out var e)) map[key] = e = new Entry();
        e.Total += n;
        var i = e.Opts.FindIndex(o => o.Key == nxt);
        if (i < 0) e.Opts.Add(new(nxt, n)); else e.Opts[i] = new(nxt, e.Opts[i].Value + n);
    }

    public static long Bit(int jobNum) => 1L << jobNum;
    public static bool HasBit(long mask, int jobNum) => (mask / Bit(jobNum)) % 2 == 1;
    public static long WithBit(long mask, int jobNum) => HasBit(mask, jobNum) ? mask : mask + Bit(jobNum);
    public static long WithoutBit(long mask, int jobNum) => HasBit(mask, jobNum) ? mask - Bit(jobNum) : mask;

    public RoutePrediction PredictNext(int cur, long mask)
    {
        var source = SourceSame;
        _bySig.TryGetValue((cur, mask), out var e);
        if (e is null || e.Total < _cfg.MinSupport) { _byCur.TryGetValue(cur, out e); source = SourceCurOnly; }
        if (e is null || e.Total == 0) return new RoutePrediction(Array.Empty<NextOption>(), null, 0, 0, SourceNone, false);
        var opts = e.Opts.Select(o => new NextOption(o.Key, o.Value, (double)o.Value / e.Total)).OrderByDescending(o => o.N).ToList();   // OrderBy เสถียร = เท่ากับ sort ของ JS
        var top = opts[0];
        return new RoutePrediction(opts, top, top.P, e.Total, source, source == SourceSame && top.P >= _cfg.AutoThreshold);
    }

    /// <summary>เดินตามเส้นทางที่น่าจะเป็นที่สุดจากขั้นปัจจุบันจนถึง Packing (ใช้คำนวณเวลาที่เหลือ) · first = ขั้นถัดไปที่กำหนดไว้แล้ว (ถ้ามี)</summary>
    public List<int> PredictChain(int cur, long mask, int? first = null)
    {
        var chain = new List<int>();
        var c = cur; var m = mask; var next = first;
        for (var i = 0; i < 8; i++)
        {
            if (next is null) { var p = PredictNext(c, m); next = p.Top?.Nxt ?? 0; }
            if (next == 0 || chain.Contains(next.Value)) break;
            chain.Add(next.Value);
            m = WithBit(m, c); c = next.Value; next = null;
        }
        return chain;
    }
}
