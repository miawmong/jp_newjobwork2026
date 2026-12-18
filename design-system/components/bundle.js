/* @ds-bundle: {"format":4,"namespace":"JobworkUI","components":[{"name":"Button"},{"name":"Badge"},{"name":"StatCard"},{"name":"Tabs"},{"name":"Note"},{"name":"DataTable"},{"name":"CheckList"},{"name":"Drawer"},{"name":"FlowBar"},{"name":"ApprovalStamp"}]} */
(function () {
  var React = window.React;
  var h = React.createElement;
  function cx() { return Array.prototype.filter.call(arguments, Boolean).join(' '); }

  // Button — variant: primary (default) | ghost | danger | success
  function Button(props) {
    var variant = props.variant && props.variant !== 'primary' ? props.variant : '';
    return h('button', { type: props.type || 'button', className: cx('jd', 'jd-btn', variant), disabled: props.disabled, onClick: props.onClick, title: props.title }, props.children);
  }

  // Badge — tone: neutral (default) | red | amber | green | blue | yellow | info
  function Badge(props) {
    var tone = props.tone && props.tone !== 'neutral' ? props.tone : '';
    return h('span', { className: cx('jd', 'jd-badge', tone) }, props.children);
  }

  // StatCard — label (k), value (v), sub (s); tone: red | amber | green | yellow; late: boolean
  function StatCard(props) {
    return h('div', { className: cx('jd', 'jd-card', props.tone, props.late && 'late', props.onClick && 'click', props.selected && 'sel'), onClick: props.onClick },
      h('div', { className: 'k' }, props.label),
      h('div', { className: 'v' }, props.value),
      props.sub ? h('div', { className: 's' }, props.sub) : null);
  }

  // Tabs — tabs: [{id,label}], active: id, onChange(id)
  function Tabs(props) {
    return h('nav', { className: 'jd jd-tabs', role: 'tablist' }, (props.tabs || []).map(function (t) {
      return h('button', { key: t.id, role: 'tab', 'aria-selected': t.id === props.active, className: cx('jd-tab', t.id === props.active && 'active'), onClick: function () { props.onChange && props.onChange(t.id); } }, t.label);
    }));
  }

  // Note — blue info callout
  function Note(props) { return h('div', { className: cx('jd', props.error ? 'jd-err' : 'jd-note') }, props.children); }

  // DataTable — columns: [{key,label,num?,render?}], rows: [obj], dense, selectedIndex, onRowClick(row,i)
  function DataTable(props) {
    var cols = props.columns || [];
    return h('div', { className: 'jd jd-tablewrap' },
      h('table', { className: cx('jd-table', props.dense && 'dense') },
        h('thead', null, h('tr', null, cols.map(function (c) { return h('th', { key: c.key, className: c.num ? 'num' : '' }, c.label); }))),
        h('tbody', null, (props.rows || []).map(function (r, i) {
          return h('tr', { key: i, className: cx(props.onRowClick && 'click', props.selectedIndex === i && 'sel'), onClick: function () { props.onRowClick && props.onRowClick(r, i); } },
            cols.map(function (c) { return h('td', { key: c.key, className: c.num ? 'num' : '' }, c.render ? c.render(r[c.key], r) : r[c.key]); }));
        }))));
  }

  // CheckList — items: [{level:'red'|'amber'|'info'|'ok', title, detail?}]
  function CheckList(props) {
    return h('ul', { className: 'jd jd-checks' }, (props.items || []).map(function (it, i) {
      return h('li', { key: i, className: it.level }, it.title, it.detail ? h('small', null, it.detail) : null);
    }));
  }

  // Drawer — static panel (position it yourself); title, onClose
  function Drawer(props) {
    return h('aside', { className: 'jd jd-drawer' },
      h('div', { className: 'jd-drawer-head' }, h('h2', null, props.title), h(Button, { variant: 'ghost', onClick: props.onClose }, '\u2715')),
      h('div', { className: 'jd-drawer-body' }, props.children));
  }

  // FlowBar — segments: [{label,value,color}] with color a token name such as 'seg-work'
  function FlowBar(props) {
    var segs = props.segments || [];
    var total = segs.reduce(function (a, s) { return a + s.value; }, 0) || 1;
    return h('div', { className: 'jd' },
      h('div', { className: 'jd-bar', role: 'img', 'aria-label': segs.map(function (s) { return s.label + ' ' + s.value; }).join(', ') },
        segs.map(function (s, i) { return h('span', { key: i, style: { width: (100 * s.value / total) + '%', background: 'var(--' + s.color + ')' } }); })),
      h('div', { className: 'jd-legend', style: { marginTop: 6 } }, segs.map(function (s, i) {
        return h('span', { key: i }, h('i', { style: { background: 'var(--' + s.color + ')' } }), s.label + ' ' + s.value);
      })));
  }

  // ApprovalStamp — the red "waiting for audit, do not dispatch" mark printed on a work ticket
  function ApprovalStamp(props) {
    return h('span', { className: 'jd jd-stamp' }, props.children || '\u0e23\u0e2d\u0e2d\u0e19\u0e38\u0e21\u0e31\u0e15\u0e34 \u0e2b\u0e49\u0e32\u0e21\u0e08\u0e48\u0e32\u0e22\u0e07\u0e32\u0e19');
  }

  window.JobworkUI = { Button: Button, Badge: Badge, StatCard: StatCard, Tabs: Tabs, Note: Note, DataTable: DataTable, CheckList: CheckList, Drawer: Drawer, FlowBar: FlowBar, ApprovalStamp: ApprovalStamp };
})();
