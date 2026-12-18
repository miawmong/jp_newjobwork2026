Button — the action control. Use `primary` (accent fill) for the one main action of a screen or form, `ghost` for navigation and secondary actions, `danger` for reject / cancel / delete, `success` only to confirm an approval.

**Consumer provides:** a short Thai verb label as children and an `onClick`. One primary button per view; header links to other pages are `ghost`.

**Do:** put the page's refresh/save button last in `.top-actions`; disable with `disabled` while a request runs (cursor becomes wait). **Don't:** use `danger` for anything that is not destructive; don't put an emoji in the label unless it carries meaning (`💎 ส่งให้แผนกพลอย`).
