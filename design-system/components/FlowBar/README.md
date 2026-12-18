FlowBar — a stacked horizontal bar (14px, 4px radius) of the six work-state colours with a legend that names every segment and its number. Use it for "where is the work" on the overview and per-step columns.

**Consumer provides:** `segments` with a `color` token name (`seg-wait`, `seg-open`, `seg-work`, `seg-slow`, `seg-out`, `seg-end`). Segment colours carry no text, so the legend is mandatory and `aria-label` repeats the numbers.

**Don't:** add a seventh colour; don't use `seg-slow` for anything but "too long at the craftsman".
