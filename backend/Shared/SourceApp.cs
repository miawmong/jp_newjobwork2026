namespace JobworkDispatch.Shared;

/// <summary>
/// ค่าในคอลัมน์ <c>SourceApp varchar(10)</c> ("มาจากโปรแกรมนี้") ของตาราง ERP และตาราง NJ_ ที่โปรแกรมนี้เขียน
/// ผู้ใช้ยืนยัน 2026-12-18: แยกรหัสตามระบบ NJ / JW / IB (ดู CLAUDE.md)
/// </summary>
public static class SourceApp
{
    public const string Nj = "NJ";          // ระบบจ่ายงานอัจฉริยะ
    public const string Jobwork = "JW";     // ระบบจ่ายงานที่สร้างใหม่ (ต้นฉบับ FoxPro JobWork4)
    public const string InputBill = "IB";   // ระบบลงบิลที่สร้างใหม่ (ต้นฉบับ FoxPro InputBill)
}
