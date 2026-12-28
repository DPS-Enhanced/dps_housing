// Drawing property lines from above, built from the DPS Look part MapDraw. The game holds a camera
// straight over the ground and sends where it is. This screen puts the lines on top, and sends back
// what was clicked, measured from the middle of the screen. The game finds the ground there.
(() => {
  const root = document.createElement('div');
  root.id = 'dps-lots';
  root.className = 'dps-over';
  root.innerHTML = `
    <svg></svg>
    <header class="dps-title"><span class="mark"></span><div><p class="eyebrow"></p><h2>Property lines</h2></div></header>
    <div class="side">
      <aside class="dps-info"></aside>
      <div class="dps-note"><span class="dot"></span><p class="head"></p></div>
    </div>
    <footer class="dps-hints"></footer>
    <div class="ask">
      <section class="dps-box"><p class="says">Leave without saving these lines?</p>
        <div class="dps-buttons"><span class="dps-button lead" data-a="yes">Leave</span><span class="dps-button" data-a="no">Back</span></div></section>
    </div>`;
  document.addEventListener('DOMContentLoaded', () => document.body.appendChild(root));

  const $ = (s) => root.querySelector(s);
  const post = (name, data) => fetch(`https://${GetParentResourceName()}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}),
  }).catch(() => null);
  const esc = (t) => String(t ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const list = (v) => (Array.isArray(v) ? v : []);
  const count = (n) => Math.round(n).toLocaleString('en-US');

  let open = false, asking = false;
  let set = {};                       // what the game sent when it opened: theirs, tan, max, most
  let cam = null;                     // where the camera is
  let shape = { parts: [[]] };        // the lines so far
  let says = {};                      // what the server thinks of them
  let mouse = null;                   // the pointer, in pixels
  let drag = null;                    // the corner being moved: { part, i }
  const held = {};                    // the look around keys that are down

  // ---- from the ground to the screen, and from the screen to the camera's own measure
  const half = () => window.innerHeight / 2;
  function pixel(p) {
    const s = half() / set.tan / Math.max(1, cam.z - p.z);
    return [window.innerWidth / 2 + (p.x - cam.x) * s, half() - (p.y - cam.y) * s];
  }
  const aim = (x, y) => ({ dx: (x - window.innerWidth / 2) / half() * set.tan, dy: (half() - y) / half() * set.tan });

  function cornerAt(x, y) {
    const reach = window.innerHeight / 1080 * 16;
    let best = null, near = reach;
    list(shape.parts).forEach((points, part) => list(points).forEach((p, i) => {
      const [px, py] = pixel(p), d = Math.hypot(px - x, py - y);
      if (d <= near) { near = d; best = { part, i }; }
    }));
    return best;
  }

  const line = (pts, shut) => pts.length ? `M${pts.map((p) => `${p[0].toFixed(1)} ${p[1].toFixed(1)}`).join('L')}${shut ? 'Z' : ''}` : '';

  function draw() {
    if (!open || !cam) return;
    let out = '';
    list(set.theirs).forEach((lot) => list(lot.parts).forEach((points, n) => {
      const pts = points.map(pixel);
      out += `<path class="line-theirs" d="${line(pts, true)}"/>`;
      if (n) return;
      const mid = pts.reduce((a, p) => [a[0] + p[0] / pts.length, a[1] + p[1] / pts.length], [0, 0]);
      out += `<text class="theirs-name" x="${mid[0].toFixed(1)}" y="${mid[1].toFixed(1)}">${esc(lot.name)}</text>`;
    }));
    const parts = list(shape.parts);
    parts.forEach((points, part) => {
      const pts = list(points).map(pixel);
      if (drag && drag.moved && drag.part === part && mouse) pts[drag.i] = mouse;
      if (pts.length) out += `<path class="line-mine" d="${line(pts, pts.length > 2)}"/>`;
      if (part === parts.length - 1 && pts.length && mouse && !drag && !asking) {
        out += `<path class="line-next" d="${line([pts[pts.length - 1], mouse], false)}"/>`;
      }
      pts.forEach((p) => { out += `<circle class="corner" cx="${p[0].toFixed(1)}" cy="${p[1].toFixed(1)}" r="${(window.innerHeight / 1080 * 8).toFixed(1)}"/>`; });
    });
    $('svg').innerHTML = out;
  }

  function words() {
    const second = shape.pieces > 1, need = 3 - (shape.corners || 0);
    const bad = !shape.short && !!says.why;
    root.classList.toggle('bad', bad);
    root.classList.toggle('asking', asking);
    const facts = [
      ['Corners', `${shape.corners || 0} of ${set.most}`],
      ['Land', shape.land > 0 && `${count(Math.round(shape.land * 10.764))} sq ft`],
      ['Across', shape.across > 0 && `${count(Math.round(shape.across * 3.281))} of ${count(Math.round(set.max * 3.281))} ft`],
      ['Homes on it', !shape.short && !bad && says.homes > 0 && count(says.homes)],
    ];
    $('.dps-info').innerHTML = `<p class="eyebrow">${second ? 'Second piece' : 'This property'}</p>
      ${facts.filter((f) => f[1]).map((f) => `<div class="fact"><span>${f[0]}</span><b>${f[1]}</b></div>`).join('')}
      ${says.homes > 1 && !shape.short && !bad ? '<p class="quiet">Several homes share the yard. Nobody can put furniture in it.</p>' : ''}`;
    const note = shape.short
      ? (second && !shape.corners ? 'Draw the second piece, for a garage' : `${need} more ${need === 1 ? 'corner' : 'corners'}`)
      : says.why ? says.why : says.homes === undefined ? 'Checking' : 'Ready to save';
    $('.dps-note .head').textContent = says.soft ? says.why : note;
    $('.dps-note').classList.toggle('bad', bad || !!says.soft);
    const keys = asking ? [['Enter', 'Leave'], ['Esc', 'Back']] : [
      ['Click', 'Corner'], ['Drag', 'Move corner'], ['W A S D', 'Look around'], ['Wheel', 'Closer, further'], ['Backspace', 'Undo'],
      !second && !shape.short && ['G', 'Add garage land'],
      !shape.short && !says.why && says.homes !== undefined && ['Enter', 'Save'], ['Esc', 'Leave'],
    ].filter(Boolean);
    $('.dps-hints').innerHTML = keys.map((h) => `<div class="dps-hint">${h[0].split(' ').map((k) => `<kbd>${k}</kbd>`).join('')}<span>${h[1]}</span></div>`).join('');
  }

  function go() {
    post('lotGo', { x: (held.d ? 1 : 0) - (held.a ? 1 : 0), y: (held.w ? 1 : 0) - (held.s ? 1 : 0) });
  }
  function still() {
    Object.keys(held).forEach((k) => delete held[k]);
    go();
  }
  function leave() {
    if (!list(shape.parts).some((p) => list(p).length)) return post('lotLeave');
    still();
    asking = true;
    words();
    draw();
  }
  function answer(yes) {
    asking = false;
    if (yes) return post('lotLeave');
    words();
    draw();
  }

  window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'dpsLot') {
      set = d;
      open = true; asking = false; cam = null; mouse = null; drag = null; says = {};
      shape = { parts: [[]], short: true };
      Object.keys(held).forEach((k) => delete held[k]);
      $('.eyebrow').textContent = d.eyebrow || '';
      root.classList.add('open');
      words();
    } else if (d.action === 'dpsLotClose') {
      open = false;
      root.classList.remove('open', 'bad', 'asking');
      $('svg').innerHTML = '';
    } else if (d.action === 'dpsLotCam') {
      cam = d;
      draw();
    } else if (d.action === 'dpsLotShape') {
      shape = d; says = {};
      words();
      draw();
    } else if (d.action === 'dpsLotSays') {
      // a soft word is about the last click, not about the lines
      says = d.soft ? Object.assign({}, says, { soft: true, why: d.why }) : d;
      words();
      if (d.soft) {
        const was = shape;
        setTimeout(() => { if (open && shape === was && says.soft) { says = {}; post('lotAgain'); words(); } }, 2000);
      }
    }
  });

  root.addEventListener('mousedown', (e) => {
    if (asking || !cam || e.button !== 0) return;
    mouse = [e.clientX, e.clientY];
    const c = cornerAt(e.clientX, e.clientY);
    drag = c ? Object.assign(c, { x: e.clientX, y: e.clientY }) : null;
    if (!c) post('lotCorner', aim(e.clientX, e.clientY));
  });
  window.addEventListener('mousemove', (e) => {
    if (!open) return;
    mouse = [e.clientX, e.clientY];
    if (drag && Math.hypot(e.clientX - drag.x, e.clientY - drag.y) > 4) drag.moved = true;
  });
  window.addEventListener('mouseup', (e) => {
    if (!open || !drag) return;
    if (drag.moved) post('lotCorner', Object.assign(aim(e.clientX, e.clientY), { part: drag.part + 1, i: drag.i + 1 }));
    drag = null;
  });
  root.addEventListener('wheel', (e) => { if (!asking) post('lotZoom', { by: e.deltaY }); });
  root.addEventListener('click', (e) => {
    const b = asking && e.target.closest('.dps-button');
    if (b) answer(b.dataset.a === 'yes');
  });

  const LOOK = { w: 'w', a: 'a', s: 's', d: 'd', arrowup: 'w', arrowleft: 'a', arrowdown: 's', arrowright: 'd' };
  window.addEventListener('keydown', (e) => {
    if (!open) return;
    const k = e.key.toLowerCase();
    e.preventDefault();
    if (asking) {
      if (k === 'enter') answer(true);
      else if (k === 'escape') answer(false);
      return;
    }
    if (LOOK[k]) { if (!held[LOOK[k]]) { held[LOOK[k]] = true; go(); } return; }
    if (k === 'backspace') post('lotUndo');
    else if (e.repeat) return;
    else if (k === 'g') post('lotPiece');
    else if (k === 'enter') post('lotDone');
    else if (k === 'escape') leave();
  });
  window.addEventListener('keyup', (e) => {
    const k = LOOK[e.key.toLowerCase()];
    if (open && k && held[k]) { delete held[k]; go(); }
  });
  window.addEventListener('blur', () => { if (open) still(); });
})();
