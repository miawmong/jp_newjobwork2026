using JobworkDispatch.Nj.Engine;

namespace JobworkDispatch.Tests;

public class RouteModelTests
{
    private static RouteModel Build() => new(new[]
    {
        new RouteTransition("live", 2, 0, 3, 8), new RouteTransition("live", 2, 0, 4, 2),     // รูปแบบ (2, 0): 10 ครั้ง 80% → 3
        new RouteTransition("live", 2, 4, 3, 2),                                              // รูปแบบ (2, 4): 2 ครั้ง < minSupport 5 → ใช้ขั้นปัจจุบันอย่างเดียว
        new RouteTransition("live", 3, 4, 0, 6),                                              // (3, 4) → จบ
        new RouteTransition("live", 5, 0, 6, 6), new RouteTransition("live", 6, 32, 5, 6),    // วน 5 → 6 → 5
        new RouteTransition("train", 2, 0, 9, 7),                                             // คนละ model ต้องไม่ปน
    }, "live");

    [Fact]
    public void SamePatternWithEnoughSupport_IsAuto()
    {
        var p = Build().PredictNext(2, 0);
        Assert.Equal(RouteModel.SourceSame, p.Source);
        Assert.Equal(3, p.Top!.Nxt);
        Assert.Equal(0.8, p.Conf, 12);
        Assert.Equal(10, p.Support);
        Assert.True(p.Auto);   // 0.8 >= 0.7
        Assert.Equal(new[] { 3, 4 }, p.Opts.Select(o => o.Nxt));
    }

    [Fact]
    public void FewCases_FallBackToCurrentStepOnly_NotAuto()
    {
        var p = Build().PredictNext(2, 4);
        Assert.Equal(RouteModel.SourceCurOnly, p.Source);
        Assert.Equal(3, p.Top!.Nxt);
        Assert.Equal(12, p.Support);          // 8 + 2 + 2
        Assert.Equal(10.0 / 12, p.Conf, 12);
        Assert.False(p.Auto);                 // ไม่ใช่ "รูปแบบเดียวกัน" ไม่ตัดสินอัตโนมัติ
    }

    [Fact]
    public void NoHistory_ReturnsNone()
    {
        var p = Build().PredictNext(9, 0);
        Assert.Equal(RouteModel.SourceNone, p.Source);
        Assert.Null(p.Top); Assert.Empty(p.Opts); Assert.Equal(0, p.Support); Assert.False(p.Auto);
    }

    [Fact]
    public void ModelsAreSeparate() => Assert.Equal(9, new RouteModel(new[] { new RouteTransition("train", 2, 0, 9, 7), new RouteTransition("live", 2, 0, 3, 7) }, "train").PredictNext(2, 0).Top!.Nxt);

    [Fact]
    public void Chain_StopsAtPacking() => Assert.Equal(new[] { 3 }, Build().PredictChain(2, 0));

    [Fact]
    public void Chain_StopsWhenStepRepeats() => Assert.Equal(new[] { 6, 5 }, Build().PredictChain(5, 0));

    [Fact]
    public void Chain_UsesGivenFirstStep() => Assert.Equal(new[] { 4 }, Build().PredictChain(2, 0, first: 4));

    [Theory]
    [InlineData(0, 1L)] [InlineData(3, 8L)] [InlineData(13, 8192L)]
    public void Bit(int jobNum, long expected) => Assert.Equal(expected, RouteModel.Bit(jobNum));

    [Fact]
    public void BitOps()
    {
        Assert.True(RouteModel.HasBit(12, 2)); Assert.True(RouteModel.HasBit(12, 3)); Assert.False(RouteModel.HasBit(12, 1));
        Assert.Equal(14, RouteModel.WithBit(12, 1)); Assert.Equal(12, RouteModel.WithBit(12, 2));
        Assert.Equal(8, RouteModel.WithoutBit(12, 2)); Assert.Equal(12, RouteModel.WithoutBit(12, 1));
    }
}
