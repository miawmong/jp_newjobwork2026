namespace JobworkDispatch.Nj.Data;

/// <summary>ชุดข้อมูลอ่านอย่างเดียวที่พอร์ตจาก DispatchBrain/sql (SQL 2008 R2) — ชื่อชุดผลลัพธ์ตามลำดับในไฟล์ SQL</summary>
public sealed record DatasetInfo(string Name, string File, string[] Sets, string Description, bool UsesDays = false);

public static class Datasets
{
    public const int DefaultDays = 45;   // ค่าเริ่มต้นเดิม (queueDays) ของระบบจ่ายงานอัจฉริยะ

    public static readonly IReadOnlyList<DatasetInfo> All = new DatasetInfo[]
    {
        new("dispatch", "dispatch_queue.sql", new[] { "queue", "lot_steps", "orders", "continuity", "jobgroup", "lot_jobs", "lot_remarks", "hidden", "lot_info", "lot_center", "lot_gems", "lot_mats", "newdesign_paid", "newdesign_emp" },
            "คิวจ่ายงานทั้งหมด (งานรอขั้นถัดไป, ความคืบหน้า Lot, กำหนดส่ง, ช่างล่าสุด, พลอย/วัตถุดิบของ Lot)", UsesDays: true),
        new("holding", "holding.sql", new[] { "jobs", "perf", "empstep" }, "งานที่ช่างถืออยู่ (บ้านช่าง) + ผลงาน 90 วัน + ยอดบิลต่อขั้น 30 วัน"),
        new("qc", "qc.sql", new[] { "queue", "staff", "skill", "today", "rotation", "flow", "rush" }, "คิวและภาพรวม QC"),
        new("qc-kpi", "qc_kpi.sql", new[] { "base", "find", "esc", "workdays", "persondays", "std" }, "KPI ผู้ตรวจ QC"),
        new("qc-remarks", "qc_remarks.sql", new[] { "by_emp", "by_step", "codes" }, "หมายเหตุ QC ที่เขียนบนบิล"),
        new("routes", "routes.sql", new[] { "transitions" }, "เส้นทางผลิตที่เรียนรู้ (ขั้นปัจจุบัน → ขั้นถัดไป)"),
        new("repair-routes", "repair_routes.sql", new[] { "repair_emp" }, "ใครทำงานซ่อม"),
        new("mat-steps", "mat_steps.sql", new[] { "steps" }, "วัตถุดิบแต่ละรหัสเบิกไปใช้ในขั้นไหน"),
        new("shadow", "shadow.sql", new[] { "steps", "picks" }, "เทียบกฎกับสิ่งที่คนทำจริง (30 วัน / 14 วัน)"),
        new("silver-limit", "silver_limit.sql", new[] { "emp" }, "ข้อมูลดิบเพดานน้ำหนักเงินของช่างแต่ละคน"),
    };

    public static DatasetInfo? Find(string name) => All.FirstOrDefault(d => string.Equals(d.Name, name, StringComparison.OrdinalIgnoreCase));
}
