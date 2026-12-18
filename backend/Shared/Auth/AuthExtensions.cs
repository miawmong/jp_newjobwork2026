using JobworkDispatch.Shared.Data;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;

namespace JobworkDispatch.Shared.Auth;

/// <summary>token ที่ยังมีธง "ต้องเปลี่ยนรหัสผ่าน" (mcp=1) ใช้ได้เฉพาะ endpoint นโยบาย AnyAuthenticated (me / change-password)</summary>
public sealed class PasswordUpToDateRequirement : IAuthorizationRequirement { }

public sealed class PasswordUpToDateHandler : AuthorizationHandler<PasswordUpToDateRequirement>
{
    protected override Task HandleRequirementAsync(AuthorizationHandlerContext context, PasswordUpToDateRequirement requirement)
    {
        if (context.User.FindFirst("mcp")?.Value != "1") context.Succeed(requirement);
        return Task.CompletedTask;
    }
}

public static class AuthExtensions
{
    public static IServiceCollection AddAppAuth(this IServiceCollection services, IHostEnvironment env)
    {
        var jwt = JwtSettings.Load(env);
        services.AddSingleton(jwt);

        // EF Core: MaxBatchSize(1) = หนึ่ง statement ต่อหนึ่งคำสั่ง ไม่ให้ EF สร้าง MERGE/VALUES หลายแถวที่ SQL 2008 อาจไม่ชอบ; UseCompatibilityLevel(100) = SQL 2008
        services.AddDbContext<AuthDbContext>((sp, o) =>
            o.UseSqlServer(sp.GetRequiredService<ErpDatabaseOptions>().BuildConnectionString(), s => { s.UseCompatibilityLevel(100); s.MaxBatchSize(1); }));

        services.AddSingleton<IAuthorizationHandler, PasswordUpToDateHandler>();
        services.AddAuthorizationBuilder()
            .SetDefaultPolicy(new AuthorizationPolicyBuilder().RequireAuthenticatedUser().AddRequirements(new PasswordUpToDateRequirement()).Build())
            .AddPolicy(AuthEndpoints.PolicyAny, p => p.RequireAuthenticatedUser())
            .AddPolicy(AuthEndpoints.PolicyNjMember, p => p.RequireAuthenticatedUser().RequireAssertion(c => c.User.HasClaim(x => x.Type == "role" && x.Value.StartsWith("NJ:"))).AddRequirements(new PasswordUpToDateRequirement()))
            .AddPolicy(AuthEndpoints.PolicyNjAdmin, p => p.RequireAuthenticatedUser().RequireRole("NJ:admin").AddRequirements(new PasswordUpToDateRequirement()));

        services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme).AddJwtBearer(o =>
        {
            o.MapInboundClaims = false;
            o.TokenValidationParameters = new TokenValidationParameters
            {
                ValidIssuer = JwtSettings.Issuer, ValidAudience = JwtSettings.Audience, IssuerSigningKey = jwt.Key,
                ValidateIssuer = true, ValidateAudience = true, ValidateIssuerSigningKey = true, ValidateLifetime = true, ClockSkew = TimeSpan.FromMinutes(1),
                NameClaimType = "name", RoleClaimType = "role"
            };
            // บัญชีที่ถูกปิดใช้งานหลังออก token แล้ว ต้องใช้ไม่ได้ทันที
            o.Events = new JwtBearerEvents
            {
                OnTokenValidated = async ctx =>
                {
                    var db = ctx.HttpContext.RequestServices.GetRequiredService<AuthDbContext>();
                    if (!int.TryParse(ctx.Principal?.FindFirst("sub")?.Value, out var id) || !await db.Users.AnyAsync(u => u.UserId == id && u.IsActive, ctx.HttpContext.RequestAborted))
                        ctx.Fail("บัญชีถูกปิดใช้งานหรือไม่มีอยู่");
                }
            };
        });
        return services;
    }
}
