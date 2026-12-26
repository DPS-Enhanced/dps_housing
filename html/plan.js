// The house builder's drawing screen: the DPS Look part PlanDraw. The floor plan is on the left, and
// the real home stands behind it. Every change goes to the game, which puts the pieces up at once.
// What a plan is, is written in shared/plan.lua. The game and the server both check it.
(() => {
  const root = document.createElement('div');
  root.id = 'dps-plan';
  root.className = 'dps-over';
  root.innerHTML = `
    <header class="dps-title"><span class="mark"></span><div><p class="eyebrow"></p><h2>House builder</h2></div></header>
    <div class="sheet">
      <div class="tags tools"></div>
      <div class="paper"><svg></svg></div>
      <div class="under-paper"><div class="tags levels"></div><div class="tags sets"></div></div>
    </div>
    <div class="side">
      <aside class="dps-info"></aside>
      <div class="dps-note"><span class="dot"></span><p class="head"></p></div>
      <div class="looks"></div>
      <div class="designs">
        <div class="shelf keep"><input type="text" maxlength="30" placeholder="Name this design" spellcheck="false"><span class="dps-button lead" data-do="keep">Save</span></div>
        <div class="shelf"><div class="rows"></div><div class="foot"></div></div>
      </div>
    </div>
    <footer class="dps-hints"></footer>
    <div class="ask">
      <section class="dps-box"><p class="says"></p>
        <div class="dps-buttons"><span class="dps-button lead" data-a="yes"></span><span class="dps-button" data-a="no">Back</span></div></section>
    </div>`;
  document.addEventListener('DOMContentLoaded', () => document.body.appendChild(root));

  const $ = (s) => root.querySelector(s);
  const post = (name, data) => fetch(`https://${GetParentResourceName()}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}),
  }).then((r) => r.json()).catch(() => ({ why: 'the game did not answer' }));
  const list = (v) => (Array.isArray(v) ? v : []);
  const copy = (v) => JSON.parse(JSON.stringify(v));

  const TOOLS = [
    { id: 'wall', name: 'Wall', does: 'Click a corner, then the next' },
    { id: 'doorway', name: 'Doorway', does: 'Click where it goes' },
    { id: 'wallhole', name: 'Window', does: 'Click where it goes' },
    { id: 'halfwall', name: 'Half wall', does: 'Click where it goes' },
    { id: 'floor', name: 'Floor', does: 'Click fills the room, drag fills a part' },
    { id: 'stairs', name: 'Stairs', does: 'Click where they start, R turns them' },
    { id: 'paint', name: 'Looks', does: 'Pick a look, then click the plan' },
    { id: 'erase', name: 'Erase', does: 'Click or drag' },
    { id: 'designs', name: 'Designs', does: 'Save this one, or use another' },
  ];
  const PAGE = 6;                     // designs on one page
  const TOOL_KEYS = `1 - ${TOOLS.length}`;
  const KINDS = [['wall', 'Walls'], ['floor', 'Floors']];
  const SCOPES = [['one', 'One piece'], ['room', 'Room'], ['level', 'Whole floor']];
  const PICTURES = 'https://nui-img/qs_mlo_textures/qs_';
  const FEET = 3.281;                 // the game counts in metres. The screen shows feet
  const TIMES = [['clock', 'Game time'], ['dawn', 'Morning'], ['day', 'Noon'], ['sunset', 'Sunset'], ['night', 'Night']];
  const OPENINGS = { doorway: 1, wallhole: 1, halfwall: 1 };
  const WAY = [[0, -1], [1, 0], [0, 1], [-1, 0]];   // the same as in shared/plan.lua

  let open = false, asking = false, saving = false;
  let set = null;                     // what the game sent when it opened
  let plan = null;                    // { walls, floors, stairs }
  let past = [];                      // the plans before each change
  let changed = false;                // something is not saved
  let why = '';                       // why the last thing was refused
  let tool = 'wall', level = 1, turn = 0;
  let S = 70;                         // one square, in pixels
  let at = null;                      // the pointer on the plan, in squares. Row 0 is the bottom
  let from = null;                    // where a wall or an area was started: { c, r, moved }
  let look = null;                    // the pointer while the view is being turned
  let cam = null;
  let sent = 0;
  let above = false;                  // the view from above is on
  let kind = 'wall', scope = 'room', group = 0;
  let mat = {};                       // the look in hand, for walls and for floors. New pieces get it too
  let colors = {}, names = {};        // look -> its colour, its name
  let ready = false;                  // the pictures of the looks are loaded in the game
  let designs = [], page = 0, chosen = null, busy = false;
  let time = 0;                       // what time it is in the windows, one of TIMES
  let shown = '';                 // what the looks panel shows now
  const held = {};

  // ---- the plan
  const grid = () => set.sets[plan.set];   // the set of pieces in use: { name, cell, cols, rows, levels, view }
  const wallAt = (l, a, c, r) => plan.walls.find((w) => w.l === l && w.a === a && w.c === c && w.r === r);
  const floorAt = (l, c, r) => plan.floors.find((f) => f.l === l && f.c === c && f.r === r);
  const squaresOf = (s) => [0, 1].map((i) => [s.c + WAY[s.d][0] * i, s.r + WAY[s.d][1] * i]);
  const stairsAt = (l, c, r) => plan.stairs.find((s) => s.l === l && squaresOf(s).some((q) => q[0] === c && q[1] === r));
  const holeAt = (l, c, r) => stairsAt(l - 1, c, r);
  const inside = (c, r) => c >= 1 && r >= 1 && c <= grid().cols && r <= grid().rows;
  const count = () => plan.walls.length + plan.floors.length + plan.stairs.length;

  function setWall(l, a, c, r, s) {
    const w = wallAt(l, a, c, r);
    if (w) w.s = s; else plan.walls.push({ l, a, c, r, s, m: mat.wall });
  }
  function setFloor(l, c, r) {
    if (inside(c, r) && !holeAt(l, c, r) && !floorAt(l, c, r)) plan.floors.push({ l, c, r, m: mat.floor });
  }

  ///Does one change. It is taken back when it does nothing, or makes the home too full.
  function change(fn) {
    const before = copy(plan);
    fn();
    const same = JSON.stringify(before) === JSON.stringify(plan);
    if (!same && count() > set.most) {
      plan = before;
      return refuse(`A home can have ${set.most} pieces`);
    }
    if (same) return draw();
    past.push(before);
    if (past.length > 200) past.shift();
    changed = true;
    tellGame(true);
  }
  function undo() {
    if (from) { from = null; return draw(); }
    if (!past.length) return;
    plan = past.pop();
    changed = true;
    tellGame();
  }
  ///fresh: a new change, which is taken back when the game refuses it.
  async function tellGame(fresh) {
    why = '';
    settle();
    const turnNow = ++sent;
    const r = await post('planChange', { plan });
    if (!open || turnNow !== sent || !r || !r.why) return;
    if (fresh && past.length) plan = past.pop();
    settle();
    refuse(r.why);
  }
  ///The plan can be in another set of pieces now, with other sizes and fewer floors.
  function settle() {
    fit();
    if (level > grid().levels) goLevel(grid().levels); else { words(); draw(); }
  }
  function useSet(id) {
    if (id === plan.set) return;
    const go_ = () => change(() => { plan = { set: id, walls: [], floors: [], stairs: [] }; });
    from = null;
    if (!count()) return go_();
    question(`Start again with ${set.sets[id].name}? The pieces have other sizes, so what is drawn goes. Backspace brings it back.`, 'Start again', go_);
  }
  function nextTime() {
    time = (time + 1) % TIMES.length;
    post('planTime', { time: TIMES[time][0] });
    words();
  }
  function refuse(text) {
    why = text;
    words(); draw();
    setTimeout(() => { if (why === text) { why = ''; if (open) words(); } }, 4000);
  }

  // ---- what is under the pointer
  function nearEdge(p) {
    const c = Math.min(grid().cols, Math.max(1, Math.floor(p.c) + 1)), r = Math.min(grid().rows, Math.max(1, Math.floor(p.r) + 1));
    const x = p.c - (c - 1), y = p.r - (r - 1);
    return [
      { far: Math.abs(y), a: 0, c, r: r - 1 }, { far: Math.abs(1 - y), a: 0, c, r },
      { far: Math.abs(x), a: 1, c: c - 1, r }, { far: Math.abs(1 - x), a: 1, c, r },
    ].sort((m, n) => m.far - n.far)[0];
  }
  const corner = (p) => ({ c: Math.min(grid().cols, Math.max(0, Math.round(p.c))), r: Math.min(grid().rows, Math.max(0, Math.round(p.r))) });
  const square = (p) => ({ c: Math.floor(p.c) + 1, r: Math.floor(p.r) + 1 });

  ///The wall pieces from one corner to another, straight along the longer way.
  function run(a, b) {
    const out = [];
    if (Math.abs(b.c - a.c) >= Math.abs(b.r - a.r)) {
      for (let c = Math.min(a.c, b.c) + 1; c <= Math.max(a.c, b.c); c++) out.push({ a: 0, c, r: a.r });
    } else {
      for (let r = Math.min(a.r, b.r) + 1; r <= Math.max(a.r, b.r); r++) out.push({ a: 1, c: a.c, r });
    }
    return out;
  }
  function area(a, b) {
    const out = [];
    for (let c = Math.min(a.c, b.c); c <= Math.max(a.c, b.c); c++) {
      for (let r = Math.min(a.r, b.r); r <= Math.max(a.r, b.r); r++) if (inside(c, r)) out.push({ c, r });
    }
    return out;
  }
  ///Every square that can be reached without going through a wall, a doorway or a window.
  function room(s) {
    const seen = {}, out = [], todo = [s];
    while (todo.length) {
      const q = todo.pop(), key = `${q.c}:${q.r}`;
      if (seen[key] || !inside(q.c, q.r)) continue;
      seen[key] = true;
      out.push(q);
      if (!wallAt(level, 0, q.c, q.r - 1)) todo.push({ c: q.c, r: q.r - 1 });
      if (!wallAt(level, 0, q.c, q.r)) todo.push({ c: q.c, r: q.r + 1 });
      if (!wallAt(level, 1, q.c - 1, q.r)) todo.push({ c: q.c - 1, r: q.r });
      if (!wallAt(level, 1, q.c, q.r)) todo.push({ c: q.c + 1, r: q.r });
    }
    return out;
  }
  function stairsHere(s) {
    const st = { l: level, c: s.c, r: s.r, d: turn };
    const w = WAY[turn];
    if (level >= grid().levels) return { why: grid().levels > 1 ? 'There is no floor above this one' : 'This shell has one floor' };
    if (!inside(s.c, s.r) || !inside(s.c + w[0] * 2, s.r + w[1] * 2)) return { st, why: 'The stairs need room to arrive. R turns them' };
    if (squaresOf(st).some((q) => stairsAt(level, q[0], q[1]))) return { st, why: 'There are stairs here already' };
    return { st };
  }
  function toErase(p) {
    const e = nearEdge(p), s = square(p);
    if (e.far < 0.25 && wallAt(level, e.a, e.c, e.r)) return { wall: wallAt(level, e.a, e.c, e.r) };
    const st = stairsAt(level, s.c, s.r);
    if (st) return { stairs: st };
    const f = floorAt(level, s.c, s.r);
    return f ? { floor: f } : null;
  }

  ///The walls or floors that get the look in hand when the plan is clicked here.
  function toPaint(p, reach) {
    const s = square(p), how = reach || scope;
    if (how === 'level') return (kind === 'wall' ? plan.walls : plan.floors).filter((q) => q.l === level);
    if (how === 'one') {
      const e = nearEdge(p);
      return [kind === 'wall' ? wallAt(level, e.a, e.c, e.r) : floorAt(level, s.c, s.r)].filter(Boolean);
    }
    if (!inside(s.c, s.r)) return [];
    const cells = room(s);
    if (kind === 'floor') return cells.map((q) => floorAt(level, q.c, q.r)).filter(Boolean);
    const out = new Set();
    cells.forEach((q) => [[0, q.c, q.r - 1], [0, q.c, q.r], [1, q.c - 1, q.r], [1, q.c, q.r]].forEach((w) => out.add(wallAt(level, w[0], w[1], w[2]))));
    out.delete(undefined);
    return [...out];
  }
  function paint(quiet) {
    const pieces = toPaint(at);
    if (pieces.length) return change(() => pieces.forEach((p) => { p.m = mat[kind]; }));
    if (!quiet) refuse(kind === 'wall' ? 'There is no wall here' : 'There is no floor here');
  }
  function take(id) {
    if (!names[id]) return;
    mat[kind] = id;
    group = Math.max(0, set.looks.findIndex((g) => g.items.some((m) => m.id === id)));
  }
  function setKind(k) { kind = k; take(mat[k]); words(); draw(); }

  // ---- drawing
  const feet = (squares, id) => Math.round(squares * (id ? set.sets[id] : grid()).cell * FEET);
  const size = (text, c, r) => `<text class="size" x="${X(c)}" y="${Y(r)}">${text}</text>`;
  const X = (c) => (c * S).toFixed(1), Y = (r) => ((grid().rows - r) * S).toFixed(1);
  const ends = (w) => (w.a === 0 ? [[w.c - 1, w.r], [w.c, w.r]] : [[w.c, w.r - 1], [w.c, w.r]]);
  const seg = (cls, a, b, color) => `<line class="${cls}"${color ? ` style="stroke:${color}"` : ''} x1="${X(a[0])}" y1="${Y(a[1])}" x2="${X(b[0])}" y2="${Y(b[1])}"/>`;
  const part = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
  const block = (cls, c, r, color) => `<rect class="${cls}"${color ? ` style="fill:${color}"` : ''} x="${X(c - 1)}" y="${Y(r)}" width="${S}" height="${S}"/>`;

  function wallShape(w) {
    const [a, b] = ends(w);
    if (w.s === 'halfwall' || w.s === 'quarterwall') return seg('low', a, b);
    if (w.s === 'wall') return seg('wall', a, b);
    const l = part(a, b, 0.24), r = part(a, b, 0.76);
    const posts = seg('post', a, l) + seg('post', r, b);
    if (w.s === 'wallhole') return posts + seg('thin', l, r);
    const reach = [l[0] + (w.a === 0 ? 0 : 0.5), l[1] + (w.a === 0 ? 0.5 : 0)];
    return `${posts}<path class="swing" d="M${X(l[0])} ${Y(l[1])}L${X(reach[0])} ${Y(reach[1])}"/>`;
  }
  ///A line in the wall's own colour, on top of the wall. Only while looks are being picked.
  function wallColor(w) {
    const [a, b] = ends(w), color = colors[w.m];
    if (w.s !== 'doorway' && w.s !== 'wallhole') return seg('tint', a, b, color);
    return seg('tint', a, part(a, b, 0.24), color) + seg('tint', part(a, b, 0.76), b, color);
  }
  function stairShape(s, cls) {
    const w = WAY[s.d], q = squaresOf(s);
    const c0 = Math.min(q[0][0], q[1][0]) - 1, r1 = Math.max(q[0][1], q[1][1]);
    const wide = w[0] ? 2 : 1, tall = w[1] ? 2 : 1;
    let out = `<rect class="${cls || 'step'}" x="${X(c0)}" y="${Y(r1)}" width="${wide * S}" height="${tall * S}"/>`;
    const mid = [s.c - 0.5, s.r - 0.5], tip = [mid[0] + w[0] * 1.2, mid[1] + w[1] * 1.2];
    const side = [w[1] * 0.18, w[0] * 0.18], back = [tip[0] - w[0] * 0.25, tip[1] - w[1] * 0.25];
    out += `<path class="arrow" d="M${X(mid[0])} ${Y(mid[1])}L${X(tip[0])} ${Y(tip[1])}M${X(back[0] + side[0])} ${Y(back[1] + side[1])}L${X(tip[0])} ${Y(tip[1])}L${X(back[0] - side[0])} ${Y(back[1] - side[1])}"/>`;
    return out;
  }

  function preview() {
    if (!at || asking) return '';
    if (tool === 'wall') {
      const c = corner(at);
      let out = from ? run(from, c).map((w) => { const [a, b] = ends(w); return seg('next', a, b); }).join('') : '';
      if (from) out += `<circle class="dot near" cx="${X(from.c)}" cy="${Y(from.r)}" r="8"/>`;
      out += `<circle class="dot near" cx="${X(c.c)}" cy="${Y(c.r)}" r="8"/>`;
      const pieces = from ? run(from, c) : [];
      if (!pieces.length) return out;
      const across = pieces[0].a === 0;
      return out + size(`${feet(pieces.length)} ft`, across ? (from.c + c.c) / 2 : from.c + (from.c > grid().cols / 2 ? -0.5 : 0.5), across ? from.r + (from.r > grid().rows / 2 ? -0.4 : 0.4) : (from.r + c.r) / 2);
    }
    if (tool === 'paint') {
      return toPaint(at).map((p) => { if (kind === 'floor') return block('next-area', p.c, p.r); const [a, b] = ends(p); return seg('next', a, b); }).join('');
    }
    if (OPENINGS[tool]) { const [a, b] = ends(nearEdge(at)); return seg('next', a, b); }
    const s = square(at);
    if (tool === 'floor') {
      if (!inside(s.c, s.r)) return '';
      const cells = from && from.moved ? area(from, s) : room(s);
      const out = cells.map((q) => block('next-area', q.c, q.r)).join('');
      if (!from || !from.moved || !cells.length) return out;
      const c = cells.map((q) => q.c), r = cells.map((q) => q.r), c0 = Math.min(...c) - 1, c1 = Math.max(...c), r0 = Math.min(...r) - 1, r1 = Math.max(...r);
      return out + size(`${feet(c1 - c0)} x ${feet(r1 - r0)} ft`, (c0 + c1) / 2, (r0 + r1) / 2);
    }
    if (tool === 'stairs') {
      const h = stairsHere(s);
      return h.st && inside(s.c, s.r) ? stairShape(h.st, h.why ? 'goes' : 'next-area') : '';
    }
    const e = tool === 'erase' && toErase(at);
    if (!e) return '';
    if (e.wall) { const [a, b] = ends(e.wall); return seg('goes', a, b); }
    if (e.stairs) return stairShape(e.stairs, 'goes');
    return block('goes', e.floor.c, e.floor.r);
  }

  function draw() {
    if (!open || !plan) return;
    const { cols, rows } = grid();
    const tint = tool === 'paint';
    let out = '';
    plan.floors.filter((f) => f.l === level).forEach((f) => { out += block(tint ? 'floor tinted' : 'floor', f.c, f.r, tint && colors[f.m]); });
    for (let c = 1; c <= cols; c++) for (let r = 1; r <= rows; r++) {
      out += block('square', c, r);
      if (holeAt(level, c, r)) out += block('hole', c, r);
    }
    out += `<rect class="edge" x="0" y="0" width="${cols * S}" height="${rows * S}"/>`;
    // the walls of the floor below, faint, so the floors can be lined up
    plan.walls.filter((w) => w.l === level - 1).forEach((w) => { const [a, b] = ends(w); out += seg('under', a, b); });
    plan.stairs.filter((s) => s.l === level).forEach((s) => { out += stairShape(s); });
    plan.walls.filter((w) => w.l === level).forEach((w) => { out += wallShape(w) + (tint ? wallColor(w) : ''); });
    if (tool === 'wall') for (let c = 0; c <= cols; c++) for (let r = 0; r <= rows; r++) out += `<circle class="dot" cx="${X(c)}" cy="${Y(r)}" r="2.5"/>`;
    out += preview();
    if (cam && cam.l === level) {
      const a = cam.h * Math.PI / 180, x = cam.c * S, y = (rows - cam.r) * S, far = S * 1.1;
      const to = (o) => `${(x - Math.sin(a + o) * far).toFixed(1)} ${(y - Math.cos(a + o) * far).toFixed(1)}`;
      out += `<path class="sees" d="M${x.toFixed(1)} ${y.toFixed(1)}L${to(0.6)}L${to(-0.6)}Z"/><circle class="you" cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="7"/>`;
    }
    $('.paper svg').innerHTML = out;
  }

  ///The looks to pick from, under the help line. Made again only when something in it changed.
  function panel() {
    const on = tool === 'paint' && !asking, now = on ? [kind, scope, group, mat[kind], ready].join() : '';
    if (now === shown) return;
    shown = now;
    $('.looks').style.display = on ? '' : 'none';
    if (!on) return;
    const row = (list_, key, is) => `<div class="tags">${list_.map((v) => `<span class="tag${v[0] === is ? ' on' : ''}" data-${key}="${v[0]}">${v[1]}</span>`).join('')}</div>`;
    const order = set.looks.map((g, i) => [i, g.name, g.on]).sort((a, b) => (b[2] === kind) - (a[2] === kind));
    $('.looks').innerHTML = `${row(KINDS, 'kind', kind)}${row(SCOPES, 'scope', scope)}
      <div class="shelf"><div class="groups">${order.map((g) => `<span class="group${g[0] === group ? ' on' : ''}" data-group="${g[0]}">${g[1]}</span>`).join('')}</div>
      <div class="swatches">${set.looks[group].items.map((m) => `<span class="swatch${m.id === mat[kind] ? ' on' : ''}" data-look="${m.id}" style="background-color:${m.color}">${ready ? `<i style="background-image:url('${PICTURES}${m.id}')"></i>` : ''}</span>`).join('')}</div>
      <p class="name">${names[mat[kind]] || ''}</p></div>`;
  }

  // ---- designs: plans with a name, kept on the server
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
  function tooBig({ needs }) {
    const room_ = set.sets[needs.set];
    if (needs.levels > room_.levels) return `Needs ${needs.levels} floors`;
    return needs.cols > room_.cols || needs.rows > room_.rows ? `Needs ${feet(needs.cols, needs.set)} x ${feet(needs.rows, needs.set)} ft` : '';
  }
  function shelf() {
    const on = tool === 'designs';
    $('.designs').style.display = on ? '' : 'none';
    if (!on) return;
    const pages = Math.max(1, Math.ceil(designs.length / PAGE));
    page = Math.min(page, pages - 1);
    const one = designs.find((d) => d.id === chosen);
    $('.designs .rows').innerHTML = designs.slice(page * PAGE, (page + 1) * PAGE).map((d) => `<div class="row${d.id === chosen ? ' on' : ''}${tooBig(d) ? ' off' : ''}" data-design="${d.id}">
      <b>${esc(d.name)}</b><span>${tooBig(d) || `${d.pieces} pieces${d.needs.levels > 1 ? `, ${d.needs.levels} floors` : ''}`}</span></div>`).join('') || '<p class="quiet">No designs yet.</p>';
    $('.designs .foot').innerHTML = `${pages > 1 ? `<span class="dps-button" data-do="page">Page ${page + 1} of ${pages}</span>` : ''}
      ${one && one.mine ? '<span class="dps-button" data-do="delete">Delete</span>' : ''}${one && !tooBig(one) ? '<span class="dps-button lead" data-do="use">Use</span>' : ''}`;
  }
  async function fetchDesigns() {
    const r = await post('planDesigns');
    designs = list(r && r.designs);
    if (!designs.some((d) => d.id === chosen)) chosen = null;
    if (open) shelf();
  }
  ///Asks the game one thing at a time, and says why when it is refused.
  async function ask(name, data) {
    if (busy) return null;
    busy = true;
    const r = await post(name, data);
    busy = false;
    if (!open) return null;
    if (r && r.why) { refuse(r.why); return null; }
    return r;
  }
  async function keep() {
    const box = $('.designs input'), name = box.value.trim();
    if (!name) return refuse('Give it a name first');
    // the game must have the newest plan before it keeps it
    if (!await ask('planChange', { plan }) || !await ask('planDesignSave', { name })) return;
    box.value = '';
    box.blur();
    fetchDesigns();
  }
  ///A plan as the game sends it: an empty list can arrive as something else.
  const take_ = (p) => ({ set: p.set || set.first, walls: list(p.walls), floors: list(p.floors), stairs: list(p.stairs) });
  async function use() {
    const r = await ask('planDesignGet', { id: chosen });
    if (!r || !r.plan) return;
    from = null;
    change(() => { plan = take_(r.plan); });
  }
  function drop() {
    const one = designs.find((d) => d.id === chosen);
    if (!one) return;
    question(`Delete the design "${one.name}"? It cannot be brought back. Homes that used it stay as they are.`, 'Delete', async () => {
      if (await ask('planDesignDelete', { id: one.id })) fetchDesigns();
    });
  }

  function words() {
    if (!set) return;
    panel();
    shelf();
    root.classList.toggle('asking', asking);
    root.classList.toggle('bad', !!why);
    $('.tools').innerHTML = TOOLS.map((t) => `<span class="tag${t.id === tool ? ' on' : ''}" data-tool="${t.id}">${t.name}</span>`).join('');
    $('.sets').innerHTML = Object.keys(set.sets).sort((a, b) => (b === set.first) - (a === set.first)).map((id) => `<span class="tag${id === plan.set ? ' on' : ''}" data-set="${id}">${set.sets[id].name}</span>`).join('');
    const levels = $('.levels');
    levels.style.display = grid().levels > 1 ? '' : 'none';
    levels.innerHTML = Array.from({ length: grid().levels },(_, i) => `<span class="tag${i + 1 === level ? ' on' : ''}" data-level="${i + 1}">Floor ${i + 1}</span>`).join('');
    const land = plan.floors.length * grid().cell * grid().cell;
    const facts = [
      ['Room inside', `${feet(grid().cols)} x ${feet(grid().rows)} ft`],
      ['Pieces', `${count()} of ${set.most}`],
      ['Floor space', land > 0 && `${Math.round(land * FEET * FEET).toLocaleString('en-US')} sq ft`],
      ['In the windows', grid().view && plan.walls.some((w) => w.s === 'wallhole') && TIMES[time][1]],
      ['Not saved', set.saves && changed && 'Yes'],
    ];
    $('.dps-info').innerHTML = `<p class="eyebrow">Floor ${level} of ${grid().levels}</p>
      ${facts.filter((f) => f[1]).map((f) => `<div class="fact"><span>${f[0]}</span><b>${f[1]}</b></div>`).join('')}
      ${set.saves ? '' : '<p class="quiet">The practice box is not saved. Keep what you drew as a design.</p>'}
      ${ready ? '' : '<p class="quiet">Getting the walls and floors. The first time takes a moment.</p>'}`;
    $('.dps-note .head').textContent = why || (saving ? 'Saving' : TOOLS.find((t) => t.id === tool).does);
    $('.dps-note').classList.toggle('bad', !!why);
    if (asking) { $('.ask .says').textContent = asking.text; $('.ask [data-a="yes"]').textContent = asking.yes; }
    const keys = asking ? [['Enter', asking.yes], ['Esc', 'Back']] : [
      [TOOL_KEYS, 'Tools'], tool === 'stairs' && ['R', 'Turn'], tool === 'paint' && ['Right click', 'Copy a look'], ['Backspace', 'Undo'],
      grid().view && ['T', 'Time in the windows'], ['V', above ? 'Look from inside' : 'Look from above'], ['W A S D', above ? 'Move' : 'Look around'],
      !above && ['Drag', 'Turn the view'], ['Wheel', above ? 'Closer, further' : 'Up, down'], ['Tab', 'Walk round'],
      set.saves && ['Enter', 'Save'], ['Esc', 'Leave'],
    ].filter(Boolean);
    $('.dps-hints').innerHTML = keys.map((h) => `<div class="dps-hint">${(h[0] === 'W A S D' ? h[0].split(' ') : [h[0]]).map((k) => `<kbd>${k}</kbd>`).join('')}<span>${h[1]}</span></div>`).join('');
  }

  function fit() {
    if (!set) return;
    const u = window.innerHeight / 1080;
    const { cols, rows } = grid();
    S = Math.floor(Math.min(72 * u, 660 * u / cols, 620 * u / rows, window.innerWidth * 0.42 / cols));
    const svg = $('.paper svg');
    svg.setAttribute('width', cols * S);
    svg.setAttribute('height', rows * S);
  }

  function pick(id) { tool = id; from = null; why = ''; words(); draw(); if (id === 'designs') fetchDesigns(); }
  function goLevel(n) { level = n; from = null; post('planLevel', { level: n }); words(); draw(); }
  function go() { post('planGo', { x: (held.d ? 1 : 0) - (held.a ? 1 : 0), y: (held.w ? 1 : 0) - (held.s ? 1 : 0) }); }
  function still() { Object.keys(held).forEach((k) => delete held[k]); go(); }

  function leave() {
    if (from) { from = null; return draw(); }
    if (!changed || (!set.saves && !count())) return post('planLeave');
    question('Leave without saving?', 'Leave', () => post('planLeave'));
  }
  function question(text, yes, run_) {
    still();
    asking = { text, yes, run: run_ };
    words(); draw();
  }
  function answer(yes) {
    const was = asking;
    asking = false;
    words(); draw();
    if (yes) was.run();
  }
  async function save() {
    if (!set.saves || saving) return;
    saving = true;
    still();
    words();
    // the game must have the newest plan before it saves
    const last = await post('planChange', { plan });
    const r = last && last.why ? last : await post('planSave');
    saving = false;
    if (open && r && r.why) refuse(r.why);
  }

  // ---- the mouse on the plan
  function where(e) {
    const b = $('.paper svg').getBoundingClientRect();
    return { c: (e.clientX - b.left) / S, r: grid().rows - (e.clientY - b.top) / S };
  }
  const erase = () => {
    const e = toErase(at);
    if (!e) return;
    change(() => {
      if (e.wall) plan.walls.splice(plan.walls.indexOf(e.wall), 1);
      else if (e.stairs) plan.stairs.splice(plan.stairs.indexOf(e.stairs), 1);
      else plan.floors.splice(plan.floors.indexOf(e.floor), 1);
    });
  };
  function wallTo(c) {
    const pieces = run(from, c);
    from = null;
    if (pieces.length) change(() => pieces.forEach((w) => setWall(level, w.a, w.c, w.r, 'wall'))); else draw();
  }

  function press(e) {
    at = where(e);
    if (e.button === 2) {
      from = null;
      const p = tool === 'paint' && toPaint(at, 'one')[0];
      if (p) { take(p.m); words(); }
      return draw();
    }
    if (e.button !== 0 || saving) return;
    const s = square(at);
    if (tool === 'wall') {
      const c = corner(at);
      if (from) wallTo(c); else { from = Object.assign(c, { fresh: true }); draw(); }
    } else if (OPENINGS[tool]) {
      const w = nearEdge(at);
      change(() => setWall(level, w.a, w.c, w.r, tool));
    } else if (tool === 'floor') {
      if (inside(s.c, s.r)) from = Object.assign(s, { moved: false });
    } else if (tool === 'stairs') {
      const h = stairsHere(s);
      if (h.why) return refuse(h.why);
      change(() => {
        plan.stairs.push(h.st);
        squaresOf(h.st).forEach((q) => {
          const over = floorAt(level + 1, q[0], q[1]);
          if (over) plan.floors.splice(plan.floors.indexOf(over), 1);
        });
        // low walls round the opening upstairs, but not where the stairs arrive
        const w = WAY[h.st.d], sq = squaresOf(h.st);
        const guard = (a, c, r) => { if (!wallAt(level + 1, a, c, r)) setWall(level + 1, a, c, r, 'halfwall'); };
        sq.forEach((q) => {
          if (w[0]) { guard(0, q[0], q[1] - 1); guard(0, q[0], q[1]); } else { guard(1, q[0] - 1, q[1]); guard(1, q[0], q[1]); }
        });
        const q = sq[0];
        if (w[0]) guard(1, w[0] > 0 ? q[0] - 1 : q[0], q[1]); else guard(0, q[0], w[1] > 0 ? q[1] - 1 : q[1]);
      });
    } else if (tool === 'paint') {
      if (scope === 'one') from = { painting: true };
      paint();
    } else if (tool === 'erase') {
      from = { erasing: true };
      erase();
    }
  }
  function release() {
    if (!from) return;
    if (tool === 'wall') {
      // a drag ends the wall where it was let go. A click leaves it open for the next click
      const c = corner(at), was = from;
      if (was.fresh && c.c === was.c && c.r === was.r) { was.fresh = false; return; }
      if (was.fresh) wallTo(c);
    } else if (tool === 'floor') {
      const s = square(at), cells = from.moved ? area(from, s) : room(from);
      from = null;
      change(() => cells.forEach((q) => setFloor(level, q.c, q.r)));
    } else from = null;
  }

  root.addEventListener('contextmenu', (e) => e.preventDefault());
  root.addEventListener('mousedown', (e) => {
    if (asking || !set) return;
    const t = e.target.closest('.tag, .group, .swatch'), d = t && t.dataset;
    if (t) {
      if (d.tool) return pick(d.tool);
      if (d.set) return useSet(d.set);
      if (d.level) return goLevel(Number(d.level));
      if (d.kind) return setKind(d.kind);
      if (d.scope) scope = d.scope;
      if (d.group) group = Number(d.group);
      if (d.look) mat[kind] = d.look;
      words();
      return draw();
    }
    const row = e.target.closest('.row'), b = e.target.closest('[data-do]');
    if (row) { chosen = Number(row.dataset.design); return shelf(); }
    if (b) {
      e.preventDefault();
      if (b.dataset.do === 'page') { page = (page + 1) % Math.ceil(designs.length / PAGE); chosen = null; return shelf(); }
      return { keep, use, delete: drop }[b.dataset.do]();
    }
    if (e.target.closest('.looks, .designs')) return;
    if (e.target.closest('.paper')) return press(e);
    look = [e.clientX, e.clientY];
  });
  window.addEventListener('mousemove', (e) => {
    if (!open || !set) return;
    if (look) {
      post('planTurn', { x: e.clientX - look[0], y: e.clientY - look[1] });
      look = [e.clientX, e.clientY];
      return;
    }
    const over = e.target.closest && e.target.closest('.paper');
    if (!over && !from) { if (at) { at = null; draw(); } return; }
    at = where(e);
    if (from && tool === 'floor') { const s = square(at); if (s.c !== from.c || s.r !== from.r) from.moved = true; }
    if (from && from.erasing) erase(); else if (from && from.painting) paint(true); else draw();
  });
  root.addEventListener('mouseover', (e) => {
    const s = e.target.closest('.swatch'), name = $('.looks .name');
    if (name) name.textContent = names[s ? s.dataset.look : mat[kind]] || '';
  });
  window.addEventListener('mouseup', () => { look = null; if (open && at) release(); });
  root.addEventListener('wheel', (e) => { if (!asking) post('planRise', { by: e.deltaY }); });
  root.addEventListener('click', (e) => {
    const b = asking && e.target.closest('.dps-button');
    if (b) answer(b.dataset.a === 'yes');
  });
  window.addEventListener('resize', () => { if (open) { fit(); draw(); } });

  // ---- the keys
  const LOOK = { w: 'w', a: 'a', s: 's', d: 'd', arrowup: 'w', arrowleft: 'a', arrowdown: 's', arrowright: 'd' };
  window.addEventListener('keydown', (e) => {
    if (!open) return;
    const k = e.key.toLowerCase();
    if (e.target.tagName === 'INPUT') {
      // typing a name: only these three do something else
      if (k === 'enter' && !e.repeat) keep(); else if (k === 'escape' || k === 'tab') { e.preventDefault(); e.target.blur(); }
      return;
    }
    e.preventDefault();
    if (saving) return;
    if (asking) {
      if (k === 'enter') answer(true); else if (k === 'escape') answer(false);
      return;
    }
    if (LOOK[k]) { if (!held[LOOK[k]]) { held[LOOK[k]] = true; go(); } return; }
    if (k === 'backspace') return undo();
    if (e.repeat) return;
    const n = Number(k);
    if (n >= 1 && n <= TOOLS.length) pick(TOOLS[n - 1].id);
    else if (k === 'r' && tool === 'stairs') { turn = (turn + 1) % 4; draw(); }
    else if (k === 't' && grid().view) nextTime();
    else if (k === 'v') { above = !above; look = null; post('planAbove', { on: above, level }); words(); }
    else if (k === 'tab') { still(); post('planWalk'); }
    else if (k === 'enter') save();
    else if (k === 'escape') leave();
  });
  window.addEventListener('keyup', (e) => {
    const k = LOOK[e.key.toLowerCase()];
    if (open && k && held[k]) { delete held[k]; go(); }
  });
  window.addEventListener('blur', () => { if (open) { look = null; still(); } });

  // ---- the game
  window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'dpsPlan') {
      // the same drawing comes back after a walk: keep the undo steps and the floor
      const again = set && past.length && d.changed;
      set = d;
      plan = take_(d.plan);
      colors = {}; names = {};
      set.looks.forEach((g) => g.items.forEach((m) => { colors[m.id] = m.color; names[m.id] = m.name; }));
      if (!again) { past = []; level = 1; time = 0; post('planTime', {}); tool = 'wall'; turn = 0; mat = { wall: d.wall, floor: d.floor }; kind = 'wall'; group = 0; }
      above = false; ready = false; shown = null; busy = false; chosen = null;
      if (tool === 'designs') tool = 'wall';
      open = true; asking = false; saving = false; changed = !!d.changed; why = ''; at = null; from = null; look = null; cam = null;
      Object.keys(held).forEach((k) => delete held[k]);
      $('.eyebrow').textContent = d.eyebrow || '';
      root.classList.add('open');
      fit(); words(); draw();
    } else if (d.action === 'dpsPlanClose') {
      open = false; asking = false;
      $('.designs input').blur();
      root.classList.remove('open', 'bad', 'asking');
    } else if (d.action === 'dpsPlanReady') {
      ready = true;
      if (open) words();
    } else if (d.action === 'dpsPlanCam') {
      cam = d;
      draw();
    }
  });
})();
