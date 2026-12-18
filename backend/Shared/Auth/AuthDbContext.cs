using Microsoft.EntityFrameworkCore;

namespace JobworkDispatch.Shared.Auth;

/// <summary>EF Core เฉพาะ 3 ตาราง NJ_AppUser* (ตารางเดี่ยว CRUD ง่าย — ผู้ใช้ตัดสิน 2026-12-18) ไม่แตะตาราง ERP</summary>
public sealed class AuthDbContext : DbContext
{
    public AuthDbContext(DbContextOptions<AuthDbContext> options) : base(options) { }

    public DbSet<AppUser> Users => Set<AppUser>();
    public DbSet<AppUserRole> UserRoles => Set<AppUserRole>();
    public DbSet<AppUserLog> UserLogs => Set<AppUserLog>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<AppUser>(e =>
        {
            e.ToTable("NJ_AppUser", "dbo");
            e.HasKey(x => x.UserId);
            e.Property(x => x.UserCode).HasMaxLength(20).IsUnicode(false);
            e.Property(x => x.DisplayName).HasMaxLength(100);
            e.Property(x => x.Team).HasMaxLength(50);
            e.Property(x => x.PasswordHash).HasMaxLength(255).IsUnicode(false);
            e.Property(x => x.CreatedBy).HasMaxLength(50).IsUnicode(false);
            e.Property(x => x.UpdatedBy).HasMaxLength(50).IsUnicode(false);
            e.Property(x => x.SourceApp).HasMaxLength(10).IsUnicode(false);
            foreach (var c in new[] { nameof(AppUser.LastLoginAt), nameof(AppUser.PasswordChangedAt), nameof(AppUser.CreatedAt), nameof(AppUser.UpdatedAt) })
                e.Property(c).HasColumnType("datetime");
            e.HasMany(x => x.Roles).WithOne().HasForeignKey(r => r.UserId);
        });
        b.Entity<AppUserRole>(e =>
        {
            e.ToTable("NJ_AppUserRole", "dbo");
            e.HasKey(x => new { x.UserId, x.App, x.Role });
            e.Property(x => x.App).HasMaxLength(10).IsUnicode(false);
            e.Property(x => x.Role).HasMaxLength(30).IsUnicode(false);
            e.Property(x => x.CreatedBy).HasMaxLength(50).IsUnicode(false);
            e.Property(x => x.SourceApp).HasMaxLength(10).IsUnicode(false);
            e.Property(x => x.CreatedAt).HasColumnType("datetime");
        });
        b.Entity<AppUserLog>(e =>
        {
            e.ToTable("NJ_AppUserLog", "dbo");
            e.HasKey(x => x.LogId);
            e.Property(x => x.UserCodeTried).HasMaxLength(20).IsUnicode(false);
            e.Property(x => x.ByUser).HasMaxLength(50).IsUnicode(false);
            e.Property(x => x.What).HasMaxLength(30).IsUnicode(false);
            e.Property(x => x.Detail).HasMaxLength(500);
            e.Property(x => x.IpAddress).HasMaxLength(45).IsUnicode(false);
            e.Property(x => x.SourceApp).HasMaxLength(10).IsUnicode(false);
            e.Property(x => x.EventAt).HasColumnType("datetime");
        });
    }
}
