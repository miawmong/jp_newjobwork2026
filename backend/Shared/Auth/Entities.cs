namespace JobworkDispatch.Shared.Auth;

/// <summary>แถวของ <c>dbo.NJ_AppUser</c> — login ชุดเดียวของทั้ง 3 ระบบ (ดู docs/migrations-draft/0003_create_NJ_AppUser.sql)</summary>
public sealed class AppUser
{
    public int UserId { get; set; }
    public string UserCode { get; set; } = "";
    public string DisplayName { get; set; } = "";
    public string? Team { get; set; }
    public string PasswordHash { get; set; } = "";
    public bool MustChangePassword { get; set; } = true;
    public bool IsActive { get; set; } = true;
    public DateTime? LastLoginAt { get; set; }
    public DateTime? PasswordChangedAt { get; set; }
    public DateTime CreatedAt { get; set; }
    public string CreatedBy { get; set; } = "";
    public DateTime? UpdatedAt { get; set; }
    public string? UpdatedBy { get; set; }
    public string SourceApp { get; set; } = Shared.SourceApp.Nj;
    public List<AppUserRole> Roles { get; set; } = new();
}

/// <summary>แถวของ <c>dbo.NJ_AppUserRole</c> — สิทธิ์ต่อระบบ (App = NJ/JW/IB)</summary>
public sealed class AppUserRole
{
    public int UserId { get; set; }
    public string App { get; set; } = "";
    public string Role { get; set; } = "";
    public DateTime CreatedAt { get; set; }
    public string CreatedBy { get; set; } = "";
    public string SourceApp { get; set; } = Shared.SourceApp.Nj;
}

/// <summary>แถวของ <c>dbo.NJ_AppUserLog</c> — ห้ามใส่รหัสผ่าน/hash ใน Detail</summary>
public sealed class AppUserLog
{
    public int LogId { get; set; }
    public int? UserId { get; set; }
    public string? UserCodeTried { get; set; }
    public DateTime EventAt { get; set; }
    public string? ByUser { get; set; }
    public string What { get; set; } = "";
    public string? Detail { get; set; }
    public string? IpAddress { get; set; }
    public string SourceApp { get; set; } = Shared.SourceApp.Nj;
}
