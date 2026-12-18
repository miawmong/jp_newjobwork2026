StatCard — one KPI: a 12.5px label, a 22px bold tabular number and an optional 12px sub line. `tone` colours the number only; `late` turns the whole card red for the thing that is already past due.

**Consumer provides:** `label`, `value` (already formatted, with units in the sub line), optional `sub`. Cards sit in a `.jd-cards` grid (`repeat(auto-fit, minmax(170px, 1fr))`, gap 12px). Make it clickable (`onClick`) when it filters the table below; the selected one shows an accent outline.

**Don't:** put more than six cards in one row; don't tone a number without saying why in `sub`.
