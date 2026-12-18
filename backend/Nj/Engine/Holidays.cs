namespace JobworkDispatch.Nj.Engine;

/// <summary>วันหยุดบริษัท: Weight = 1 (วันธรรมดา) หรือ 0.5 (เสาร์) — อาทิตย์รวมอยู่ในวันที่เรียนรู้แล้ว</summary>
public sealed record Holiday(DateTime Date, double Weight);

public static class HolidayCalc
{
    /// <summary>วันที่เหลือที่วิ่งทับวันหยุดจะสิ้นสุดช้าลงเท่าจำนวนวันหยุด (พอร์ตจาก withHolidays ใน app.js) → (วันรวม, วันหยุดที่เพิ่ม)</summary>
    public static (double Days, double Hol) WithHolidays(DateTime start, double days, IReadOnlyList<Holiday> holidays)
    {
        if (holidays.Count == 0 || !(days > 0)) return (days, 0);
        var s = start.Date;
        double Sum(double d)
        {
            var end = s.AddDays(Math.Floor(d));
            return holidays.Sum(h => h.Date > s && h.Date <= end ? h.Weight : 0);
        }
        double extra = 0;
        for (var i = 0; i < 20; i++) { var e = Sum(days + extra); if (e == extra) break; extra = e; }
        return (days + extra, extra);
    }

    public static int QtyBucket(double q) => q <= 2 ? 0 : q <= 10 ? 1 : q <= 50 ? 2 : 3;
    public static double Clamp(double v, double lo, double hi) => Math.Min(hi, Math.Max(lo, v));
}
