using Microsoft.Data.SqlClient;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

namespace JobworkDispatch.Shared.Data;

/// <summary>ผลตรวจการเชื่อมต่อฐานข้อมูล — ไม่มีค่าลับ (ไม่มี server/user/password)</summary>
public sealed record DbCheckResult(bool Ok, string Message, string? Database = null, string? SqlVersion = null, bool? IsSql2008R2 = null);

/// <summary>
/// จุดเดียวที่เปิดการเชื่อมต่อ ERP: ปฏิเสธถ้าไม่ใช่ Database Test และตรวจ DB_NAME() จริงหลังต่อทุกครั้งก่อนคืน connection
/// (กันกรณี connection string ชี้ผิดฐาน — บนเซิร์ฟเวอร์เดียวกันมี PrincessData / PrincessData_Test ที่หน้าตาเหมือน Test)
/// </summary>
public sealed class ErpDatabase
{
    private readonly ErpDatabaseOptions _options;
    public ErpDatabase(ErpDatabaseOptions options) => _options = options;

    public bool IsConfigured => _options.IsUsable;
    public string? Problem => _options.Problem;

    public async Task<SqlConnection> OpenAsync(CancellationToken ct = default)
    {
        var conn = new SqlConnection(_options.BuildConnectionString());
        try
        {
            await conn.OpenAsync(ct);
            await using var cmd = new SqlCommand("SELECT DB_NAME()", conn);
            var name = (string?)await cmd.ExecuteScalarAsync(ct);
            if (!string.Equals(name, ErpDatabaseOptions.ExpectedTestDatabase, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("เชื่อมต่อแล้วแต่ฐานข้อมูลที่ได้ไม่ใช่ Database Test — ปิดการเชื่อมต่อ");
            return conn;
        }
        catch
        {
            await conn.DisposeAsync();
            throw;
        }
    }

    /// <summary>ตรวจการเชื่อมต่อ: ชื่อฐานข้อมูล + รุ่น SQL Server (อ่านอย่างเดียว ไม่แก้อะไร)</summary>
    public async Task<DbCheckResult> CheckAsync(CancellationToken ct = default)
    {
        if (!IsConfigured) return new DbCheckResult(false, Problem!);
        try
        {
            await using var conn = await OpenAsync(ct);
            await using var cmd = new SqlCommand("SELECT DB_NAME(), CAST(SERVERPROPERTY('ProductVersion') AS varchar(32))", conn);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            await r.ReadAsync(ct);
            var version = r.GetString(1);
            return new DbCheckResult(true, "เชื่อมต่อ Database Test ได้", r.GetString(0), version, version.StartsWith("10.50"));
        }
        catch (Exception ex) when (ex is SqlException or InvalidOperationException or TimeoutException)
        {
            // ไม่ส่ง ex.Message ออกไป (อาจมีชื่อเซิร์ฟเวอร์) — บอกแค่ประเภท
            return new DbCheckResult(false, ex is SqlException se ? $"เชื่อมต่อไม่สำเร็จ (SQL error {se.Number})" : "เชื่อมต่อไม่สำเร็จ: " + (ex is InvalidOperationException ? ex.Message : "หมดเวลา"));
        }
    }
}

public static class ErpDatabaseExtensions
{
    public static IServiceCollection AddErpDatabase(this IServiceCollection services, IHostEnvironment env)
    {
        var options = ErpDatabaseOptions.Load(env.ContentRootPath, allowDotEnv: env.IsDevelopment());
        services.AddSingleton(options);
        services.AddSingleton<ErpDatabase>();
        services.AddSingleton<QueryCache>();
        return services;
    }
}
