Tabs — the screen-level navigation under the header: text-only, a 2px accent underline and weight 600 on the active one, muted otherwise; scrolls sideways when too long.

**Consumer provides:** `tabs` (`{id,label}`), `active`, `onChange`. Keep labels to a noun or two ("คิวจ่ายงาน", "บ้านช่าง"). A tab loads its panel; hidden panels stay in the DOM only for printing rules.

**Don't:** nest tabs; don't add icons or counts inside the label (put counts in the panel's cards).
