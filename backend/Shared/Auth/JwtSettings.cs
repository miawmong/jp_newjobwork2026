using System.Security.Cryptography;
using System.Text;
using JobworkDispatch.Shared.Data;
using Microsoft.Extensions.Hosting;
using Microsoft.IdentityModel.Tokens;

namespace JobworkDispatch.Shared.Auth;

/// <summary>
/// ค่า JWT: อายุ 24 ชั่วโมง (ผู้ใช้ตัดสิน 2026-12-18) · คีย์เซ็นต์อ่านจาก JWT_SIGNING_KEY (ตัวแปรสภาพแวดล้อม หรือ .env ตอน Development; ยาว ≥ 32 ตัวอักษร)
/// ถ้าไม่ตั้งค่าตอน Development จะสุ่มคีย์ชั่วคราวต่อการรัน (token เก่าใช้ไม่ได้หลังรีสตาร์ท) · นอก Development ถ้าไม่ตั้งค่า = ไม่ยอมเริ่ม
/// ห้ามพิมพ์/log คีย์
/// </summary>
public sealed class JwtSettings
{
    public const string Issuer = "JobworkDispatch";
    public const string Audience = "JobworkDispatch";
    public static readonly TimeSpan Lifetime = TimeSpan.FromHours(24);

    public SymmetricSecurityKey Key { get; }
    public bool IsEphemeralKey { get; }

    private JwtSettings(byte[] key, bool ephemeral) { Key = new SymmetricSecurityKey(key); IsEphemeralKey = ephemeral; }

    public static JwtSettings Load(IHostEnvironment env)
    {
        var fromEnv = Environment.GetEnvironmentVariable("JWT_SIGNING_KEY");
        if (string.IsNullOrWhiteSpace(fromEnv) && env.IsDevelopment())
            ErpDatabaseOptions.ReadDotEnv(env.ContentRootPath).TryGetValue("JWT_SIGNING_KEY", out fromEnv);
        if (!string.IsNullOrWhiteSpace(fromEnv))
        {
            if (fromEnv.Length < 32) throw new InvalidOperationException("JWT_SIGNING_KEY ต้องยาวอย่างน้อย 32 ตัวอักษร");
            return new JwtSettings(Encoding.UTF8.GetBytes(fromEnv), false);
        }
        if (!env.IsDevelopment()) throw new InvalidOperationException("ยังไม่ได้ตั้งค่า JWT_SIGNING_KEY");
        return new JwtSettings(RandomNumberGenerator.GetBytes(48), true);
    }
}
