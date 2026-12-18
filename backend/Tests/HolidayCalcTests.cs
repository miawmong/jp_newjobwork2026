using System.Globalization;
using JobworkDispatch.Nj.Engine;

namespace JobworkDispatch.Tests;

public class HolidayCalcTests
{
    private static DateTime D(string s) => DateTime.Parse(s, CultureInfo.InvariantCulture);   // ห้ามใช้ culture เครื่อง (เครื่องไทยตีปีเป็น พ.ศ.)

    [Fact]
    public void NoHolidays_Unchanged() => Assert.Equal((10.0, 0.0), HolidayCalc.WithHolidays(D("2026-12-21T09:30:00"), 10, Array.Empty<Holiday>()));

    [Fact]
    public void ZeroDays_Unchanged() => Assert.Equal((0.0, 0.0), HolidayCalc.WithHolidays(D("2026-12-21"), 0, new[] { new Holiday(D("2026-12-25"), 1) }));

    [Fact]
    public void HolidayInsideWindow_AddsDay()   // ค่าตรงกับ withHolidays เดิมใน app.js
        => Assert.Equal((43.0, 1.0), HolidayCalc.WithHolidays(D("2026-12-21T09:30:00"), 42, new[] { new Holiday(D("2027-01-23"), 1) }));

    [Fact]
    public void HolidayBeyondWindow_Ignored() => Assert.Equal((5.0, 0.0), HolidayCalc.WithHolidays(D("2026-12-21"), 5, new[] { new Holiday(D("2027-01-23"), 1) }));

    [Fact]
    public void HolidayOnStartDay_NotCounted() => Assert.Equal((5.0, 0.0), HolidayCalc.WithHolidays(D("2026-12-21T09:30:00"), 5, new[] { new Holiday(D("2026-12-21"), 1) }));

    [Fact]
    public void SaturdayHalfDay() => Assert.Equal((10.5, 0.5), HolidayCalc.WithHolidays(D("2026-12-21"), 10, new[] { new Holiday(D("2026-12-26"), 0.5) }));

    [Fact]
    public void ExtensionPullsInNextHoliday()   // วันหยุดแรกทำให้ช่วงยาวขึ้นจนชนวันหยุดที่สอง
        => Assert.Equal((12.0, 2.0), HolidayCalc.WithHolidays(D("2026-12-21"), 10, new[] { new Holiday(D("2026-12-30"), 1), new Holiday(D("2027-01-01"), 1) }));

    [Theory]
    [InlineData(0, 0)] [InlineData(2, 0)] [InlineData(2.5, 1)] [InlineData(10, 1)] [InlineData(11, 2)] [InlineData(50, 2)] [InlineData(51, 3)]
    public void QtyBucket(double q, int expected) => Assert.Equal(expected, HolidayCalc.QtyBucket(q));

    [Fact]
    public void Clamp() { Assert.Equal(0.5, HolidayCalc.Clamp(0.1, 0.5, 2.5)); Assert.Equal(2.5, HolidayCalc.Clamp(9, 0.5, 2.5)); Assert.Equal(1.2, HolidayCalc.Clamp(1.2, 0.5, 2.5)); }
}
