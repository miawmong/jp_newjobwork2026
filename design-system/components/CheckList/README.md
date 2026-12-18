CheckList — the audit result list: one rounded row per finding, coloured by level. `red` = must write a reason before approving; `amber` = look before approving; `info` = recorded only; `ok` = passed. Title is the finding, `detail` is the numbers behind it.

**Consumer provides:** items already sorted most severe first. Every row carries its words — the level is never shown by colour alone.

**Don't:** use `amber` text on any fill but `amber-soft` (it uses `amber-ink`); don't hide `ok` rows when the list is short.
