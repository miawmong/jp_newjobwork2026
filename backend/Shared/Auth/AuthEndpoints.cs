using System.Security.Claims;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace JobworkDispatch.Shared.Auth;

public sealed record SetupRequest(string UserCode, string DisplayName, string Password);
public sealed record LoginRequest(string UserCode, string Password);
public sealed record ChangePasswordRequest(string CurrentPassword, string NewPassword);
public sealed record RoleDto(string App, string Role);
public sealed record UserDto(int UserId, string UserCode, string DisplayName, string? Team, bool IsActive, bool MustChangePassword, DateTime? LastLoginAt, IReadOnlyList<RoleDto> Roles);
public sealed record TokenResponse(string AccessToken, string TokenType, DateTime ExpiresAt, bool MustChangePassword, UserDto User);
public sealed record SetupStatus(bool NeedsSetup);
public sealed record CreateUserRequest(string UserCode, string DisplayName, string? Team, string Password, IReadOnlyList<RoleDto> Roles);
public sealed record UpdateUserRequest(string DisplayName, string? Team, bool IsActive, IReadOnlyList<RoleDto> Roles);
public sealed record ResetPasswordRequest(string NewPassword);

/// <summary>Endpoint ของ login ชุดเดียวทั้ง 3 ระบบ (OpenAPI เอกสาร "auth") — ดู docs/spec_backend.md เฟส B3</summary>
public static class AuthEndpoints
{
    public const string DocumentName = "auth";
    public const string PolicyAny = "AnyAuthenticated";   // login แล้ว (แม้ยังต้องเปลี่ยนรหัสผ่าน)
    public const string PolicyNjMember = "NjMember";      // มีสิทธิ์ใดสิทธิ์หนึ่งของระบบ NJ (NJ:*)
    public const string PolicyNjAdmin = "NjAdmin";        // ผู้ดูแลระบบ NJ (จัดการผู้ใช้ทั้ง 3 ระบบ)

    private static readonly string[] NjRoles = { "dispatcher", "auditor", "qclead", "gem", "mat", "center", "admin" };
    private static readonly string[] Apps = { SourceApp.Nj, SourceApp.Jobwork, SourceApp.InputBill };
    private static readonly Regex CodeRx = new("^[A-Za-z0-9._-]{3,20}$", RegexOptions.Compiled);
    private static readonly Regex RoleRx = new("^[a-z_]{2,30}$", RegexOptions.Compiled);
    private const int MinPassword = 8, MaxPassword = 128;   // ≥ 8 ตัวอักษร (ผู้ใช้ตัดสิน); ไม่จำกัดจำนวนครั้งที่ใส่ผิด ไม่ล็อกบัญชี
    private static readonly PasswordHasher<AppUser> Hasher = new();

    public static IEndpointRouteBuilder MapAuthEndpoints(this IEndpointRouteBuilder app)
    {
        var g = app.MapGroup("/api/auth").WithGroupName(DocumentName).WithTags("เข้าสู่ระบบ");

        g.MapGet("/setup-status", async (AuthDbContext db, CancellationToken ct) => new SetupStatus(!await db.Users.AnyAsync(ct)))
            .AllowAnonymous().Produces<SetupStatus>();

        g.MapPost("/setup", Setup).AllowAnonymous()
            .Produces<TokenResponse>().ProducesProblem(400).ProducesProblem(409);

        g.MapPost("/login", Login).AllowAnonymous()
            .Produces<TokenResponse>().ProducesProblem(400).ProducesProblem(401);

        g.MapGet("/me", async (ClaimsPrincipal p, AuthDbContext db, CancellationToken ct) =>
        {
            var u = await LoadUser(db, p, ct);
            return u is null ? Results.Unauthorized() : Results.Ok(ToDto(u));
        }).RequireAuthorization(PolicyAny).Produces<UserDto>().ProducesProblem(401);

        g.MapPost("/change-password", ChangePassword).RequireAuthorization(PolicyAny)
            .Produces<TokenResponse>().ProducesProblem(400).ProducesProblem(401);

        var admin = g.MapGroup("/users").RequireAuthorization(PolicyNjAdmin).WithTags("จัดการผู้ใช้ (ผู้ดูแล NJ)");
        admin.MapGet("", async (AuthDbContext db, CancellationToken ct) =>
            Results.Ok((await db.Users.Include(u => u.Roles).OrderBy(u => u.UserCode).ToListAsync(ct)).Select(ToDto)))
            .Produces<UserDto[]>();
        admin.MapPost("", CreateUser).Produces<UserDto>(201).ProducesProblem(400).ProducesProblem(409);
        admin.MapPut("/{id:int}", UpdateUser).Produces<UserDto>().ProducesProblem(400).ProducesProblem(404).ProducesProblem(409);
        admin.MapPost("/{id:int}/reset-password", ResetPassword).Produces(204).ProducesProblem(400).ProducesProblem(404);

        return app;
    }

