// DPS shell picker, built from the DPS Look parts: Panel, Title, Form field, CardDetail, KeyHint.
// Type to search (name, type, size, floors, furnished, pack). Up and down move, left and right
// change the type, Enter chooses, Esc closes. Size and floors come from the model's measured size.
(() => {
  const SHOW = 8;
  const root = document.createElement('div');
  root.id = 'dps-picker';
  root.innerHTML = `
    <div class="dps-panel">
      <div class="dps-title"><div class="mark"></div><div><div class="eyebrow"></div><h2></h2></div></div>
      <label class="dps-field"><span class="name">Search<b></b></span><input placeholder="Trailer, small, 2 floors, furnished" /></label>
      <ul class="dps-cards"></ul>
      <div class="dps-hints">
        <div class="dps-hint"><kbd>&uarr;</kbd><kbd>&darr;</kbd><span>Move</span></div>
        <div class="dps-hint"><kbd>&larr;</kbd><kbd>&rarr;</kbd><span>Type</span></div>
        <div class="dps-hint"><kbd>Drag</kbd><span>Look</span></div>
        <div class="dps-hint"><kbd>Enter</kbd><span>Choose</span></div>
        <div class="dps-hint"><kbd>Esc</kbd><span>Close</span></div>
      </div>
    </div>
    <div class="dps-look"></div>
    <section class="dps-box dps-info"></section>`;
  document.addEventListener('DOMContentLoaded', () => document.body.appendChild(root));

  const $ = (s) => root.querySelector(s);
  const post = (name, data) => fetch(`https://${GetParentResourceName()}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}),
  }).catch(() => {});
  const esc = (t) => String(t ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  let shells = [], types = [], rows = [], focus = 0, typeAt = 0, q = '', mode = 'setup';

  const size = (d) => !d ? null : (d.w * d.d < 150 ? 'Small' : d.w * d.d < 400 ? 'Medium' : 'Large');
  const floors = (d) => !d ? null : Math.max(1, Math.floor(d.h / 3.5 + 0.3));
  const line = (s) => {
    const fl = floors(s.dims);
    return [s.type, size(s.dims), fl && `${fl} ${fl === 1 ? 'floor' : 'floors'}`,
      s.furnished === true ? 'Furnished' : s.furnished === false ? 'Empty' : null].filter(Boolean).join(' · ');
  };

  function filter() {
    const t = typeAt === 0 ? null : types[typeAt - 1];
    const words = q ? q.split(/\s+/) : [];
    rows = shells.filter((s) => {
      if (t && s.type !== t) return false;
      if (!words.length) return true;
      const hay = `${s.label} ${s.model} ${line(s)} ${s.pack || ''}`.toLowerCase();
      return words.every((w) => hay.includes(w));
    });
    focus = Math.min(focus, Math.max(0, rows.length - 1));
  }

  // The game shows the inside of the shell in focus. Told once the list has stopped moving.
  let shown = null, showTimer = null;
  function show() {
    const s = rows[focus];
    clearTimeout(showTimer);
    if (!s || s.model === shown) return;
    showTimer = setTimeout(() => { shown = s.model; post('dpsPickerFocus', { model: s.model }); }, 250);
  }

  // The info card: everything known about the shell in focus, beside the list.
  const tier = (s) => {
    if (!s.dims || (s.use && s.use !== 'Home')) return null;
    const a = s.dims.w * s.dims.d;
    return a < 100 ? 'Starter' : a < 250 ? 'Mid' : a < 500 ? 'High' : 'Luxury';
  };
  const num = (n) => `<b>${esc(n)}</b>`;
  const known = (n) => (n === undefined || n === null ? null : num(n));
  // Rooms: the count a person typed in, else a guess from type and floor space: under 4, or 4 or more.
  const FEW = ['Trailer', 'Cabin', 'Motel', 'Garage', 'Warehouse', 'Store'];
  const rooms = (s) => {
    if (known(s.rooms)) return known(s.rooms);
    if (s.type === 'Mansion') return '4 or more';
    if (FEW.includes(s.type)) return 'Under 4';
    if (!s.dims) return null;
    const space = s.dims.w * s.dims.d * (floors(s.dims) || 1);
    return space >= (s.type === 'Loft' ? 300 : 150) ? '4 or more' : 'Under 4';
  };
  function info() {
    const box = $('.dps-info');
    const s = rows[focus];
    if (!s) { box.style.display = 'none'; return; }
    const d = s.dims, fl = floors(d);
    const facts = [
      ['Style', s.style && esc(s.style)],
      ['Tier', tier(s) && esc(tier(s))],
      ['Floor area', d && `${num(Math.round(d.w * d.d))} m²`],
      ['Size', d && `${num(Math.round(d.w))} x ${num(Math.round(d.d))} m`],
      ['Floors', fl && num(fl)],
      ['Height', d && `${num(Math.round(d.h))} m`],
      ['Rooms', rooms(s)],
      ['Bedrooms', known(s.bedrooms)],
      ['Bathrooms', known(s.bathrooms)],
      ['Furniture', s.furnished === true ? 'Furnished' : s.furnished === false ? 'Empty' : null],
      ['Front door', s.ready ? 'Set' : 'Not set'],
      ['Pack', s.pack && esc(s.pack)],
      ['Model', esc(s.model)],
    ].filter((f) => f[1]);
    box.style.display = '';
    box.innerHTML = `
      <header class="dps-title"><span class="mark"></span><div>
        <p class="eyebrow">${esc([s.use, s.type].filter(Boolean).join(' · '))}</p><h2>${esc(s.label.replace(/^[^:]+:\s*/, ''))}</h2>
      </div></header>
      <dl>${facts.map((f) => `<div><dt>${f[0]}</dt><dd>${f[1]}</dd></div>`).join('')}</dl>
      ${s.description ? `<p class="says">${esc(s.description)}</p>` : ''}`;
  }

  function draw() {
    show();
    info();
    $('.eyebrow').textContent = typeAt === 0 ? 'All types' : types[typeAt - 1];
    $('h2').textContent = mode === 'make' ? 'New property' : 'Set up a shell';
    $('.dps-field b').textContent = `${rows.length}/${shells.length}`;
    const list = $('.dps-cards');
    if (!rows.length) {
      list.classList.remove('more');
      list.innerHTML = '<li class="dps-card empty"><div class="who"><div class="label">Nothing matches</div></div></li>';
      return;
    }
    const start = Math.max(0, Math.min(focus - 2, rows.length - SHOW));
    const view = rows.slice(start, start + SHOW);
    list.classList.toggle('more', start + SHOW < rows.length);
    list.innerHTML = view.map((s, i) => `
      <li class="dps-card${start + i === focus ? ' selected' : ''}" data-i="${start + i}">
        <div class="who"><div class="label">${esc(s.label)}</div><div class="line">${esc(line(s) || 'Measuring')}</div></div>
        <span class="tag${s.ready ? ' on' : ''}">${s.ready ? 'Ready' : 'No door'}</span>
      </li>`).join('');
  }

  function move(by) { if (rows.length) { focus = (focus + by + rows.length) % rows.length; draw(); } }
  function type(by) { typeAt = (typeAt + by + types.length + 1) % (types.length + 1); focus = 0; filter(); draw(); }
  function choose(i) {
    const s = rows[i];
    if (!s) return;
    close(false);
    post('dpsPickerPick', { model: s.model });
  }
  function close(notify = true) {
    clearTimeout(showTimer);
    shown = null;
    root.classList.remove('open');
    if (notify) post('dpsPickerClose');
  }

  window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'dpsShellPicker') {
      shells = d.shells || []; types = d.types || []; mode = d.mode || 'setup';
      // making a property: ready shells first; setting up: the ones with no door first
      const first = mode === 'make' ? -1 : 1;
      shells.sort((a, b) => (a.ready === b.ready ? a.label.localeCompare(b.label) : a.ready ? first : -first));
      focus = 0; filter();
      root.classList.add('open'); draw();
      const input = $('input'); input.value = q; input.focus();
    } else if (d.action === 'dpsShellDims') {
      const s = shells.find((x) => x.model === d.model);
      if (s) { s.dims = d.dims; if (root.classList.contains('open')) { filter(); draw(); } }
    }
  });

  root.addEventListener('input', (e) => { q = e.target.value.trim().toLowerCase(); focus = 0; filter(); draw(); });
  root.addEventListener('click', (e) => { const c = e.target.closest('.dps-card[data-i]'); if (c) choose(+c.dataset.i); });
  root.addEventListener('wheel', (e) => move(e.deltaY > 0 ? 1 : -1));

  // Dragging on the game side looks around inside the shell.
  let held = false, dx = 0, dy = 0, lookTimer = null;
  root.addEventListener('mousedown', (e) => {
    if (e.target.classList.contains('dps-look')) { held = true; e.target.classList.add('held'); e.preventDefault(); }
  });
  window.addEventListener('mouseup', () => {
    held = false;
    $('.dps-look').classList.remove('held');
    $('input').focus();
  });
  window.addEventListener('mousemove', (e) => {
    if (!held) return;
    dx += e.movementX; dy += e.movementY;
    if (lookTimer) return;
    lookTimer = setTimeout(() => { post('dpsPickerLook', { dx, dy }); dx = 0; dy = 0; lookTimer = null; }, 30);
  });
  window.addEventListener('keydown', (e) => {
    if (!root.classList.contains('open')) return;
    const k = { ArrowDown: () => move(1), ArrowUp: () => move(-1), ArrowRight: () => type(1), ArrowLeft: () => type(-1),
      Enter: () => choose(focus), Escape: () => close() }[e.key];
    if (k) { e.preventDefault(); k(); }
  });
})();
