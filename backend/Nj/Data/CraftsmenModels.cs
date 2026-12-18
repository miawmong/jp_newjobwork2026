namespace JobworkDispatch.Nj.Data;

/// <summary>สถิติช่าง × ประเภทงาน (งานใหม่ 180 วันล่าสุด) — ผลชุดที่ 1 ของ craftsmen.sql</summary>
public sealed class CraftsmanStat
{
    public int EmpCode { get; set; }
    public int JobType { get; set; }
    public int? Jobs { get; set; }
    public decimal? Qty { get; set; }
    public int? ActiveDays { get; set; }
    /// <summary>เวลาเฉลี่ยจากจ่ายถึงลงบิลครบ (วัน) เฉพาะใบที่ลงบิลครบแล้ว</summary>
    public decimal? Tat { get; set; }
    /// <summary>สัดส่วนงานไม่ปกติ (ส่งซ่อม+ไม่ผ่าน+เสีย) ต่องานที่ลงบิลแล้ว</summary>
    public decimal? Nonok { get; set; }
    public int? OpenJobs { get; set; }
    public decimal? OpenQty { get; set; }
    public string? LastJob { get; set; }
}

/// <summary>ข้อมูลช่างจาก TEmpProfile — ผลชุดที่ 2 (f1..f7 = ความสามารถ/ขั้นตอนที่ช่างทำได้)</summary>
public sealed class CraftsmanProfile
{
    public int EmpCode { get; set; }
    public string? Name { get; set; }
    public bool F1 { get; set; } public bool F2 { get; set; } public bool F3 { get; set; } public bool F4 { get; set; }
    public bool F5 { get; set; } public bool F6 { get; set; } public bool F7 { get; set; }
    public bool Status { get; set; }
    public bool LockWgOver { get; set; }
    public bool NotOpen { get; set; }
}

/// <summary>ยอดหักช่างที่ทำเสีย (Job_EmpDamage) 180 วัน — ผลชุดที่ 3</summary>
public sealed class CraftsmanDamage
{
    public int EmpCode { get; set; }
    public int? Rows { get; set; }
    public decimal? Baht { get; set; }
}

public sealed record CraftsmenResult(IReadOnlyList<CraftsmanStat> Stats, IReadOnlyList<CraftsmanProfile> Profiles, IReadOnlyList<CraftsmanDamage> Damages, DateTime GeneratedAt);
