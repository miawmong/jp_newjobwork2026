DataTable — the workhorse of every list screen: header row on `surface-head` (12.5px, weight 600, sticky), 7px 9px cells, 1px `line` dividers, tabular numerals, hover and selected row tints, numeric columns right-aligned with `num`. `dense` (4px 7px) is for the dispatch queue where scrolling is the cost.

**Consumer provides:** `columns` (`render` for badges or two-line cells), `rows`, optional `onRowClick` (opens a drawer) and `selectedIndex`. The wrapper scrolls horizontally; cells do not wrap except where a column opts in (`td.wrapw`).

**Don't:** wrap a table in another card; don't colour whole rows (colour the badge); don't put actions in the first column.
