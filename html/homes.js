// The starter homes of the house builder, drawn by hand on squares of about 6.5 ft (the 10 ft walls).
// A home fills the shell it is for. Room sizes, halls and closets follow the homes in the game.
//
//   size, floors, beds, baths   the answers this home belongs to
//   f = one entry a floor, the ground floor first:
//     w, h   squares wide and deep. Row 1 is the front
//     r      rooms: name, kind, column, row, wide, deep. 'void' is the opening over the stairs
//     d      doorways, o  walls that are left out: way (0 across, 1 along), column, row, as in shared/plan.lua
//     k      walls left out for an open kitchen, kd  the doorway a closed kitchen gets there
//     st     stairs: column, row, way up
//   or = the same home with another number of bedrooms: which rooms are something else then
(() => {
  const BUILT = [
    { size: 'small', floors: 1, beds: 0, baths: 1, f: [
      { w: 3, h: 2,
        r: [['Living and bed', 'live', 1, 1, 2, 2], ['Kitchen', 'kit', 3, 1, 1, 1], ['Bath', 'bath', 3, 2, 1, 1]],
        d: [[0, 1, 0], [0, 3, 1]], o: [[1, 2, 1]] },
    ] },
    { size: 'medium', floors: 1, beds: 1, baths: 1, f: [
      { w: 4, h: 3,
        r: [['Living', 'live', 1, 1, 2, 2], ['Kitchen', 'kit', 1, 3, 2, 1], ['Hall', 'hall', 3, 1, 1, 1], ['Bath', 'bath', 4, 1, 1, 1], ['Bedroom', 'bed', 3, 2, 2, 2]],
        d: [[0, 1, 0], [0, 3, 1], [1, 3, 1]], o: [[1, 2, 1]], k: [[0, 1, 2], [0, 2, 2]], kd: [0, 1, 2] },
    ] },
    { size: 'medium', floors: 2, beds: 2, baths: 1.5, or: { 1: { 'Bedroom 2': ['Office', 'other'] } }, f: [
      { w: 4, h: 3,
        r: [['Living', 'live', 1, 1, 2, 3], ['', 'hall', 3, 3, 1, 1], ['Kitchen', 'kit', 3, 1, 2, 2], ['Half bath', 'bath', 4, 3, 1, 1]],
        d: [[0, 1, 0], [0, 4, 2]], o: [[1, 2, 3]], k: [[1, 2, 1], [1, 2, 2]], kd: [1, 2, 1], st: [2, 3, 1] },
      { w: 4, h: 3,
        r: [['Main bedroom', 'bed', 1, 1, 2, 2], ['Main bath', 'bath', 1, 3, 1, 1], ['', 'void', 2, 3, 2, 1], ['', 'hall', 4, 3, 1, 1], ['Hall', 'hall', 3, 2, 2, 1], ['Bedroom 2', 'bed', 3, 1, 2, 1]],
        d: [[1, 2, 2], [0, 1, 2], [0, 4, 1]], o: [[1, 3, 3], [0, 4, 2]] },
    ] },
    { size: 'large', floors: 1, beds: 3, baths: 2, or: { 2: { 'Bedroom 3': ['Office', 'other'] } }, f: [
      { w: 7, h: 5,
        r: [['Living', 'live', 1, 1, 3, 3], ['Kitchen and dining', 'kit', 1, 4, 3, 2], ['Hall', 'hall', 4, 3, 3, 1], ['Bath', 'bath', 7, 3, 1, 1], ['Bedroom 2', 'bed', 4, 1, 2, 2],
          ['Bedroom 3', 'bed', 6, 1, 2, 2], ['Main bath', 'bath', 4, 4, 1, 1], ['Walk-in', 'closet', 4, 5, 1, 1], ['Main bedroom', 'bed', 5, 4, 3, 2]],
        d: [[0, 2, 0], [1, 6, 3], [0, 4, 2], [0, 6, 2], [0, 6, 3], [1, 4, 4], [1, 4, 5]], o: [[1, 3, 3]], k: [[0, 1, 3], [0, 2, 3], [0, 3, 3]], kd: [0, 2, 3] },
    ] },
    { size: 'large', floors: 2, beds: 4, baths: 2.5, or: { 3: { 'Bedroom 4': ['Game room', 'other'] } }, f: [
      { w: 7, h: 5,
        r: [['Living', 'live', 1, 1, 4, 3], ['Kitchen and dining', 'kit', 1, 4, 4, 2], ['Family room', 'live', 5, 4, 3, 2], ['Office', 'other', 5, 1, 3, 2], ['Half bath', 'bath', 5, 3, 1, 1], ['Laundry', 'wash', 6, 3, 2, 1]],
        d: [[0, 2, 0], [1, 4, 1], [0, 5, 3], [0, 6, 3]], o: [[1, 4, 4], [1, 4, 5]], k: [[0, 1, 3], [0, 2, 3]], kd: [0, 1, 3], st: [3, 3, 1] },
      { w: 7, h: 5,
        r: [['Main bedroom', 'bed', 3, 1, 3, 2], ['Main bath', 'bath', 1, 1, 2, 1], ['Walk-in', 'closet', 1, 2, 2, 2], ['', 'void', 3, 3, 2, 1], ['Hall', 'hall', 5, 3, 2, 1], ['Bath', 'bath', 7, 3, 1, 1],
          ['Bedroom 3', 'bed', 6, 1, 2, 2], ['Bedroom 2', 'bed', 6, 4, 2, 2], ['Bedroom 4', 'bed', 3, 4, 3, 2], ['Bonus room', 'other', 1, 4, 2, 2]],
        d: [[0, 5, 2], [1, 2, 1], [1, 2, 2], [1, 6, 3], [0, 6, 2], [0, 6, 3], [0, 5, 3], [1, 2, 4]], o: [[1, 4, 3]] },
    ] },
    { size: 'extra_large', floors: 1, beds: 3, baths: 2.5, or: { 2: { 'Bedroom 2': ['Office', 'other'], 'Bedroom 3': ['Bedroom 2', 'bed'] } }, f: [
      { w: 9, h: 7,
        r: [['Living', 'live', 1, 1, 4, 3], ['Dining', 'live', 1, 4, 4, 2], ['Kitchen', 'kit', 1, 6, 4, 2], ['Hall', 'hall', 5, 4, 5, 1], ['Bedroom 2', 'bed', 5, 1, 2, 3], ['Bath', 'bath', 7, 2, 1, 2],
          ['Walk-in', 'closet', 7, 1, 1, 1], ['Bedroom 3', 'bed', 8, 1, 2, 3], ['Main bedroom', 'bed', 7, 5, 3, 3], ['Walk-in', 'closet', 6, 5, 1, 1], ['Main bath', 'bath', 6, 6, 1, 2],
          ['Half bath', 'bath', 5, 5, 1, 1], ['Laundry', 'wash', 5, 6, 1, 2]],
        d: [[0, 2, 0], [0, 5, 3], [0, 7, 3], [1, 7, 1], [0, 8, 3], [0, 8, 4], [1, 6, 5], [1, 6, 6], [0, 5, 4], [1, 4, 6]],
        o: [[0, 1, 3], [0, 2, 3], [0, 3, 3], [0, 4, 3], [1, 4, 4]], k: [[0, 1, 5], [0, 2, 5], [0, 3, 5], [0, 4, 5]], kd: [0, 2, 5] },
    ] },
    { size: 'extra_large', floors: 2, beds: 4, baths: 2.5, or: { 3: { 'Bedroom 4': ['Game room', 'other'] }, 5: { Study: ['Bedroom 5', 'bed'] } }, f: [
      { w: 9, h: 7,
        r: [['Living', 'live', 1, 1, 3, 4], ['Entry', 'hall', 4, 1, 3, 4], ['Office', 'other', 7, 1, 3, 3], ['Hall', 'hall', 7, 4, 3, 1], ['Kitchen', 'kit', 1, 5, 4, 3], ['Dining', 'live', 5, 5, 3, 3],
          ['Half bath', 'bath', 8, 5, 2, 1], ['Laundry', 'wash', 8, 6, 2, 2]],
        d: [[0, 5, 0], [1, 6, 2], [0, 5, 4], [0, 8, 4], [1, 7, 6], [1, 4, 6]],
        o: [[1, 3, 1], [1, 3, 2], [1, 3, 3], [1, 3, 4], [1, 6, 4]], k: [[0, 1, 4], [0, 2, 4], [0, 3, 4]], kd: [0, 2, 4], st: [4, 3, 1] },
      { w: 9, h: 7,
        r: [['Main bedroom', 'bed', 1, 1, 3, 3], ['Study', 'other', 4, 1, 3, 2], ['', 'void', 4, 3, 2, 1], ['', 'hall', 6, 3, 1, 1], ['Bedroom 4', 'bed', 7, 1, 3, 3], ['Main bath', 'bath', 1, 4, 1, 2],
          ['Walk-in', 'closet', 2, 4, 1, 2], ['Landing', 'hall', 3, 4, 7, 2], ['Bedroom 2', 'bed', 1, 6, 3, 2], ['Bath', 'bath', 4, 6, 1, 2], ['Bedroom 3', 'bed', 5, 6, 3, 2], ['Bonus room', 'other', 8, 6, 2, 2]],
        d: [[0, 3, 3], [0, 1, 3], [0, 2, 3], [0, 6, 2], [0, 8, 3], [0, 3, 5], [0, 4, 5], [0, 6, 5], [0, 8, 5]], o: [[0, 6, 3], [1, 5, 3]] },
    ] },
  ];

  const HOMES = BUILT.flatMap((h) => [h, ...Object.entries(h.or || {}).map(([beds, rooms]) => ({
    ...h, beds: Number(beds), f: h.f.map((f) => ({ ...f, r: f.r.map((r) => (rooms[r[0]] ? [...rooms[r[0]], ...r.slice(2)] : r)) })),
  }))]);

  // what is on the floor when nobody has picked anything yet
  const FLOORS = { kit: 'tile_marble_floor', bath: 'tile_hex_white', wash: 'tile_slate_floor', bed: 'fabric_carpet_grey', closet: 'fabric_carpet_grey' };
  const WINDOWS = { live: 1, kit: 1, bed: 1, other: 1 };   // the rooms that get windows
  const SHUT = { bed: 1, bath: 1, closet: 1, wash: 1, other: 1 };   // the rooms that get a door

  const id = (e) => e.join(':');

  ///The walls of one floor: edge -> { a, c, r, s }.
  function wallsOf(f, open) {
    const out = {};
    const set = (a, c, r, s) => { out[id([a, c, r])] = { a, c, r, s }; };
    const doors = [...f.d, ...(!open && f.kd ? [f.kd] : [])];
    f.r.forEach(([, , c0, r0, w, h]) => {
      for (let c = c0; c < c0 + w; c++) { set(0, c, r0 - 1, 'wall'); set(0, c, r0 + h - 1, 'wall'); }
      for (let r = r0; r < r0 + h; r++) { set(1, c0 - 1, r, 'wall'); set(1, c0 + w - 1, r, 'wall'); }
    });
    // one window in the middle of an outside wall, two in a long one
    f.r.forEach(([, kind, c0, r0, w, h]) => {
      if (!WINDOWS[kind]) return;
      const side = (n, edge) => (n < 4 ? [Math.floor((n - 1) / 2)] : [1, n - 2]).forEach((i) => set(...edge(i), 'wallhole'));
      if (r0 === 1) side(w, (i) => [0, c0 + i, 0]);
      if (r0 + h - 1 === f.h) side(w, (i) => [0, c0 + i, f.h]);
      if (c0 === 1) side(h, (i) => [1, 0, r0 + i]);
      if (c0 + w - 1 === f.w) side(h, (i) => [1, f.w, r0 + i]);
    });
    [...f.o, ...(open && f.k ? f.k : [])].forEach((e) => { delete out[id(e)]; });
    doors.forEach((e) => set(...e, 'doorway'));
    return out;
  }

  ///A plan (shared/plan.lua) of a home. looks: the looks for walls, floors and ceilings.
  function make(home, open, looks) {
    const plan = { set: 'kq', walls: [], floors: [], stairs: [], ceilings: [], names: [] };
    home.f.forEach((f, i) => {
      const l = i + 1, steps = {};
      if (f.st) {
        const [c, r, d] = f.st, way = [[0, -1], [1, 0], [0, 1], [-1, 0]][d];
        plan.stairs.push({ l, c, r, d });
        steps[id([c, r])] = steps[id([c + way[0], r + way[1]])] = true;
      }
      const kindAt = (c, r) => (f.r.find(([, , c0, r0, w, h]) => c >= c0 && r >= r0 && c < c0 + w && r < r0 + h) || [])[1];
      Object.values(wallsOf(f, open)).forEach((w) => {
        const piece = { l, ...w, m: looks.wall };
        if (w.s === 'doorway') {
          // every doorway has a frame. The way in, and the rooms that want to be shut, have a door
          const sides = [kindAt(w.c, w.r), w.a === 0 ? kindAt(w.c, w.r + 1) : kindAt(w.c + 1, w.r)];
          piece.e = true;
          if (sides.includes(undefined)) piece.d = 'front'; else if (sides.some((k) => SHUT[k])) piece.d = 'white';
        }
        plan.walls.push(piece);
      });
      f.r.forEach(([name, kind, c0, r0, w, h]) => {
        if (name) plan.names.push({ l, c: c0, r: r0, w, h, n: name });
        for (let c = c0; c < c0 + w; c++) for (let r = r0; r < r0 + h; r++) {
          if (kind !== 'void') plan.floors.push({ l, c, r, m: FLOORS[kind] || looks.floor });
          if (!steps[id([c, r])]) plan.ceilings.push({ l, c, r, m: looks.ceiling });
        }
      });
    });
    return plan;
  }

  window.DpsHomes = { HOMES, make };
})();
