// The real estate screen (/realestate), built from the DPS Look parts: Panel, Title, Form, CardDetail,
// Confirm, KeyHint. One panel, one list at a time: the parts, the homes, one home, the shells,
// the form for a new home. Up and down move, Enter chooses, Esc goes back one step.
(() => {
  const SHOW = 8;
  const root = document.createElement('div');
  root.id = 'dps-housing';
  root.innerHTML = `
    <div class="dps-panel">
      <div class="dps-title"><div class="mark"></div><div><div class="eyebrow"></div><h2></h2></div></div>
      <ol class="dps-steps"></ol>
      <label class="dps-field dps-search"><span class="name">Search<b></b></span><input /></label>
      <div class="dps-form"></div>
      <ul class="dps-cards"></ul>
      <div class="dps-hints"></div>
    </div>
    <div class="dps-look"></div>
    <section class="dps-box dps-info"></section>
    <section class="dps-photos"></section>
    <section class="dps-box dps-confirm"></section>`;
  document.addEventListener('DOMContentLoaded', () => document.body.appendChild(root));

  const $ = (s) => root.querySelector(s);
  const post = (name, data) => fetch(`https://${GetParentResourceName()}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}),
  }).then((r) => r.json()).catch(() => null);
  const esc = (t) => String(t ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const money = (n) => `$${Math.floor(Number(n) || 0).toLocaleString('en-US')}`;
  const num = (n) => `<b>${esc(n)}</b>`;
  const bare = (label) => String(label || '').replace(/^[^:]+:\s*/, '');

  let me = { can: {} }, homes = [], here = {}, shells = [], types = [];
  let marked = {}, apartments = [];   // the map markers that are on, the apartment buildings
  let lines = {};                     // the homes whose property lines show in the world
  let park = [];                      // the garage shells of the garage park
  let stack = [];        // the steps taken: each { name, focus, q, ... }
  let asking = null;     // the open question: { yes }
  let made = null;       // the place being made: { what, kind, model, photos, values, set }. Kept while the screen is away
  const top = () => stack[stack.length - 1];
  const homeOf = (id) => homes.find((h) => h.id === id) || {};

  // ---- shells: what the list and the info card say about one
  // The floor space people can walk on is measured. A shell not measured yet has only its outer box.
  const feet = (s) => s.sqft || (s.dims ? Math.round(s.dims.w * s.dims.d * 10.764) : null);
  const size = (s) => { const a = feet(s); return !a ? null : a < 1500 ? 'Small' : a < 4000 ? 'Medium' : 'Large'; };
  const floors = (s) => s.sqft ? s.floors : !s.dims ? null : Math.max(1, Math.floor(s.dims.h / 3.5 + 0.3));
  const some = (n, one, many) => (n === undefined || n === null ? null : `${n} ${n === 1 ? one : many}`);
  const beds = (s) => (s.bedrooms === 0 ? 'Studio' : some(s.bedrooms, 'bed', 'beds'));
  const shellLine = (s) => {
    const a = feet(s);
    return [s.type, beds(s), some(s.bathrooms, 'bath', 'baths'), a && `${a.toLocaleString('en-US')} sq ft`,
      floors(s) > 1 && `${floors(s)} floors`,
      s.furnished === true ? 'Furnished' : s.furnished === false ? 'Empty' : null].filter(Boolean).join(' · ');
  };
  const tier = (s) => {
    const a = feet(s);
    if (!a || (s.use && s.use !== 'Home')) return null;
    return a < 1000 ? 'Starter' : a < 2500 ? 'Mid' : a < 5000 ? 'High' : 'Luxury';
  };
  const known = (n) => (n === undefined || n === null ? null : num(n));
  // what an ad lists first: beds, baths, floor space, floors, furniture
  const adFacts = (s) => [
    ['Bedrooms', s.bedrooms === 0 ? 'Studio' : known(s.bedrooms)],
    ['Bathrooms', known(s.bathrooms)],
    ['Rooms', known(s.rooms)],
    ['Floor space', feet(s) && `${num(feet(s).toLocaleString('en-US'))} sq ft`],
    ['Floors', floors(s) && num(floors(s))],
    ['Furniture', s.furnished === true ? 'Furnished' : s.furnished === false ? 'Empty' : null],
  ];
  const nameOf = (s) => s.title || bare(s.label);
  const shellInfo = (s) => {
    return {
      eyebrow: [s.use, s.type].filter(Boolean).join(' · '),
      title: nameOf(s),
      facts: [
        ...adFacts(s),
        ['Style', s.style && esc(s.style)],
        ['Tier', tier(s) && esc(tier(s))],
        ['Front door', s.ready ? 'Set' : 'Not set'],
        ['Model', esc(s.model)],
      ],
      says: s.description,
    };
  };

  // ---- homes: what the list and the info card say about one
  const homeTag = (h) => h.landlord ? ['Let out', true] : h.held && h.tenant ? ['Evicted', true] : h.mine ? [h.rented ? 'Renting' : 'Yours', true]
    : h.held ? ['Held', false] : h.rented ? ['Rented', false] : h.owned ? ['Owned', false]
    : h.forSale ? [h.forRent ? 'Sale or rent' : 'For sale', true] : h.forRent ? ['For rent', true] : ['Off market', false];
  // time left on the rent clock, which only runs while the tenant is in the city
  const playTime = (m) => m >= 60 ? `${Math.floor(m / 60)} h ${m % 60} min in the city` : `${m} min in the city`;
  const homeOwner = (h) => h.landlord ? (h.held ? 'You. The tenant is evicted' : 'You. Let to a tenant')
    : h.rented ? (h.byOwner ? (h.tenant ? 'A resident. You rent it' : 'A resident. Rented') : h.tenant ? 'The bank. You rent it' : 'The bank. Rented')
    : h.held ? (h.byOwner ? 'A resident. Held after an eviction' : 'The bank. Held after an eviction') : h.mine ? 'You' : h.owned ? 'A resident' : 'The bank';
  const homeInfo = (h) => ({
    eyebrow: h.region,
    title: h.street,
    facts: [
      ['Price', num(money(h.price))],
      ['Bought alone', !h.mine && h.forSale && num(money(h.alone))],
      ['Furniture included', h.pieces && num(`${h.pieces} pieces`)],
      ['Rent', h.rent > 0 && h.deal !== 'sale' && num(money(h.rent))],
      ['Rent owed', h.owed > 0 && num(money(h.owed))],
      ['Next rent in', h.rented && h.dueIn != null && esc(playTime(h.dueIn))],
      ['Rent is paid', h.rented && h.auto != null && (h.auto ? 'From the bank, by itself' : 'By hand')],
      ['Tenant last here', h.away != null && (h.away < 1 ? 'Today' : `${num(h.away)} ${h.away === 1 ? 'day' : 'days'} ago`)],
      ['Notices', h.missed > 0 && `${num(h.missed)} of ${num(h.notices)}`],
      ['Things kept for', h.held && h.holdDays != null && `${num(h.holdDays)} more ${h.holdDays === 1 ? 'day' : 'days'}`],
      ['Owner', homeOwner(h)],
      [h.building ? 'Kind' : h.interior ? 'Interior' : 'Shell', h.building ? 'Real building' : esc(h.inner ? h.inner.title : bare(h.shell))],
      ...(h.inner ? adFacts(h.inner) : []),
      ['Garage', h.garage || (h.doors || []).some((d) => d.kind === 'garage') ? 'Yes' : 'No'],
      ['Land', h.land ? `${num(Math.round(h.land * 10.764).toLocaleString('en-US'))} sq ft` : h.apartment ? null : 'No lines yet'],
      ['Yard', h.together > 1 ? `Shared by ${num(h.together)} homes` : h.garden ? 'Its own' : null],
      ['Door camera', h.camera ? 'Fitted' : null],
      ['Number', num(h.id)],
    ],
    says: h.description,
  });

  // The pictures of a place: outside and inside large, the rest small. A shell or a room has no
  // outside of its own: that comes with the street door.
  let picturesOf = null;
  function drawPhotos(p) {
    const box = $('.dps-photos');
    const list = (set, word) => (set ? Array.from({ length: set.n }, (_, i) => ({ src: `${set.at}${i + 1}.webp?v=${set.v}`, word })) : []);
    const outside = list(p && p.outside, 'Outside'), inside = list(p && p.inside, 'Inside');
    const top = p && p.inside && p.inside.top ? [{ src: `${p.inside.at}top.webp?v=${p.inside.v}`, word: 'From above' }] : [];
    const big = [outside.shift(), inside.shift()].filter(Boolean), small = [...outside, ...inside, ...top].slice(0, 5);
    const now = [...big, ...small].map((x) => x.src).join();
    box.style.display = p ? '' : 'none';
    if (now === picturesOf) return;
    picturesOf = now;
    const pic = (x) => `<figure><img src="${esc(x.src)}" alt="" /><figcaption>${x.word}</figcaption></figure>`;
    box.innerHTML = big.length ? big.map(pic).join('') + (small.length ? `<div class="small">${small.map(pic).join('')}</div>` : '')
      : '<p class="none">No pictures yet</p>';
    box.querySelectorAll('img').forEach((img) => { img.onerror = () => img.parentNode.remove(); });
  }

  // The game shows the inside of the shell in focus. Told once the list has stopped moving.
  let shown = null, showTimer = null;
  function look(s) {
    clearTimeout(showTimer);
    if (!s || s.model === shown) return;
    showTimer = setTimeout(() => { shown = s.model; post('dpsPickerFocus', { model: s.model }); }, 250);
  }
  function lookEnd() {
    clearTimeout(showTimer);
    shown = null;
    post('housingLeaveShells');
  }

  // ---- what can be done with one home
  function homeActions(h) {
    const a = [];
    if (h.door) a.push({ label: 'Set waypoint', line: 'Mark the front door on your map', run: () => { post('housingWaypoint', h.door); close(); } });
    if (h.tenant && h.owed > 0) a.push({ label: h.held ? 'Pay and move back in' : 'Pay rent', line: `${money(h.owed)}, from your bank`, run: () =>
      ask(`Pay ${money(h.owed)} rent for ${h.street}?`, 'Pay', () => act(h.id, 'rentpay')) });
    if (h.tenant && h.rented) {
      a.push(h.auto
        ? { label: 'Pay rent by hand', line: 'Now it is taken from your bank by itself', run: () => act(h.id, 'rentauto', false) }
        : { label: 'Pay rent automatically', line: 'Now you pay it by hand, here', run: () => act(h.id, 'rentauto', true) });
      a.push({ label: 'Move out', line: h.byOwner ? 'End the rent. What you leave is the owner\'s' : 'End the rent. The home is emptied', run: () =>
        ask(`Move out of ${h.street}? Furniture and anything left in storage is lost.`, 'Move out', () => act(h.id, 'rentleave')) });
    }
    if (h.forRent && !h.mine) a.push({ label: 'Rent this home', line: `${money(h.rent)} each rent. Go to its front door to sign`, off: true, run: () => {} });
    if (h.away != null && !h.held) a.push(h.canEnd
      ? { label: 'End the tenancy', line: 'The tenant is gone. The home comes back to its owner', run: () =>
          ask(`End the tenancy at ${h.street}?`, 'End it', () => act(h.id, 'rentend')) }
      : { label: 'End the tenancy', line: `Only when the tenant is away for ${h.absentDays} days`, off: true, run: () => {} });
    if (h.owner && !h.rented) a.push(h.forSale || h.forRent
      ? { label: 'Take off the market', line: 'Nobody can buy or rent it', run: () => act(h.id, 'unlist') }
      : { label: 'Sell or rent it out', line: 'Meet a real estate agent at your front door', off: true, run: () => {} });
    if (h.mine) {
      if (h.owner && h.land) a.push({ label: 'Show my property lines', line: 'A low wall along them, only you see it', tag: [lines[h.id] ? 'On' : 'Off', !!lines[h.id]], run: () => showLines(h.id) });
      if (h.owner) a.push({ label: 'Keys', line: h.keys ? `${h.keys} ${h.keys === 1 ? 'key' : 'keys'} out` : 'No keys out', run: () => openKeys(h.id) });
      a.push(here.inside === h.id
        ? { label: 'Furniture', line: 'Buy, place and move furniture', run: () => { post('housingFurniture', { id: h.id }); close(); } }
        : { label: 'Furniture', line: 'Walk in first, then open this', off: true, run: () => {} });
      a.push(h.camera
        ? { label: 'Door camera', line: 'Watch the front door', run: () => { post('housingWatch', { id: h.id }); close(); } }
        : { label: 'Door camera', line: 'None fitted. Fit a Home Camera at the front door', off: true, run: () => {} });
    }
    if (me.can.list && (h.forSale || h.forRent)) a.push({ label: 'Place a sale sign', line: 'Walk to the spot and face the way it should face', run: () => { post('housingSign', { id: h.id }); close(); } });
    // a home someone owns is theirs: only staff change it (the server checks the same)
    if (h.owned && !me.staff) return a;
    if (me.can.sale && !h.owned) a.push(h.forSale
      ? { label: 'Take off sale', line: 'Nobody can buy it', run: () => act(h.id, 'forsale', false) }
      : { label: 'Put up for sale', line: `Listed at ${money(h.price)}`, run: () => act(h.id, 'forsale', true) });
    if (me.can.manage) {
      if (!h.apartment) a.push({ label: 'Change name', line: h.street, run: () => go('edit', { id: h.id, what: 'street' }) });
      a.push({ label: 'Change price', line: money(h.price), run: () => go('edit', { id: h.id, what: 'price' }) });
      a.push({ label: 'Change description', line: h.description || 'None', run: () => go('edit', { id: h.id, what: 'description' }) });
      if (!h.building && !h.interior) a.push({ label: 'Change shell', line: h.inner ? h.inner.title : bare(h.shell), run: () => openShells('change', h.id) });
      if (!h.building && !h.apartment) a.push({ label: 'Set the front door', line: 'Put a box on the door. People point at it to come in', run: () => { post('housingDoor', { id: h.id }); close(); } });
      if (!h.apartment && !h.interior) a.push({ label: h.land ? 'Change the property lines' : 'Draw the property lines', line: h.land ? 'From above. Drag a corner to move it' : 'From above. Stand near the home first', run: () => { post('housingLines', { id: h.id, street: h.street }); close(); } });
      if (h.interior) a.push({ label: 'Other doors', line: 'A back door, or a garage to drive into', tag: [String(h.doors.length), h.doors.length > 0], run: () => go('doors', { id: h.id }) });
      if (!h.interior) a.push(h.land
        ? { label: h.garage ? 'Move garage' : 'Add garage', line: 'Stand where cars come out, inside the lines', run: () => { post('housingGarage', { id: h.id }); close(); } }
        : { label: h.garage ? 'Move garage' : 'Add garage', line: 'Draw the property lines first', off: true, run: () => {} });
      if (h.garage && !h.interior && !h.apartment) a.push({ label: 'Garage inside', line: h.garageIn ? 'You can drive in. Change it, or take it away' : 'None. Pick one to drive into', tag: [h.garageIn ? 'Yes' : 'No', !!h.garageIn],
        run: async () => { const list = await post('housingInsides'); if (list) go('insides', { id: h.id, list }); } });
      if (h.building && me.can.photos) a.push(
        { label: 'Take the pictures', line: 'The camera goes through the rooms and to the front door by itself', run: () => { post('housingPhotos', { id: h.id }); close(); } },
        { label: 'Take my own pictures', line: 'Walk round inside and take up to four yourself', run: () => { post('housingPhotos', { id: h.id, own: true }); close(); } });
      if (h.garage) a.push({ label: 'Remove garage', line: 'The home has no garage', run: () =>
        ask(`Remove the garage of ${h.street}?`, 'Remove it', () => act(h.id, 'garage', false)) });
    }
    if (me.can.delete) a.push({ label: 'Delete home', line: 'Gone for good', run: () =>
      ask(`Delete ${h.street}? This cannot be undone.`, 'Delete it', () => act(h.id, 'delete')) });
    return a;
  }

  // One change to one home. The server checks it and sends the home back as it now is.
  async function act(id, what, value) {
    const r = await post('housingAct', { id, what, value });
    if (!r || !r.ok) return;
    if (r.home) homes = homes.map((h) => (h.id === id ? r.home : h));
    else {
      homes = homes.filter((h) => h.id !== id);
      while (top() && top().id === id) stack.pop();
    }
    if (top() && top().name === 'shells') back(); else draw();
  }

  // The agent record: your totals, each agent's totals for a boss, then your last deals.
  const KIND = { sale: 'Sale', lease: 'Lease', listing: 'Listing' };
  const tally = (t) => `${t.sales} ${t.sales === 1 ? 'sale' : 'sales'} · ${t.leases} ${t.leases === 1 ? 'lease' : 'leases'} · ${t.listings} ${t.listings === 1 ? 'listing' : 'listings'}`;
  function recordRows(d) {
    const rows = [];
    if (d.mine) rows.push({ label: 'You', line: tally(d.mine), tag: [money(d.mine.earned), true], off: true, run: () => {} });
    (d.agents || []).forEach((t) => rows.push({ label: t.name || 'An agent', line: `${tally(t)} · agency earned ${money(t.agency_earned)}`,
      tag: [money(t.earned), false], off: true, run: () => {} }));
    (d.recent || []).forEach((r) => rows.push({ label: `${KIND[r.kind] || r.kind} · ${r.street || 'A home'}`,
      line: `${r.day} · ${money(r.amount)}${r.kind === 'lease' ? ' rent' : ''}`, tag: r.agent_part > 0 ? [money(r.agent_part), false] : null, off: true, run: () => {} }));
    return rows;
  }
  async function openRecord() {
    const data = await post('housingRecord');
    if (data) go('record', { data });
  }

  // A map marker kind goes on or off. The game sends back what is on now.
  async function mark(kind) {
    marked = await post('housingMap', { kind }) || marked;
    draw();
  }
  async function showLines(id) {
    const r = await post('housingShowLines', { id });
    lines[id] = !!(r && r.on);
    draw();
  }
  // Another home on the property the agent stands on. The server says if that can be.
  async function useLot(what) {
    const r = await post('housingUseLot', { id: here.lot.id });
    if (!r || !r.ok) return;
    if (top().again) return send();
    go('how', { what });
  }
  const mapRow = (kind, label, line) => ({ label, line, tag: [marked[kind] ? 'On' : 'Off', !!marked[kind]], run: () => mark(kind) });

  // Apartments: pick the building, then the resident standing near you.
  async function openResidents(apartment) {
    const near = await post('housingNear');
    if (near) go('residents', { apartment, near });
  }

  async function openKeys(id) {
    const data = await post('housingKeys', { id });
    if (data) go('keys', { id, data });
  }
  // Give a key ({ give: player }) or take one back ({ take: citizen id }).
  async function key(v, what) {
    v.data = await post('housingKey', Object.assign({ id: v.id }, what)) || v.data;
    homeOf(v.id).keys = v.data.holders.length;
    draw();
  }

  // Making a place: what it is, then how its inside is made. Only the steps that case needs follow.
  const WHAT = {
    home: { label: 'Home', line: 'A place to live', fits: (s) => (s.use || 'Home') === 'Home' },
    business: { label: 'Business', line: 'An office, a shop, a warehouse or another workplace', fits: (s) => !!s.use && s.use !== 'Home' && s.type !== 'Garage' },
  };
  const fits = (v, s) => !v.what || WHAT[v.what].fits(s);
  // the shell types the list can show: all of them, or the ones that fit what is being made
  const typesOf = (v) => (v.what ? types.filter((t) => shells.some((s) => s.type === t && fits(v, s))) : types);
  const shellOf = (model) => shells.find((s) => s.model === model) || {};
  // The steps of the case being made. A step that is not needed is shown crossed out.
  const stepsOf = (v, now) => {
    const x = v.values || {};
    const list = v.building
      ? [['Lines'], ['Details'], ['Doors'], ['Outline'], ['Garage', x.garage !== 'yes'], ['Check']]
      : v.interior ? [['Interior'], ['Details'], ['Front door'], ['Entrance'], ['Check']]
      : [['Lines'], ['Shell'], ['Details'], ['Front door'], ['Garage', x.garage === 'no'], ['Entrance'], ['Check']];
    return list.map((s, i) => ({ name: s[0], skip: !!s[1], now: i === (now < 0 ? list.length - 1 : now) }));
  };

  // ---- the place being made. What was filled in stays, whatever step they go back to.
  const placeState = () => ({ what: made.what, building: made.kind === 'building', interior: made.kind === 'interior', model: made.model, photos: made.photos, values: made.values });
  // The inside is chosen: on to the details, or straight on when only the inside was changed.
  function choose(kind, model, photos, says, again) {
    const old = made.values, about = says || '';
    if (!old) made.values = { street: here.street || '', deal: 'sale', price: '', rent: '', description: about, floors: '1', garage: 'no' };
    else if (!old.description || old.description === made.says) old.description = about;
    Object.assign(made, { kind, model, photos, says: about });
    if (again) send(); else go('form', Object.assign({ at: 0 }, placeState()));
  }
  const details = () => {
    const x = made.values;
    return { what: made.what, kind: made.kind, model: made.model, garage: x.garage === 'yes', values: { street: x.street.trim(), deal: x.deal,
      price: Number(x.price) || 0, rent: Number(x.rent) || 0, description: x.description.trim(), floors: Number(x.floors) || 1 } };
  };
  function send() { post('housingMake', details()); close(); }
  // The screen is back at a step: every step before it is there to go back to.
  async function resumeAt(at, set) {
    made.set = set || {};
    const what = made.what, steps = [];
    const add = (name, s) => { const v = Object.assign({ name, focus: 0, q: '', what }, s); steps.push(v); return v; };
    add('what'); add('lot');
    if (at !== 'lot') {
      if (made.kind !== 'interior' || at === 'how') add('how');
      if (at !== 'how') {
        if (made.kind === 'interior') {
          const list = await post('housingInteriors') || [];
          const from = add('interiors', { list, type: 0 });
          from.focus = Math.max(0, list.findIndex((r) => r.label === made.model));
          if (list[from.focus]) add('room', { from, room: list[from.focus], focus: 1 });
        } else if (made.kind === 'shell') {
          if (await loadShells(-1)) { const v = add('shells', { mode: 'make', type: 0 }); v.focus = Math.max(0, views.shells.all(v).findIndex((s) => s.model === made.model)); made.photos = shellOf(made.model); }
        }
        add('form', Object.assign({ at: 0 }, placeState()));
        if (at === 'check') add('check', placeState());
      }
    }
    if (!root.classList.contains('open') || top().name !== 'parts') return;
    stack.push(...steps);
    draw();
  }
  async function goOn() {
    const set = await post('housingSet') || {};
    resumeAt(!made.values ? (set.lines ? 'how' : 'lot') : set.done ? 'check' : made.kind === 'interior' || set.lines ? 'form' : 'lot', set);
  }

  // The game interiors: for a new place, or (garage: the place's id) for the garage of one that is there.
  // at: the room to stand at in the list, use: go straight on with it.
  async function openInteriors(what, garage, at, use, again) {
    const list = await post('housingInteriors');
    if (!list) return;
    go('interiors', { what, garage, list, type: 0, again });
    if (!at) return;
    const i = rowsOf(top()).findIndex((r) => r.label === at);
    if (i < 0) return;
    top().focus = i;
    draw();
    if (use) useRoom(top(), rowsOf(top())[i]); else go('room', { from: top(), room: rowsOf(top())[i] });
  }
  const roomGroups = (v) => [...new Set(v.list.map((r) => r.group))].sort();
  const roomLine = (r) => [r.type, r.area && r.area > 100 && `${r.area.toLocaleString('en-US')} sq ft`, r.rooms > 1 && `${r.rooms} rooms`, r.drive && 'A car fits'].filter(Boolean).join(' · ');
  const roomFree = (v, r) => !r.home || (v.garage && r.label === homeOf(v.garage).shell);
  function useRoom(v, r) {
    if (!roomFree(v, r)) return;
    if (v.garage) { post('housingAddDoor', { id: v.garage, kind: 'garage', room: r.label }); return close(); }
    choose('interior', r.label, r, r.description, v.again);
  }
  async function loadShells(first) {
    const list = await post('housingShells');
    if (!list) return false;
    shells = list;
    shells.sort((a, b) => (a.ready === b.ready ? nameOf(a).localeCompare(nameOf(b)) : a.ready ? first : -first));
    return true;
  }
  async function openShells(mode, id, what, again) {
    // shell doors: the ones with no door first; anything else: ready shells first
    if (!await loadShells(mode === 'setup' ? 1 : -1)) return;
    const v = { mode, id, what, type: 0, again };
    if (mode === 'make' && made.model) v.focus = Math.max(0, views.shells.all(v).findIndex((s) => s.model === made.model));
    go('shells', v);
  }

  function startWhat(what) { made = Object.assign(made || {}, { what }); go('lot', { what }); }

  // The three lists of places: mine, on the market, all of them.
  const SHOWN = { mine: (h) => h.mine || h.landlord || (h.held && h.tenant), market: (h) => (h.forSale || h.forRent) && !h.mine, all: () => true };

  // ---- the views. A list view has rows or all + hay; a form view has fields + submit.
  const MOVE = ['↑ ↓', 'Move'], BACK = ['Esc', 'Back'], CLOSE = ['Esc', 'Close'];
  const views = {
    parts: {
      eyebrow: () => 'Property', title: () => 'Real estate',
      rows: () => [
        { label: 'My places', line: 'Places you own, rent or hold a key to', tag: [String(homes.filter(SHOWN.mine).length), false], run: () => go('homes', { show: 'mine' }) },
        { label: 'For sale or rent', line: 'Places on the market', tag: [String(homes.filter(SHOWN.market).length), false], run: () => go('homes', { show: 'market' }) },
        mapRow('sale', 'Market on the map', 'A marker at every place for sale or rent'),
      ].concat(me.can.list ? [
        mapRow('owned', 'Owned homes on the map', 'A marker at every place someone owns or rents'),
        { label: 'All properties', line: 'Every place in the city', tag: [String(homes.length), false], run: () => go('homes', { show: 'all' }) },
        made && { label: 'Go on with your place', line: (made.values && made.values.street) || 'The one you were making', tag: ['Not listed yet', true], run: goOn },
        { label: 'Make a place', line: 'A home, an apartment building, a garage or a business', run: () => {
          const fresh = () => { made = null; post('housingFresh'); go('what'); };
          if (made && made.values) ask('Start a new place? The one you were making is forgotten.', 'Start new', fresh); else fresh();
        } },
        { label: 'My record', line: 'Your listings, sales and leases, and what you earned', run: () => openRecord() },
      ].filter(Boolean) : []).concat(me.can.manage && apartments.length ? [
        { label: 'Apartments', line: 'Give a resident standing near you an apartment', run: () => go('apartments') },
      ] : []).concat(me.can.list ? [
        { label: 'Prepare a shell', line: 'Set up. Give a shell its front door, name and type', run: () => openShells('setup') },
      ] : []),
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Open'], CLOSE],
    },
    what: {
      eyebrow: () => 'Make a place', title: () => 'What is it',
      rows: () => [
        { label: WHAT.home.label, line: WHAT.home.line, run: () => startWhat('home') },
        { label: 'Apartment building', line: 'Many apartments behind one front door', tag: ['Not built yet', false], off: true, run: () => {} },
        me.staff
          ? { label: 'Garage', line: 'A garage on its own, with no home. Walk in or drive in, cars on show', run: () => go('garage') }
          : { label: 'Garage', line: 'A garage on its own, with no home', tag: ['Staff only', false], off: true, run: () => {} },
        { label: WHAT.business.label, line: WHAT.business.line, run: () => startWhat('business') },
      ],
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
    },
    // the land comes first: new lines, or the property the agent stands on
    lot: {
      eyebrow: (v) => WHAT[v.what].label, title: () => 'The land',
      rows: (v) => [
        { label: 'Draw the property lines', line: 'From above. Stand where the property is', run: () => { post('housingDraw', { what: v.what, again: !!v.again }); close(); } },
        !v.again && { label: 'Game interior', line: 'A closed room of the game, with a door on the street. Each one is used once. No lines needed', run: () => openInteriors(v.what) },
        here.lot && { label: 'Add to this property', line: `${here.lot.name}. ${here.lot.homes} ${here.lot.homes === 1 ? 'home' : 'homes'} on it. The yard is shared`, run: () => useLot(v.what) },
      ].filter(Boolean),
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
    },
    garage: {
      eyebrow: () => 'Garage', title: () => 'Two steps',
      steps: (v) => [{ name: 'The inside', now: v.focus === 0 }, { name: 'The garage', now: v.focus === 1 }],
      rows: () => [
        { label: 'Set up an inside', line: 'Go into a garage shell. There: garage admin, Interiors, Create interior. Once for each shell', tag: [String(park.length), false], run: () => go('park') },
        { label: 'Make the garage', line: 'Stand where it goes. Opens the garage admin: Garages, pick its inside, set it for sale', run: () => { post('housingGarageAdmin'); close(); } },
      ],
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
    },
    park: {
      search: 'k4, qs, small, med',
      eyebrow: () => 'Garage', title: () => 'Garage shells',
      all: () => park,
      hay: (s) => `${s.i} ${s.model}`,
      card: (s) => ({ label: `${s.i}. ${s.model}`, line: s.there ? 'Enter takes you inside. /garagepark brings you back' : 'This shell is not on the server', off: !s.there }),
      enter: (s) => { if (s.there) { post('housingPark', { i: s.i }); close(); } },
      hints: () => [MOVE, ['Enter', 'Go inside'], BACK],
      none: 'Nothing matches',
    },
    insides: {
      eyebrow: (v) => homeOf(v.id).street, title: () => 'Garage inside',
      rows: (v) => v.list.map((g) => ({ label: g.title, line: `Room for ${g.spots} cars${g.sqft ? ` · ${g.sqft.toLocaleString('en-US')} sq ft` : ''}`,
        tag: homeOf(v.id).garageIn === g.model ? ['This one', true] : null, run: () => { back(); act(v.id, 'garageinside', g.model); } })).concat(
        homeOf(v.id).garageIn ? [{ label: 'No inside', line: 'Cars are kept by the garage list, nobody walks in', run: () => { back(); act(v.id, 'garageinside', false); } }] : []),
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
    },
    interiors: {
      search: 'Arcade, bar, office, garage',
      eyebrow: (v) => (v.type === 0 ? 'All kinds' : roomGroups(v)[v.type - 1]),
      title: (v) => (v.garage ? 'Pick the garage' : 'Pick the interior'),
      all: (v) => v.list.filter((r) => (v.type === 0 || r.group === roomGroups(v)[v.type - 1]) && (!v.garage || r.drive)),
      hay: (r) => `${r.label} ${r.group} ${roomLine(r)} ${r.about || ''} ${r.words || ''}`,
      card: (r) => ({ label: r.label, line: r.home ? `Taken: ${r.home}` : [r.about, roomLine(r)].filter(Boolean).join(' '), tag: [r.home ? 'Taken' : 'Free', !r.home] }),
      photos: (r) => r,
      enter: (r, v) => go('room', { from: v, room: r }),
      side: (v, by) => { const n = roomGroups(v).length + 1; v.type = (v.type + by + n) % n; v.focus = 0; draw(); },
      hints: () => [MOVE, ['← →', 'Kind'], ['Enter', 'Open'], BACK],
      none: 'Nothing matches',
    },
    room: {
      eyebrow: (v) => v.room.group, title: (v) => v.room.label,
      photos: (_, v) => v.room,
      rows: (v) => [
        { label: 'Go look', line: v.room.changed ? 'One of our maps may have changed this one' : 'Walk round in it, then come back here', run: () => { post('housingLook', { room: v.room.label, what: v.from.what, garage: v.from.garage, again: v.from.again }); close(); } },
        roomFree(v.from, v.room)
          ? { label: 'Use this one', line: v.from.garage ? 'Mark the garage on the street next' : 'Fill in the details next', run: () => useRoom(v.from, v.room) }
          : { label: 'Use this one', line: `Taken: ${v.room.home}`, tag: ['Taken', false], off: true, run: () => {} },
      ].concat(me.can.photos ? [
        { label: 'Take the pictures', line: 'The camera does it by itself', run: () => { post('housingPhotos', { room: v.room.label }); close(); } },
        { label: 'Take my own pictures', line: 'Walk round inside and take up to four yourself', run: () => { post('housingPhotos', { room: v.room.label, own: true }); close(); } },
      ] : []),
      card: (r) => r, enter: (r) => { if (!r.off) r.run(); },
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
    },
    doors: {
      eyebrow: (v) => homeOf(v.id).street, title: () => 'Other doors',
      rows: (v) => (homeOf(v.id).doors || []).map((d) => ({ label: d.kind === 'garage' ? 'Garage' : 'Door', line: d.room ? `Into ${d.room}` : 'Into the same interior', tag: ['Remove', false], run: () =>
        ask(`Remove this ${d.kind} of ${homeOf(v.id).street}?`, 'Remove it', () => act(v.id, 'dropdoor', d.id)) })).concat([
        { label: 'Add a door', line: 'Stand at the door on the street first', run: () => { post('housingAddDoor', { id: v.id, kind: 'door' }); close(); } },
        { label: 'Add a garage', line: 'Pick the room, then stand where cars come out', run: () => openInteriors(null, v.id) },
      ]),
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
    },
    how: {
      eyebrow: (v) => WHAT[v.what].label, title: () => 'How is the inside made',
      rows: (v) => [
        { label: 'Shell', line: 'A room that appears when you walk in', run: () => openShells('make', null, v.what) },
        { label: 'Building on the map', line: 'An MLO. A real inside with real doors. You mark its doors and outline', run: () =>
          choose('building') },
      ],
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
    },
    homes: {
      search: 'Street, area, shell',
      eyebrow: () => 'Real estate',
      title: (v) => ({ mine: 'My places', market: 'For sale or rent', all: 'All properties' }[v.show]),
      all: (v) => homes.filter(SHOWN[v.show]),
      hay: (h) => `${h.street} ${h.region} ${h.shell}`,
      card: (h) => ({ label: h.street, line: [h.region, h.forSale || !(h.rent > 0) || h.deal === 'sale' ? money(h.price) : `${money(h.rent)} rent`].filter(Boolean).join(' · '), tag: homeTag(h) }),
      info: homeInfo,
      photos: (h) => h,
      enter: (h) => go('home', { id: h.id }),
      hints: () => [MOVE, ['Enter', 'Open'], BACK],
      none: 'Nothing here yet',
    },
    record: {
      eyebrow: () => 'Real estate', title: () => 'My record',
      rows: (v) => recordRows(v.data),
      card: (r) => r, enter: () => {},
      hints: () => [MOVE, BACK],
      none: 'Nothing on your record yet',
    },
    apartments: {
      eyebrow: () => 'Real estate', title: () => 'Apartments',
      rows: () => apartments.map((a) => ({ label: a, line: 'Apartment building', run: () => openResidents(a) })),
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
      none: 'No apartment buildings',
    },
    residents: {
      eyebrow: (v) => v.apartment, title: () => 'Who gets the apartment',
      rows: (v) => v.near.map((p) => ({ label: p.name, line: 'Standing near you', tag: ['Give', true], run: () =>
        ask(`Give ${p.name} an apartment at ${v.apartment}? An apartment they have elsewhere moves here.`, 'Give it', () => {
          post('housingApartment', { apartment: v.apartment, src: p.src });
          back();
        }) })),
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
      none: 'Nobody stands near you',
    },
    keys: {
      eyebrow: (v) => homeOf(v.id).street, title: () => 'Keys',
      rows: (v) => v.data.holders.map((p) => ({ label: p.name, line: 'Holds a key', tag: ['Take back', false], run: () =>
        ask(`Take the key back from ${p.name}?`, 'Take it back', () => key(v, { take: p.cid })) }))
        .concat(v.data.near.map((p) => ({ label: p.name, line: 'Standing near you', tag: ['Give key', true], run: () => key(v, { give: p.src }) }))),
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
      none: 'No keys out, nobody near',
    },
    home: {
      eyebrow: (v) => homeOf(v.id).region || 'Home', title: (v) => homeOf(v.id).street,
      rows: (v) => homeActions(homeOf(v.id)),
      card: (r) => r, enter: (r) => r.run(),
      info: (_, v) => homeInfo(homeOf(v.id)),
      photos: (_, v) => homeOf(v.id),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
      none: 'Nothing to do here yet',
    },
    shells: {
      search: 'Brick loft, 2 beds, small, furnished',
      eyebrow: (v) => (v.type === 0 ? 'All types' : typesOf(v)[v.type - 1]),
      title: (v) => ({ make: 'Pick the shell', setup: 'Prepare a shell', change: 'Change shell' }[v.mode]),
      steps: (v) => (v.mode === 'make' ? stepsOf(v, 1) : null),
      // a home can only change to a shell that has its front door
      all: (v) => shells.filter((s) => fits(v, s) && (v.type === 0 || s.type === typesOf(v)[v.type - 1]) && (v.mode !== 'change' || s.ready)),
      hay: (s) => `${s.title || ''} ${s.label} ${s.model} ${shellLine(s)} ${size(s) || ''} ${some(floors(s), 'floor', 'floors') || ''} ${s.description || ''} ${s.pack || ''}`,
      card: (s) => ({ label: nameOf(s), line: shellLine(s) || 'Measuring', tag: [s.ready ? 'Ready' : 'No door', s.ready] }),
      info: shellInfo,
      photos: (s) => s,
      enter: (s, v) => {
        if (v.mode === 'make') return choose('shell', s.model, s, s.description, v.again);
        if (v.mode === 'setup') { post('housingSetup', { model: s.model }); return close(); }
        act(v.id, 'shell', s.label);
      },
      side: (v, by) => { const n = typesOf(v).length + 1; v.type = (v.type + by + n) % n; v.focus = 0; draw(); },
      hints: (v) => [MOVE, ['← →', 'Type'], ['Drag', 'Look'], ['Enter', v.mode === 'setup' ? 'Set door' : 'Choose'], BACK],
      none: 'Nothing matches',
      leave: lookEnd,
    },
    form: {
      eyebrow: (v) => (v.building ? 'Building on the map' : v.interior ? v.model : shellOf(v.model).title || shellOf(v.model).label || ''),
      title: (v) => `${(WHAT[v.what] || WHAT.home).label}: details`,
      steps: (v) => stepsOf(v, v.building || v.interior ? 1 : 2),
      fields: (v) => [
        { key: 'street', name: 'Street and number', max: 100 },
        { key: 'deal', name: 'Deal', choices: [['sale', 'For sale'], ['rent', 'For rent'], ['both', 'For sale or rent']] },
        v.values.deal !== 'rent' && { key: 'price', name: 'Sale price', digits: true, max: 9 },
        v.values.deal !== 'sale' && { key: 'rent', name: 'Rent each month (10 hours online)', digits: true, max: 9 },
        { key: 'description', name: 'Description', max: 300 },
        v.building && { key: 'floors', name: 'Floors', choices: [['1', '1 floor'], ['2', '2 floors'], ['3', '3 floors'], ['4', '4 floors']] },
        !v.interior && { key: 'garage', name: 'Garage', choices: [['no', 'No garage'], ['yes', 'Mark the spot next']] },
      ].filter(Boolean),
      submit: (v) => {
        const x = v.values;
        if (!x.street.trim()) return focusField(v, 'street');
        if (x.deal !== 'rent' && !(Number(x.price) >= 1)) return focusField(v, 'price');
        if (x.deal !== 'sale' && !(Number(x.rent) >= 1)) return focusField(v, 'rent');
        if (x.deal !== 'rent' && Number(x.price) > 100000000) return focusField(v, 'price', '$100,000,000 at most');
        if (x.deal !== 'sale' && Number(x.rent) > 10000000) return focusField(v, 'rent', '$10,000,000 at most');
        // from the check, with nothing to set in the world for it: straight back to the check
        if (v.again && (v.interior || x.garage !== 'yes' || (made.set || {}).garage)) return post('housingDetails', details()).then((set) => { made.set = set || made.set; if (top() === v) back(); });
        send();
      },
      hints: (v) => [['↑ ↓', 'Field'], ['← →', 'Change'], ['Enter', v.again ? 'Keep' : 'Next'], BACK],
    },
    // everything that was chosen, before the place is made. Enter on a line changes just that.
    check: {
      eyebrow: (v) => WHAT[v.what].label, title: () => 'Check it',
      show: 11,
      steps: (v) => stepsOf(v, -1),
      rows: (v) => {
        const x = v.values, s = made.set || {};
        const field = (key) => () => { const f = Object.assign({ at: 0, again: true }, placeState()); f.at = Math.max(0, views.form.fields(f).findIndex((q) => q.key === key)); go('form', f); };
        const again = (step) => () => { post('housingAgain', { step }); close(); };
        const price = [x.deal !== 'rent' && `${money(x.price)}`, x.deal !== 'sale' && `${money(x.rent)} rent each month`].filter(Boolean).join(' · ');
        return [
          { label: 'Put it on the market', line: 'Everything below is how it will be', run: () => { post('housingCreate'); close(); } },
          { label: 'Name', line: x.street, run: field('street') },
          { label: { sale: 'For sale', rent: 'For rent', both: 'For sale or rent' }[x.deal], line: price, run: field('deal') },
          { label: 'Description', line: x.description || 'None', run: field('description') },
          !v.interior && { label: 'Property lines', line: s.shared ? 'On a property that was there' : `${Math.round((s.lines || 0) * 10.764).toLocaleString('en-US')} sq ft`, run: () => go('lot', { what: v.what, again: true }) },
          v.interior && { label: 'Interior', line: v.model, run: () => openInteriors(v.what, null, null, null, true) },
          !v.interior && !v.building && { label: 'Shell', line: shellOf(v.model).title || shellOf(v.model).label || v.model, run: () => openShells('make', null, v.what, true) },
          v.building && { label: 'Doors', line: `${s.doors} marked`, run: again('doors') },
          v.building && { label: 'Outline', line: `${s.outline} corners`, run: again('outline') },
          v.building && { label: 'Floors', line: x.floors, run: field('floors') },
          !v.building && { label: 'Front door', line: 'Set', run: again('door') },
          !v.interior && { label: 'Garage', line: x.garage === 'yes' ? 'Marked' : 'No garage', run: x.garage === 'yes' ? () => go('garagespot', placeState()) : field('garage') },
          !v.building && { label: 'Entrance inside', line: 'Set', run: again('inside') },
        ].filter(Boolean);
      },
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose or change'], BACK],
    },
    garagespot: {
      eyebrow: (v) => WHAT[v.what].label, title: () => 'Garage',
      rows: () => [
        { label: 'Mark it again', line: 'Stand where cars come out', run: () => { post('housingAgain', { step: 'garage' }); close(); } },
        { label: 'No garage', line: 'The place is made without one', run: () => { made.values.garage = 'no'; post('housingDetails', details()).then((set) => { made.set = set || made.set; back(); }); } },
      ],
      card: (r) => r, enter: (r) => r.run(),
      hints: () => [MOVE, ['Enter', 'Choose'], BACK],
    },
    edit: {
      eyebrow: (v) => homeOf(v.id).street, title: (v) => ({ price: 'Change price', description: 'Change description', street: 'Change name' }[v.what]),
      fields: (v) => [v.what === 'price' ? { key: 'value', name: 'Sale price', digits: true, max: 9 } : v.what === 'street' ? { key: 'value', name: 'Street and number', max: 100 } : { key: 'value', name: 'Description', max: 300 }],
      submit: (v) => {
        if (v.what === 'street' && !v.values.value.trim()) return;
        stack.pop();
        draw();
        act(v.id, v.what, v.what === 'price' ? Number(v.values.value) || 0 : v.values.value.trim());
      },
      hints: () => [['Enter', 'Save'], BACK],
    },
  };

  function rowsOf(v) {
    const V = views[v.name];
    if (V.rows) return V.rows(v);
    const words = v.q ? v.q.split(/\s+/) : [];
    return V.all(v).filter((r) => { const hay = V.hay(r).toLowerCase(); return words.every((w) => hay.includes(w)); });
  }

  function go(name, state) {
    const v = Object.assign({ name, focus: 0, q: '' }, state);
    if (name === 'edit') v.values = { value: String(homeOf(v.id)[v.what] ?? '') };
    stack.push(v);
    $('.dps-search input').value = '';
    draw();
  }
  function back() {
    if (asking) { asking = null; return draw(); }
    const v = stack.pop();
    if (v && views[v.name].leave) views[v.name].leave(v);
    if (!stack.length) return close();
    $('.dps-search input').value = top().q;
    draw();
  }
  function close(tell = true) {
    clearTimeout(showTimer);
    shown = null;
    stack = []; asking = null;
    root.classList.remove('open');
    if (tell) post('housingClose');
  }

  function ask(says, yes, fn) {
    asking = { yes: fn };
    $('.dps-confirm').innerHTML = `<p class="says">${esc(says)}</p>
      <div class="dps-buttons"><span class="dps-button lead" data-a="yes">${esc(yes)}</span><span class="dps-button" data-a="no">Back</span></div>`;
    draw();
  }
  function answer(yes) {
    const a = asking;
    asking = null;
    draw();
    if (yes && a) a.yes();
  }

  // says: why the field was sent back, shown beside its name until the form is sent again
  function focusField(v, key, says) {
    v.wrong = says ? { key, says } : null;
    v.at =Math.max(0, views[v.name].fields(v).findIndex((f) => f.key === key));
    draw();
  }

  function drawForm(v, V) {
    const fields = V.fields(v);
    v.at = Math.min(v.at || 0, fields.length - 1);
    $('.dps-form').innerHTML = fields.map((f, i) => {
      const on = i === v.at ? ' typing' : '';
      if (f.choices) {
        const c = f.choices.find((x) => x[0] === v.values[f.key]) || f.choices[0];
        return `<div class="dps-field${on}" data-i="${i}"><span class="name">${esc(f.name)}</span><div class="box">${esc(c[1])}<i>&lsaquo; &rsaquo;</i></div></div>`;
      }
      return `<label class="dps-field${on}" data-i="${i}"><span class="name">${esc(f.name)}${v.wrong && v.wrong.key === f.key ? `<b>${esc(v.wrong.says)}</b>` : ''}</span><input data-key="${f.key}" maxlength="${f.max}" value="${esc(v.values[f.key])}" /></label>`;
    }).join('');
    const f = fields[v.at];
    const input = !f.choices && $(`.dps-form input[data-key="${f.key}"]`);
    if (input) { input.focus(); input.setSelectionRange(input.value.length, input.value.length); }
    else if (document.activeElement) document.activeElement.blur();
  }

  function drawCards(v, V) {
    const rows = rowsOf(v);
    v.focus = Math.min(v.focus, Math.max(0, rows.length - 1));
    const list = $('.dps-cards');
    if (V.search) $('.dps-search b').textContent = `${rows.length}/${V.all(v).length}`;
    if (!rows.length) {
      list.classList.remove('more');
      list.innerHTML = `<li class="dps-card empty"><div class="who"><div class="label">${esc(V.none || 'Nothing here')}</div></div></li>`;
      return null;
    }
    const show = V.show || SHOW;
    const start = Math.max(0, Math.min(v.focus - 2, rows.length - show));
    list.classList.toggle('more', start + show < rows.length);
    list.innerHTML = rows.slice(start, start + show).map((r, i) => {
      const c = V.card(r);
      return `<li class="dps-card${start + i === v.focus ? ' selected' : ''}${c.off ? ' off' : ''}" data-i="${start + i}">
        <div class="who"><div class="label">${esc(c.label)}</div>${c.line ? `<div class="line">${esc(c.line)}</div>` : ''}</div>
        ${c.tag ? `<span class="tag${c.tag[1] ? ' on' : ''}">${esc(c.tag[0])}</span>` : ''}</li>`;
    }).join('');
    return rows[v.focus];
  }

  function drawInfo(info) {
    const box = $('.dps-info');
    if (!info) { box.style.display = 'none'; return; }
    box.style.display = '';
    box.innerHTML = `
      <header class="dps-title"><span class="mark"></span><div>
        <p class="eyebrow">${esc(info.eyebrow)}</p><h2>${esc(info.title)}</h2>
      </div></header>
      <dl>${info.facts.filter((f) => f[1]).map((f) => `<div><dt>${f[0]}</dt><dd>${f[1]}</dd></div>`).join('')}</dl>
      ${info.says ? `<p class="says">${esc(info.says)}</p>` : ''}`;
  }

  function draw() {
    const v = top();
    if (!v) return;
    const V = views[v.name];
    $('.eyebrow').textContent = V.eyebrow(v);
    $('h2').textContent = V.title(v);
    root.classList.toggle('has-search', !!V.search);
    root.classList.toggle('has-form', !!V.fields);
    root.classList.toggle('long-names', v.name === 'interiors');
    root.classList.toggle('checking', v.name === 'check');
    root.classList.toggle('asking', !!asking);
    // the steps of what is being made: numbered, the one in hand marked, the ones not needed crossed out
    const steps = V.steps && V.steps(v);
    let n = 0;
    $('.dps-steps').innerHTML = (steps || []).map((s) => (s.skip
      ? `<li class="skip">${esc(s.name)}</li>`
      : `<li${s.now ? ' class="now"' : ''}><b>${++n}</b>${esc(s.name)}</li>`)).join('');
    $('.dps-hints').innerHTML = (asking ? [['Enter', 'Yes'], BACK] : V.hints(v))
      .map((h) => `<div class="dps-hint">${h[0].split(' ').map((k) => `<kbd>${esc(k)}</kbd>`).join('')}<span>${esc(h[1])}</span></div>`).join('');
    if (V.fields) { drawForm(v, V); drawPhotos(v.photos); return drawInfo(null); }
    const row = drawCards(v, V);
    if (v.name === 'shells') look(row);
    drawInfo(V.info && (row || v.name === 'home') ? V.info(row, v) : null);
    root.classList.toggle('no-info', !V.info);
    drawPhotos(V.photos && row && !asking ? V.photos(row, v) : null);
    const input = $('.dps-search input');
    if (V.search) { input.placeholder = V.search; if (!asking) input.focus(); }
    else if (document.activeElement) document.activeElement.blur();
  }

  function move(by) {
    const v = top();
    if (!v || asking) return;
    const V = views[v.name];
    if (V.fields) { const n = V.fields(v).length; v.at = (v.at + by + n) % n; return draw(); }
    const n = rowsOf(v).length;
    if (n) { v.focus = (v.focus + by + n) % n; draw(); }
  }
  // Left and right: the shell type, or the choice in a form field. False when the key is not ours.
  function side(by) {
    const v = top(), V = views[v.name];
    if (V.side) { V.side(v, by); return true; }
    if (!V.fields) return false;
    const f = V.fields(v)[v.at];
    if (!f.choices) return false;
    const at = f.choices.findIndex((c) => c[0] === v.values[f.key]);
    v.values[f.key] = f.choices[(at + by + f.choices.length) % f.choices.length][0];
    draw();
    return true;
  }
  function enter(i) {
    const v = top();
    if (!v) return;
    if (asking) return answer(true);
    const V = views[v.name];
    if (V.fields) return V.submit(v);
    const row = rowsOf(v)[i === undefined ? v.focus : i];
    if (row) V.enter(row, v);
  }

  window.addEventListener('message', (e) => {
    const d = e.data || {};
    if (d.action === 'dpsHousing') {
      me = d.me || { can: {} }; homes = d.homes || []; here = d.here || {}; types = d.types || [];
      marked = d.marked || {}; apartments = d.apartments || []; park = d.park || [];
      stack = []; asking = null;
      root.classList.add('open');
      lines = Array.isArray(d.lines) ? {} : d.lines || {};
      go('parts');
      // back from drawing: on with the place being made, or once more at its land
      if (d.resume && WHAT[d.resume.what]) {
        made = Object.assign(made || {}, { what: d.resume.what });
        if (d.resume.at) resumeAt(d.resume.at, d.resume.set);
        else {
          go('what');
          go('lot', { what: d.resume.what });
          if (d.resume.room) openInteriors(d.resume.what, null, d.resume.room, d.resume.use, d.resume.again);
        }
      } else if (d.resume && d.resume.garage) {
        go('home', { id: d.resume.garage });
        go('doors', { id: d.resume.garage });
        openInteriors(null, d.resume.garage, d.resume.room, d.resume.use);
      }
    } else if (d.action === 'dpsHousingMade') {
      made = null;
    } else if (d.action === 'dpsHousingClose') {
      if (root.classList.contains('open')) close(false);
    } else if (d.action === 'dpsShellDims') {
      const s = shells.find((x) => x.model === d.model);
      if (s) { s.dims = d.dims; if (top() && top().name === 'shells') draw(); }
    }
  });

  root.addEventListener('input', (e) => {
    const v = top();
    if (!v) return;
    const key = e.target.dataset.key;
    if (!key) { v.q = e.target.value.trim().toLowerCase(); v.focus = 0; return draw(); }
    const f = views[v.name].fields(v).find((x) => x.key === key);
    if (f.digits) e.target.value = e.target.value.replace(/\D/g, '');
    v.values[key] = e.target.value;
  });
  root.addEventListener('click', (e) => {
    const b = e.target.closest('.dps-button');
    if (b) return answer(b.dataset.a === 'yes');
    if (asking) return;
    const c = e.target.closest('.dps-card[data-i]');
    if (c) return enter(+c.dataset.i);
    const f = e.target.closest('.dps-form .dps-field');
    if (f && top().at !== +f.dataset.i) { top().at = +f.dataset.i; draw(); }
  });
  root.addEventListener('wheel', (e) => move(e.deltaY > 0 ? 1 : -1));

  // Dragging on the game side looks around inside the shell.
  let held = false, dx = 0, dy = 0, lookTimer = null;
  root.addEventListener('mousedown', (e) => {
    if (e.target.classList.contains('dps-look') && top() && top().name === 'shells') { held = true; e.target.classList.add('held'); e.preventDefault(); }
  });
  window.addEventListener('mouseup', () => {
    if (!held) return;
    held = false;
    $('.dps-look').classList.remove('held');
    $('.dps-search input').focus();
  });
  window.addEventListener('mousemove', (e) => {
    if (!held) return;
    dx += e.movementX; dy += e.movementY;
    if (lookTimer) return;
    lookTimer = setTimeout(() => { post('dpsPickerLook', { dx, dy }); dx = 0; dy = 0; lookTimer = null; }, 30);
  });
  window.addEventListener('keydown', (e) => {
    if (!root.classList.contains('open')) return;
    const k = { ArrowDown: () => move(1), ArrowUp: () => move(-1), Tab: () => move(e.shiftKey ? -1 : 1),
      ArrowRight: () => !!asking || side(1), ArrowLeft: () => !!asking || side(-1),
      Enter: () => enter(), Escape: () => back() }[e.key];
    if (!k) return;
    if (k() !== false) e.preventDefault();
  });
})();
