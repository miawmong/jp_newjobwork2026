Jobwork Dispatch is the interface of one internal factory program with three systems under one login: **ระบบจ่ายงานอัจฉริยะ** (NJ — dispatch queue, QC, audit, Control Tower), **ระบบจ่ายงาน** (JW) and **ระบบลงบิล** (IB). Every screen is Thai, dense, read-first and used all day at a desk or on a shop-floor tablet. Build new screens from the tokens, classes and components in this system; the values come from the existing Dispatch Brain and Control Tower stylesheets, so a screen built here sits beside them without a seam.

## Content fundamentals

- Write Thai only, in the factory's own words: "คิวจ่ายงาน", "บ้านช่าง", "เปิดบิล", "ซ่อมคิดบัญชี", "ช่างที่ทำเสีย". Keep product codes and system codes in Latin (`NJ`, `JW`, `IB`, `Lot`, `BOM`, `QC`, `OT`, `JobBarcode`).
- Labels are a noun or a short verb phrase, never a sentence: tab "คิวจ่ายงาน", button "โหลดข้อมูลใหม่", "อนุมัติ", "ไม่อนุมัติ", "เปิดบิล". Page subtitle is one line in `page-subtitle` and says what the screen is for and who may use it ("สำหรับฝ่ายตรวจสอบ · บิลที่เปิดจากคิวจ่ายงาน ต้องอนุมัติก่อนจ่ายงานให้ช่าง").
- Address nobody ("คุณ" and "ท่าน" do not appear); state the fact or the instruction: "เปลี่ยนขั้นจากที่ระบบแนะนำต้องเลือกเหตุผล".
- Numbers carry their unit in the sub line or header, not in every cell: "ช้า 78%", "4,820 จากงบ 4,500 บาท". Dates are `d/m`; a range is `d/m–d/m`. Always use `font-variant-numeric: tabular-nums` on numbers.
- A blocked or waiting state is a fixed phrase: **"รออนุมัติห้ามจ่ายงาน"** (never "พิมพ์ไม่ได้").
- No emoji as decoration. The only glyphs are functional: ✕ close, ✓ approve, ▲ ▼ trend, ▶ current step, ⚠ must-act, and the source's 💎 on "ส่งให้แผนกพลอย".

## Visual foundations

- **Surface.** Page is `bg`; every card, table, header, tab bar and drawer is `card` with a 1px `line` border and `radius-lg`. Separate with `line`, not shadow; the only shadow is `shadow-drawer` on the right-hand drawer.
- **Text.** `ink` for content, `muted` for captions and labels but only on `card` (it is 4.40:1 on `bg`). Body is `body` (14px/1.45). Table headers are `label` in `ink-head` on `surface-head`.
- **Brand.** `accent` is the only brand hue: primary button, active tab underline, selected outline, links, the logo tile (a 40px `radius-lg` tile with two letters, no drawn logo exists).
- **Status.** Colour is meaning, always with words: `red` late / blocked / must fix, `amber` check before acting (text in `amber-ink` on `amber-soft`), `green` ok / approved / on time, `yellow` Control Tower near-deadline, `info` finished-work label. Soft fills carry badge and audit rows; the saturated hue is for numbers and the single late card.
- **Work state.** Flow bars use only `seg-wait`, `seg-open`, `seg-work`, `seg-slow`, `seg-out`, `seg-end`, each named in a legend.
- **Spacing and shape.** Page gutter `space-6` (12px on screens ≤ 600px), card padding 12px 14px, grid gap `space-3`/`space-4`. Radii: cards and tables `radius-lg`, buttons and fields `radius-md`, notes `radius-sm`, badges `radius-pill`.
- **Layout.** Header (logo tile, title, subtitle, actions on the right) → tabs → `main`. Lists open a right drawer; forms and detail-with-list screens use a two-column grid that collapses to one column under 1100px.
- **States.** Hover on a row is `row-hover`; the open row is `row-selected`; a selected card gets a 2px `accent` outline; focus is a 2px `accent` outline offset 2px; disabled buttons drop to 50% opacity.
- **Motion.** None beyond hover colour. Do not animate anything and never redraw a screen under a user who is typing or scrolling: queue the refresh and show "มีข้อมูลใหม่ — อัปเดตเลย".
- **Print.** Tickets and tables print A4 (landscape for tables, 8mm margins), hide buttons, tabs and toolbars, keep colour with `print-color-adjust: exact`.

## Iconography

No icon set exists in the source: navigation and buttons are text. Use the functional glyphs above and nothing else. Do not add an icon library; if a screen truly needs one, ask first.

## Components

Ten components in the `JobworkUI` bundle: `Button`, `Badge`, `StatCard`, `Tabs`, `Note`, `DataTable`, `CheckList`, `Drawer`, `FlowBar`, `ApprovalStamp`. `ApprovalStamp` is an intentional addition (from the rule that a bill waiting for Audit shows "รออนุมัติห้ามจ่ายงาน"); the rest are the control families the two source stylesheets define. Anything else on a screen (forms, header, key/value grid, toolbar) uses the `jd-*` classes in `components/bundle.css` with the same tokens.

## Known gaps

- Two source pairs miss 4.5:1 and stay exact: `muted` on `bg` (4.40:1) and `amber` on `amber-soft` (3.89:1) — hence the rules above and the added `amber-ink` / `on-accent` tokens.
- Only a light theme exists; the source has no dark theme and none was invented.
- Fonts are the source's system stack ("Leelawadee UI", "Noto Sans Thai", Tahoma); no font files were shipped. Load Noto Sans Thai from Google Fonts on surfaces that are not Windows.

## Consuming this system

Namespace `JobworkUI` (global `window.JobworkUI`, React 18). Load in this order: `tokens.css`, `components/bundle.css`, then `components/bundle.js`. Mount a component with `JobworkUI.<Name>` (`Button`, `Badge`, `StatCard`, `Tabs`, `Note`, `DataTable`, `CheckList`, `Drawer`, `FlowBar`, `ApprovalStamp`); everything else on a page is plain markup using the `jd-*` classes in `bundle.css`: page shell `jd-app` › `jd-sample` › `jd-top` (`jd-logo`, `jd-grow`, `jd-actions`) › `jd-sys` › `jd-tabs` › `jd-main`; content `jd-panel`, `jd-toolbar`, `jd-grid2`, `jd-split`, `jd-form`, `jd-form-grid`, `jd-arow` + `jd-adetail`, `jd-ticket`, `jd-overlay` + `jd-drawer`, `jd-center`.