    // ---------- handlers ----------
    private static async Task<IResult> Setup(SetupRequest req, AuthDbContext db, HttpContext http, JwtSettings jwt, CancellationToken ct)
    {
        if (await db.Users.AnyAsync(ct)) return Problem(409, "ตั้งค่าครั้งแรกไปแล้ว", "มีผู้ใช้ในระบบแล้ว — ใช้ได้เฉพาะตอนที่ยังไม่มีผู้ใช้เลย");
        if (Validate(req.UserCode, req.DisplayName, req.Password) is { } bad) return bad;
        var now = DateTime.Now;
        var u = new AppUser { UserCode = req.UserCode.Trim(), DisplayName = req.DisplayName.Trim(), MustChangePassword = false, IsActive = true, CreatedAt = now, CreatedBy = "setup", PasswordChangedAt = now, SourceApp = SourceApp.Nj };
        u.PasswordHash = Hasher.HashPassword(u, req.Password);
        u.Roles.Add(new AppUserRole { App = SourceApp.Nj, Role = "admin", CreatedAt = now, CreatedBy = "setup", SourceApp = SourceApp.Nj });
        db.Users.Add(u);
        await db.SaveChangesAsync(ct);
        Log(db, u.UserId, u.UserCode, "setup", "created", "ผู้ดูแลระบบคนแรก (NJ:admin)", http);
        u.LastLoginAt = now;
        await db.SaveChangesAsync(ct);
        return Results.Ok(IssueToken(u, jwt));
    }

    private static async Task<IResult> Login(LoginRequest req, AuthDbContext db, HttpContext http, JwtSettings jwt, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(req.UserCode) || string.IsNullOrEmpty(req.Password)) return Problem(400, "กรอกรหัสผู้ใช้และรหัสผ่าน");
        var code = req.UserCode.Trim();
        var u = await db.Users.Include(x => x.Roles).FirstOrDefaultAsync(x => x.UserCode == code, ct);
        var ok = false;
        if (u is not null)
        {
            var r = Hasher.VerifyHashedPassword(u, u.PasswordHash, req.Password);
            ok = u.IsActive && r != PasswordVerificationResult.Failed;
            if (ok && r == PasswordVerificationResult.SuccessRehashNeeded) u.PasswordHash = Hasher.HashPassword(u, req.Password);
        }
        else Hasher.VerifyHashedPassword(new AppUser(), Hasher.HashPassword(new AppUser(), "x"), req.Password);   // เวลาใกล้เคียงกัน ไม่บอกว่ารหัสผู้ใช้ไม่มีอยู่

