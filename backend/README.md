# backend

.NET 10 · API host เดียว (modular monolith) แยก 3 กลุ่มงาน ตาม `CLAUDE.md`

| โฟลเดอร์ | หน้าที่ | อ้างอิงได้ |
|---|---|---|
| `Api/` | host: ประกอบ 3 กลุ่ม, OpenAPI 3 เอกสาร (`/openapi/nj.json`, `/openapi/jobwork.json`, `/openapi/inputbill.json` เฉพาะ Development) | ทุกโปรเจกต์ |
| `Shared/` | Auth, การเชื่อมต่อ DB, ตัวช่วย SQL 2008 R2, `SourceApp` (NJ/JW/IB) | — |
| `Nj/` | ระบบจ่ายงานอัจฉริยะ (รวม Engine/Data ของ NJ) | `Shared` เท่านั้น |
| `Jobwork/` | ระบบFoxproจ่ายงาน (สร้างใหม่) | `Shared` เท่านั้น |
| `InputBill/` | ระบบFoxproลงบิล (สร้างใหม่) | `Shared` เท่านั้น |

กฎ: กลุ่มหนึ่งห้ามอ้างอิงอีกกลุ่มโดยตรง (ห้ามมี `ProjectReference` ข้ามกลุ่ม) — ใช้ผ่าน `Shared` · ถ้าต้องใช้ข้อมูลข้ามกลุ่ม (เช่นสถานะรออนุมัติของ `NJ_AuditItem`) ให้ย้ายส่วนที่ใช้ร่วมไป `Shared`

สถานะ (2026-12-18): ติดตั้ง .NET SDK 10.0.405 แล้ว · **`dotnet build` ผ่าน 0 warning / 0 error** · รัน `Api` จริงแบบ Development แล้วเรียก `/health`, `/api/{nj,jobwork,inputbill}/ping` และ `/openapi/{nj,jobwork,inputbill}.json` ได้ตามคาด (แต่ละเอกสารมีเฉพาะ path ของกลุ่มตัวเอง) · ยังไม่มี DB connection, JWT, ธุรกิจใด ๆ, โปรเจกต์ทดสอบ · Swagger UI = Swashbuckle.AspNetCore.SwaggerUI 11.0.1 (เพิ่ม 2026-12-18)

หมายเหตุแพ็กเกจ: `Microsoft.AspNetCore.OpenApi` 10.0.0 ดึง `Microsoft.OpenApi` 2.0.0 ที่มีช่องโหว่ระดับสูง (GHSA-v5pm-xwqc-g5wc) จึงอัปเป็น 10.0.16 (ได้ `Microsoft.OpenApi` 2.13.0) — `dotnet list package --vulnerable --include-transitive` ไม่พบช่องโหว่แล้ว

คำสั่ง: `dotnet build backend/JobworkDispatch.slnx` · `dotnet run --project backend/Api`

**Swagger UI (เฉพาะ Development):** รัน `dotnet run --project backend/Api --urls http://localhost:5099` แล้วเปิด `http://localhost:5099/swagger` (เลือกเอกสาร NJ / Jobwork / InputBill จากเมนูมุมขวาบน) — มีปุ่ม Authorize (Bearer JWT) แต่ยังไม่มี login ให้ได้ token จนกว่าเฟส B3 · ⚠️ บนเครื่องนี้ `dotnet` ไม่อยู่ใน PATH ของ Git Bash ใช้ `"C:\Program Files\dotnet\dotnet.exe"` หรือ PowerShell

ห้ามใส่ connection string / รหัสผ่านในไฟล์โค้ด — API อ่านค่า `DB_ENVIRONMENT/DB_SERVER/DB_PORT/DB_NAME/DB_USER/DB_PASSWORD` จากไฟล์ `.env` ที่ root ของโปรเจกต์ (เฉพาะ Development) หรือจากตัวแปรสภาพแวดล้อม · ปฏิเสธถ้าไม่ใช่ `TEST` / `PrincessDataSQL2008` · ตรวจการต่อด้วย `GET /health/db` (2026-12-18: ต่อ Test ได้, SQL Server 10.50 = 2008 R2; endpoint นี้ยังไม่ต้อง login จนกว่าเฟส B3)


**Login (เฟส B3, 2026-12-18):** ใน Swagger เลือกเอกสาร "เข้าสู่ระบบ / ผู้ใช้" → `setup` (ครั้งแรก) → `login` → วาง `accessToken` ที่ปุ่ม Authorize · JWT อายุ 24 ชม. · ตั้ง `JWT_SIGNING_KEY` (≥ 32 ตัวอักษร) ใน `.env` ถ้าไม่อยากให้ token หมดเมื่อรีสตาร์ท API

**ข้อมูลอ่านอย่างเดียว (เฟส B4 ส่วนแรก):** `GET /api/nj/craftsmen` (ต้อง login + สิทธิ์ NJ) · SQL เดิมอยู่ใน `Nj/Sql/` ฝังเป็นทรัพยากร · `ReadOnlySql` กันคำสั่งเขียนก่อนรันทุกครั้ง · Swagger มี 4 เอกสาร (auth / nj / jobwork / inputbill) เลือกที่มุมขวาบน "Select a definition"

**ชุดข้อมูลอ่านอย่างเดียว:** `GET /api/nj/data` ดูรายการ · `GET /api/nj/data/{name}?days=45` (days ใช้เฉพาะ `dispatch`) · แคช 2 นาที · ผลเป็นชุดคอลัมน์+แถวอาร์เรย์

**Engine + ทดสอบ:** ตรรกะล้วนอยู่ `Nj/Engine/` (เส้นทางผลิต, วันหยุด) · รันทดสอบ `dotnet test JobworkDispatch.slnx` (xUnit) · ต้องปิด API ที่รันอยู่ก่อน build ใหม่ (ไฟล์ถูกล็อก)
