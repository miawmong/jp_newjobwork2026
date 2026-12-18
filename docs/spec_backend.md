# spec_backend — แผนและ Checklist ของ Backend (.NET)

> ร่างโดย Claude 2026-12-18 ตามที่ผู้ใช้สั่ง ("ทำแผน BackEnd และ Checklist ให้ดู") — **ยังไม่ใช่แผนที่ผู้ใช้อนุมัติ** · รายการที่ขึ้นต้น `❓` ต้องให้ผู้ใช้ตัดสินก่อนลงมือ
> ชื่อไฟล์ตามที่ผู้ใช้ระบุ (`spec_backend.md`) — spec รายระบบอื่นใช้ชื่อ `spac_*.md` · กฎกลาง/ความปลอดภัยอยู่ใน `CLAUDE.md` และ `docs/spac_NJ.md` (หัวข้อ Convention, ขอบเขตการทำงานของ Claude) ไฟล์นี้ไม่แทนที่ แต่ลงรายละเอียดเฉพาะ Backend
> **กฎการทำงาน (ผู้ใช้สั่ง 2026-12-18): ก่อนเริ่มงานทุกครั้งให้เปิด checklist นี้ (และ checklist ใน `spac_NJ.md`) ดูว่าอะไรทำแล้ว และติ๊ก `[x]` หลังทำเสร็จ** · `[x]` = ทำแล้วและตรวจแล้ว · `[ ]` = ยังไม่ทำ · ⚠️ = ต้องแจ้ง/ขออนุมัติก่อนรัน

## 1. สถานะปัจจุบัน (ตรวจจริง 2026-12-18)

