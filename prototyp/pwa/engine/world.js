// Inkora Weltgenerator: baut eine Karte aus ihren Daten (Pack-JSON). Enthält keine Inhalte.
// Läuft im Browser und in Node. Ausgabe: Höhen, Sperren, Farben, Würfel-Listen, Sammelbares, Tiere.
(function (root) {
'use strict';
const S_ = .5, N = 96, W = 3;
let SEED = 11;
const hash = (x, z, s = 0) => {
  let h = Math.imul(x | 0, 374761393) ^ Math.imul(z | 0, 668265263) ^ Math.imul(SEED + s, 982451653);
  h = Math.imul(h ^ (h >>> 13), 1274126177); h ^= h >>> 16;
  return (h >>> 0) / 4294967295;
};
const sm = t => t * t * (3 - 2 * t);
const vn = (x, z, s = 0) => {
  const xi = Math.floor(x), zi = Math.floor(z), fx = sm(x - xi), fz = sm(z - zi);
  const a = hash(xi, zi, s), b = hash(xi + 1, zi, s), c = hash(xi, zi + 1, s), d = hash(xi + 1, zi + 1, s);
  return a + (b - a) * fx + (c - a) * fz + (a - b - c + d) * fx * fz;
};
const fbm = (x, z, s = 0) => (vn(x / 14, z / 14, s) + vn(x / 7, z / 7, s) * .5 + vn(x / 3.5, z / 3.5, s) * .25) / 1.75;
const idx = (i, k) => i * N + k;
const wx = i => (i - N / 2) * S_ + S_ / 2;
const cell = x => Math.floor(x / S_ + N / 2);
const HALF = N * S_ / 2;
const C = {
  grass: [0x6f9a3c, 0x7aa444, 0x66903a, 0x80a84a, 0x74983e], dry: [0x9aa04a, 0xa8a452], moss: [0x4e7a32, 0x557f36, 0x48702e],
  dirt: [0x7a5832, 0x86613a], path: [0x9a7a4c, 0xa6845a, 0x8e6e44], stone: 0x6e6a64,
  sand: [0xcdb47a, 0xd6be84], mud: [0x6e5a3a, 0x7a6440], water: [0x2f6aa8, 0x3574b2, 0x2b64a0], trunk: [0x5a3a20, 0x4e321c],
  leaf: [0x2e6a2a, 0x377a30, 0x3f8636, 0x285e26, 0x468e3a], darkleaf: [0x1f4e22, 0x26592a, 0x2c6430, 0x1a4420, 0x336e34],
  field: [0x8a6234, 0x6e4c28], wheat: [0xd8b84a, 0xc8a83e, 0xe2c45a], reed: [0x9aa04a, 0x7a8a3a, 0xc0b060],
  wall: [0xb08a5a, 0x9c784c, 0xbc9664], straw: [0xc6a24e, 0xb8963e], sign: 0x7a5430, signboard: 0xc8a466,
  door: 0x4a2e16, rock: [0x8a8680, 0x76726c, 0x9a958e], berry: 0xb02838, apple: 0xc8282a, capRed: 0xc03028, capDot: 0xf0e8d8, plank: [0x7a5a36, 0x6a4c2c]
};
const pick = (v, s) => Array.isArray(v) ? v[Math.floor(s * v.length) % v.length] : v;
const OPP = { east: 'west', west: 'east', north: 'south', south: 'north' };
const exitInfo = side => {
  const m = N / 2, far = N - 1;
  const edge = { east: [far, m], west: [0, m], south: [m, far], north: [m, 0] }[side];
  const inward = { east: [-1, 0], west: [1, 0], south: [0, -1], north: [0, 1] }[side];
  return { side, ei: edge[0], ek: edge[1], di: inward[0], dk: inward[1],
    spawn: { x: wx(edge[0] + inward[0] * 9), z: wx(edge[1] + inward[1] * 9) },
    sign: { x: wx(edge[0] + inward[0] * 5) + (inward[1] ? 2 : 0), z: wx(edge[1] + inward[1] * 5) + (inward[0] ? 2 : 0) } };
};
const inCorridor = (i, k, ex) => ex.di ? Math.abs(k - ex.ek) <= 3 : Math.abs(i - ex.ei) <= 3;
const distToSeg = (px, pz, ax, az, bx, bz) => {
  const vx = bx - ax, vz = bz - az, t = Math.max(0, Math.min(1, ((px - ax) * vx + (pz - az) * vz) / (vx * vx + vz * vz)));
  return Math.hypot(px - ax - vx * t, pz - az - vz * t);
};

// def: Kartendaten, deren veränderliche Werte bereits aufgelöst sind (siehe core.resolveMap)
function genMap(def) {
  SEED = def.seed;
  const F = def.features || [], of = t => F.filter(f => f.type === t);
  const H = new Int32Array(N * N), blocked = new Uint8Array(N * N), topCol = new Int32Array(N * N), isPath = new Uint8Array(N * N);
  const ground = [], props = [], canopy = [], apples = [], sheepSpawn = [], deerSpawn = [], items = [], treesAt = [];
  const p = (x, y, z, c) => props.push([x, y, z, c]);
  const exits = (def.exits || []).map(e => Object.assign(exitInfo(e.side), { to: e.to }));
  for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
    const x = wx(i), z = wx(k), d = Math.hypot(x, z) / HALF;
    H[idx(i, k)] = Math.floor((1.6 + fbm(x, z) * 3.2 + d * d * 2.2) / S_);
  }
  for (const ex of exits) {
    const ax = wx(ex.ei), az = wx(ex.ek);
    for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
      const d = distToSeg(wx(i), wx(k), ax, az, 0, 0);
      if (d < 1.1) { isPath[idx(i, k)] = 1; H[idx(i, k)] = Math.max(H[idx(i, k)], W + 2); }
      else if (d < 2.4) H[idx(i, k)] = Math.max(H[idx(i, k)], W + 1);
    }
  }
  // Geländeformen in der Reihenfolge der Daten
  for (const f of F) {
    if (f.type === 'plateau') {
      const ph = Math.max(W + (f.minAbove || 2), H[idx(cell(f.x), cell(f.z))]);
      for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
        const dv = Math.hypot(wx(i) - f.x, wx(k) - f.z);
        if (dv < f.blend) H[idx(i, k)] = dv < f.r ? ph : Math.round((H[idx(i, k)] + ph) / 2);
      }
    }
    if (f.type === 'pond') {
      for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
        if (isPath[idx(i, k)]) continue;
        const dp = Math.hypot(wx(i) - f.x, (wx(k) - f.z) * (f.scaleZ || 1));
        if (dp < f.basin) H[idx(i, k)] = Math.min(H[idx(i, k)], W + 1);
        if (dp < f.r) H[idx(i, k)] = W - 1 - (dp < f.r * .58 ? 1 : 0);
        else if (dp < f.ring) H[idx(i, k)] = W;
      }
    }
    if (f.type === 'lake') {
      for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
        if (isPath[idx(i, k)]) continue;
        const x = wx(i), z = wx(k), e = Math.hypot((x - f.x) / f.rx, (z - f.z) / f.rz) + (fbm(x * 3, z * 3, 4) - .5) * .25;
        if (e < 1) H[idx(i, k)] = Math.min(H[idx(i, k)], e < .6 ? W - 3 : e < .85 ? W - 2 : W - 1);
        else if (e < 1.25) H[idx(i, k)] = Math.min(H[idx(i, k)], W + 1);
      }
    }
    if (f.type === 'flat') {
      for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) if (Math.hypot(wx(i) - f.x, wx(k) - f.z) < f.r) H[idx(i, k)] = W + f.height;
    }
    if (f.type === 'pool') {
      for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
        const dp = Math.hypot(wx(i) - f.x, wx(k) - f.z);
        if (dp < f.flat) H[idx(i, k)] = W + 1;
        if (f.r > 0 && dp < f.r) H[idx(i, k)] = W - 1 - (dp < f.r * .55 ? 1 : 0);
        else if (dp < f.ring) H[idx(i, k)] = W;
      }
    }
  }
  // Glätten: zwischen Landfeldern höchstens 1 m Stufe, damit man überall wieder herauskommt
  for (let pass = 0; pass < 24; pass++) {
    let ch = 0;
    for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
      const n = idx(i, k); if (H[n] < W) continue;
      let mn = 1e9;
      for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) { if (!a && !b) continue; const ii = i + a, kk = k + b; if (ii < 0 || kk < 0 || ii >= N || kk >= N) continue; const h2 = H[idx(ii, kk)]; if (h2 >= W && h2 < mn) mn = h2; }
      if (mn < 1e9 && H[n] > mn + 2) { H[n] = mn + 2; ch++; }
    }
    if (!ch) break;
  }
  const hAt = (i, k) => (i < 0 || k < 0 || i >= N || k >= N) ? 0 : H[idx(i, k)];
  const topY = (x, z) => (hAt(cell(x), cell(z)) + 1) * S_;
  const block = (x0, z0, x1, z1) => { for (let i = cell(x0); i <= cell(x1); i++) for (let k = cell(z0); k <= cell(z1); k++) if (i >= 0 && k >= 0 && i < N && k < N) blocked[idx(i, k)] = 1; };
  for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
    if (i > 1 && k > 1 && i < N - 2 && k < N - 2) continue;
    if (!exits.some(ex => inCorridor(i, k, ex))) blocked[idx(i, k)] = 1;
  }
  const FIELDS = of('field');
  const inField = (x, z) => FIELDS.find(f => x > f.x - f.w / 2 && x < f.x + f.w / 2 && z > f.z - f.d / 2 && z < f.z + f.d / 2);
  const nearPath = (x, z, r) => exits.some(ex => distToSeg(x, z, wx(ex.ei), wx(ex.ek), 0, 0) < r);
  const dryPond = (x, z) => of('pond').some(f => { const dp = Math.hypot(x - f.x, (z - f.z) * (f.scaleZ || 1)); return dp >= f.r && dp < f.ring; })
    || of('pool').some(f => { const dp = Math.hypot(x - f.x, z - f.z); return dp >= f.r && dp < f.ring; });
  const groundCol = def.ground === 'moss' ? 'moss' : 'grass';
  for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
    const h = H[idx(i, k)], x = wx(i), z = wx(k);
    const edge = i === 0 || k === 0 || i === N - 1 || k === N - 1;
    const lo = edge ? 0 : Math.min(h, hAt(i + 1, k), hAt(i - 1, k), hAt(i, k + 1), hAt(i, k - 1)) - 1;
    const f = inField(x, z);
    let top;
    if (h <= W && dryPond(x, z)) top = pick(C.mud, hash(i, k, 1));
    else if (h <= W) top = pick(C.sand, hash(i, k, 1));
    else if (isPath[idx(i, k)] && hash(i, k, 3) > .08) top = pick(C.path, hash(i, k, 1));
    else if (f) top = C.field[k & 1];
    else if (groundCol === 'moss') top = pick(C.moss, hash(i, k, 1));
    else top = fbm(x * 2, z * 2, 9) > .62 ? pick(C.dry, hash(i, k, 1)) : pick(C.grass, hash(i, k, 1));
    topCol[idx(i, k)] = top;
    for (let y = Math.max(0, lo); y <= h; y++) ground.push([x, y * S_ + S_ / 2, z, y === h ? top : (y >= h - 3 ? pick(C.dirt, hash(i, y, k)) : C.stone)]);
    if (h < W) {
      if (!blocked[idx(i, k)]) blocked[idx(i, k)] = 2;
      topCol[idx(i, k)] = pick(C.water, hash(i, k, 2));
      for (let y = edge ? h + 1 : W; y <= W; y++) ground.push([x, y * S_ + S_ / 2 - .12, z, topCol[idx(i, k)]]);
    }
    if (f && h > W && (k & 1) === 0 && hash(i, k, 8) > 1 - f.wheat * .85)
      for (let a = 0; a < 2; a++) p(x - .125 + a * .25, (h + 1) * S_ + .125 + (hash(i + a, k, 4) > .5 ? .25 : 0), z, pick(C.wheat, hash(i, k + a, 5)));
  }
  for (const ex of exits) {
    const x = ex.sign.x, z = ex.sign.z, y = topY(x, z);
    for (let l = 0; l < 7; l++) p(x, y + l * .25 + .125, z, C.sign);
    for (let a = -2; a <= 2; a++) for (let b = 0; b < 2; b++) p(x + (ex.di ? 0 : a * .25), y + 1.25 + b * .25 + .125, z + (ex.di ? a * .25 : 0), C.signboard);
    block(x - .3, z - .3, x + .3, z + .3);
  }
  for (const hu of of('hut')) {
    const nx = Math.round(hu.w / .25), nz = Math.round(hu.d / .25), x0 = hu.x - hu.w / 2, z0 = hu.z - hu.d / 2, y0 = topY(hu.x, hu.z);
    for (let i = 0; i < nx; i++) for (let k = 0; k < nz; k++) {
      if (!(i === 0 || k === 0 || i === nx - 1 || k === nz - 1)) continue;
      for (let l = 0; l < 9; l++) {
        const door = k === nz - 1 && Math.abs(i - nx / 2 + .5) < 1.5 && l < 7;
        p(x0 + i * .25 + .125, y0 + l * .25 + .125, z0 + k * .25 + .125, door ? C.door : pick(C.wall, hash(i, l, k)));
      }
    }
    const layers = Math.ceil(nz / 2) + 1;
    for (let l = 0; l < layers; l++) for (let i = -2; i < nx + 2; i++) for (let k = l - 2; k <= nz + 1 - l; k++)
      if (k === l - 2 || k === nz + 1 - l || l === layers - 1 || i === -2 || i === nx + 1)
        p(x0 + i * .25 + .125, y0 + 2.25 + l * .25 + .125, z0 + k * .25 + .125, pick(C.straw, hash(i, l, k + 50)));
    block(x0, z0, x0 + hu.w - .01, z0 + hu.d - .01);
    for (let i = cell(x0); i <= cell(x0 + hu.w - .01); i++) for (let k = cell(z0); k <= cell(z0 + hu.d - .01); k++) topCol[idx(i, k)] = 0xb8963e;
  }
  for (const j of of('jetty')) for (let a = 0; a < j.len; a++) for (let b = 0; b < j.width; b++) p(j.x + b * .25, W * S_ + S_ + .06, j.z + a * .25, pick(C.plank, (a + b) & 1));
  for (const sp of of('spring')) {
    const sx = sp.x, sz = sp.z, y = topY(sx, sz);
    for (let a = -3; a <= 2; a++) for (let c = -3; c <= 2; c++) {
      const r = Math.hypot(a + .5, c + .5);
      if (r > 3.2) continue;
      if (r > 1.6) p(sx + a * .25 + .125, y + .125 + (hash(a, c, 77) > .6 ? .25 : 0), sz + c * .25 + .125, pick(C.rock, hash(a, c, 78)));
      else p(sx + a * .25 + .125, y + .06, sz + c * .25 + .125, pick(C.water, hash(a, c, 79)));
    }
    block(sx - .7, sz - .7, sx + .7, sz + .7);
    for (let i = cell(sx - .7); i <= cell(sx + .7); i++) for (let k = cell(sz - .7); k <= cell(sz + .7); k++) topCol[idx(i, k)] = 0x3574b2;
    for (let s = 1; s < (sp.ditch || 0); s++) {
      const gx = sx + .7 + s * .25, gz = sz - s * .12, gy = topY(gx, gz);
      p(gx, gy - .1, gz, sp.wet ? pick(C.water, hash(s, 0, 80)) : pick(C.dirt, hash(s, 0, 81)));
    }
  }
  const T = def.trees || {};
  const treeAt = (x, z, big, dark) => {
    const base = topY(x, z), th = big ? 2.2 + hash(x * 7, z * 7, 1) : 1.6, leaves = dark ? C.darkleaf : C.leaf;
    for (let l = 0; l * .25 < th; l++) for (let a = 0; a < 2; a++) for (let b = 0; b < 2; b++)
      p(x - .125 + a * .25, base + l * .25 + .125, z - .125 + b * .25, pick(C.trunk, a));
    const R = big ? 1.3 + hash(x, z, 2) * .45 : 1.0, cy = base + th + R * .55, n = Math.ceil(R / .25);
    for (let a = -n; a <= n; a++) for (let b = -n; b <= n; b++) for (let c = -n; c <= n; c++) {
      const r = Math.hypot(a, b * 1.25, c) * .25;
      if (r > R || r < R - .3) continue;
      if (hash(a * 13 + x * 31, c * 17 + z * 29, b + 40) > .86) continue;
      const shade = b > 1 ? 4 : b < -1 ? 3 : Math.floor(hash(a, b, c + x) * 3);
      canopy.push([x + a * .25, cy + b * .25, z + c * .25, leaves[shade]]);
    }
    block(x - .3, z - .3, x + .3, z + .3);
    topCol[idx(cell(x), cell(z))] = leaves[1];
    treesAt.push([x, z]);
  };
  const keep = def.keepClear || [], zones = def.clearZones || [];
  const inZone = (list, x, z) => list.some(c => Math.hypot(x - c.x, z - c.z) < c.r);
  const keepFree = (x, z) => nearPath(x, z, 2.4) || exits.some(ex => Math.hypot(x - ex.spawn.x, z - ex.spawn.z) < 3) || keep.some(([a, b]) => Math.hypot(x - a, z - b) < 2.2) || inZone(zones, x, z);
  const IT = def.items || {};
  const appleN = IT.apple ? IT.apple.count : 0;
  for (let i = 4; i < N - 4; i += 4) for (let k = 4; k < N - 4; k += 4) {
    const x = wx(i) + (hash(i, k, 30) - .5) * 1.4, z = wx(k) + (hash(i, k, 31) - .5) * 1.4;
    if (hAt(cell(x), cell(z)) <= W + 1 || inField(x, z) || keepFree(x, z)) continue;
    if (inZone(T.clear || [], x, z)) continue;
    const forest = fbm(x, z, 5);
    const chance = forest > T.threshold ? T.hi : T.lo;
    if (hash(i, k, 32) > chance || blocked[idx(cell(x), cell(z))]) continue;
    treeAt(x, z, T.big === 'always' || forest > (T.bigAbove !== undefined ? T.bigAbove : .58), !!T.dark);
    if (hash(i, k, 33) > (IT.apple ? IT.apple.chance : 1) && apples.length < appleN) {
      const off = IT.apple.offset || 2.2;
      const ax = x + (hash(i, k, 34) > .5 ? off : -off), az = z + 1.2;
      if (!blocked[idx(cell(ax), cell(az))] && hAt(cell(ax), cell(az)) > W) apples.push({ x: ax, z: az });
    }
  }
  for (let n = 0; apples.length < appleN && n < 400; n++) {
    const x = (hash(n, 5, 61) - .5) * (N * S_ - 14), z = (hash(n, 6, 61) - .5) * (N * S_ - 14);
    if (blocked[idx(cell(x), cell(z))] || hAt(cell(x), cell(z)) <= W || inField(x, z)) continue;
    apples.push({ x, z });
  }
  const SC = def.scatter || { count: 0 };
  for (let n = 0; n < SC.count; n++) {
    const x = (hash(n, 1, 60) - .5) * (N * S_ - 8), z = (hash(n, 2, 60) - .5) * (N * S_ - 8);
    if (blocked[idx(cell(x), cell(z))] || hAt(cell(x), cell(z)) <= W || inField(x, z) || keepFree(x, z)) continue;
    if (inZone(SC.avoid || [], x, z)) continue;
    const y = topY(x, z);
    if (SC.mushrooms && n % 2 === 0) {
      for (let m = 0; m < 3; m++) { const mx = x + (m - 1) * .5, mz = z + (m & 1) * .4; p(mx, y + .125, mz, 0xe8dcc4); p(mx, y + .375, mz, C.capRed); p(mx + .25, y + .375, mz, hash(n, m, 7) > .5 ? C.capDot : C.capRed); }
      continue;
    }
    const rock = n % 3 === 0;
    for (let a = -2; a <= 1; a++) for (let b = 0; b < (rock ? 3 : 2); b++) for (let c = -2; c <= 1; c++) {
      if (Math.hypot(a + .5, b * 1.4, c + .5) > (rock ? 2.4 : 2.2) || hash(a + n, b, c + n) > .9) continue;
      const berry = !rock && b === 1 && hash(a, n, c) > .6;
      p(x + a * .25 + .125, y + b * .25 + .125, z + c * .25 + .125, rock ? pick(C.rock, hash(a, b + n, c)) : berry ? C.berry : C.leaf[1 + (b & 1)]);
    }
    if (rock) block(x - .4, z - .4, x + .4, z + .4);
  }
  if (def.reeds) {
    for (let i = 2; i < N - 2; i++) for (let k = 2; k < N - 2; k++) {
      if (H[idx(i, k)] !== W || hash(i, k, 90) > .35) continue;
      if (![[1, 0], [-1, 0], [0, 1], [0, -1]].some(([a, b]) => hAt(i + a, k + b) < W)) continue;
      const x = wx(i), z = wx(k), y = topY(x, z), hgt = 2 + Math.floor(hash(i, k, 91) * 4);
      for (let l = 0; l < hgt; l++) p(x + (hash(i, k, 92) - .5) * .25, y + l * .25 + .125, z, pick(C.reed, l === hgt - 1 ? .99 : hash(i, l, k)));
    }
  }
  // Sammelbares
  const okSpot = (x, z) => { const i = cell(x), k = cell(z); return i > 2 && k > 2 && i < N - 3 && k < N - 3 && !blocked[idx(i, k)] && hAt(i, k) >= W && !inField(x, z) && !items.some(it => Math.hypot(it.x - x, it.z - z) < 1.2); };
  apples.forEach((a, n) => items.push({ id: 'a' + n, kind: 'apple', x: a.x, z: a.z }));
  const woodN = IT.wood ? IT.wood.count : 0;
  for (let n = 0, t = 0; n < woodN && t < 200; t++) {
    const tr = treesAt[Math.floor(hash(t, 9, 95) * treesAt.length)]; if (!tr) break;
    const x = tr[0] + (hash(t, 1, 96) - .5) * 2.4, z = tr[1] + 1 + hash(t, 2, 96) * .8;
    if (!okSpot(x, z) || hAt(cell(x), cell(z)) <= W) continue;
    items.push({ id: 'w' + n, kind: 'wood', x, z }); n++;
  }
  if (IT.shore) {
    const want = IT.shore, nR = want.reed || 0, nS = want.shell || 0;
    let r = 0, sh = 0;
    for (let t = 0; t < 4000 && (r < nR || sh < nS); t++) {
      const i = 4 + Math.floor(hash(t, 3, 97) * (N - 8)), k = 4 + Math.floor(hash(t, 4, 97) * (N - 8));
      if (H[idx(i, k)] < W || H[idx(i, k)] > W + 1 || blocked[idx(i, k)]) continue;
      if (![[1, 0], [-1, 0], [0, 1], [0, -1], [2, 0], [-2, 0], [0, 2], [0, -2]].some(([a, b]) => hAt(i + a, k + b) < W)) continue;
      const x = wx(i), z = wx(k); if (!okSpot(x, z)) continue;
      if (sh < nS && t % 3 === 0) items.push({ id: 's' + sh++, kind: 'shell', x, z });
      else if (r < nR) items.push({ id: 'r' + r++, kind: 'reed', x, z });
    }
  }
  for (const s of IT.spots || []) items.push({ id: s.id, kind: s.kind, x: s.x, z: s.z });
  // Weitere Sammelstellen aus dem Pack: { kind, count, near: 'trees'|'water'|'field'|'any' }
  (IT.forage || []).forEach((fo, fi) => {
    const want = fo.count | 0; let got = 0;
    for (let t = 0; got < want && t < 600; t++) {
      let x, z;
      if (fo.near === 'trees' && treesAt.length) { const tr = treesAt[Math.floor(hash(t, fi, 120) * treesAt.length)]; x = tr[0] + (hash(t, 1, 121 + fi) - .5) * 3; z = tr[1] + (hash(t, 2, 121 + fi) - .5) * 3; }
      else if (fo.near === 'field' && FIELDS.length) { const fd = FIELDS[Math.floor(hash(t, fi, 122) * FIELDS.length)]; x = fd.x + (hash(t, 1, 123 + fi) - .5) * (fd.w + 2); z = fd.z + (hash(t, 2, 123 + fi) < .5 ? -1 : 1) * (fd.d / 2 + .8); }
      else { x = (hash(t, 1, 124 + fi) - .5) * (N * S_ - 10); z = (hash(t, 2, 124 + fi) - .5) * (N * S_ - 10); }
      if (!okSpot(x, z) || hAt(cell(x), cell(z)) <= W) continue;
      if (fo.near === 'water' && ![[2, 0], [-2, 0], [0, 2], [0, -2], [3, 0], [-3, 0], [0, 3], [0, -3]].some(([a, b]) => hAt(cell(x) + a, cell(z) + b) < W)) continue;
      items.push({ id: 'f' + fi + '_' + got, kind: fo.kind, x, z }); got++;
    }
  });
  for (const it of items) it.y = topY(it.x, it.z) + .125;
  for (const a of def.animals || []) {
    if (a.kind === 'sheep') for (let n = 0; n < a.count; n++) sheepSpawn.push({ x: a.x + (hash(n, 3, 70) - .5) * a.w, z: a.z + (hash(n, 4, 70) - .5) * a.d, lamb: n === a.lambIndex });
    if (a.kind === 'deer') for (let n = 0; n < a.count; n++) deerSpawn.push({ x: a.spots[n][0], z: a.spots[n][1] });
  }
  return { id: def.id, def, H, blocked, topCol, ground, props, canopy, items, exits, sheepSpawn, deerSpawn, hAt, topY };
}

const World = { S: S_, N, W, HALF, C, idx, wx, cell, exitInfo, inCorridor, OPP, genMap };
if (typeof module !== 'undefined' && module.exports) module.exports = World; else root.InkoraWorld = World;
})(typeof self !== 'undefined' ? self : this);
