using JobworkDispatch.InputBill;
using JobworkDispatch.Jobwork;
using JobworkDispatch.Nj;
using JobworkDispatch.Shared.Auth;
using JobworkDispatch.Shared.Data;
using Microsoft.OpenApi;

var builder = WebApplication.CreateBuilder(args);

// OpenAPI แยก 3 เอกสาร (ชื่อเอกสาร = GroupName ของ endpoint แต่ละกลุ่ม) เพื่อ generate client ฝั่ง frontend แยกกลุ่ม
// ทุกเอกสารมี Bearer scheme (JWT) เพื่อให้ Swagger UI มีปุ่ม Authorize — ตัว login/JWT จริงอยู่เฟส B3 (docs/spec_backend.md)
builder.Services.AddOpenApi(AuthEndpoints.DocumentName, o => o.AddDocumentTransformer(AddBearerScheme));
builder.Services.AddOpenApi(NjEndpoints.DocumentName, o => o.AddDocumentTransformer(AddBearerScheme));
builder.Services.AddOpenApi(JobworkEndpoints.DocumentName, o => o.AddDocumentTransformer(AddBearerScheme));
builder.Services.AddOpenApi(InputBillEndpoints.DocumentName, o => o.AddDocumentTransformer(AddBearerScheme));

// DB: อ่านจาก .env (Development) หรือตัวแปรสภาพแวดล้อม DB_* — ปฏิเสธถ้าไม่ใช่ Database Test · JWT: เฟส B3 (docs/spec_backend.md)
builder.Services.AddErpDatabase(builder.Environment);
builder.Services.AddAppAuth(builder.Environment);

var app = builder.Build();

app.UseAuthentication();
app.UseAuthorization();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi(); // /openapi/nj.json, /openapi/jobwork.json, /openapi/inputbill.json

    // Swagger UI (Swashbuckle) เฉพาะ Development: /swagger — เลือกเอกสาร 3 กลุ่มจากเมนูมุมขวาบน
    app.UseSwaggerUI(o =>
    {
        o.RoutePrefix = "swagger";
        o.DocumentTitle = "Jobwork Dispatch API";
        o.SwaggerEndpoint($"/openapi/{AuthEndpoints.DocumentName}.json", "เข้าสู่ระบบ / ผู้ใช้ (ใช้ร่วมทุกระบบ)");
        o.SwaggerEndpoint($"/openapi/{NjEndpoints.DocumentName}.json", "ระบบจ่ายงานอัจฉริยะ (NJ)");
        o.SwaggerEndpoint($"/openapi/{JobworkEndpoints.DocumentName}.json", "ระบบFoxproจ่ายงาน (Jobwork)");
        o.SwaggerEndpoint($"/openapi/{InputBillEndpoints.DocumentName}.json", "ระบบFoxproลงบิล (InputBill)");
    });
}

app.MapGet("/health", () => Results.Ok(new { status = "ok" })).ExcludeFromDescription();

// ตรวจการเชื่อมต่อ DB Test (อ่านอย่างเดียว ไม่มีค่าลับในผลลัพธ์) — ผู้ดูแล NJ เท่านั้น (เฟส B3)
app.MapGet("/health/db", async (ErpDatabase db, CancellationToken ct) =>
{
    var r = await db.CheckAsync(ct);
    return r.Ok ? Results.Ok(r) : Results.Json(r, statusCode: StatusCodes.Status503ServiceUnavailable);
}).RequireAuthorization(AuthEndpoints.PolicyNjAdmin).WithGroupName(AuthEndpoints.DocumentName).WithTags("Health");

app.MapAuthEndpoints();
app.MapNjEndpoints();
app.MapJobworkEndpoints();
app.MapInputBillEndpoints();

app.Run();

static Task AddBearerScheme(OpenApiDocument document, Microsoft.AspNetCore.OpenApi.OpenApiDocumentTransformerContext context, CancellationToken ct)
{
    document.Components ??= new OpenApiComponents();
    document.Components.SecuritySchemes ??= new Dictionary<string, IOpenApiSecurityScheme>();
    document.Components.SecuritySchemes["Bearer"] = new OpenApiSecurityScheme
    {
        Type = SecuritySchemeType.Http,
        Scheme = "bearer",
        BearerFormat = "JWT",
        Description = "วาง JWT ที่ได้จาก login (ไม่ต้องพิมพ์คำว่า Bearer)"
    };
    document.Security ??= new List<OpenApiSecurityRequirement>();
    document.Security.Add(new OpenApiSecurityRequirement { [new OpenApiSecuritySchemeReference("Bearer", document)] = new List<string>() });
    return Task.CompletedTask;
}
