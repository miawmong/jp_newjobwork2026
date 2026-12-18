# frontend

Next.js (React + TypeScript) แอปเดียว เมนู 3 ส่วน · **ใช้ pnpm เท่านั้น** (ห้าม npm / yarn / npx)

| โฟลเดอร์ | หน้าที่ |
|---|---|
| `shared/` | login, layout, UI กลาง, API client — ที่เดียวที่โฟลเดอร์งานใช้ร่วมกัน |
| `nj/` | ระบบจ่ายงานอัจฉริยะ |
| `jobwork/` | ระบบFoxproจ่ายงาน (สร้างใหม่) |
| `inputbill/` | ระบบFoxproลงบิล (สร้างใหม่) |

กฎ: **ห้าม import ข้ามโฟลเดอร์งาน** (`nj` ↔ `jobwork` ↔ `inputbill`) ให้ผ่าน `shared/` เท่านั้น · type ของ API generate จาก `/openapi/<กลุ่ม>.json` ของ backend ห้ามเขียนเองและห้ามแก้ไฟล์ที่ generate

สถานะ (2026-12-18): สร้างแอปด้วย `create-next-app` 16.5.2 (App Router, TypeScript, Tailwind CSS, ESLint, ไม่มี `src/`, alias `@/*` → `./*`) · ติดตั้งด้วย pnpm 12.29.0 · **`pnpm run build` ผ่าน, `pnpm run lint` ผ่าน (exit 0)** · หน้าเดียวยังเป็นหน้าเริ่มต้นของ Next.js ยังไม่มีหน้าจอของระบบใด ๆ · ยังไม่ได้ติดตั้ง shadcn/ui, TanStack Query/Table, ตัว generate API client (Orval/openapi-typescript) และยังไม่ได้ตั้งกฎกันการ import ข้ามโฟลเดอร์งาน

ข้อสังเกต: ค่าเริ่มต้นของ scaffold เปิด `cacheComponents` และ `partialPrefetching` ใน `next.config.ts` (ผมไม่ได้เลือกเอง) · `pnpm peers check` เตือนว่า ESLint 10 ที่ติดตั้งไม่ตรงช่วงที่ปลั๊กอินของ `eslint-config-next` รองรับ (ปลั๊กอินระบุถึง ^9) — lint ยังรันผ่านตอนนี้ แต่ถ้าเจออาการแปลก ให้ลองลดเป็น ESLint 9

คำสั่ง: `pnpm install` · `pnpm run dev` · `pnpm run build` · `pnpm run lint` (รันในโฟลเดอร์ `frontend/`)
