// The house builder's drawing screen: the DPS Look part PlanDraw. The floor plan is on the left, and
// the real home stands behind it. Every change goes to the game, which puts the pieces up at once.
// It goes in seven steps, from the first questions (html/homes.js) to saving. Any step can be opened at any time.
// Design is the same screen without the floor plan: the player clicks things in the real room.
// What a plan is, is written in shared/plan.lua. The game and the server both check it.
(() => {
  const root = document.createElement('div');
  root.id = 'dps-plan';
  root.className = 'dps-over';
  root.innerHTML = `
    <svg class="glow"></svg>
    <header class="dps-title"><span class="mark"></span><div><p class="eyebrow"></p><h2>House builder</h2></div></header>
    <div class="sheet">
      <div class="tags modes"></div>
      <div class="tags steps"></div>
      <div class="tags tools"></div>
      <div class="paper"><svg></svg></div>
      <div class="tags levels"></div>
    </div>
    <div class="side">
      <aside class="dps-info"></aside>
      <div class="dps-note"><span class="dot"></span><p class="head"></p></div>
      <div class="start"></div>
      <div class="looks"></div>
      <div class="designs">
        <div class="shelf keep"><input type="text" maxlength="30" placeholder="Name this design" spellcheck="false"><span class="dps-button lead" data-do="keep">Save</span></div>
        <div class="shelf"><div class="rows"></div><div class="foot"></div></div>
      </div>
      <div class="onward"></div>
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

  const TOOLS = {
    start: { does: 'Answer these, then draw your house' },
    room: { name: 'Room', does: 'Drag a box. Walls, floor and ceiling go up together' },
    wall: { name: 'Wall', does: 'Click a corner, then the next' },
    halfwall: { name: 'Half wall', does: 'Click where it goes' },
    floor: { name: 'Floor', does: 'Click fills the room, drag fills a part' },
    erase: { name: 'Erase', does: 'Click or drag over what has to go' },
    doorway: { name: 'Doorway', does: 'Click the wall it goes in' },
    wallhole: { name: 'Window', does: 'Click the wall it goes in' },
    plain: { name: 'Plain wall', does: 'Click a door or a window to close it up' },
    stairs: { name: 'Stairs', does: 'Click where they start. R turns them' },
    ceiling: { name: 'Ceiling', does: 'Pick a look, then click the room' },
    paint: { name: 'Looks', does: 'Pick a look, then click the room' },
    designs: { name: 'Designs', does: 'Save this one, or use another' },
  };
  const STEPS = [
    { name: 'Start', tools: ['start'] },
    { name: 'Rooms', tools: ['room', 'wall', 'halfwall', 'floor', 'erase'] },
    { name: 'Doors and windows', tools: ['doorway', 'wallhole', 'plain'] },
    { name: 'Upstairs', tools: ['stairs', 'erase'] },
    { name: 'Ceilings', tools: ['ceiling', 'erase'] },
    { name: 'Looks', tools: ['paint'] },
    { name: 'Finish', tools: ['designs'] },
  ];
  const START = 0, UPSTAIRS = 3, CEILINGS = 4, FINISH = 6;
  const PAGE = 5;                     // designs on one page
  const KINDS = [['wall', 'Walls'], ['floor', 'Floors']];
  const SCOPES = [['one', 'One piece'], ['room', 'Room'], ['level', 'Whole floor']];
  const PICTURES = 'https://nui-img/qs_mlo_textures/qs_';
  const FEET = 3.281;                 // the game counts in metres. The screen shows feet
  const TIMES = [['clock', 'Game time'], ['dawn', 'Morning'], ['day', 'Noon'], ['sunset', 'Sunset'], ['night', 'Night']];
  const OPENINGS = { doorway: 'doorway', wallhole: 'wallhole', halfwall: 'halfwall', plain: 'wall' };   // tool -> what the wall becomes
  const WAY = [[0, -1], [1, 0], [0, 1], [-1, 0]];   // the same as in shared/plan.lua
  const STILL = 6;                    // a click in the room may slip this many pixels
  const STARTER = 'kq';              // the starter homes are made of these pieces

  let open = false, asking = false;
  let busyWith = '';                  // what the screen is waiting for, nothing can be clicked
  let set = null;                     // what the game sent when it opened
  let plan = null;                    // { set, walls, floors, stairs, ceilings, names }
  let past = [];                      // the plans before each change
  let changed = false;                // something is not saved
  let why = '';                       // why the last thing was refused
  let step = START, tool = 'start', level = 1, turn = 0;
  let q = {};                         // the answers: { size, floors, beds, baths, kitchen }
  let S = 70;                         // one square, in pixels
  let view = { cols: 1, rows: 1 };    // the squares on the paper
  let at = null;                      // the pointer on the plan, in squares. Row 0 is the bottom
  let from = null;                    // where a wall or an area was started: { c, r, moved }
  let look = null;                    // the pointer while the view is being turned
  let cam = null;
  let sent = 0;
  let above = false;                  // the view from above is on
  let kind = 'wall', scope = 'room', group = 0;
  let mat = {};                       // the look in hand, for walls, floors and ceilings. New pieces get it too
  let colors = {}, names = {};        // look -> its colour, its name
  let ready = false;                  // the pictures of the looks are loaded in the game
  let designs = [], page = 0, chosen = null, busy = false;
  let houses = null, house = null;    // the houses made here before, null while they are on their way, and the chosen one
  let drawings = {};                  // the plans of the houses that were looked at
  let asks = false;                   // the first step shows the questions, not the houses
  let kept = '';                      // the practice house: '', 'saving', 'yes' or 'no'
  let time = 0;                       // what time it is in the windows, one of TIMES
  let shown = '';                     // what the looks panel shows now
  let fitting = {};                   // the window and the doorway in hand: { t, e, d }, as in shared/plan.lua
  let design = false;                 // in the room, not on the plan
  let hover = null, picked = null;    // what the mouse is on, and what was clicked: { what, l, a, c, r, high }
  let reach = {};                     // how much of it, for each kind of thing
  let mouse = null;                   // the mouse on the screen
  let moved = 0;                      // how far the mouse went since the button went down
  let first = null, peeking = false;  // the plan as it was, and whether it is being shown
  const held = {};

  // ---- the plan
  const empty = (id) => ({ set: id, walls: [], floors: [], stairs: [], ceilings: [], names: [] });
  const grid = () => set.sets[plan.set];   // the set of pieces in use: { name, cell, cols, rows, levels, view }
  const wallAt = (l, a, c, r) => plan.walls.find((w) => w.l === l && w.a === a && w.c === c && w.r === r);
  const floorAt = (l, c, r) => plan.floors.find((f) => f.l === l && f.c === c && f.r === r);
  const ceilingAt = (l, c, r) => plan.ceilings.find((f) => f.l === l && f.c === c && f.r === r);
  const squaresOf = (s) => [0, 1].map((i) => [s.c + WAY[s.d][0] * i, s.r + WAY[s.d][1] * i]);
  const stairsAt = (l, c, r, p) => (p || plan).stairs.find((s) => s.l === l && squaresOf(s).some((o) => o[0] === c && o[1] === r));
  const holeAt = (l, c, r, p) => stairsAt(l - 1, c, r, p);
  const inside = (c, r) => c >= 1 && r >= 1 && c <= grid().cols && r <= grid().rows;
  const inHouse = (l, c, r) => !!(floorAt(l, c, r) || holeAt(l, c, r));
  const count = (p = plan) => p.floors.length + p.stairs.length + p.ceilings.length + p.walls.reduce((n, w) => n + 1 + !!w.b + !!w.d + !!w.e, 0);
  const remove = (from_, piece) => { if (piece) from_.splice(from_.indexOf(piece), 1); };
  const painting = () => tool === 'paint' || tool === 'ceiling';

  function setWall(l, a, c, r, s, m) {
    const w = wallAt(l, a, c, r);
    if (!w) return plan.walls.push({ l, a, c, r, s, m: m || mat.wall });
    if (w.s !== s) { delete w.t; delete w.e; delete w.d; }
    w.s = s;
  }
  ///What stands on the two sides of a wall. The high side is the one of the higher row or column.
  const beside = (w, high) => inHouse(w.l, w.a === 1 && high ? w.c + 1 : w.c, w.a === 0 && high ? w.r + 1 : w.r);
  const lookOf = (w, high) => (high && w.b) || w.m;
  ///Gives one side of a wall a look. A wall with nothing on its other side gets it on both, which saves a piece.
  function dye(w, high, id) {
    const low_ = beside(w, !high) ? (high ? w.m : id) : id, high_ = beside(w, !high) ? (high ? id : lookOf(w, true)) : id;
    w.m = low_;
    if (high_ === low_) delete w.b; else w.b = high_;
  }
  ///Gives a window or a doorway its style, its frame and its door.
  function fitOut(w, f) {
    if (f.t > 1) w.t = f.t; else delete w.t;
    if (f.e) w.e = true; else delete w.e;
    if (f.d && !(f.t > 1)) w.d = f.d; else delete w.d;
  }
  function setFloor(l, c, r) {
    if (inside(c, r) && !holeAt(l, c, r) && !floorAt(l, c, r)) plan.floors.push({ l, c, r, m: mat.floor });
  }
  ///A ceiling goes over a floor or over the opening of the stairs, not over the stairs themselves.
  const canCeil = (l, c, r) => inside(c, r) && inHouse(l, c, r) && !stairsAt(l, c, r);
  function setCeiling(l, c, r, again) {
    if (!canCeil(l, c, r)) return;
    const f = ceilingAt(l, c, r);
    if (!f) plan.ceilings.push({ l, c, r, m: mat.ceiling }); else if (again) f.m = mat.ceiling;
  }
  function fill(l, cells) {
    cells.forEach((s) => { setFloor(l, s.c, s.r); setCeiling(l, s.c, s.r); });
  }
  ///The walls with the house on one side only.
  function outside(l) {
    return plan.walls.filter((w) => w.l === l && inHouse(l, w.c, w.r) !== inHouse(l, w.a === 0 ? w.c : w.c + 1, w.a === 0 ? w.r + 1 : w.r));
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
    if (design && !count()) goDesign(false);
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
  ///The plan can be in another set of pieces now, with other sizes, fewer floors and other ceilings.
  function settle() {
    if (!set.looks.some((g) => (!g.set || g.set === plan.set) && g.items.some((m) => m.id === mat.ceiling))) mat.ceiling = set.ceiling;
    fit();
    if (level > grid().levels) goLevel(grid().levels); else { words(); draw(); }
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

  // ---- the questions
  const shellOf = (id) => set.shells.find((s) => s.id === id);
  ///The starter homes that can stand here: any of them in the practice box, and in a home the ones of its size.
  function homesHere() {
    const { HOMES } = window.DpsHomes, g = set.sets[STARTER];
    return set.shells ? HOMES : HOMES.filter((h) => h.f[0].w === g.cols && h.f[0].h === g.rows && h.floors <= g.levels);
  }
  ///The questions with their answers, and the home they lead to. An answer that does not go with the ones before it moves on.
  function answers() {
    let left = homesHere();
    const rows = [];
    const ask_ = (key, title, all, name) => {
      if (!all.length) return;
      if (!all.includes(q[key])) q[key] = all[0];
      rows.push({ key, title, all: all.map((v) => [v, name ? name(v) : v]) });
      left = left.filter((h) => h[key] === q[key]);
    };
    const kinds = (key) => [...new Set(left.map((h) => h[key]))].sort((a, b) => a - b);
    if (set.shells) ask_('size', 'Footprint', set.shells.map((s) => s.id), (v) => shellOf(v).name);
    ask_('floors', 'Stories', Array.from({ length: set.shells ? shellOf(q.size).floors : set.sets[STARTER].levels }, (_, i) => i + 1));
    ask_('beds', 'Bedrooms', kinds('beds'), (v) => v || 'Studio');
    ask_('baths', 'Bathrooms', kinds('baths'));
    const home = left[0];
    if (home && home.f.some((f) => f.k)) rows.push({ key: 'kitchen', title: 'Kitchen', all: [['open', 'Open'], ['closed', 'Closed']] });
    return { rows, home };
  }
  const starter = (home) => window.DpsHomes.make(home, q.kitchen === 'open', { wall: set.wall, floor: set.floor, ceiling: set.ceiling });
  ///The size of the empty shell the answers ask for, in squares.
  function shellSquares(home) {
    if (home) return { cols: home.f[0].w, rows: home.f[0].h };
    const same = set.shells && window.DpsHomes.HOMES.find((h) => h.size === q.size);
    return same ? { cols: same.f[0].w, rows: same.f[0].h } : set.sets[STARTER];
  }
  ///Starts the drawing: with a home when there is one, or with nothing, made of the pieces of set 'id'.
  ///In the practice box it is a new house, and the one before it stays in the list.
  function begin(home, id) {
    const go_ = async () => {
      if (set.shells) {
        const r = await wait_('Getting the empty shell', 'planShell', { id: q.size, floors: q.floors });
        if (!r || !r.sets) return;
        stand(r, empty(id));
      }
      level = 1; from = null;
      change(() => { plan = home ? starter(home) : empty(id); });
      if (set.shells) past = [];
      goStep(START + 1);
      if (home) return goDesign(true, true);
      post('planLevel', { level: 1 });
    };
    if (!count() || (set.shells && kept !== 'no')) return go_();
    question(set.shells ? 'The house you have now is not saved. It goes.' : 'This takes the place of what is drawn now. Backspace brings it back.', home ? 'Draw it' : 'Start empty', go_);
  }

  // ---- your houses: the practice box keeps every house
  const listing = () => !!set.shells && !asks && (!houses || houses.length > 0);
  const chosenHouse = () => list(houses).find((h) => h.id === house);
  const storiesOf = (h) => `${h.needs.levels} ${h.needs.levels > 1 ? 'stories' : 'story'}`;
  ///The practice box has this shell now, with this plan in it.
  function stand(r, plan_) {
    set.sets = r.sets; set.shell = r.shell;
    plan = plan_; past = []; changed = false; above = false; kept = ''; level = 1; from = null;
  }
  ///Asks the game something that takes a moment. Nothing can be clicked until it answers.
  async function wait_(text, name, data) {
    busyWith = text;
    words();
    const r = await ask(name, data);
    busyWith = '';
    if (!open) return null;
    words();
    return r;
  }
  async function fetchHouses() {
    const r = await post('planHouses');
    if (!open) return;
    houses = list(r && r.houses);
    drawings = {};
    if (r && houses.some((h) => h.id === r.open)) house = r.open;
    if (!chosenHouse()) house = houses.length ? houses[0].id : null;
    lookAt(house);
  }
  ///Shows a house of the list on the plan.
  async function lookAt(id) {
    house = id;
    page = Math.max(0, Math.floor(houses.findIndex((h) => h.id === id) / PAGE));
    level = 1;
    fit(); words(); draw();
    if (!id || drawings[id]) return;
    const r = await post('planHouseGet', { id });
    if (!open || !r) return;
    if (r.plan) drawings[id] = take_(r.plan); else if (r.why) refuse(r.why);
    words(); draw();
  }
  async function openHouse() {
    if (!chosenHouse()) return;
    const r = await wait_('Opening your house', 'planHouseOpen', { id: house });
    if (!r || !r.plan) return;
    stand(r, take_(r.plan));
    kept = 'yes';
    goStep(START + 1);
    goDesign(true, true);
  }
  function dropHouse() {
    const h = chosenHouse();
    if (!h) return;
    question(`Delete House ${h.number}? It cannot be brought back.`, 'Delete', async () => {
      const r = await wait_('Deleting', 'planHouseDelete', { id: h.id });
      if (!r || !r.ok) return;
      if (r.gone) { plan = empty(plan.set); past = []; changed = false; kept = ''; }
      house = null;
      fetchHouses();
    });
  }
  function turnTo(questions_) { asks = questions_; level = 1; fit(); words(); draw(); }
  ///Where to stand in a house that was just drawn or opened: a corner of its biggest room, looking across it.
  function spot() {
    const { cell, cols, rows } = grid(), low = Math.min(...plan.floors.map((f) => f.l));
    const rooms = plan.names.filter((n) => n.l === low).sort((a, b) => b.w * b.h - a.w * a.h), n = rooms[0];
    let c, r, to;
    if (n) { c = n.c - 1 + n.w * 0.15; r = n.r - 1 + n.h * 0.15; to = [n.w, n.h]; } else {
      const own = plan.floors.filter((f) => f.l === low), mid = (k) => own.reduce((s, f) => s + f[k], 0) / own.length;
      const f = own.sort((a, b) => Math.hypot(a.c - mid('c'), a.r - mid('r')) - Math.hypot(b.c - mid('c'), b.r - mid('r')))[0];
      c = f.c - 0.5; r = f.r - 0.5; to = [0, 1];
    }
    return { x: (c - cols / 2) * cell, y: (r - rows / 2) * cell, h: Math.atan2(-to[0], to[1]) * 180 / Math.PI, level: low };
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
  ///The box round some squares, in corners.
  function box(cells) {
    const c = cells.map((s) => s.c), r = cells.map((s) => s.r);
    return { c0: Math.min(...c) - 1, c1: Math.max(...c), r0: Math.min(...r) - 1, r1: Math.max(...r) };
  }
  ///Every square that can be reached without going through a wall, a doorway or a window.
  function room(s, l = level) {
    const seen = {}, out = [], todo = [s];
    while (todo.length) {
      const o = todo.pop(), key = `${o.c}:${o.r}`;
      if (seen[key] || !inside(o.c, o.r)) continue;
      seen[key] = true;
      out.push(o);
      if (!wallAt(l, 0, o.c, o.r - 1)) todo.push({ c: o.c, r: o.r - 1 });
      if (!wallAt(l, 0, o.c, o.r)) todo.push({ c: o.c, r: o.r + 1 });
      if (!wallAt(l, 1, o.c - 1, o.r)) todo.push({ c: o.c - 1, r: o.r });
      if (!wallAt(l, 1, o.c, o.r)) todo.push({ c: o.c + 1, r: o.r });
    }
    return out;
  }
  ///The walls round some squares, each with the side that is on the inside: { w, high }.
  function wallsRound(l, cells) {
    return cells.flatMap((o) => [[0, o.c, o.r - 1, true], [0, o.c, o.r, false], [1, o.c - 1, o.r, true], [1, o.c, o.r, false]]
      .map(([a, c, r, high]) => ({ w: wallAt(l, a, c, r), high })).filter((s) => s.w));
  }
  function stairsHere(s) {
    const st = { l: level, c: s.c, r: s.r, d: turn };
    const w = WAY[turn];
    if (level >= grid().levels) return { why: grid().levels > 1 ? 'There is no floor above this one' : 'This shell has one floor' };
    if (!inside(s.c, s.r) || !inside(s.c + w[0] * 2, s.r + w[1] * 2)) return { st, why: 'The stairs need room to arrive. R turns them' };
    if (squaresOf(st).some((o) => stairsAt(level, o[0], o[1]))) return { st, why: 'There are stairs here already' };
    return { st };
  }
  ///What Erase takes here. Each step only takes its own kind of thing.
  function toErase(p) {
    const e = nearEdge(p), s = square(p);
    if (step === CEILINGS) { const f = ceilingAt(level, s.c, s.r); return f ? { square: f, ceiling: f } : null; }
    const st = stairsAt(level, s.c, s.r);
    if (step === UPSTAIRS) return st ? { stairs: st } : null;
    if (e.far < 0.25 && wallAt(level, e.a, e.c, e.r)) return { wall: wallAt(level, e.a, e.c, e.r) };
    if (st) return { stairs: st };
    const f = floorAt(level, s.c, s.r);
    return f ? { square: f, floor: f, ceiling: ceilingAt(level, s.c, s.r) } : null;
  }

  ///The walls, floors or squares for a ceiling that get the look in hand when the plan is clicked here.
  function toPaint(p, reach) {
    const s = square(p), how = reach || scope;
    if (kind === 'ceiling') {
      const cells = how === 'level' ? area({ c: 1, r: 1 }, { c: grid().cols, r: grid().rows }) : how === 'one' ? [s] : room(s);
      return cells.filter((o) => canCeil(level, o.c, o.r));
    }
    if (how === 'level') return (kind === 'wall' ? plan.walls : plan.floors).filter((o) => o.l === level);
    if (how === 'one') {
      const e = nearEdge(p);
      return [kind === 'wall' ? wallAt(level, e.a, e.c, e.r) : floorAt(level, s.c, s.r)].filter(Boolean);
    }
    if (!inside(s.c, s.r)) return [];
    const cells = room(s);
    if (kind === 'floor') return cells.map((o) => floorAt(level, o.c, o.r)).filter(Boolean);
    return [...new Set(wallsRound(level, cells).map((s) => s.w))];
  }
  ///On the plan one piece or a whole floor changes both sides of its walls. A room only changes its own side.
  function paint(quiet) {
    const pieces = toPaint(at), s = square(at);
    if (pieces.length) {
      return change(() => {
        if (kind === 'wall' && scope === 'room') return wallsRound(level, room(s)).forEach((o) => dye(o.w, o.high, mat.wall));
        pieces.forEach((p) => { if (kind === 'ceiling') setCeiling(level, p.c, p.r, true); else { p.m = mat[kind]; delete p.b; } });
      });
    }
    if (!quiet) refuse(kind === 'wall' ? 'There is no wall here' : kind === 'floor' ? 'There is no floor here' : 'A ceiling needs a floor under it');
  }
  function take(id) {
    if (!names[id]) return;
    mat[kind] = id;
    group = Math.max(0, set.looks.findIndex((g) => g.items.some((m) => m.id === id)));
  }
  function setKind(k) { kind = k; take(mat[k]); words(); draw(); }

  // ---- drawing
  const feet = (squares, id) => Math.round(squares * (id ? set.sets[id] : grid()).cell * FEET);
  const landOf = (squares, id) => `${Math.round(squares * (set.sets[id].cell * FEET) ** 2).toLocaleString('en-US')} sq ft`;
  const X = (c) => (c * S).toFixed(1), Y = (r) => ((view.rows - r) * S).toFixed(1);
  const size = (text, c, r) => `<text class="size" x="${X(c)}" y="${Y(r)}">${text}</text>`;
  const ends = (w) => (w.a === 0 ? [[w.c - 1, w.r], [w.c, w.r]] : [[w.c, w.r - 1], [w.c, w.r]]);
  const seg = (cls, a, b, color) => `<line class="${cls}"${color ? ` style="stroke:${color}"` : ''} x1="${X(a[0])}" y1="${Y(a[1])}" x2="${X(b[0])}" y2="${Y(b[1])}"/>`;
  const part = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
  const block = (cls, c, r, color) => `<rect class="${cls}"${color ? ` style="fill:${color}"` : ''} x="${X(c - 1)}" y="${Y(r)}" width="${S}" height="${S}"/>`;
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

  function wallShape(w) {
    const [a, b] = ends(w);
    if (w.s === 'halfwall' || w.s === 'quarterwall') return seg('low', a, b);
    if (w.s === 'wall') return seg('wall', a, b);
    const l = part(a, b, 0.24), r = part(a, b, 0.76);
    const posts = seg('post', a, l) + seg('post', r, b);
    if (w.s === 'wallhole') return posts + seg('thin', l, r);
    if (!w.d && plan.set === STARTER) return posts;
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
    const w = WAY[s.d], o = squaresOf(s);
    const c0 = Math.min(o[0][0], o[1][0]) - 1, r1 = Math.max(o[0][1], o[1][1]);
    const wide = w[0] ? 2 : 1, tall = w[1] ? 2 : 1;
    let out = `<rect class="${cls || 'step'}" x="${X(c0)}" y="${Y(r1)}" width="${wide * S}" height="${tall * S}"/>`;
    const mid = [s.c - 0.5, s.r - 0.5], tip = [mid[0] + w[0] * 1.2, mid[1] + w[1] * 1.2];
    const side = [w[1] * 0.18, w[0] * 0.18], back = [tip[0] - w[0] * 0.25, tip[1] - w[1] * 0.25];
    out += `<path class="arrow" d="M${X(mid[0])} ${Y(mid[1])}L${X(tip[0])} ${Y(tip[1])}M${X(back[0] + side[0])} ${Y(back[1] + side[1])}L${X(tip[0])} ${Y(tip[1])}L${X(back[0] - side[0])} ${Y(back[1] - side[1])}"/>`;
    return out;
  }
  ///One floor of a plan. color: 'wall' or 'ceiling' shows the looks. sizes: the names come with the size of the room.
  function sheet(p, l, color, sizes) {
    let out = '';
    const under = color === 'ceiling' ? p.ceilings : p.floors;
    if (color === 'ceiling') p.floors.filter((f) => f.l === l).forEach((f) => { out += block('floor', f.c, f.r); });
    under.filter((f) => f.l === l).forEach((f) => { out += block(color ? 'floor tinted' : 'floor', f.c, f.r, color && colors[f.m]); });
    for (let c = 1; c <= view.cols; c++) for (let r = 1; r <= view.rows; r++) {
      out += block('square', c, r);
      if (holeAt(l, c, r, p)) out += block('hole', c, r);
    }
    out += `<rect class="edge" x="0" y="0" width="${view.cols * S}" height="${view.rows * S}"/>`;
    // the walls of the floor below, faint, so the floors can be lined up
    if (!sizes) p.walls.filter((w) => w.l === l - 1).forEach((w) => { const [a, b] = ends(w); out += seg('under', a, b); });
    p.stairs.filter((s) => s.l === l).forEach((s) => { out += stairShape(s); });
    p.walls.filter((w) => w.l === l).forEach((w) => { out += wallShape(w) + (color === 'wall' ? wallColor(w) : ''); });
    p.names.filter((n) => n.l === l).forEach((n) => {
      const mid = [n.c - 1 + n.w / 2, n.r - 1 + n.h / 2];
      // not on the stairs
      if (stairsAt(l, Math.ceil(mid[0]), Math.floor(mid[1]) + 1, p) || stairsAt(l, Math.ceil(mid[0]), Math.ceil(mid[1]), p)) mid[1] = n.r;
      const x = X(mid[0]), y = Number(Y(mid[1])), cls = n.w === 1 ? 'room-name small' : 'room-name';
      out += `<text class="${cls}" x="${x}" y="${y - (sizes ? S * 0.1 : 0)}">${esc(n.n)}</text>`;
      if (sizes) out += `<text class="${cls} faint" x="${x}" y="${y + S * 0.16}">${feet(n.w, STARTER)} x ${feet(n.h, STARTER)}</text>`;
    });
    return out;
  }
  ///A person and a car under the plan, at the same scale.
  function scale() {
    const foot = S / (set.sets[STARTER].cell * FEET), y = view.rows * S + S * 0.65;
    const w = 15 * foot, h = 6 * foot, x = 2.5 * S;
    return `<circle class="you" cx="${S * 0.25}" cy="${y}" r="${foot * 0.9}"/><text class="room-name left" x="${S * 0.5}" y="${y}">A person</text>
      <rect class="car" x="${x}" y="${y - h / 2}" width="${w}" height="${h}" rx="${foot * 1.4}"/><rect class="glass" x="${x + w * 0.24}" y="${y - h * 0.36}" width="${w * 0.12}" height="${h * 0.72}" rx="2"/>
      <rect class="glass" x="${x + w * 0.72}" y="${y - h * 0.36}" width="${w * 0.1}" height="${h * 0.72}" rx="2"/><text class="room-name left" x="${x + w + S * 0.2}" y="${y}">A car</text>`;
  }

  function preview() {
    if (!at || asking || step === START) return '';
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
    if (painting()) {
      return toPaint(at).map((p) => { if (kind !== 'wall') return block('next-area', p.c, p.r); const [a, b] = ends(p); return seg('next', a, b); }).join('');
    }
    if (OPENINGS[tool]) { const [a, b] = ends(nearEdge(at)); return seg('next', a, b); }
    const s = square(at);
    if (tool === 'floor' || tool === 'room') {
      if (!inside(s.c, s.r) && !from) return '';
      const drag = from && (from.moved || tool === 'room');
      const cells = drag ? area(from, s) : tool === 'room' ? [s] : room(s);
      const out = cells.map((o) => block('next-area', o.c, o.r)).join('');
      if (!drag || !cells.length) return out;
      const b = box(cells);
      return out + size(`${feet(b.c1 - b.c0)} x ${feet(b.r1 - b.r0)} ft`, (b.c0 + b.c1) / 2, (b.r0 + b.r1) / 2);
    }
    if (tool === 'stairs') {
      const h = stairsHere(s);
      return h.st && inside(s.c, s.r) ? stairShape(h.st, h.why ? 'goes' : 'next-area') : '';
    }
    const e = tool === 'erase' && toErase(at);
    if (!e) return '';
    if (e.wall) { const [a, b] = ends(e.wall); return seg('goes', a, b); }
    if (e.stairs) return stairShape(e.stairs, 'goes');
    return block('goes', e.square.c, e.square.r);
  }

  // ---- Design: what is under the mouse in the real room. The game sends where the camera is.
  const RAD = Math.PI / 180;
  const KINDS_OF = { wall: 'Wall', floor: 'Floor', ceiling: 'Ceiling', wallhole: 'Window', doorway: 'Doorway' };
  const REACHES = {
    wall: [['wall', 'Whole wall'], ['room', 'Room'], ['one', 'One piece']], floor: [['room', 'Room'], ['one', 'One piece']], ceiling: [['room', 'Room'], ['one', 'One piece']],
    wallhole: [['one', 'This one'], ['room', 'Room'], ['home', 'Whole house']], doorway: [['one', 'This one'], ['room', 'Room'], ['home', 'Whole house']],
  };
  const LOW = { halfwall: 1.35, quarterwall: 0.9 };                                                        // how high these are, in metres
  const HOLES = { doorway: { from: 0.18, to: 0.82, low: 0, high: 2.45 }, wallhole: { from: 0.08, to: 0.92, low: 0.4, high: 2.7 } };   // the part of the wall that counts as the opening
  const footOf = (l) => (l - 1) * grid().level + 0.03;
  const topOf = (w) => footOf(w.l) + (LOW[w.s] || grid().level - 0.07);
  const dot3 = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

  function eye() {
    const h = cam.h * RAD, p = cam.p * RAD, cell = grid().cell;
    return {
      at: [cam.c * cell, cam.r * cell, cam.z], tan: Math.tan(cam.f * RAD / 2), wide: window.innerWidth / window.innerHeight,
      ahead: [-Math.sin(h) * Math.cos(p), Math.cos(h) * Math.cos(p), Math.sin(p)], right: [Math.cos(h), Math.sin(h), 0],
      up: [Math.sin(h) * Math.sin(p), -Math.cos(h) * Math.sin(p), Math.cos(p)],
    };
  }
  ///The nearest wall, floor or ceiling under a point of the screen.
  function under(m) {
    if (!cam || cam.z === undefined || !m) return null;
    const e = eye(), cell = grid().cell;
    const x = (2 * m.x / window.innerWidth - 1) * e.tan * e.wide, y = (1 - 2 * m.y / window.innerHeight) * e.tan;
    const way = [0, 1, 2].map((i) => e.ahead[i] + e.right[i] * x + e.up[i] * y);
    let best = null, near = Infinity;
    const hit = (i, plane) => {   // how far along the ray the plane is, when it is nearer than what was found
      const far = Math.abs(way[i]) < 1e-6 ? -1 : (plane - e.at[i]) / way[i];
      return far > 0.05 && far < near ? far : 0;
    };
    plan.walls.forEach((w) => {
      const across = w.a === 0, i = across ? 1 : 0, line = (across ? w.r : w.c) * cell, far = hit(i, line);
      if (!far) return;
      const along = (e.at[1 - i] + way[1 - i] * far) / cell - ((across ? w.c : w.r) - 1), z = e.at[2] + way[2] * far;
      if (along < 0 || along > 1 || z < footOf(w.l) || z > topOf(w)) return;
      const o = HOLES[w.s], up_ = z - footOf(w.l);
      near = far;
      best = { what: o && along > o.from && along < o.to && up_ > o.low && up_ < o.high ? w.s : 'wall', l: w.l, a: w.a, c: w.c, r: w.r, high: e.at[i] > line };
    });
    const flat = (list_, what, z) => {
      const planes = {};
      list_.forEach((f) => { planes[f.l] = true; });
      Object.keys(planes).map(Number).forEach((l) => {
        const far = hit(2, z(l));
        if (!far) return;
        const c = Math.floor((e.at[0] + way[0] * far) / cell) + 1, r = Math.floor((e.at[1] + way[1] * far) / cell) + 1;
        if (list_.some((f) => f.l === l && f.c === c && f.r === r)) { near = far; best = { what, l, c, r }; }
      });
    };
    flat(plan.floors, 'floor', footOf);
    flat(plan.ceilings, 'ceiling', (l) => footOf(l) + grid().level - 0.07);
    return best;
  }
  ///The square of the room a thing was clicked from.
  const roomSquare = (p) => (p.a === undefined ? { c: p.c, r: p.r } : { c: p.a === 1 && p.high ? p.c + 1 : p.c, r: p.a === 0 && p.high ? p.r + 1 : p.r });
  ///A wall from corner to corner, on the side it is seen from: it ends where another wall meets it on that side.
  function wholeWall(p) {
    const out = [wallAt(p.l, p.a, p.c, p.r)], side = roomSquare(p);
    [-1, 1].forEach((by) => {
      for (let i = p.a === 0 ? p.c : p.r; ; i += by) {
        const joint = by > 0 ? i : i - 1;
        if (p.a === 0 ? wallAt(p.l, 1, joint, side.r) : wallAt(p.l, 0, side.c, joint)) return;
        const w = p.a === 0 ? wallAt(p.l, 0, i + by, p.r) : wallAt(p.l, 1, p.c, i + by);
        if (!w) return;
        out.push(w);
      }
    });
    return out;
  }
  ///Everything a choice changes: walls with their side, floors, or squares of a ceiling. Empty when the thing is gone.
  function parts(p, how = reach[p.what]) {
    if (p.what === 'floor' || p.what === 'ceiling') {
      const of = p.what === 'floor' ? floorAt : ceilingAt, own = of(p.l, p.c, p.r);
      if (!own) return [];
      return how === 'one' ? [own] : room(p, p.l).map((o) => of(p.l, o.c, o.r)).filter(Boolean);
    }
    const own = wallAt(p.l, p.a, p.c, p.r);
    if (!own || (p.what !== 'wall' && own.s !== p.what)) return [];
    if (how === 'one') return [{ w: own, high: p.high }];
    if (p.what === 'wall') return how === 'room' ? wallsRound(p.l, room(roomSquare(p), p.l)) : wholeWall(p).map((w) => ({ w, high: p.high }));
    if (how === 'home') return plan.walls.filter((w) => w.s === p.what).map((w) => ({ w, high: p.high }));
    return wallsRound(p.l, room(roomSquare(p), p.l)).filter((o) => o.w.s === p.what);
  }
  const lookNow = (p) => { const o = parts(p, 'one')[0]; return o && (o.w ? lookOf(o.w, o.high) : o.m); };

  ///A flat shape in the room, as it is on the screen. What is behind the camera is cut off.
  function project(points) {
    const e = eye(), seen = [];
    const own = points.map((p) => { const v = [p[0] - e.at[0], p[1] - e.at[1], p[2] - e.at[2]]; return [dot3(v, e.right), dot3(v, e.up), dot3(v, e.ahead)]; });
    own.forEach((p, i) => {
      const q_ = own[(i + 1) % own.length], front = p[2] > 0.05;
      if (front) seen.push(p);
      if (front !== q_[2] > 0.05) { const t = (0.05 - p[2]) / (q_[2] - p[2]); seen.push([p[0] + (q_[0] - p[0]) * t, p[1] + (q_[1] - p[1]) * t, 0.05]); }
    });
    return seen.map((p) => `${((0.5 + p[0] / (p[2] * e.tan * e.wide) / 2) * window.innerWidth).toFixed(1)} ${((0.5 - p[1] / (p[2] * e.tan) / 2) * window.innerHeight).toFixed(1)}`);
  }
  ///The shapes of a thing: the pieces to fill, and the lines round them all.
  function shapes(p, how) {
    const cell = grid().cell, fills = [], lines = {};
    const line = (a, b) => { const key = [a, b].map((o) => o.map((n) => n.toFixed(2)).join()).sort().join('|'); if (lines[key]) delete lines[key]; else lines[key] = [a, b]; };
    parts(p, how).forEach((o) => {
      let q_;
      if (o.w) {
        const { w } = o, h = HOLES[p.what], n = (w.a === 0 ? w.c : w.r) - 1, from_ = (n + (h ? h.from : 0)) * cell, to = (n + (h ? h.to : 1)) * cell;
        const low = footOf(w.l) + (h ? h.low : 0), high = h ? footOf(w.l) + h.high : topOf(w), at_ = (w.a === 0 ? w.r : w.c) * cell;
        q_ = [[from_, low], [to, low], [to, high], [from_, high]].map(([s, z]) => (w.a === 0 ? [s, at_, z] : [at_, s, z]));
      } else {
        const z = footOf(o.l) + (p.what === 'ceiling' ? grid().level - 0.07 : 0);
        q_ = [[o.c - 1, o.r - 1], [o.c, o.r - 1], [o.c, o.r], [o.c - 1, o.r]].map(([c, r]) => [c * cell, r * cell, z]);
      }
      fills.push(q_);
      q_.forEach((a, i) => line(a, q_[(i + 1) % 4]));
    });
    return { fills, lines: Object.values(lines) };
  }
  function drawGlow() {
    const path = (points, end) => { const s = project(points); return s.length > 1 ? `M${s.join('L')}${end}` : ''; };
    let out = '';
    if (cam && cam.z !== undefined && !asking && !peeking) {
      const same = hover && picked && ['what', 'l', 'a', 'c', 'r', 'high'].every((k) => hover[k] === picked[k]);
      if (hover && !look && !same) out += `<path class="lit" d="${shapes(hover, hover.what === 'wall' ? 'wall' : undefined).fills.map((f) => path(f, 'Z')).join('')}"/>`;
      if (picked) out += `<path class="round" d="${shapes(picked).lines.map((l) => path(l, '')).join('')}"/>`;
    }
    $('.glow').innerHTML = out;
  }
  function choose(p) {
    picked = p;
    if (p && !HOLES[p.what]) { const id = lookNow(p); group = Math.max(0, set.looks.findIndex((g) => g.items.some((m) => m.id === id))); }
    words(); draw();
  }
  ///A look for the thing that was clicked.
  function wear(id) {
    change(() => parts(picked).forEach((o) => { if (o.w) dye(o.w, o.high, id); else o.m = id; }));
    words();
  }
  ///From the plan to the room and back. Only the floor plan can move walls, and an owner may not.
  ///land: go and stand in the biggest room.
  async function goDesign(on_, land) {
    if (on_ === design || (!on_ && set.only)) return;
    if (on_ && !count()) return refuse('Draw something first');
    still();
    if (on_) first = copy(plan);
    design = on_; above = false; at = null; from = null; look = null; hover = null; picked = null; cam = null;
    if (!on_ && step === START) { step = START + 1; tool = STEPS[step].tools[0]; }
    const to = land && plan.floors.length ? spot() : undefined;
    if (to) level = to.level;
    await post('planInside', { on: on_, at: to });
    if (!open) return;
    fit(); words(); draw();
  }
  function peek(on_) {
    if (on_ === peeking) return;
    peeking = on_;
    post('planPeek', on_ ? { plan: first } : {});
    words(); draw();
  }

  function draw() {
    if (!open || !plan) return;
    if (design) return drawGlow();
    $('.glow').innerHTML = '';
    if (step === START && listing()) {
      $('.paper svg').innerHTML = sheet(drawings[house] || empty(STARTER), level, '', true) + scale();
      return;
    }
    if (step === START) {
      const { home } = answers();
      $('.paper svg').innerHTML = sheet(home ? starter(home) : empty(STARTER), Math.min(level, q.floors), '', true) + scale();
      return;
    }
    let out = sheet(plan, level, step === CEILINGS ? 'ceiling' : tool === 'paint' ? 'wall' : '');
    if (tool === 'wall') for (let c = 0; c <= view.cols; c++) for (let r = 0; r <= view.rows; r++) out += `<circle class="dot" cx="${X(c)}" cy="${Y(r)}" r="2.5"/>`;
    out += preview();
    if (cam && cam.l === level) {
      const a = cam.h * Math.PI / 180, x = cam.c * S, y = (view.rows - cam.r) * S, far = S * 1.1;
      const to = (o) => `${(x - Math.sin(a + o) * far).toFixed(1)} ${(y - Math.cos(a + o) * far).toFixed(1)}`;
      out += `<path class="sees" d="M${x.toFixed(1)} ${y.toFixed(1)}L${to(0.6)}L${to(-0.6)}Z"/><circle class="you" cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="7"/>`;
    }
    $('.paper svg').innerHTML = out;
  }

  const tags = (list_, key, is) => `<div class="tags">${list_.map((v) => `<span class="tag${v[0] === is ? ' on' : ''}" data-${key}="${v[0]}">${v[1]}</span>`).join('')}</div>`;

  ///The questions of the first step.
  function questions(rows, home) {
    const on = step === START && !asking && !design;
    $('.start').style.display = on ? '' : 'none';
    if (!on) return;
    if (listing()) {
      const pages = Math.ceil(list(houses).length / PAGE);
      const row = (h) => `<div class="row${h.id === house ? ' on' : ''}" data-house="${h.id}"><b>House ${h.number}</b><span>${shellOf(h.box).name}, ${storiesOf(h)}</span></div>`;
      $('.start').innerHTML = `<div class="shelf">${houses ? houses.slice(page * PAGE, (page + 1) * PAGE).map(row).join('') : '<p class="quiet">Getting your houses.</p>'}
        ${houses ? `<div class="foot">${pages > 1 ? `<span class="dps-button" data-do="housePage">Page ${page + 1} of ${pages}</span>` : ''}<span class="dps-button" data-do="dropHouse">Delete</span><span class="dps-button lead" data-do="openHouse">Open</span></div>` : ''}</div>
        <div class="shelf"><div class="foot alone"><span class="dps-button" data-do="newHouse">New house</span></div></div>`;
      return;
    }
    const back = set.shells && list(houses).length ? '<span class="dps-button" data-do="myHouses">Your houses</span>' : '';
    $('.start').innerHTML = `<div class="shelf">${rows.map((r) => (r.all.length === 1 ? `<p class="ask-for only">${r.title}<b>${r.all[0][1]}</b></p>` : `<p class="ask-for">${r.title}</p>${tags(r.all.map((v) => [`${r.key}:${v[0]}`, v[1]]), 'answer', `${r.key}:${q[r.key]}`)}`)).join('')}
      ${home ? '' : '<p class="quiet none">There is no ready house like this yet. Start empty and draw your own.</p>'}
      ${home || back ? `<div class="foot">${back}${home ? '<span class="dps-button lead" data-do="house">Draw my house</span>' : ''}</div>` : ''}</div>
      <div class="shelf"><p class="ask-for">Or start empty</p>${tags(Object.keys(set.sets).sort().map((id) => [id, set.sets[id].name]), 'empty')}</div>`;
  }

  ///The groups of looks for a wall, a floor or a ceiling, and the pictures of the open group. now: the one in use.
  function pictures(k, now) {
    const order = set.looks.map((g, i) => ({ g, i })).filter(({ g }) => g.on !== 'ceiling' || (k === 'ceiling' && g.set === plan.set)).sort((a, b) => (b.g.on === k) - (a.g.on === k));
    const open_ = order.some((o) => o.i === group) ? group : order[0].i;
    const picture = (m) => (m.mark ? `<b>${m.mark}</b>` : ready ? `<i style="background-image:url('${PICTURES}${m.id}')"></i>` : '');
    return `<div class="shelf"><div class="groups">${order.map(({ g, i }) => `<span class="group${i === open_ ? ' on' : ''}" data-group="${i}">${g.name}</span>`).join('')}</div>
      <div class="swatches">${set.looks[open_].items.map((m) => `<span class="swatch${m.id === now ? ' on' : ''}" data-look="${m.id}" style="background-color:${m.color}">${picture(m)}</span>`).join('')}</div>
      <p class="name" data-now="${now}">${names[now] || ''}</p></div>`;
  }
  ///What a window or a doorway can be. f: what it is now, { t, e, d }.
  function openings(what, f) {
    const styles = list(set.styles[plan.set] && set.styles[plan.set][what]);
    if (!styles.length) return `<div class="shelf"><p class="quiet">With ${grid().name} there is one kind. The 10 ft walls have more.</p></div>`;
    const row = (title, key, all, is) => `<p class="ask-for">${title}</p>${tags(all.map(([v, name]) => [`${key}:${v}`, name]), 'fit', `${key}:${is}`)}`;
    let out = row('Style', 't', styles.map((name, i) => [i + 1, name]), f.t || 1);
    if (what === 'doorway') {
      out += row('Molding round it', 'e', [[1, 'Yes'], [0, 'No']], f.e ? 1 : 0);
      if (!(f.t > 1)) {
        const door = set.doors.find((d) => d.id === f.d);
        out += `<p class="ask-for">Door</p><div class="swatches"><span class="swatch none-door${door ? '' : ' on'}" data-door="">None</span>${set.doors.map((d) => `<span class="swatch${d === door ? ' on' : ''}" data-door="${d.id}" style="background-color:${d.color}"></span>`).join('')}</div>
          <p class="name" data-now="${door ? door.id : ''}">${door ? door.name : 'No door'}</p>`;
      }
    }
    return `<div class="shelf fits">${out}</div>`;
  }
  ///The card of the thing that was clicked in the room.
  function card() {
    if (!picked) return '';
    const own = wallAt(picked.l, picked.a, picked.c, picked.r), hole = own && HOLES[own.s];
    return `${hole ? tags([[own.s, KINDS_OF[own.s]], ['wall', 'Wall']], 'part', picked.what) : ''}${tags(REACHES[picked.what], 'reach', reach[picked.what])}
      ${HOLES[picked.what] ? openings(picked.what, own) : pictures(picked.what, lookNow(picked))}`;
  }
  ///The choices under the help line. Made again only when something in it changed.
  function panel() {
    let html = '';
    if (asking || peeking) html = '';
    else if (design) html = card();
    else if (painting()) html = `${kind === 'ceiling' ? '' : tags(KINDS, 'kind', kind)}${tags(SCOPES, 'scope', scope)}${pictures(kind, mat[kind])}`;
    else if (fitting[tool]) html = openings(tool, fitting[tool]);
    if (html === shown) return;
    shown = html;
    $('.looks').style.display = html ? '' : 'none';
    $('.looks').innerHTML = html;
  }
  ///A style, a frame or a door was picked: for what was clicked in the room, or for the next one on the plan.
  function pickFit(key, v) {
    const set_ = (f) => ({ t: f.t || 1, e: !!f.e, d: f.d || '', [key]: v });
    if (!design) { fitting[tool] = set_(fitting[tool]); return words(); }
    change(() => parts(picked).forEach(({ w }) => fitOut(w, set_(w))));
    words();
  }

  // ---- designs: plans with a name, kept on the server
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
    const input = $('.designs input'), name = input.value.trim();
    if (!name) return refuse('Give it a name first');
    // the game must have the newest plan before it keeps it
    if (!await ask('planChange', { plan }) || !await ask('planDesignSave', { name })) return;
    input.value = '';
    input.blur();
    fetchDesigns();
  }
  ///A plan as the game sends it: an empty list can arrive as something else.
  const take_ = (p) => ({ set: p.set || set.first, walls: list(p.walls), floors: list(p.floors), stairs: list(p.stairs), ceilings: list(p.ceilings), names: list(p.names) });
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

  ///What may still be missing, for the last step.
  function missing() {
    const bare = plan.floors.filter((f) => canCeil(f.l, f.c, f.r) && !ceilingAt(f.l, f.c, f.r)).length;
    const up = Math.max(1, ...plan.floors.map((f) => f.l));
    return [
      ['Front door', outside(1).some((w) => w.s === 'doorway') ? 'Yes' : 'Missing'],
      ['Ceilings', bare ? `${bare} missing` : 'All'],
      up > 1 && ['Stairs', plan.stairs.length >= up - 1 ? 'Yes' : 'Missing'],
    ].filter(Boolean);
  }

  ///The practice house saves itself. This says how that goes.
  const keptFact = () => !set.saves && kept && ['Saved', { saving: 'Saving', yes: 'Yes', no: 'Not yet' }[kept]];

  function words() {
    if (!set) return;
    if (design && picked && !parts(picked, 'one').length) picked = null;
    root.classList.toggle('design', design);
    root.classList.toggle('asking', !!asking);
    const modes = !set.only && !asking && (design || step !== START || count() > 0);
    $('.modes').style.display = modes ? '' : 'none';
    $('.modes').innerHTML = [['look', 'Change the look', design], ['walls', 'Move walls', !design && step !== START]].map(([id, name, on]) => `<span class="tag${on ? ' on' : ''}" data-mode="${id}">${name}</span>`).join('');
    if (design) return designWords();
    const first = step === START, { rows, home } = first ? answers() : {}, mine = first && listing(), old = mine && chosenHouse();
    questions(rows, home);
    panel();
    shelf();
    root.classList.toggle('bad', !!why);
    root.classList.toggle('first', first);
    $('.steps').innerHTML = STEPS.map((s, i) => `<span class="tag${i === step ? ' on' : ''}" data-step="${i}"><i>${i + 1}</i>${s.name}</span>`).join('');
    const own = STEPS[step].tools;
    $('.tools').style.display = own.length > 1 ? '' : 'none';
    $('.tools').innerHTML = own.map((id) => `<span class="tag${id === tool ? ' on' : ''}" data-tool="${id}">${TOOLS[id].name}</span>`).join('');
    const most = mine ? (old ? old.needs.levels : 1) : first ? q.floors : grid().levels, now = Math.min(level, most);
    $('.levels').style.display = most > 1 ? '' : 'none';
    $('.levels').innerHTML = Array.from({ length: most }, (_, i) => `<span class="tag${i + 1 === now ? ' on' : ''}" data-level="${i + 1}">Floor ${i + 1}</span>`).join('');
    const box_ = first ? shellSquares(home) : grid(), id = first ? STARTER : plan.set;
    const seen = old && drawings[house];
    const facts = mine ? [
      seen && ['Floor space', landOf(seen.floors.length, seen.set)],
      seen && ['Pieces', count(seen)],
      old && ['Last change', new Date(old.at * 1000).toLocaleString('en-US', { month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })],
    ].filter(Boolean) : [
      ['Room inside', `${feet(box_.cols, id)} x ${feet(box_.rows, id)} ft`],
      first && ['Floor space', landOf(box_.cols * box_.rows * q.floors, id)],
      !first && ['Pieces', `${count()} of ${set.most}`],
      !first && plan.floors.length > 0 && ['Floor space', landOf(plan.floors.length, id)],
      !first && grid().view && plan.walls.some((w) => w.s === 'wallhole') && ['In the windows', TIMES[time][1]],
      ...(step === FINISH && count() ? missing() : []),
      set.saves && changed && ['Not saved', 'Yes'],
      !first && keptFact(),
    ].filter(Boolean);
    $('.dps-info').innerHTML = `<p class="eyebrow">${old ? `House ${old.number}` : first ? 'Your house' : `Floor ${level} of ${grid().levels}`}</p>
      ${facts.map((f) => `<div class="fact"><span>${f[0]}</span><b>${f[1]}</b></div>`).join('')}
      ${step === FINISH && !set.saves ? '<p class="quiet">This house saves itself. Give it a name here to use it in a real home.</p>' : ''}
      ${ready ? '' : '<p class="quiet">Getting the walls and floors. The first time takes a moment.</p>'}`;
    const flat = step === UPSTAIRS && grid().levels === 1;
    $('.dps-note .head').textContent = why || (busyWith || (mine ? 'Open one to go on with it, or start a new one' : flat ? 'This house has one floor. Go on to the next step' : TOOLS[tool].does));
    $('.dps-note').classList.toggle('bad', !!why);
    const next = STEPS[step + 1];
    $('.onward').style.display = asking || first ? 'none' : '';
    $('.onward').innerHTML = `${step === UPSTAIRS && level < grid().levels ? '<span class="dps-button" data-do="up">Copy outside walls up</span>' : ''}
      ${next ? `<span class="dps-button lead" data-do="next">Next: ${next.name}</span>` : set.saves ? '<span class="dps-button lead" data-do="save">Save this home</span>' : ''}`;
    if (asking) { $('.ask .says').textContent = asking.text; $('.ask [data-a="yes"]').textContent = asking.yes; }
    const keys = asking ? [['Enter', asking.yes], ['Esc', 'Back']] : first ? [['1 - 7', 'Steps'], mine ? old && ['Enter', 'Open'] : home && ['Enter', 'Draw my house'], count() > 0 && ['F', 'Change the look'], ['Esc', 'Leave']] : [
      ['1 - 7', 'Steps'], own.length > 1 && ['Q E', 'Tools'], tool === 'stairs' && ['R', 'Turn'], painting() && ['Right click', 'Copy a look'], ['Backspace', 'Undo'],
      grid().view && ['T', 'Window time'], count() > 0 && ['F', 'Change the look'], ['V', above ? 'From inside' : 'From above'], ['W A S D', 'Move'],
      !above && ['Drag', 'Turn'], ['Wheel', above ? 'Closer, further' : 'Up, down'], ['Tab', 'Walk round'],
      next ? ['Enter', 'Next step'] : set.saves && ['Enter', 'Save'], ['Esc', 'Leave'],
    ];
    hints(keys);
  }
  function hints(keys) {
    $('.dps-hints').innerHTML = keys.filter(Boolean).map((h) => `<div class="dps-hint">${(/^. ./.test(h[0]) && h[0] !== '1 - 7' ? h[0].split(' ') : [h[0]]).map((k) => `<kbd>${k}</kbd>`).join('')}<span>${h[1]}</span></div>`).join('');
  }
  ///The words of Design: what was clicked, its card, and the keys.
  function designWords() {
    questions();
    shelf();
    panel();
    root.classList.toggle('bad', !!why);
    root.classList.remove('first');
    const most = Math.max(1, ...plan.floors.map((f) => f.l)), now = picked ? picked.l : level;
    $('.levels').style.display = most > 1 ? '' : 'none';
    $('.levels').innerHTML = Array.from({ length: most }, (_, i) => `<span class="tag${i + 1 === now ? ' on' : ''}" data-level="${i + 1}">Floor ${i + 1}</span>`).join('');
    const n = picked ? parts(picked) : [];
    const facts = [
      picked && picked.what === 'wall' && reach.wall !== 'room' && ['Width', `${feet(n.length)} ft`],
      picked && (picked.what === 'floor' || picked.what === 'ceiling') && ['Size', landOf(n.length, plan.set)],
      picked && HOLES[picked.what] && n.length > 1 && ['Changes', `${n.length} at once`],
      set.saves && (!picked || changed) && ['Changes saved', changed ? 'Not yet' : 'Yes'],
      keptFact(),
    ].filter(Boolean);
    $('.dps-info').innerHTML = `<p class="eyebrow">${peeking ? 'How it was' : picked ? KINDS_OF[picked.what] : 'Your home'}</p>
      ${facts.map((f) => `<div class="fact"><span>${f[0]}</span><b>${f[1]}</b></div>`).join('')}
      ${ready ? '' : '<p class="quiet">Getting the walls and floors. The first time takes a moment.</p>'}`;
    $('.dps-note .head').textContent = why || busyWith || (picked ? 'Pick one. It changes at once' : 'Click anything to change it: a wall, the floor, the ceiling, a window or a door');
    $('.dps-note').classList.toggle('bad', !!why);
    $('.onward').style.display = asking ? 'none' : '';
    $('.onward').innerHTML = set.saves && changed ? '<span class="dps-button lead" data-do="save">Save</span>' : '';
    if (asking) { $('.ask .says').textContent = asking.text; $('.ask [data-a="yes"]').textContent = asking.yes; }
    hints(asking ? [['Enter', asking.yes], ['Esc', 'Back']] : [
      ['Click', 'Change it'], ['Drag', 'Look round'], ['W A S D', 'Move'], changed && ['Hold C', 'How it was'], past.length > 0 && ['Backspace', 'Undo'],
      picked && picked.what === 'wallhole' && grid().view && ['T', `Window time: ${TIMES[time][1]}`], ['Tab', 'Walk round'], !set.only && ['F', 'Move walls'],
      set.saves && changed && ['Enter', 'Save'], ['Esc', picked ? 'Close the card' : 'Leave'],
    ]);
  }

  function fit() {
    if (!set) return;
    const u = window.innerHeight / 1080, first = step === START;
    const old = first && listing() && chosenHouse();
    view = old ? { cols: old.needs.cols, rows: old.needs.rows } : first ? shellSquares(answers().home) : grid();
    // the first step draws every size at one scale, so a small home looks small
    const cols = first ? 9 : view.cols, rows = first ? 8 : view.rows;
    S = Math.floor(Math.min(72 * u, 660 * u / cols, 570 * u / rows, window.innerWidth * 0.42 / cols));
    const svg = $('.paper svg');
    svg.setAttribute('width', Math.max(view.cols, first ? 6 : 1) * S);
    svg.setAttribute('height', (view.rows + (first ? 1.1 : 0)) * S);
  }

  function pick(id) {
    tool = id; from = null; why = '';
    if (id === 'ceiling') kind = 'ceiling'; else if (kind === 'ceiling') kind = 'wall';
    if (painting()) take(mat[kind]);
    words(); draw();
    if (id === 'designs') fetchDesigns();
  }
  function goStep(i) {
    if (i === step || !STEPS[i]) return;
    step = i;
    if (step !== START && level > grid().levels) level = grid().levels;
    if (step === START && set.shells) { asks = false; houses = null; fetchHouses(); }
    fit();
    pick(STEPS[i].tools[0]);
  }
  function nextTool(by) {
    const own = STEPS[step].tools;
    if (own.length > 1) pick(own[(own.indexOf(tool) + by + own.length) % own.length]);
  }
  function goLevel(n) { level = n; from = null; if (design) picked = null; if (design || step !== START) post('planLevel', { level: n }); words(); draw(); }
  function go() { post('planGo', { x: (held.d ? 1 : 0) - (held.a ? 1 : 0), y: (held.w ? 1 : 0) - (held.s ? 1 : 0) }); }
  function still() { Object.keys(held).forEach((k) => delete held[k]); go(); }

  ///The outside walls go up one floor, with a floor and a ceiling between them. Doorways become wall.
  function up() {
    const walls = outside(level), cells = area({ c: 1, r: 1 }, { c: grid().cols, r: grid().rows }).filter((s) => inHouse(level, s.c, s.r));
    if (!cells.length || !walls.length) return refuse('There is nothing on this floor to copy');
    change(() => {
      walls.forEach((w) => {
        if (wallAt(level + 1, w.a, w.c, w.r)) return;
        setWall(level + 1, w.a, w.c, w.r, w.s === 'doorway' ? 'wall' : w.s, lookOf(w, beside(w, true)));
        if (w.s === 'wallhole') fitOut(wallAt(level + 1, w.a, w.c, w.r), w);
      });
      fill(level + 1, cells);
    });
    goLevel(level + 1);
  }

  function leave() {
    if (from) { from = null; return draw(); }
    if (set.saves ? !changed : kept !== 'no') return post('planLeave');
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
    if (!set.saves || busyWith) return;
    busyWith = 'Saving';
    still();
    words();
    // the game must have the newest plan before it saves
    const last = await post('planChange', { plan });
    const r = last && last.why ? last : await post('planSave');
    busyWith = '';
    if (open && r && r.why) refuse(r.why);
  }
  function onward() {
    if (step === START && listing()) return openHouse();
    if (step === START) { const { home } = answers(); if (home) begin(home, STARTER); return; }
    if (STEPS[step + 1]) goStep(step + 1); else save();
  }

  // ---- the mouse on the plan
  function where(e) {
    const b = $('.paper svg').getBoundingClientRect();
    return { c: (e.clientX - b.left) / S, r: view.rows - (e.clientY - b.top) / S };
  }
  const erase = () => {
    const e = toErase(at);
    if (!e) return;
    change(() => {
      if (e.wall) return remove(plan.walls, e.wall);
      if (e.stairs) return remove(plan.stairs, e.stairs);
      remove(plan.floors, e.floor);
      remove(plan.ceilings, e.ceiling);
    });
  };
  function wallTo(c) {
    const pieces = run(from, c);
    from = null;
    if (pieces.length) change(() => pieces.forEach((w) => setWall(level, w.a, w.c, w.r, 'wall'))); else draw();
  }
  ///A whole room at once. A wall that is there already stays as it is, so two rooms share it.
  function makeRoom(cells) {
    const b = box(cells), put = (a, c, r) => { if (!wallAt(level, a, c, r)) setWall(level, a, c, r, 'wall'); };
    for (let c = b.c0 + 1; c <= b.c1; c++) { put(0, c, b.r0); put(0, c, b.r1); }
    for (let r = b.r0 + 1; r <= b.r1; r++) { put(1, b.c0, r); put(1, b.c1, r); }
    fill(level, cells);
  }

  function press(e) {
    if (step === START) return;
    at = where(e);
    if (e.button === 2) {
      from = null;
      const s = square(at), p = painting() && (kind === 'ceiling' ? ceilingAt(level, s.c, s.r) : toPaint(at, 'one')[0]);
      if (p) { take(p.m); words(); }
      return draw();
    }
    if (e.button !== 0) return;
    const s = square(at);
    if (tool === 'wall') {
      const c = corner(at);
      if (from) wallTo(c); else { from = Object.assign(c, { fresh: true }); draw(); }
    } else if (OPENINGS[tool]) {
      const w = nearEdge(at);
      if (tool === 'plain' && !wallAt(level, w.a, w.c, w.r)) return refuse('There is no wall here');
      change(() => {
        setWall(level, w.a, w.c, w.r, OPENINGS[tool]);
        if (fitting[tool] && plan.set === STARTER) fitOut(wallAt(level, w.a, w.c, w.r), fitting[tool]);
      });
    } else if (tool === 'floor' || tool === 'room') {
      if (inside(s.c, s.r)) { from = Object.assign(s, { moved: false }); draw(); }
    } else if (tool === 'stairs') {
      const h = stairsHere(s);
      if (h.why) return refuse(h.why);
      change(() => {
        plan.stairs.push(h.st);
        squaresOf(h.st).forEach((o) => {
          remove(plan.floors, floorAt(level + 1, o[0], o[1]));
          remove(plan.ceilings, ceilingAt(level, o[0], o[1]));
        });
        // low walls round the opening upstairs, but not where the stairs arrive
        const w = WAY[h.st.d], sq = squaresOf(h.st);
        const guard = (a, c, r) => { if (!wallAt(level + 1, a, c, r)) setWall(level + 1, a, c, r, 'halfwall'); };
        sq.forEach((o) => {
          if (w[0]) { guard(0, o[0], o[1] - 1); guard(0, o[0], o[1]); } else { guard(1, o[0] - 1, o[1]); guard(1, o[0], o[1]); }
        });
        const o = sq[0];
        if (w[0]) guard(1, w[0] > 0 ? o[0] - 1 : o[0], o[1]); else guard(0, o[0], w[1] > 0 ? o[1] - 1 : o[1]);
      });
    } else if (painting()) {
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
    } else if (tool === 'floor' || tool === 'room') {
      const cells = from.moved || tool === 'room' ? area(from, square(at)) : room(from);
      from = null;
      if (!cells.length) return draw();
      change(() => { if (tool === 'room') makeRoom(cells); else fill(level, cells); });
    } else from = null;
  }

  root.addEventListener('contextmenu', (e) => e.preventDefault());
  root.addEventListener('mousedown', (e) => {
    if (asking || !set || busyWith) return;
    const t = e.target.closest('.tag, .group, .swatch'), d = t && t.dataset;
    if (t) {
      if (d.mode) { if (d.mode === 'walls' && !design && step === START) return goStep(START + 1); return goDesign(d.mode === 'look'); }
      if (d.step) return goStep(Number(d.step));
      if (d.tool) return pick(d.tool);
      if (d.empty) return begin(null, d.empty);
      if (d.level) return goLevel(Number(d.level));
      if (d.kind) return setKind(d.kind);
      if (d.answer) {
        const [key, v] = d.answer.split(':');
        q[key] = key === 'size' || key === 'kitchen' ? v : Number(v);
        answers();
        fit();
      }
      if (d.fit) { const [key, v] = d.fit.split(':'); return pickFit(key, key === 'e' ? v === '1' : Number(v)); }
      if (d.door !== undefined) return pickFit('d', d.door);
      if (d.part) return choose({ ...picked, what: d.part });
      if (d.reach) reach[picked.what] = d.reach;
      if (d.scope) scope = d.scope;
      if (d.group) group = Number(d.group);
      if (d.look && design) return wear(d.look);
      if (d.look) mat[kind] = d.look;
      words();
      return draw();
    }
    const row = e.target.closest('.row'), b = e.target.closest('[data-do]');
    if (row && row.dataset.house) return lookAt(Number(row.dataset.house));
    if (row) { chosen = Number(row.dataset.design); return shelf(); }
    if (b) {
      e.preventDefault();
      if (b.dataset.do === 'page') { page = (page + 1) % Math.ceil(designs.length / PAGE); chosen = null; return shelf(); }
      if (b.dataset.do === 'housePage') return lookAt(houses[((page + 1) % Math.ceil(houses.length / PAGE)) * PAGE].id);
      return { keep, use, delete: drop, house: onward, next: onward, save, up, openHouse, dropHouse, newHouse: () => turnTo(true), myHouses: () => turnTo(false) }[b.dataset.do]();
    }
    if (e.target.closest('.start, .looks, .designs, .onward')) return;
    if (e.target.closest('.paper')) return press(e);
    if (design && e.target.closest('.dps-info, .dps-note')) return;
    look = [e.clientX, e.clientY];
    moved = design && e.button === 0 ? 0 : Infinity;
  });
  window.addEventListener('mousemove', (e) => {
    if (!open || !set) return;
    mouse = { x: e.clientX, y: e.clientY };
    if (look) {
      const x = e.clientX - look[0], y = e.clientY - look[1];
      moved += Math.abs(x) + Math.abs(y);
      if (design && moved <= STILL) return;   // a hand is never quite still while it clicks
      post('planTurn', { x, y });
      look = [e.clientX, e.clientY];
      return;
    }
    if (design) {
      hover = e.target === root || e.target.closest('.glow') ? under(mouse) : null;
      return draw();
    }
    const over = e.target.closest && e.target.closest('.paper');
    if (!over && !from) { if (at) { at = null; draw(); } return; }
    at = where(e);
    if (from && tool === 'floor') { const s = square(at); if (s.c !== from.c || s.r !== from.r) from.moved = true; }
    if (from && from.erasing) erase(); else if (from && from.painting) paint(true); else draw();
  });
  root.addEventListener('mouseover', (e) => {
    const s = e.target.closest('.swatch'), name = $('.looks .name');
    if (!name) return;
    const door = s ? s.dataset.door : $('.looks [data-door]') && name.dataset.now;
    if (door !== undefined && door !== null) name.textContent = (set.doors.find((d) => d.id === door) || { name: 'No door' }).name;
    else name.textContent = names[s ? s.dataset.look : name.dataset.now] || '';
  });
  window.addEventListener('mouseup', () => {
    const clicked = design && look && moved <= STILL && !asking;
    look = null;
    if (open && clicked) choose(under(mouse)); else if (open && at) release();
  });
  root.addEventListener('wheel', (e) => { if (!asking) post('planRise', { by: e.deltaY }); });
  root.addEventListener('click', (e) => {
    const b = asking && e.target.closest('[data-a]');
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
    if (busyWith) return;
    if (asking) {
      if (k === 'enter') answer(true); else if (k === 'escape') answer(false);
      return;
    }
    if (LOOK[k]) { if (!held[LOOK[k]]) { held[LOOK[k]] = true; go(); } return; }
    if (peeking) return;
    if (k === 'backspace') return undo();
    if (e.repeat) return;
    if (design) {
      if (k === 'c' && changed) peek(true);
      else if (k === 'enter' && set.saves && changed) save();
      else if (k === 'escape') { if (picked) choose(null); else leave(); }
      else if (k === 'f') goDesign(false);
      else if (k === 't' && grid().view) nextTime();
      else if (k === 'tab') { still(); post('planWalk'); }
      return;
    }
    const n = Number(k);
    if (n >= 1 && n <= STEPS.length) goStep(n - 1);
    else if (k === 'q') nextTool(-1);
    else if (k === 'e') nextTool(1);
    else if (k === 'enter') onward();
    else if (k === 'escape') leave();
    else if (step === START) { if (k === 'f' && count()) goDesign(true); }
    else if (k === 'r' && tool === 'stairs') { turn = (turn + 1) % 4; draw(); }
    else if (k === 't' && grid().view) nextTime();
    else if (k === 'f') goDesign(true);
    else if (k === 'v') { above = !above; look = null; post('planAbove', { on: above, level }); words(); }
    else if (k === 'tab') { still(); post('planWalk'); }
  });
  window.addEventListener('keyup', (e) => {
    if (open && e.key.toLowerCase() === 'c') peek(false);
    const k = LOOK[e.key.toLowerCase()];
    if (open && k && held[k]) { delete held[k]; go(); }
  });
  window.addEventListener('blur', () => { if (open) { look = null; still(); peek(false); } });

  // ---- the game
  window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'dpsPlan') {
      // the same drawing comes back after a walk: keep the undo steps, the step and the floor
      const again = set && past.length && d.changed;
      set = d;
      plan = take_(d.plan);
      colors = {}; names = {};
      set.looks.forEach((g) => g.items.forEach((m) => { colors[m.id] = m.color; names[m.id] = m.name; }));
      if (!again) {
        past = []; level = 1; time = 0; turn = 0;
        first = copy(plan);
        reach = { wall: 'wall', floor: 'room', ceiling: 'room', wallhole: 'one', doorway: 'one' };
        fitting = { wallhole: { t: 1 }, doorway: { t: 1, e: true, d: 'white' } };
        post('planTime', {});
        mat = { wall: d.wall, floor: d.floor, ceiling: d.ceiling };
        kind = 'wall'; group = 0;
        q = { size: d.shell && d.shell.id, floors: d.shell ? d.shell.floors : 1, beds: 3, kitchen: 'open' };
        step = count() ? START + 1 : START;
        tool = STEPS[step].tools[0];
        houses = null; house = null; asks = false; page = 0;
      }
      kept = d.house || '';
      design = !!d.inside; hover = null; picked = null; peeking = false; mouse = null;
      above = false; ready = false; shown = null; busy = false; busyWith = ''; chosen = null;
      open = true; asking = false; changed = !!d.changed; why = ''; at = null; from = null; look = null; cam = null;
      Object.keys(held).forEach((k) => delete held[k]);
      $('.eyebrow').textContent = d.eyebrow || '';
      root.classList.add('open');
      fit(); words(); draw();
      if (tool === 'designs') fetchDesigns();
      if (step === START && set.shells && !design) fetchHouses();
    } else if (d.action === 'dpsPlanSaved') {
      kept = d.state;
      if (open && d.why) refuse(`Not saved: ${d.why}`); else if (open) words();
    } else if (d.action === 'dpsPlanClose') {
      open = false; asking = false;
      $('.designs input').blur();
      peeking = false;
      root.classList.remove('open', 'bad', 'asking', 'design');
    } else if (d.action === 'dpsPlanReady') {
      ready = true;
      if (open) words();
    } else if (d.action === 'dpsPlanCam') {
      cam = d;
      if (design) { if (d.l !== level && !picked) { level = d.l; words(); } if (hover) hover = under(mouse); draw(); } else if (step !== START) draw();
    }
  });
})();
