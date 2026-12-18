using System.Text.RegularExpressions;
using Dapper;
using Microsoft.Data.SqlClient;

namespace JobworkDispatch.Shared.Data;

/// <summary>
/// ตัวรัน SQL "อ่านอย่างเดียว" ของ ERP: ปฏิเสธสคริปต์ที่มีคำสั่งเขียน/เปลี่ยน schema/EXEC · อนุญาตตาราง temp (#xxx) เท่านั้นสำหรับ INTO/INSERT/DROP/CREATE INDEX
/// (temp table อยู่ใน tempdb ไม่ใช่ตาราง ERP) · ตั้ง READ UNCOMMITTED ในสคริปต์เดิมเอง
/// </summary>
public static class ReadOnlySql
{
    private static readonly Regex Forbidden = new(@"\b(UPDATE|DELETE|MERGE|TRUNCATE|ALTER|GRANT|REVOKE|EXEC|EXECUTE|DENY|BACKUP|RESTORE|SHUTDOWN|OPENROWSET|OPENQUERY|xp_\w+|sp_\w+)\b", RegexOptions.IgnoreCase | RegexOptions.Compiled);
    // ปลายทางของคำสั่งที่สร้าง/ลบ/เขียนตาราง ต้องขึ้นต้นด้วย # (temp table)
    private static readonly Regex WriteTarget = new(@"\b(?:INTO|DROP\s+TABLE(?:\s+IF\s+EXISTS)?|CREATE\s+TABLE|CREATE\s+(?:UNIQUE\s+)?(?:CLUSTERED\s+|NONCLUSTERED\s+)?INDEX\s+\w+\s+ON)\s+(\S+)", RegexOptions.IgnoreCase | RegexOptions.Compiled);
    private static readonly Regex OtherCreate = new(@"\bCREATE\s+(?:PROC|PROCEDURE|VIEW|FUNCTION|TRIGGER|DATABASE|SCHEMA|LOGIN|USER)\b", RegexOptions.IgnoreCase | RegexOptions.Compiled);
    private static readonly Regex Comments = new(@"/\*.*?\*/|--[^\r\n]*", RegexOptions.Singleline | RegexOptions.Compiled);
    private static readonly Regex Strings = new(@"'(?:[^']|'')*'", RegexOptions.Compiled);

    /// <summary>ตรวจสคริปต์ ถ้ามีคำสั่งเขียนที่ไม่ใช่ temp table จะ throw</summary>
    public static void EnsureReadOnly(string sql)
    {
        var text = Strings.Replace(Comments.Replace(sql, " "), "''");
        if (Forbidden.Match(text) is { Success: true } f) throw new InvalidOperationException($"SQL อ่านอย่างเดียวห้ามมีคำสั่ง '{f.Value}'");
        if (OtherCreate.Match(text) is { Success: true } c) throw new InvalidOperationException($"SQL อ่านอย่างเดียวห้ามมีคำสั่ง '{c.Value}'");
        foreach (Match m in WriteTarget.Matches(text))
            if (!m.Groups[1].Value.StartsWith('#'))
                throw new InvalidOperationException($"SQL อ่านอย่างเดียวห้ามเขียนตารางจริง: '{m.Value.Trim()}'");
    }

    public static string LoadEmbedded(System.Reflection.Assembly asm, string fileName)
    {
        var name = asm.GetManifestResourceNames().FirstOrDefault(n => n.EndsWith("." + fileName, StringComparison.OrdinalIgnoreCase))
                   ?? throw new FileNotFoundException("ไม่พบ SQL ที่ฝังไว้: " + fileName);
        using var s = asm.GetManifestResourceStream(name)!;
        using var r = new StreamReader(s);
        return r.ReadToEnd();
    }