| เรื่อง | สถานะ |
|---|---|
| โครงโซลูชัน `backend/JobworkDispatch.slnx` (`Api`, `Shared`, `Nj`, `Jobwork`, `InputBill`) | มี · `dotnet build` ผ่าน (.NET SDK 10.0.405 ที่ `C:\Program Files\dotnet\` — **ไม่อยู่ใน PATH ของ Git Bash** ต้องเรียกด้วยพาธเต็ม หรือใช้ PowerShell) |
| API ที่รันได้ | `/health`, `/api/{nj,jobwork,inputbill}/ping`, OpenAPI JSON 3 เอกสาร (`/openapi/nj.json` ฯลฯ, เฉพาะ Development) — รันจริงแล้ว ตอบ 200 |
| Swagger UI (หน้าเว็บทดสอบ + ปุ่ม Authorize) | **มีแล้ว (เฟส B1, 2026-12-18)** ที่ `/swagger` เฉพาะ Development · ตรวจ 200 + ลิสต์ 3 เอกสาร + Bearer scheme ใน JSON (ยังไม่ได้ดูด้วยตา) |
| Authentication / Authorization (JWT, login, role) | **ยังไม่ได้ทำ** (ตารางบน Test พร้อมแล้ว: `NJ_AppUser`, `NJ_AppUserRole`, `NJ_AppUserLog`) |
| การเชื่อมต่อ DB | **ยังไม่ได้ตั้ง** (ยังไม่มี connection string, ไม่มีโค้ดเข้าถึง DB) |
| Endpoint ธุรกิจ | ไม่มี · โปรเจกต์ `Tests` ไม่มี · แพ็กเกจ `Microsoft.AspNetCore.OpenApi` อัปเป็น 10.0.16 แล้ว (กันช่องโหว่ GHSA-v5pm-xwqc-g5wc) |

## 2. สถาปัตยกรรม (ตัดสินแล้ว / ข้อเสนอ)

**ตัดสินแล้ว** (ผู้ใช้ตอบ 2026-12-16–18; ที่มา `CLAUDE.md`, `spac_NJ.md`)
- .NET 10 · ASP.NET Core Web API เดียว (modular monolith) แยก 3 กลุ่ม `Nj` / `Jobwork` / `InputBill` + `Shared` · กลุ่มหนึ่งห้ามอ้างอิงอีกกลุ่ม (ผ่าน `Shared` เท่านั้น) · OpenAPI แยก 3 เอกสาร
- ฐานข้อมูล SQL Server **2008 R2** (ห้ามใช้ `OFFSET/FETCH`, `OPENJSON`, `STRING_AGG`, `IIF`, `FORMAT`, `TRY_CONVERT` ฯลฯ) · พัฒนาบน **Database Test (`PrincessDataSQL2008`) เท่านั้น** · Table ใหม่ขึ้นต้น `NJ_` อยู่ DB เดียวกับ ERP
- Login/role ชุดเดียวทั้ง 3 ระบบ (`NJ_AppUser`, JWT) · รหัสที่มา `NJ`/`JW`/`IB` · ข้อมูลที่ NJ สร้างเขียน `UserName='NJ'` และ `SourceApp='NJ'` · ไม่มีการล็อกบัญชีอัตโนมัติ · แอดมินคนแรกสร้างจากหน้าตั้งค่าครั้งแรก
- กฎธุรกิจรันที่ server (`Jobwork.Engine`) ไม่ใช่ที่เบราว์เซอร์ · Agent 07:00 และตัวกวาดรายการขยายหมดอายุเป็น hosted service ของ NJ
- Secrets (connection string, JWT key) ใช้ user-secrets / environment variable ห้าม commit · ห้ามใช้ SQL login ที่ฝังในโค้ด FoxPro

**ข้อเสนอ (ยังไม่ตัดสิน)**
- **เข้าถึงข้อมูล (ผู้ใช้ตัดสิน 2026-12-18):** แบบผสม — query ซับซ้อน = Dapper · ตารางเดี่ยว/CRUD ง่าย = EF Core (ต้องทดสอบ `UseCompatibilityLevel(100)` กับ 2008 R2 จริงก่อน)
- **Password:** hash แบบ salted ด้วย `PasswordHasher` ของ ASP.NET Core (PBKDF2) เก็บใน `NJ_AppUser.PasswordHash` — ไม่ย้าย `pinHash` เดิม
- **Token:** JWT Bearer อายุ 24 ชม. (ผู้ใช้ตัดสิน 2026-12-18) ไม่ทำ refresh token รอบแรก · claim: รหัสผู้ใช้, ชื่อ, และ role แยกตามระบบ (`NJ:dispatcher` ฯลฯ)
- **Swagger UI (ตัดสินแล้ว: Swashbuckle):** `Microsoft.AspNetCore.OpenApi` ให้แค่ JSON จึงเพิ่ม `Swashbuckle.AspNetCore.SwaggerUI` ชี้ไป JSON ทั้ง 3 เอกสาร + ปุ่ม Authorize แบบ Bearer เปิดเฉพาะ Development — ทำแล้วในเฟส B1
- **รูปแบบ error:** `ProblemDetails` (RFC 7807) ข้อความผู้ใช้เป็นภาษาไทย · ทุก endpoint validate input ซ้ำที่ server
- **เครือข่าย:** Next.js เรียก API จากฝั่ง server (BFF) → ไม่ต้องเปิด CORS ให้เบราว์เซอร์ในรอบแรก · bind/HTTPS ถ้าให้เครื่องอื่นใน LAN เข้า ตัดสินภายหลัง ❓
- **SQL Server TLS:** 2008 R2 มักไม่รองรับ TLS รุ่นใหม่ → ลอง `Encrypt=false` เฉพาะ Test; ถ้าต่อไม่ได้จริง ทางสำรองคือ ASP.NET Framework 4.8 (ตามที่ระบุใน `spac_NJ.md`)

## 3. Checklist การทำงาน

### เฟส B0 — ตัดสินใจก่อนลงมือ (ผู้ใช้ตอบ)
- [x] เห็นชอบแผนนี้ — ผู้ใช้ตอบ "ตามนี้เลย" 2026-12-18
- [x] Swagger UI = **Swashbuckle** (ผู้ใช้ตอบ 2026-12-18)
- [x] อายุ JWT = **24 ชั่วโมง** (ผู้ใช้ตอบ 2026-12-18) · ไม่ทำ refresh token รอบแรก (ผู้ใช้ไม่ได้คัดค้านหลังได้รับคำอธิบาย — ถ้าต้องการต่ออายุอัตโนมัติให้บอก)
- [x] รหัสผ่านขั้นต่ำ ≥ 8 ตัวอักษร · **ไม่ล็อกบัญชีและไม่จำกัดจำนวนครั้งที่ใส่ผิด** (ผู้ใช้ตอบ 2026-12-18 — ตัดข้อเสนอ rate limit ออกจากแผนแล้ว) · ยังบันทึก `login_failed` ลง log ตามเดิม
- [x] วิธีตั้ง connection string: ผู้ใช้สั่ง 2026-12-18 "ให้ไปอ่าน user/password/connection ใน `.env`" → โค้ดอ่านค่า `DB_ENVIRONMENT/DB_SERVER/DB_PORT/DB_NAME/DB_USER/DB_PASSWORD` จาก `.env` (Development) หรือตัวแปรสภาพแวดล้อม (ที่อื่น) **โดยไม่คัดลอกค่าไปไว้ที่ใด** (ตรงกับคำในไฟล์ `.env` ที่ว่า Claude ไม่คัดลอกค่าไปที่อื่น) · Claude ไม่พิมพ์ค่าในแชท/เอกสาร · `.env` อยู่ใน `.gitignore`
- [x] เข้าถึงข้อมูลแบบผสม (ผู้ใช้ตอบ 2026-12-18): **query ซับซ้อน = Dapper · ตารางเดี่ยว/CRUD ง่าย = EF Core** (ยังต้องทดสอบ `UseCompatibilityLevel(100)` กับ 2008 R2 จริง; ถ้า EF สร้าง SQL ที่ 2008 ไม่รู้จัก ให้ใช้ Dapper แทนเฉพาะจุด)
- [x] `JobLockEmp`: ผู้ใช้ตอบ 2026-12-18 "ถ้า NJ ไม่ได้เรียกใช้ก็ไม่ต้องทำอะไร ให้ถามก่อนว่า NJ เรียกใช้ไหม" → **ตรวจแล้ว: ระบบเดิมของ NJ เรียกใช้แบบอ่านอย่างเดียว** (`DispatchBrain/sql/bill_prep.sql` บรรทัด 84-85: `SELECT JobCode, JobList FROM JobLockEmp WHERE EmpCode = …` เพื่อบล็อกการเปิดบิลของช่างที่ถูกล็อกรหัสงาน) → **NJ อ่านอย่างเดียว ไม่เขียน ไม่ทำหน้าจัดการ ไม่ต้อง `ALTER`**

### เฟส B1 — Swagger UI ให้ทดสอบได้ (ไม่แตะ DB)
- [x] โครงโซลูชัน + `Api` host build ผ่าน, OpenAPI 3 เอกสาร, `/health`, `ping` ×3 (ตรวจจริง 2026-12-18)
- [x] เพิ่ม Swagger UI (Swashbuckle.AspNetCore.SwaggerUI 11.0.1, เฉพาะ Development) ที่ `/swagger` เลือกเอกสาร nj / jobwork / inputbill ได้จากเมนู — ตรวจจริง: `/swagger/index.html` ตอบ 200 และ `index.js` ลิสต์ 3 เอกสาร
- [x] ตั้งค่า Bearer (JWT) security scheme ในทั้ง 3 เอกสาร → มีปุ่ม Authorize (ตรวจ: `components.securitySchemes.Bearer` อยู่ใน `/openapi/nj.json`; **ยังไม่ได้ดูหน้าเว็บด้วยตา** และกดแล้วยังไม่มี login ให้ได้ token จนกว่าเฟส B3)
- [ ] ตรวจว่า Production ไม่เปิด Swagger/OpenAPI (โค้ดครอบด้วย `IsDevelopment()` แล้ว แต่ยังไม่ได้รันโหมด Production ทดสอบ)
- [x] อัปเดต `backend/README.md` (URL ของ Swagger, คำสั่งรัน — ระบุว่าใช้ `dotnet` ผ่านพาธเต็ม/PowerShell)

### เฟส B2 — ชั้นเชื่อมต่อ DB (`Shared`) ⚠️ ต้องใช้ connection string ของ Test
- [x] อ่านค่าเชื่อมต่อจาก `.env` (Development) / ตัวแปรสภาพแวดล้อม `DB_*` (`Shared/Data/ErpDatabaseOptions.cs`) — ไม่มีค่าในไฟล์โค้ด; `.env` อยู่ใน `.gitignore` (โปรเจกต์นี้ยังไม่ใช่ git repo)
- [x] **ตัวกันผิดฐาน:** ปฏิเสธถ้า `DB_ENVIRONMENT` ≠ `TEST` หรือ `DB_NAME` ≠ `PrincessDataSQL2008`; และหลังต่อทุกครั้งตรวจ `SELECT DB_NAME()` อีกชั้นก่อนคืน connection · รายงานรุ่น SQL Server (`SERVERPROPERTY('ProductVersion')` ขึ้นต้น 10.50 = 2008 R2) ไม่ใช่เงื่อนไขปฏิเสธ
- [x] Connection factory `ErpDatabase.OpenAsync` (`Microsoft.Data.SqlClient` 8.0.0, `Encrypt=false` เฉพาะ Test; แก้แพ็กเกจแฝง `Microsoft.Bcl.Cryptography` มีช่องโหว่ → ปักเป็น 11.0.1, `dotnet list package --vulnerable` สะอาด)
- [~] ตัวช่วย SQL 2008 R2: ตัวรัน/ตัวกัน SQL อ่านอย่างเดียวทำแล้ว (`ReadOnlySql`, ดูเฟส B4) · การแบ่งหน้า `ROW_NUMBER()` ยังไม่ทำ (ทำเมื่อมี endpoint ที่ต้องแบ่งหน้า) · EF Core ทดสอบแล้วว่าอ่านตารางผู้ใช้ได้ (`UseCompatibilityLevel(100)`) ส่วน Skip/Take ยังไม่ทดสอบ
- [x] ทดสอบกับ Test จริง 2026-12-18 (อ่านอย่างเดียว `SELECT DB_NAME(), SERVERPROPERTY('ProductVersion')`): `GET /health/db` → 200 `database=PrincessDataSQL2008`, `sqlVersion=10.50.6560.0`, `isSql2008R2=true` · ผลลัพธ์ไม่มีค่าลับ
- [ ] ⚠️ `/health/db` ตอนนี้ **ยังเปิดโดยไม่ต้อง login** (ชั่วคราว) — ต้องย้ายไปหลัง `[Authorize]` (admin) ในเฟส B3
- [ ] ทดสอบ EF Core `UseCompatibilityLevel(100)` + Skip/Take กับ 2008 R2 จริง (ผู้ใช้เลือกแบบผสม EF + Dapper) — ยังไม่ได้เพิ่มแพ็กเกจ EF Core/Dapper (เพิ่มตอนเริ่มใช้ใน B3)

### เฟส B3 — Authentication / Authorization (เป้าหมายที่ผู้ใช้อยากทดสอบใน Swagger)
> โค้ดเขียนแล้ว 2026-12-18 (`backend/Shared/Auth/`): build ผ่าน 0 warning · ตรวจแล้วเฉพาะส่วนที่ไม่เขียนฐานข้อมูล · **ส่วนเขียน (setup/login/เปลี่ยนรหัส/จัดการผู้ใช้) ยังไม่ได้ทดสอบ — ให้ผู้ใช้ทดสอบใน Swagger** (Claude ไม่ได้ทดสอบเขียนเอง เพื่อไม่ให้แถวทดสอบไปกินสิทธิ์ "ตั้งค่าครั้งแรก")
- [x] `PasswordHasher` (PBKDF2, ASP.NET Core) + EF Core อ่าน/เขียน `NJ_AppUser`, `NJ_AppUserRole`, `NJ_AppUserLog` (`UseCompatibilityLevel(100)`, `MaxBatchSize(1)`) — ตรวจจริง: `GET /api/auth/setup-status` อ่านตาราง `NJ_AppUser` บน 2008 R2 ผ่าน EF ได้ (`needsSetup:true`)
- [x] **ตั้งค่าครั้งแรก** `POST /api/auth/setup`: ใช้ได้เฉพาะเมื่อ `NJ_AppUser` ว่าง · สร้างแอดมินคนแรก (`NJ:admin`, ไม่บังคับเปลี่ยนรหัส เพราะผู้ใช้ตั้งเอง) · คืน token · log `created` — ✅ ตรวจ validation แล้ว (400) · ✅ **ผู้ใช้ทดสอบสร้างจริงแล้ว 2026-12-18** (Claude อ่านตารางยืนยัน: `NJ_AppUser` 1 แถว `admin01`, `MustChangePassword=0`, `NJ_AppUserRole` = `NJ:admin`, log `created`, hash เป็นรูปแบบ Identity v3 ยาว 84 ไม่ใช่รหัสผ่านจริง)
- [x] `POST /api/auth/login`: รหัสผิด/ไม่มีผู้ใช้/บัญชีปิด → 401 ข้อความเดียวกัน · **ไม่จำกัดจำนวนครั้งที่ใส่ผิด ไม่ล็อกบัญชี** · log `login_ok`/`login_failed` (+IP, ไม่ใส่รหัสผ่าน) · อัปเดต `LastLoginAt` · rehash อัตโนมัติถ้าจำเป็น — ✅ login สำเร็จ 1 ครั้ง (log `login_ok`, IP, `LastLoginAt` ถูกอัปเดต; ไม่มีรหัสผ่านใน `Detail`) · ❓ ยังไม่ได้ทดสอบ login ผิดรหัส
- [x] `POST /api/auth/change-password` (≥ 8 ตัวอักษร) คืน token ใหม่ + บังคับเปลี่ยนเมื่อ `MustChangePassword=1` (token มีธง `mcp` ใช้ได้เฉพาะ `/me` และ `/change-password`) — ❓ ยังไม่ได้ทดสอบ
- [x] `GET /api/auth/me` (ผู้ใช้ปัจจุบัน + สิทธิ์) — ✅ ไม่มี token → 401
- [x] JWT อายุ 24 ชม., HS256, คีย์จาก `JWT_SIGNING_KEY` (`.env`/ตัวแปรสภาพแวดล้อม, ≥ 32 ตัวอักษร) — ถ้าไม่ตั้งตอน Development จะสุ่มคีย์ต่อการรัน (**token หมดอายุเมื่อรีสตาร์ท API**); นอก Development ไม่ตั้ง = ไม่ยอมเริ่ม · บัญชีที่ถูกปิดหลังออก token ใช้ไม่ได้ทันที (ตรวจ DB ทุก request)
- [x] policy: ค่าเริ่มต้น = ต้อง login + ไม่มีธงเปลี่ยนรหัสผ่าน · `AnyAuthenticated` · `NjAdmin` (role `NJ:admin`) · role ของ NJ: `dispatcher, auditor, qclead, gem, mat, center, admin` · role ของ JW/IB ยังไม่กำหนด (รับชื่อรูปแบบ `[a-z_]` ไว้ก่อน)
- [x] จัดการผู้ใช้ (เฉพาะ `NJ:admin`): `GET/POST /api/auth/users`, `PUT /api/auth/users/{id}` (ชื่อ/ทีม/เปิด-ปิด/สิทธิ์), `POST /api/auth/users/{id}/reset-password` · กันปิดหรือถอดแอดมิน NJ คนสุดท้าย · log `created`, `role_added/removed`, `activated/deactivated`, `password_reset` — ✅ ไม่ login → 401 · ❓ ยังไม่ได้ทดสอบ
- [x] `/health/db` ย้ายไปหลัง `NjAdmin` แล้ว — ✅ ไม่ login → 401
- [x] OpenAPI เอกสารที่ 4 ชื่อ `auth` ("เข้าสู่ระบบ / ผู้ใช้ (ใช้ร่วมทุกระบบ)") อยู่แรกสุดใน Swagger UI
- [ ] **ผู้ใช้ทดสอบใน Swagger:** `setup-status` (ต้องได้ `needsSetup:true`) → `setup` (ตั้งแอดมินคนแรก) → ก๊อป `accessToken` → ปุ่ม **Authorize** วาง token → `me` → `users` → สร้างผู้ใช้ทดสอบ → login ด้วยผู้ใช้นั้น (ต้องถูกบังคับเปลี่ยนรหัส: เรียก `users` ต้อง 403/401, `change-password` ต้องผ่าน) → login ผิดรหัส (ต้อง 401) → เรียกโดยไม่มี token (401) / role ไม่พอ (403)
- [x] เทียบ log รอบแรก (setup + login_ok): ครบและไม่มีรหัสผ่าน/hash ใน `Detail`
- [ ] ยังไม่ได้ทดสอบ: `login_failed`, `change-password`, สร้าง/แก้/รีเซ็ตผู้ใช้, role ไม่พอ (403), ผู้ใช้ที่ถูกบังคับเปลี่ยนรหัส — ให้ผู้ใช้ทดสอบต่อ แล้ว Claude อ่าน log ตรวจซ้ำ
- [ ] โปรเจกต์ `Tests` มี test ของ hasher/policy/login (เฟส B8)
- [ ] ❓ ประเด็นที่ยังไม่ตัดสิน: สิทธิ์ของ JW/IB, ปุ่ม/หน้าตั้งค่าครั้งแรกฝั่ง frontend, การย้ายผู้ใช้เดิม (ตัดสินแล้วว่าไม่ย้าย `pinHash`/`demo1`/`audit1`)

### เฟส B4 — ข้อมูลอ่านอย่างเดียว + Engine (`Nj`, `Jobwork.Engine`)
- [x] **โครงชั้นอ่าน ERP** (2026-12-18): `Shared/Data/ReadOnlySql.cs` (ตัวกัน SQL เขียน: ปฏิเสธ UPDATE/DELETE/MERGE/TRUNCATE/ALTER/EXEC/GRANT/CREATE PROC ฯลฯ และ INTO/INSERT/DROP/CREATE INDEX ที่ปลายทางไม่ใช่ temp `#xxx`; ทดสอบ 13 กรณีผ่านหมด รวม SQL เดิม 3 ไฟล์) + Dapper + SQL ฝังเป็นทรัพยากรใน `Nj/Sql/`
- [x] ช่าง: `GET /api/nj/craftsmen` (SQL เดิม `craftsmen.sql` พอร์ตมาตรงตัว, policy `NjMember` = ต้อง login และมีสิทธิ์ `NJ:*` ใดก็ได้) — ตรวจแล้วบน Test: รันได้บน 2008 R2 · ได้ stats 179 / profiles 141 / damages 111 แถว (ตรงกับรัน SQL ตรง) · map ชนิดข้อมูลถูกต้อง (ชื่อไทยอ่านได้) · ใช้เวลา ~3-15 วินาที · ไม่มี token → 401 · ❓ ผ่าน Swagger ด้วย token ยังไม่ได้ทดสอบ
- [x] ชั้นอ่านชุดข้อมูล **10 ชุดที่ไม่ต้องใส่ค่าสตริง** (2026-12-18): `GET /api/nj/data` (รายการ) และ `GET /api/nj/data/{name}` โดย name = `dispatch` (14 ชุดผลลัพธ์, พารามิเตอร์ `days` ค่าเริ่มต้น 45 ตามระบบเดิม, 1-365), `holding`, `qc`, `qc-kpi`, `qc-remarks`, `routes`, `repair-routes`, `mat-steps`, `shadow`, `silver-limit` · ใช้ SQL เดิมพอร์ตตรงตัว (`{{DAYS}}` เปลี่ยนเป็นพารามิเตอร์ `@days`) · policy `NjMember` · แคช 2 นาที + กันเรียกซ้ำพร้อมกัน
  - ตรวจบน Test (อ่านอย่างเดียว) ผ่านทั้ง 10 ชุด: ตัวกันเขียนอนุญาต, จำนวนชุดผลลัพธ์ตรงที่ลงทะเบียน (รวม 14 ชุดของ `dispatch`), เวลา 0.3-9 วินาทีต่อชุด (ครั้งแรก), เรียกซ้ำใช้แคช · ตัวอย่างขนาด: dispatch queue 432 แถว, lot_jobs 7,623 แถว, holding jobs 1,376, qc queue 563, qc-kpi persondays 3,369
  - ⚠️ ผลเป็น "ชุดคอลัมน์ + แถวอาร์เรย์" แบบทั่วไป ยังไม่มี model ชนิดข้อมูลต่อคอลัมน์ (จะทำเมื่อเขียน Engine ที่ใช้ข้อมูลจริง) — ผลชุด `qc.today` ได้ 0 แถวตอนตรวจ (SQL นับเฉพาะ QC ที่บันทึกตั้งแต่เริ่มวันนี้ `qc.mdate >= @today`; สันนิษฐานว่า Test ไม่มีข้อมูลของวันนี้ — ยังไม่ได้ยืนยัน)
  - ❓ ยังไม่ได้ทดสอบผ่าน Swagger ด้วย token; สิทธิ์ละเอียดต่อชุด (เช่น QC เฉพาะ `qclead`) ยังไม่กำหนด — ตอนนี้ role NJ ใดก็ได้อ่านได้
- [ ] ชั้นอ่านที่มี**ค่าสตริงใส่ในตัว SQL** (`{{LOT}}`, `{{TYPES}}`, `{{EMP}}`, `{{JOBBARCODE}}`, `{{ORDER}}`, `{{ARTICLE}}`, `{{CUST}}`): `bill_prep`, `bill_audit`, `qc_detail` — ระบบเดิมแทนที่ข้อความตรงๆ ในไฟล์ SQL; ฉบับใหม่ต้องแปลงเป็นพารามิเตอร์จริง (กัน SQL injection) และตรวจรูปแบบค่าก่อน → ทำคู่กับ endpoint เปิดบิล/Audit (เฟส B5)
- [ ] `craftsmen` ยังเป็น endpoint แยกแบบมี model ชนิดข้อมูล (ต่างจาก 10 ชุดนี้) — รวมแนวทางเดียวกันตอนเขียน Engine
- [x] ตรวจตารางที่เห็นแต่ในโค้ด: ทั้ง 7 ตารางมีอยู่จริงบน Test (รายละเอียดใน `spac_NJ.md`) · ❓ ค้าง: `JobStock` ยังไม่ทราบว่า "ตายแล้ว" จริงไหม และ `MDRequest` พบ 2 วัตถุ
- [~] `Engine` (ตรรกะล้วน ไม่แตะ SQL) — โฟลเดอร์ `backend/Nj/Engine/` · **ทำแล้ว 2026-12-18:**
  - [x] เส้นทางผลิต `RouteModel`: `PredictNext` (รูปแบบเดียวกัน/ขั้นปัจจุบันเท่านั้น/ไม่มีประวัติ, minSupport 5, autoThreshold 0.7), `PredictChain`, `Bit/HasBit/WithBit/WithoutBit` (พอร์ตจาก `buildRouteModel/predictNext/predictChain` ใน `app.js`)
  - [x] วันหยุด `HolidayCalc.WithHolidays` + `QtyBucket` + `Clamp`
  - ✅ **เทียบกับโค้ด JS เดิมบนข้อมูลจริงชุดเดียวกัน** (รัน `app.js` ด้วย node กับข้อมูล `routes` จาก Test): เส้นทาง 1,869 กรณี (live/train/rlive ทุกคู่ cur×mask ที่มี + กรณีไม่มีประวัติ) ตรงทุกกรณี · วันหยุด 400 กรณีสุ่ม ตรงทุกกรณี (สคริปต์เทียบอยู่ในโฟลเดอร์ scratchpad ของ session ไม่ได้เก็บในโปรเจกต์)
  - [ ] ที่เหลือ: slack/"ทันเวลา" (`remainingDays`, `learnedStep` — ต้องมีข้อมูล `step_times.sql` ซึ่งยังไม่ได้พอร์ต), สถานะ Lot (`CauseOf`), เลือกช่าง (`scoreCraftsmen`), เลือกผู้ตรวจ QC (`buildQc`), เพดานน้ำหนักเงิน (`buildSilver/silverCheck`), "เสร็จแล้ว/ซ่อน", ส่วน "สอนระบบ" (ใช้ข้อมูลกลุ่ม B)
  - ⚠️ บทเรียน: ห้าม parse วันที่จากข้อความด้วย culture ของเครื่อง (เครื่องไทยอ่านปีเป็น พ.ศ. ทำให้ผลผิดเงียบๆ) — ใช้ `CultureInfo.InvariantCulture` เสมอ
- [~] test เทียบผลกับระบบเดิมบนข้อมูลชุดเดียวกัน (ต้องตรง): ทำแล้วสำหรับ `RouteModel` และ `HolidayCalc` (ดูด้านบน) · ที่เหลือทำตามกฎที่พอร์ตเพิ่ม · ❓ ยังไม่ได้เก็บสคริปต์เทียบเป็นส่วนของโปรเจกต์ (ต้องใช้ node และฐาน Test) — ถ้าต้องการให้รันซ้ำได้ ให้บอก
- [ ] endpoint อ่าน: คิวจ่ายงาน, ภาพรวมงาน, คิว QC, บ้านช่าง, ช่าง ฯลฯ (ตามหน้าในต้นแบบ) พร้อม policy
- [ ] ตารางกลุ่ม B (0004) สร้างบน Test และ seed แล้ว (ดู `spac_NJ.md`) ⚠️ รอผู้ใช้อนุมัติ `CREATE TABLE`

### เฟส B5 — เขียนลง ERP (⚠️ Test เท่านั้น แจ้งก่อนรันทุกครั้ง)
- [ ] ตัวเขียนกลางใน `Shared` ชั้นเดียว: เติม `SourceApp` ทุก INSERT/UPDATE ตาราง ERP, `UserName='NJ'`, transaction, ห้ามเดาชื่อฟิลด์
- [ ] เปิดบิลงานใหม่ → `JobHead`/`JobDetail` สถานะ "รออนุมัติ" ที่ FoxPro มองเห็น
- [ ] ตรวจงบเต็ม (สูตร `checkprice2`), ซ่อมคิดบัญชี/ไม่คิดบัญชี, กันบิลซ้ำ, ช่างเดิมของ Lot, `JobLockEmp` (บล็อก ยกเว้นขั้น 1/10/12)
- [ ] รายการรอ Audit (`NJ_AuditItem*`): อนุมัติ/ไม่อนุมัติ, หักช่างที่ทำเสีย, ขยายคุณสมบัติ (`A1Pay`/`A1SilverExtend`/`Lock_wg_Over`) — ระวัง FoxPro เขียน `Lock_wg_Over` ทับ
- [ ] นับครั้งที่พิมพ์ใบจ่ายงาน, ข้อมูลใบจ่ายงานสำหรับหน้าพิมพ์

### เฟส B6 — Hosted services
- [ ] ตัวกวาดรายการขยายหมดอายุ (NJ เป็นเจ้าของ ยืนยันแล้ว; ทำซ้ำได้ไม่เสียหาย)
- [ ] Agent รายงาน 07:00 (เขียน `NJ_AgentRun/Order/Item/Followup`) + log ผลรัน

### เฟส B7 — กลุ่ม Jobwork / InputBill (หลังสำรวจ FoxPro เสร็จ)
- [ ] เติม `spac_Jobwork.md` / `spac_InputBill.md` จากการอ่านโค้ด FoxPro (อ่านอย่างเดียว) แล้วทำแผน backend ของแต่ละกลุ่มต่อ
- [ ] จุดที่ต่างจาก NJ ถามผู้ใช้เป็นรายจุดก่อนทำ

### เฟส B8 — คุณภาพ ความปลอดภัย และการขึ้นจริง
- [~] โปรเจกต์ `Tests` สร้างแล้ว 2026-12-18: **xUnit** (Claude เลือกเป็นค่าเริ่มต้นของ .NET — เปลี่ยนได้ถ้าไม่ต้องการ) · 41 ข้อผ่าน: `RouteModel` (10), `HolidayCalc` (14), `ReadOnlySql` ตัวกันเขียน (17 รวมตรวจ SQL ฝังทุกไฟล์) · รัน: `dotnet test backend/JobworkDispatch.slnx` · ❓ ยังไม่มี test ของ auth (hasher/policy/login)
- [ ] `dotnet list package --vulnerable --include-transitive` สะอาด · ไม่มีความลับในโค้ด/ประวัติ
- [ ] logging โดยไม่ลงรหัสผ่าน/token/connection string · ProblemDetails ภาษาไทย
- [ ] Generate client ฝั่ง frontend จาก OpenAPI แล้ว frontend build ผ่าน
- [ ] ⚠️ ขึ้น Database จริง: Migrate เฉพาะ Structure (ตารางใหม่ + `SourceApp` ใน 12 ตาราง) ผู้ใช้สั่งและอนุมัติรายครั้ง; ตัดสินเรื่อง bind/CORS/HTTPS
- [ ] อัปเดต `backend/README.md`, `CLAUDE.md`, และ spec ที่เกี่ยวข้องให้ตรงของจริง

## 4. ความเสี่ยงที่รู้แล้ว
- EF Core ไม่รองรับ SQL 2008 R2 อย่างเป็นทางการ (การแบ่งหน้า/`OPENJSON`) → เสนอ Dapper-first
- TLS ของ SQL 2008 R2 อาจต่อไม่ได้จาก .NET 10 → ลอง `Encrypt=false`; สำรอง ASP.NET Framework 4.8
- บนเซิร์ฟเวอร์เดียวกันมี `PrincessData` / `PrincessData_Test` ที่หน้าตาเหมือน Test → ตัวกันผิดฐานต้องตรวจชื่อ DB เป๊ะ
- FoxPro เขียน `TEmpProfile.Lock_wg_Over` ทับทุกครั้งที่บันทึกบิล → ผลขยายคุณสมบัติจาก NJ อาจถูกคำนวณทับ ต้องตรวจในเฟส B5
- การเขียนบิลรออนุมัติลง `JobHead`/`JobDetail` ทันที ทำให้ FoxPro เห็นบิลก่อนอนุมัติ ต้องมีวิธีทำเครื่องหมาย "รออนุมัติ" (ดู `spac_NJ.md`)
