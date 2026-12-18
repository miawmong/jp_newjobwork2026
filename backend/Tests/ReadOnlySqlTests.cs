using JobworkDispatch.Nj.Data;
using JobworkDispatch.Shared.Data;

namespace JobworkDispatch.Tests;

public class ReadOnlySqlTests
{
    [Theory]
    [InlineData("UPDATE JobHead SET BillCancel=1")]
    [InlineData("DELETE FROM JobHead")]
    [InlineData("INSERT INTO JobHead (a) VALUES (1)")]
    [InlineData("SELECT * INTO JobCopy FROM JobHead")]
    [InlineData("DROP TABLE JobHead")]
    [InlineData("EXEC sp_who")]
    [InlineData("CREATE PROC x AS SELECT 1")]
    [InlineData("CREATE INDEX ix ON JobHead (DocNo)")]
    [InlineData("TRUNCATE TABLE JobHead")]
    [InlineData("ALTER TABLE JobHead ADD x int")]
    [InlineData("MERGE JobHead AS t USING x ON 1=1 WHEN MATCHED THEN DELETE;")]
    public void WriteStatements_AreBlocked(string sql) => Assert.Throws<InvalidOperationException>(() => ReadOnlySql.EnsureReadOnly(sql));

    [Theory]
    [InlineData("SELECT 'UPDATE x' -- DELETE\n/* DROP TABLE a */ SELECT 1")]
    [InlineData("SELECT 1 a INTO #t; INSERT INTO #t SELECT 2; DROP TABLE #t")]
    [InlineData("IF OBJECT_ID('tempdb..#t') IS NOT NULL DROP TABLE #t; SELECT 1 a INTO #t; CREATE INDEX ix ON #t (a)")]
    public void ReadsAndTempTables_AreAllowed(string sql) => ReadOnlySql.EnsureReadOnly(sql);

    [Fact]
    public void AllEmbeddedDatasets_PassTheGuard_AndHaveSetNames()
    {
        var asm = typeof(DatasetInfo).Assembly;
        foreach (var ds in Datasets.All)
        {
            var sql = ReadOnlySql.LoadEmbedded(asm, ds.File);
            ReadOnlySql.EnsureReadOnly(sql);
            Assert.NotEmpty(ds.Sets);
            Assert.False(sql.Contains("{{", StringComparison.Ordinal));   // ห้ามเหลือตัวแทนค่าแบบข้อความ (ต้องเป็นพารามิเตอร์)
            if (ds.UsesDays) Assert.True(sql.Contains("@days", StringComparison.Ordinal));
        }
        ReadOnlySql.EnsureReadOnly(ReadOnlySql.LoadEmbedded(asm, "craftsmen.sql"));
    }
}