    public static async Task<SqlMapper.GridReader> QueryMultipleAsync(this SqlConnection conn, string sql, int timeoutSeconds = 120, CancellationToken ct = default)
    {
        EnsureReadOnly(sql);
        return await conn.QueryMultipleAsync(new CommandDefinition(sql, commandTimeout: timeoutSeconds, cancellationToken: ct));
    }
}

/// <summary>ผลหนึ่งชุด (result set) ของ SQL อ่านอย่างเดียว: ชื่อคอลัมน์ + แถวเป็นอาร์เรย์ (เล็กกว่าอ็อบเจกต์ต่อแถว)</summary>
public sealed record ResultSetDto(string Name, IReadOnlyList<string> Columns, IReadOnlyList<object?[]> Rows);

public static class ReadOnlyQuery
{
    /// <summary>รัน SQL อ่านอย่างเดียว (ตรวจด้วย <see cref="ReadOnlySql.EnsureReadOnly"/> ก่อน) แล้วอ่านทุกชุดผลลัพธ์ ตั้งชื่อตามลำดับ</summary>
    public static async Task<List<ResultSetDto>> ReadAllAsync(SqlConnection conn, string sql, IReadOnlyList<string> setNames,
        IDictionary<string, object>? parameters = null, int timeoutSeconds = 180, CancellationToken ct = default)
    {
        ReadOnlySql.EnsureReadOnly(sql);
        await using var cmd = new SqlCommand(sql, conn) { CommandTimeout = timeoutSeconds };
        if (parameters != null) foreach (var (k, v) in parameters) cmd.Parameters.AddWithValue(k, v);
        await using var r = await cmd.ExecuteReaderAsync(ct);
        var result = new List<ResultSetDto>();
        do
        {
            var cols = Enumerable.Range(0, r.FieldCount).Select(r.GetName).ToList();
            var rows = new List<object?[]>();
            while (await r.ReadAsync(ct))
            {
                var row = new object?[cols.Count];
                for (var i = 0; i < row.Length; i++) { var v = r.GetValue(i); row[i] = v is DBNull ? null : v is string s ? s.TrimEnd() : v; }
                rows.Add(row);
            }
            var idx = result.Count;
            result.Add(new ResultSetDto(idx < setNames.Count ? setNames[idx] : "set" + (idx + 1), cols, rows));
        } while (await r.NextResultAsync(ct));
        if (result.Count != setNames.Count) throw new InvalidOperationException($"จำนวนชุดผลลัพธ์ไม่ตรงกับที่ลงทะเบียนไว้ (ได้ {result.Count} ต้องการ {setNames.Count})");
        return result;
    }
}

/// <summary>แคชผลลัพธ์ในหน่วยความจำ + กันเรียกซ้ำพร้อมกัน (SQL เหล่านี้ใช้เวลา 7-30 วินาที) — ผลของ key เดียวกันที่ยังไม่หมดอายุใช้ซ้ำ</summary>
public sealed class QueryCache
{
    private sealed record Entry(DateTime At, List<ResultSetDto> Data);
    private readonly Dictionary<string, Entry> _items = new();
    private readonly Dictionary<string, SemaphoreSlim> _locks = new();
    private readonly object _gate = new();

    public async Task<(List<ResultSetDto> Data, DateTime At, bool FromCache)> GetAsync(string key, TimeSpan ttl, Func<Task<List<ResultSetDto>>> load)
    {
        SemaphoreSlim sem;
        lock (_gate) { if (!_locks.TryGetValue(key, out sem!)) _locks[key] = sem = new SemaphoreSlim(1, 1); }
        await sem.WaitAsync();
        try
        {
            lock (_gate) { if (_items.TryGetValue(key, out var e) && DateTime.UtcNow - e.At < ttl) return (e.Data, e.At.ToLocalTime(), true); }
            var data = await load();
            var now = DateTime.UtcNow;
            lock (_gate) _items[key] = new Entry(now, data);
            return (data, now.ToLocalTime(), false);
        }
        finally { sem.Release(); }
    }
}