        if (!ok)
        {
            Log(db, u?.UserId, code, null, "login_failed", u is { IsActive: false } ? "บัญชีถูกปิดใช้งาน" : null, http);
            await db.SaveChangesAsync(ct);
            return Problem(401, "เข้าสู่ระบบไม่สำเร็จ", "รหัสผู้ใช้หรือรหัสผ่านไม่ถูกต้อง");   // ข้อความเดียวกันทุกกรณี
        }
        u!.LastLoginAt = DateTime.Now;
        Log(db, u.UserId, code, null, "login_ok", null, http);
        await db.SaveChangesAsync(ct);
        return Results.Ok(IssueToken(u, jwt));
    }

    private static async Task<IResult> ChangePassword(ChangePasswordRequest req, ClaimsPrincipal p, AuthDbContext db, HttpContext http, JwtSettings jwt, CancellationToken ct)
    {
        var u = await LoadUser(db, p, ct);
        if (u is null) return Results.Unauthorized();
        if (Hasher.VerifyHashedPassword(u, u.PasswordHash, req.CurrentPassword ?? "") == PasswordVerificationResult.Failed) return Problem(400, "รหัสผ่านเดิมไม่ถูกต้อง");
        if (PasswordProblem(req.NewPassword) is { } pw) return pw;
        if (req.NewPassword == req.CurrentPassword) return Problem(400, "รหัสผ่านใหม่ต้องต่างจากรหัสผ่านเดิม");
        u.PasswordHash = Hasher.HashPassword(u, req.NewPassword);
        u.MustChangePassword = false; u.PasswordChangedAt = DateTime.Now; u.UpdatedAt = DateTime.Now; u.UpdatedBy = u.UserCode;
        Log(db, u.UserId, u.UserCode, u.UserCode, "password_changed", null, http);
        await db.SaveChangesAsync(ct);
        return Results.Ok(IssueToken(u, jwt));   // token ใหม่ (ไม่มีธง "ต้องเปลี่ยนรหัสผ่าน")
    }

    private static async Task<IResult> CreateUser(CreateUserRequest req, ClaimsPrincipal p, AuthDbContext db, HttpContext http, CancellationToken ct)
    {
        if (Validate(req.UserCode, req.DisplayName, req.Password) is { } bad) return bad;
        if (RolesProblem(req.Roles) is { } rp) return rp;
        var code = req.UserCode.Trim();
        if (await db.Users.AnyAsync(x => x.UserCode == code, ct)) return Problem(409, "รหัสผู้ใช้นี้มีอยู่แล้ว");
        var by = p.Identity?.Name ?? "admin"; var now = DateTime.Now;
        var u = new AppUser { UserCode = code, DisplayName = req.DisplayName.Trim(), Team = req.Team?.Trim(), MustChangePassword = true, IsActive = true, CreatedAt = now, CreatedBy = by, SourceApp = SourceApp.Nj };
        u.PasswordHash = Hasher.HashPassword(u, req.Password);
        foreach (var r in req.Roles.DistinctBy(x => (x.App, x.Role))) u.Roles.Add(new AppUserRole { App = r.App, Role = r.Role, CreatedAt = now, CreatedBy = by, SourceApp = SourceApp.Nj });
        db.Users.Add(u);
        await db.SaveChangesAsync(ct);
        Log(db, u.UserId, code, by, "created", "สร้างโดยผู้ดูแล · บังคับเปลี่ยนรหัสผ่านครั้งแรก · สิทธิ์: " + string.Join(",", u.Roles.Select(r => r.App + ":" + r.Role)), http);
        await db.SaveChangesAsync(ct);
        return Results.Created($"/api/auth/users/{u.UserId}", ToDto(u));
    }

    private static async Task<IResult> UpdateUser(int id, UpdateUserRequest req, ClaimsPrincipal p, AuthDbContext db, HttpContext http, CancellationToken ct)
    {
        var u = await db.Users.Include(x => x.Roles).FirstOrDefaultAsync(x => x.UserId == id, ct);
        if (u is null) return Problem(404, "ไม่พบผู้ใช้");
        if (string.IsNullOrWhiteSpace(req.DisplayName) || req.DisplayName.Length > 100) return Problem(400, "ชื่อที่แสดงต้องไม่ว่างและไม่เกิน 100 ตัวอักษร");
        if (RolesProblem(req.Roles) is { } rp) return rp;
        var wantsAdmin = req.Roles.Any(r => r is { App: SourceApp.Nj, Role: "admin" });
        if ((!req.IsActive || !wantsAdmin) && u.IsActive && u.Roles.Any(r => r is { App: SourceApp.Nj, Role: "admin" })
            && !await db.Users.AnyAsync(x => x.UserId != id && x.IsActive && x.Roles.Any(r => r.App == SourceApp.Nj && r.Role == "admin"), ct))
            return Problem(409, "ต้องมีผู้ดูแลระบบ NJ ที่ใช้งานอยู่อย่างน้อย 1 คน");
        var by = p.Identity?.Name ?? "admin"; var now = DateTime.Now;
        var before = u.Roles.Select(r => r.App + ":" + r.Role).ToHashSet();
        var after = req.Roles.Select(r => r.App + ":" + r.Role).ToHashSet();
        foreach (var r in u.Roles.Where(r => !after.Contains(r.App + ":" + r.Role)).ToList()) { db.UserRoles.Remove(r); u.Roles.Remove(r); Log(db, id, u.UserCode, by, "role_removed", r.App + ":" + r.Role, http); }
        foreach (var r in req.Roles.DistinctBy(x => (x.App, x.Role)).Where(r => !before.Contains(r.App + ":" + r.Role)))
        { u.Roles.Add(new AppUserRole { UserId = id, App = r.App, Role = r.Role, CreatedAt = now, CreatedBy = by, SourceApp = SourceApp.Nj }); Log(db, id, u.UserCode, by, "role_added", r.App + ":" + r.Role, http); }
        if (u.IsActive != req.IsActive) Log(db, id, u.UserCode, by, req.IsActive ? "activated" : "deactivated", null, http);
        u.DisplayName = req.DisplayName.Trim(); u.Team = req.Team?.Trim(); u.IsActive = req.IsActive; u.UpdatedAt = now; u.UpdatedBy = by;
        await db.SaveChangesAsync(ct);
        return Results.Ok(ToDto(u));
    }

    private static async Task<IResult> ResetPassword(int id, ResetPasswordRequest req, ClaimsPrincipal p, AuthDbContext db, HttpContext http, CancellationToken ct)
    {
        var u = await db.Users.FirstOrDefaultAsync(x => x.UserId == id, ct);
        if (u is null) return Problem(404, "ไม่พบผู้ใช้");
        if (PasswordProblem(req.NewPassword) is { } pw) return pw;
        var by = p.Identity?.Name ?? "admin";
        u.PasswordHash = Hasher.HashPassword(u, req.NewPassword);
        u.MustChangePassword = true; u.PasswordChangedAt = DateTime.Now; u.UpdatedAt = DateTime.Now; u.UpdatedBy = by;
        Log(db, id, u.UserCode, by, "password_reset", "ผู้ดูแลตั้งรหัสใหม่ · บังคับเปลี่ยนเมื่อเข้าครั้งถัดไป", http);
        await db.SaveChangesAsync(ct);
        return Results.NoContent();
    }

    // ---------- helpers ----------
    internal static TokenResponse IssueToken(AppUser u, JwtSettings jwt)
    {
        var expires = DateTime.UtcNow.Add(JwtSettings.Lifetime);
        var id = new ClaimsIdentity();
        id.AddClaim(new Claim("sub", u.UserId.ToString()));
        id.AddClaim(new Claim("name", u.UserCode));
        id.AddClaim(new Claim("dn", u.DisplayName));
        foreach (var r in u.Roles) id.AddClaim(new Claim("role", $"{r.App}:{r.Role}"));
        if (u.MustChangePassword) id.AddClaim(new Claim("mcp", "1"));
        var token = new JsonWebTokenHandler().CreateToken(new SecurityTokenDescriptor
        {
            Issuer = JwtSettings.Issuer, Audience = JwtSettings.Audience, Subject = id, Expires = expires,
            SigningCredentials = new SigningCredentials(jwt.Key, SecurityAlgorithms.HmacSha256)
        });
        return new TokenResponse(token, "Bearer", expires, u.MustChangePassword, ToDto(u));
    }

    private static UserDto ToDto(AppUser u) => new(u.UserId, u.UserCode, u.DisplayName, u.Team, u.IsActive, u.MustChangePassword, u.LastLoginAt,
        u.Roles.OrderBy(r => r.App).ThenBy(r => r.Role).Select(r => new RoleDto(r.App, r.Role)).ToList());

    private static async Task<AppUser?> LoadUser(AuthDbContext db, ClaimsPrincipal p, CancellationToken ct)
    {
        if (!int.TryParse(p.FindFirstValue("sub"), out var id)) return null;
        return await db.Users.Include(x => x.Roles).FirstOrDefaultAsync(x => x.UserId == id && x.IsActive, ct);
    }

    private static void Log(AuthDbContext db, int? userId, string? codeTried, string? by, string what, string? detail, HttpContext http) =>
        db.UserLogs.Add(new AppUserLog { UserId = userId, UserCodeTried = codeTried?.Length > 20 ? codeTried[..20] : codeTried, EventAt = DateTime.Now, ByUser = by, What = what, Detail = detail, IpAddress = http.Connection.RemoteIpAddress?.ToString(), SourceApp = SourceApp.Nj });

    private static IResult? Validate(string? code, string? name, string? password)
    {
        if (string.IsNullOrWhiteSpace(code) || !CodeRx.IsMatch(code.Trim())) return Problem(400, "รหัสผู้ใช้ไม่ถูกต้อง", "ใช้ตัวอักษรอังกฤษ ตัวเลข . _ - ยาว 3-20 ตัว");
        if (string.IsNullOrWhiteSpace(name) || name.Trim().Length > 100) return Problem(400, "ชื่อที่แสดงต้องไม่ว่างและไม่เกิน 100 ตัวอักษร");
        return PasswordProblem(password);
    }

    private static IResult? PasswordProblem(string? pw) =>
        string.IsNullOrEmpty(pw) || pw.Length < MinPassword || pw.Length > MaxPassword ? Problem(400, "รหัสผ่านไม่ผ่านเงื่อนไข", $"ต้องยาว {MinPassword}-{MaxPassword} ตัวอักษร") : null;

    private static IResult? RolesProblem(IReadOnlyList<RoleDto>? roles)
    {
        if (roles is null) return Problem(400, "ต้องระบุสิทธิ์ (roles)");
        foreach (var r in roles)
        {
            if (!Apps.Contains(r.App)) return Problem(400, "ระบบ (App) ไม่ถูกต้อง", "ใช้ NJ, JW หรือ IB");
            if (!RoleRx.IsMatch(r.Role ?? "")) return Problem(400, "ชื่อสิทธิ์ไม่ถูกต้อง", r.Role);
            if (r.App == SourceApp.Nj && !NjRoles.Contains(r.Role)) return Problem(400, "สิทธิ์ของ NJ ต้องเป็นหนึ่งใน " + string.Join(", ", NjRoles), r.Role);
        }
        return null;
    }

    private static IResult Problem(int status, string title, string? detail = null) => Results.Problem(title: title, detail: detail, statusCode: status);
}
