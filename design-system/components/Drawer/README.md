Drawer — the right-hand detail panel (width min(760px, 100%)) that opens over a list when a row is clicked: a 16px title, a ghost ✕ and a scrolling body of `h3` sections and key/value grids. Position it `fixed; top:0; right:0; bottom:0` in the page; the component only draws the panel.

**Consumer provides:** `title`, `onClose`, children. Close on ✕ and on Esc.

**Don't:** put a form with a submit in a drawer (forms get their own page); don't open a drawer from a drawer.
