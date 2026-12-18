using Dapper;
using JobworkDispatch.Nj.Data;
using JobworkDispatch.Shared;
using JobworkDispatch.Shared.Auth;
using JobworkDispatch.Shared.Data;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace JobworkDispatch.Nj;

public static class NjEndpoints
{
    /// <summary>OpenAPI document name = "nj" (แยกเอกสาร เพื่อ generate client ของ frontend/nj แยกกลุ่ม)</summary>
    public const string DocumentName = "nj";

    public static IEndpointRouteBuilder MapNjEndpoints(this IEndpointRouteBuilder app)
    {
        DefaultTypeMap.MatchNamesWithUnderscores = true;   // active_days → ActiveDays

        var group = app.MapGroup("/api/nj").WithGroupName(DocumentName).WithTags("NJ");

        // จุดทดสอบว่ากลุ่มทำงาน — ต้อง login และมีสิทธิ์ใดสิทธิ์หนึ่งของ NJ
        group.MapGet("/ping", () => Results.Ok(new { group = DocumentName, sourceApp = SourceApp.Nj }))
            .RequireAuthorization(AuthEndpoints.PolicyNjMember);

        // สถิติช่าง: อ่านอย่างเดียวจาก ERP (SQL เดิม craftsmen.sql, SQL 2008 R2) ใช้เวลาประมาณ 15 วินาที
        group.MapGet("/craftsmen", async (ErpDatabase erp, CancellationToken ct) =>
        {
            var sql = ReadOnlySql.LoadEmbedded(typeof(NjEndpoints).Assembly, "craftsmen.sql");
            await using var conn = await erp.OpenAsync(ct);
            using var grid = await conn.QueryMultipleAsync(sql, 120, ct);
            var stats = (await grid.ReadAsync<CraftsmanStat>()).ToList();
            var profiles = (await grid.ReadAsync<CraftsmanProfile>()).ToList();
            var damages = (await grid.ReadAsync<CraftsmanDamage>()).ToList();
            return Results.Ok(new CraftsmenResult(stats, profiles, damages, DateTime.Now));
        }).RequireAuthorization(AuthEndpoints.PolicyNjMember).Produces<CraftsmenResult>().ProducesProblem(401).ProducesProblem(403);

        // รายการชุดข้อมูลอ่านอย่างเดียว
        group.MapGet("/data", () => Results.Ok(Datasets.All.Select(d => new { d.Name, d.Description, sets = d.Sets, d.UsesDays })))
            .RequireAuthorization(AuthEndpoints.PolicyNjMember);

        // ชุดข้อมูลอ่านอย่างเดียวจาก ERP (SQL เดิมของ DispatchBrain) — ผลแคช 2 นาที กันรันซ้ำ (แต่ละชุดใช้ 1-30 วินาที)
        group.MapGet("/data/{name}", async (string name, int? days, ErpDatabase erp, QueryCache cache, CancellationToken ct) =>
        {
            var ds = Datasets.Find(name);
            if (ds is null) return Results.Problem(title: "ไม่พบชุดข้อมูล", detail: "ดูรายชื่อที่ GET /api/nj/data", statusCode: 404);
            var d = ds.UsesDays ? Math.Clamp(days ?? Datasets.DefaultDays, 1, 365) : 0;
            var key = ds.Name + "|" + d;
            var (data, at, fromCache) = await cache.GetAsync(key, TimeSpan.FromMinutes(2), async () =>
            {
                var sql = ReadOnlySql.LoadEmbedded(typeof(NjEndpoints).Assembly, ds.File);
                await using var conn = await erp.OpenAsync(ct);
                return await ReadOnlyQuery.ReadAllAsync(conn, sql, ds.Sets, ds.UsesDays ? new Dictionary<string, object> { ["@days"] = d } : null, 180, ct);
            });
            return Results.Ok(new DatasetResult(ds.Name, d == 0 ? null : d, at, fromCache, data));
        }).RequireAuthorization(AuthEndpoints.PolicyNjMember).Produces<DatasetResult>().ProducesProblem(401).ProducesProblem(403).ProducesProblem(404);

        return app;
    }
}

public sealed record DatasetResult(string Name, int? Days, DateTime GeneratedAt, bool FromCache, IReadOnlyList<ResultSetDto> Sets);
