using Microsoft.Data.SqlClient;

namespace JobworkDispatch.Shared.Data;

/// <summary>
/// ค่าเชื่อมต่อฐานข้อมูล ERP (SQL Server 2008 R2) — อ่านจากตัวแปรสภาพแวดล้อม DB_ENVIRONMENT / DB_SERVER / DB_PORT / DB_NAME / DB_USER / DB_PASSWORD
/// ตอนพัฒนา (Development) อ่านจากไฟล์ .env ที่ root ของโปรเจกต์ (ไฟล์นี้ผู้ใช้กรอกเอง ห้าม commit) โดยไม่คัดลอกค่าไปไว้ที่อื่น
/// ห้าม log หรือส่งค่าเหล่านี้ออกไปที่ใด (ดู CLAUDE.md กฎความปลอดภัย)
/// </summary>
public sealed class ErpDatabaseOptions
{
    /// <summary>ชื่อ Database Test เท่านั้นที่อนุญาตระหว่างพัฒนา (ผู้ใช้ยืนยันว่า PrincessDataSQL2008 = Test; มี PrincessData / PrincessData_Test อยู่บนเซิร์ฟเวอร์เดียวกัน ห้ามสับสน)</summary>
    public const string ExpectedTestDatabase = "PrincessDataSQL2008";

    public string Environment { get; init; } = "";
    public string Server { get; init; } = "";
    public string Port { get; init; } = "";
    public string Database { get; init; } = "";
    public string User { get; init; } = "";
    public string Password { get; init; } = "";

    /// <summary>ข้อความอธิบายว่าตั้งค่าไม่ครบ/ไม่ปลอดภัยอย่างไร (ไม่มีค่าลับ) — null = ใช้ได้</summary>
    public string? Problem { get; init; }
    public bool IsUsable => Problem is null;

    public string BuildConnectionString()
    {
        if (!IsUsable) throw new InvalidOperationException(Problem);
        var b = new SqlConnectionStringBuilder
        {
            DataSource = string.IsNullOrWhiteSpace(Port) ? Server : $"{Server},{Port}",
            InitialCatalog = Database,
            UserID = User,
            Password = Password,
            // SQL Server 2008 R2 มักไม่รองรับ TLS รุ่นใหม่ → ไม่เข้ารหัส (เฉพาะ Test; ดู spac_NJ.md หัวข้อ Convention)
            Encrypt = false,
            TrustServerCertificate = true,
            ConnectTimeout = 10,
            ApplicationName = "JobworkDispatch.Api"
        };
        return b.ConnectionString;
    }

    public static ErpDatabaseOptions Load(string contentRoot, bool allowDotEnv)
    {
        var fromFile = allowDotEnv ? ReadDotEnv(contentRoot) : new Dictionary<string, string>();
        string Get(string key) => System.Environment.GetEnvironmentVariable(key) is { Length: > 0 } v ? v : fromFile.GetValueOrDefault(key, "");

        var o = new ErpDatabaseOptions
        {
            Environment = Get("DB_ENVIRONMENT"), Server = Get("DB_SERVER"), Port = Get("DB_PORT"),
            Database = Get("DB_NAME"), User = Get("DB_USER"), Password = Get("DB_PASSWORD")
        };
        string? problem = null;
        var missing = new[] { ("DB_ENVIRONMENT", o.Environment), ("DB_SERVER", o.Server), ("DB_NAME", o.Database), ("DB_USER", o.User), ("DB_PASSWORD", o.Password) }
            .Where(x => string.IsNullOrWhiteSpace(x.Item2)).Select(x => x.Item1).ToList();
        if (missing.Count > 0) problem = "ยังตั้งค่าฐานข้อมูลไม่ครบ: ขาด " + string.Join(", ", missing) + " (ใส่ในไฟล์ .env หรือตัวแปรสภาพแวดล้อม)";
        else if (!string.Equals(o.Environment, "TEST", StringComparison.OrdinalIgnoreCase)) problem = "DB_ENVIRONMENT ต้องเป็น TEST ระหว่างพัฒนา — ปฏิเสธการเชื่อมต่อ";
        else if (!string.Equals(o.Database, ExpectedTestDatabase, StringComparison.OrdinalIgnoreCase)) problem = $"DB_NAME ต้องเป็น {ExpectedTestDatabase} (Database Test) — ปฏิเสธการเชื่อมต่อ";
        return new ErpDatabaseOptions
        {
            Environment = o.Environment, Server = o.Server, Port = o.Port, Database = o.Database, User = o.User, Password = o.Password, Problem = problem
        };
    }

    /// <summary>หา .env ขึ้นไปจากโฟลเดอร์ของโปรเจกต์ (สูงสุด 6 ระดับ) แล้วแยก KEY=VALUE — ไม่ log เนื้อหา</summary>
    internal static Dictionary<string, string> ReadDotEnv(string start)
    {
        var map = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        var dir = new DirectoryInfo(start);
        for (var i = 0; i < 6 && dir is not null; i++, dir = dir.Parent)
        {
            var path = Path.Combine(dir.FullName, ".env");
            if (!File.Exists(path)) continue;
            foreach (var raw in File.ReadAllLines(path))
            {
                var line = raw.Trim();
                if (line.Length == 0 || line[0] == '#') continue;
                var eq = line.IndexOf('=');
                if (eq <= 0) continue;
                var key = line[..eq].Trim();
                var val = line[(eq + 1)..].Trim();
                if (val.Length >= 2 && (val[0] == '"' && val[^1] == '"' || val[0] == '\'' && val[^1] == '\'')) val = val[1..^1];
                map[key] = val;
            }
            break;
        }
        return map;
    }
}
