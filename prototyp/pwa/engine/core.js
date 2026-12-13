// Inkora Kern v1: spielt Story-Packs ab. Enthält keine Inhalte (keine Namen, keine Texte, keine Orte).
// Läuft im Browser (global InkoraCore) und in Node (require).
(function (root) {
'use strict';
const API = 1;
let PK = null;                       // aktives Pack
const CH = {}, SPK = {}, MAPS = {};  // Figuren, Sprecher (Figuren + Objekte mit Dialogen), Karten

// ---------- Pack laden ----------
function usePack(pack) {
  if (!pack || pack.api !== API) throw new Error('Pack passt nicht zu dieser Version (API ' + (pack && pack.api) + ', erwartet ' + API + ').');
  PK = pack;
  for (const k of Object.keys(CH)) delete CH[k];
  for (const k of Object.keys(SPK)) delete SPK[k];
  for (const k of Object.keys(MAPS)) delete MAPS[k];
  for (const c of pack.characters) { CH[c.id] = c; SPK[c.id] = { name: c.name, dialogs: c.dialogs || [], gifts: c.gifts || [] }; }
  for (const [id, d] of Object.entries(pack.story.dialogs || {})) SPK[id] = { name: d.name, dialogs: d.dialogs, gifts: d.gifts || [] };
  for (const m of pack.maps) MAPS[m.id] = m;
  return pack;
}
const pack = () => PK;
const days = () => PK.cycle.days;

// ---------- Zustand ----------
function newState() {
  const st = PK.start, inv = {};
  for (const id of Object.keys(PK.items)) inv[id] = (st.inventory && st.inventory[id]) || 0;
  const taken = {}; for (const m of PK.maps) taken[m.id] = [];
  return { v: PK.saveVersion || 1, pack: PK.id, map: st.map, x: st.x, z: st.z, food: st.food, water: st.water, inv, hours: PK.cycle.startHour, day: 1,
    flags: {}, chron: [], mem: [], bond: {}, visited: [st.map], taken, gone: [], cycleDone: false, nightToast: 0, faint: 0 };
}
const clock = S => { if (S.hours >= 24) return 'Mitternacht'; const h = Math.floor(S.hours) % 24, m = Math.floor((S.hours % 1) * 60); return String(h).padStart(2, '0') + ':' + String(m).padStart(2, '0'); };
const countText = (S, id) => { const it = PK.items[id], n = S.inv[id] || 0; return n === 0 ? (it.none || 'kein ' + it.name) : n === 1 ? (it.one || 'ein ' + it.name) : n + ' ' + (it.plural || it.name); };
const fill = (S, t) => String(t).replace(/\{count:(\w+)\}/g, (_, id) => countText(S, id)).replace(/\{n:(\w+)\}/g, (_, id) => S.inv[id] || 0);
const chron = (S, text) => { S.chron.push({ day: S.day, t: clock(S), text: fill(S, text) }); return S.chron.length - 1; };
const dec = (S, k, v) => { S.flags[k] = v; S.flags[k + 'Day'] = S.day; S.flags[k + 'Hour'] = S.hours; };
const elapsed = (S, k) => (S.day - S.flags[k + 'Day']) * 24 + S.hours - S.flags[k + 'Hour'];
const isSet = v => v !== undefined && v !== false && v !== null;

// ---------- Bedingungen ----------
// Ein Objekt = alle Schlüssel müssen gelten. Eine Liste = alle Einträge müssen gelten.
function C(S, c) {
  if (!c) return true;
  if (Array.isArray(c)) { for (const x of c) if (!C(S, x)) return false; return true; }
  const f = S.flags;
  if ('flag' in c) {
    const v = f[c.flag];
    if ('is' in c) { if (v !== c.is) return false; }
    else if ('not' in c) { if (v === c.not) return false; }
    else if ('in' in c) { if (!c.in.includes(v)) return false; }
    else if ('notIn' in c) { if (c.notIn.includes(v)) return false; }
    else if (c.set === false) { if (isSet(v)) return false; }
    else if (!isSet(v)) return false;
  }
  if ('day' in c) { const d = c.day; if (typeof d === 'number' ? S.day !== d : ((d.min !== undefined && S.day < d.min) || (d.max !== undefined && S.day > d.max))) return false; }
  if ('hour' in c) { const h = c.hour; if ((h.min !== undefined && S.hours < h.min) || (h.max !== undefined && S.hours >= h.max)) return false; }
  if ('since' in c) { const s = c.since; if (!isSet(f[s.flag])) return false; if (s.days !== undefined && S.day < f[s.flag + 'Day'] + s.days) return false; if (s.hours !== undefined && elapsed(S, s.flag) < s.hours) return false; }
  if ('until' in c) { const s = c.until; if (!isSet(f[s.flag])) return false; if (S.day > f[s.flag + 'Day'] + s.days) return false; }
  if ('within' in c) { const s = c.within; if (!isSet(f[s.flag]) || elapsed(S, s.flag) >= s.hours) return false; }
  if ('have' in c) { for (const [id, n] of Object.entries(c.have)) if ((S.inv[id] || 0) < n) return false; }
  if ('lacks' in c) { if ((S.inv[c.lacks] || 0) > 0) return false; }
  if ('met' in c) { if (!isSet(f[c.met + 'Met'])) return false; }
  if ('map' in c) { if (S.map !== c.map) return false; }
  if ('cycle' in c) { if ((c.cycle === 'open') === S.cycleDone) return false; }
  if ('pred' in c) { const p = PK.story.predicates[c.pred]; if (!p) throw new Error('Unbekanntes Prädikat: ' + c.pred); if (!C(S, p)) return false; }
  if ('notPred' in c) { if (C(S, PK.story.predicates[c.notPred])) return false; }
  if ('any' in c) { if (!c.any.some(x => C(S, x))) return false; }
  if ('all' in c) { if (!C(S, c.all)) return false; }
  if ('unless' in c) { if (C(S, c.unless)) return false; }
  return true;
}
// Wert mit Auswahlliste: [{when, value}, …, {value}] → erster passender Wert
const isPick = v => Array.isArray(v) && v.length > 0 && v[0] !== null && typeof v[0] === 'object' && 'value' in v[0];
function val(S, v) { if (!isPick(v)) return v; for (const e of v) if (C(S, e.when)) return e.value; return undefined; }

// ---------- Wirkungen ----------
function E(S, list) {
  for (const e of list || []) {
    if (e.when && !C(S, e.when)) continue;
    if (e.set) for (const [k, v] of Object.entries(e.set)) S.flags[k] = v;
    if (e.setIf) for (const [k, cond] of Object.entries(e.setIf)) S.flags[k] = C(S, cond);
    if (e.decide) for (const [k, v] of Object.entries(e.decide)) dec(S, k, v);
    if (e.unset) for (const k of e.unset) delete S.flags[k];
    if (e.give) for (const [id, n] of Object.entries(e.give)) S.inv[id] = Math.max(0, (S.inv[id] || 0) + n);
    if (e.food) S.food = Math.max(0, Math.min(100, S.food + e.food));
    if (e.water) S.water = Math.max(0, Math.min(100, S.water + e.water));
    if (e.hours) S.hours += e.hours;
    if (e.meet) { dec(S, e.meet + 'Met', true); S.bond[e.meet] = 1; }
    if (e.bond) S.bond[e.bond] = 1;
    if (e.chron) chron(S, e.chron);
    if (e.remember) remember(S, Object.assign({}, e.remember, { text: fill(S, e.remember.text) }));
    if (e.done) done(S, e.done);
    if (e.score) { let pts = 0; for (const p of e.score.parts) if (C(S, p.when)) pts += p.points; for (const [min, v] of e.score.ranks) if (pts >= min) { S.flags[e.score.flag] = v; break; } }
  }
}

// ---------- Erinnerung ----------
function remember(S, m) {
  const id = m.id || ('m' + S.mem.length + '-' + S.day);
  let e = S.mem.find(x => x.id === id);
  if (!e) { const mp = m.map || S.map; e = { id, day: S.day, t: clock(S), where: MAPS[mp] ? MAPS[mp].name : mp, map: mp, x: m.x !== undefined ? m.x : S.x, z: m.z !== undefined ? m.z : S.z }; S.mem.push(e); }
  Object.assign(e, { text: m.text, vague: m.vague || PK.story.vagueDefault || '…', persons: m.persons || e.persons || [], task: !!m.task, done: false, ink: 1 });
  if (m.ref !== undefined) e.ref = m.ref;
  return e;
}
const done = (S, id) => { const e = S.mem.find(m => m.id === id); if (e) e.done = true; };
const memText = e => e.ink >= .5 ? e.text : e.vague;
const forgotten = e => e.ink < .25;
function refreshMemory(S, x, z, persons) {
  const back = [];
  for (const p of persons) S.bond[p] = 1;
  for (const e of S.mem) {
    if (e.ink >= 1) continue;
    const place = e.map === S.map && Math.hypot(e.x - x, e.z - z) < 6;
    const person = e.persons.some(p => persons.includes(p));
    if (place || person) { if (e.ink < .5) back.push(e); e.ink = 1; }
  }
  return back;
}
const nameOf = (S, id) => !CH[id] ? id : (S.bond[id] || 0) >= .3 ? CH[id].name : (CH[id].stranger || CH[id].name);
const met = (S, id) => isSet(S.flags[id + 'Met']);
function woodNeed(S) {
  const F = PK.fire, base = F.perDay[Math.min(S.day, F.perDay.length) - 1];
  let n = base; for (const m of F.mods || []) if (C(S, m.when)) n += m.add;
  return Math.max(0, n);
}

// ---------- Wer und was ist wo ----------
function npcsFor(S, mapId) {
  const out = [];
  for (const c of PK.characters) for (const a of c.appear || []) {
    if (a.map !== mapId || !C(S, a.when)) continue;
    out.push({ id: c.id, x: a.x, z: a.z, pose: val(S, a.pose) || '', follow: a.follow ? C(S, a.follow) : false });
    break;
  }
  return out;
}
function objectsFor(S, mapId) {
  const m = MAPS[mapId], out = [];
  for (const o of (m && m.objects) || []) if (C(S, o.when)) out.push({ kind: o.id, model: o.model || 'none', x: o.x, z: o.z, def: o });
  return out;
}
// Kartendaten mit aufgelösten Werten für den Weltgenerator
function resolveMap(S, mapId) {
  const m = MAPS[mapId], vars = {};
  for (const [k, v] of Object.entries(m.vars || {})) vars[k] = val(S, v);
  const R = v => typeof v === 'string' && v[0] === '@' ? vars[v.slice(1)] : val(S, v);
  const deep = o => { const r = {}; for (const [k, v] of Object.entries(o)) r[k] = R(v); return r; };
  return Object.assign({}, m, {
    features: (m.features || []).map(deep),
    animals: (m.animals || []).map(deep),
    items: m.items ? Object.assign({}, m.items, { forage: (m.items.forage || []).map(deep) }) : m.items
  });
}

// ---------- Gespräche ----------
// Laufzeit-Knoten wie bisher: { who, text, choices:[{label, need(S), go(S)}], dilemma, offer, scene }
const R = (who, text, mem) => ({ who, text, mem: mem || null });
const bye = { label: '', go: () => null, bye: true };
function textOf(S, t) { if (typeof t === 'string') return fill(S, t); for (const e of t) if (C(S, e.when)) return fill(S, e.text); return ''; }
function makeChoice(S, who, ch) {
  return { label: ch.label, scene: ch.scene || null,
    need: ch.need ? (S2 => C(S2, ch.need)) : null,
    go: S2 => { E(S2, ch.do); if (!ch.result) return null; return R(ch.result.who || who, fill(S2, ch.result.text), ch.result.mem || null); } };
}
function gifts(S, id) { const sp = SPK[id]; return (sp && sp.gifts || []).filter(g => C(S, g.when)).map(g => makeChoice(S, sp.name, g)); }
function talk(S, id) {
  const sp = SPK[id]; if (!sp) return null;
  for (const n of sp.dialogs) {
    if (!C(S, n.when)) continue;
    const who = n.who || sp.name;
    const choices = (n.choices || []).map(ch => makeChoice(S, who, ch));
    if (n.kind === 'chat' || !n.kind) { choices.push(...gifts(S, id)); choices.push(Object.assign({}, bye, { label: PK.story.byeLabel || 'Weiter' })); }
    return { id: n.id, who, text: textOf(S, n.text), choices, dilemma: n.kind === 'dilemma', offer: n.kind === 'offer' || n.kind === 'intro', scene: n.scene || null };
  }
  return null;
}
function markFor(S, id) {
  const n = talk(S, id);
  if (!n) return '';
  if (n.dilemma || n.offer) return '!';
  if (n.choices && n.choices.some(c => !c.bye && (!c.need || c.need(S)))) return '?';
  return '';
}
// Eine Wahl treffen: neue Erinnerungen werden an die neue Tatsache gekoppelt
function choose(S, c) {
  const cLen = S.chron.length, mLen = S.mem.length, nx = c.go(S);
  if (S.chron.length > cLen) { const ref = S.chron.length - 1; for (let i = mLen; i < S.mem.length; i++) if (S.mem[i].ref === undefined) S.mem[i].ref = ref; if (nx && nx.mem) nx.ref = ref; }
  return nx;
}
function keepResult(S, n, persons) { if (!n || !n.mem) return null; return remember(S, { text: n.mem[0], vague: n.mem[1], persons, ref: n.ref }); }
// Objekt benutzen: liefert, was die Oberfläche tun soll
function useObject(S, def) {
  const u = def.use || {};
  if (u.sleep) {
    if (S.hours < (u.sleep.minHour || 0)) return { toast: u.sleep.early };
    if (u.sleep.before && C(S, u.sleep.before.when)) return { talk: u.sleep.before.talk, thenSleep: true };
    return { sleep: true };
  }
  if (u.talk) return { talk: u.talk, as: u.as || u.talk };
  const cLen = S.chron.length;
  E(S, u.do);
  const out = {};
  if (u.toast) out.toast = fill(S, u.toast);
  if (u.result) { out.node = R(u.result.who || def.name || '', fill(S, u.result.text), u.result.mem || null); if (S.chron.length > cLen) out.node.ref = S.chron.length - 1; }
  else if (S.chron.length > cLen && u.remember) remember(S, Object.assign({ ref: S.chron.length - 1 }, u.remember));
  out.changed = !!(u.do && u.do.length);
  return out;
}
function useItem(S, id) {
  const u = PK.items[id] && PK.items[id].use;
  if (!u || !C(S, u.when) || (S.inv[id] || 0) < 1) return false;
  const cLen = S.chron.length, mLen = S.mem.length;
  E(S, u.do);
  if (S.chron.length > cLen) for (let i = mLen; i < S.mem.length; i++) if (S.mem[i].ref === undefined) S.mem[i].ref = S.chron.length - 1;
  return true;
}

// ---------- Schlaf, Ohnmacht ----------
function sleep(S, collapsed) {
  const st = PK.story, N = PK.needs, F = PK.fire;
  for (const rule of st.onSleep || []) if (C(S, rule.when)) E(S, rule.do);
  const need = woodNeed(S), warm = !collapsed && (S.inv[F.item] || 0) >= need;
  S.food = Math.max(0, S.food - N.food.night); S.water = Math.max(0, S.water - N.water.night);
  if (warm) S.inv[F.item] -= need;
  else {
    if (!collapsed) S.inv[F.item] = 0;
    S.food = Math.max(0, S.food - F.cold.food); S.water = Math.max(0, S.water - F.cold.water);
    const ref = chron(S, collapsed ? F.cold.chronCollapsed : F.cold.chron);
    const wasSick = isSet(S.flags[N.sickFlag]);
    remember(S, { id: 'kalt' + S.day, text: wasSick ? F.cold.rememberAgain : F.cold.remember, vague: F.cold.vague, map: PK.bed.map, x: PK.bed.x, z: PK.bed.z, ref });
    S.flags[N.sickFlag] = true;
  }
  for (const e of S.mem) e.ink = Math.max(.1, e.ink - .2);
  for (const p of Object.keys(S.bond)) S.bond[p] = Math.max(0, S.bond[p] - .25);
  for (const k of Object.keys(S.taken)) S.taken[k] = [];
  const ending = !S.cycleDone && S.day >= days();
  if (ending) { S.hours = 24; for (const rule of st.onCycleEnd || []) if (C(S, rule.when)) E(S, rule.do); S.cycleDone = true; }
  S.day++; S.hours = PK.cycle.startHour; S.map = PK.bed.map; S.x = PK.bed.x; S.z = PK.bed.z; S.nightToast = 0; S.faint = 0;
  for (const rule of st.onDayStart || []) if (C(S, rule.when)) E(S, rule.do);
  return { result: ending ? 'mirror' : 'day', warm };
}
function faint(S, what) {
  const f = PK.needs.faint;
  const ref = chron(S, f.chron.replace('{what}', what));
  remember(S, { text: f.remember, vague: f.vague, map: PK.bed.map, x: PK.bed.x, z: PK.bed.z, ref });
  S.hours = Math.min(23.5, S.hours + f.hours); S.food = Math.max(S.food, f.min); S.water = Math.max(S.water, f.min); S.faint = 0;
  S.map = PK.bed.map; S.x = PK.bed.x; S.z = PK.bed.z;
  for (const [id, n] of Object.entries(f.lose || {})) S.inv[id] = Math.max(0, (S.inv[id] || 0) - n);
}

// ---------- Spiegel ----------
function mirrorRows(S) { return S.chron.map((c, i) => { const m = S.mem.filter(e => e.ref === i).sort((a, b) => (a.task ? 1 : 0) - (b.task ? 1 : 0))[0]; return { fact: c, mem: m || null }; }); }
function fates(S) { const out = []; for (const g of PK.story.epilogue.fates) for (const e of g) if (C(S, e.when)) { if (e.text) out.push(fill(S, e.text)); break; } return out; }
function voices(S) {
  const out = [];
  for (const c of PK.characters) {
    if (!c.remembers || !C(S, c.remembers.if)) continue;
    for (const l of c.remembers.lines) if (C(S, l.when)) { out.push({ id: c.id, name: c.name, text: l.text ? fill(S, l.text) : null }); break; }
  }
  return out;
}
const selfRows = () => PK.story.epilogue.self || [];

// ---------- Szenen ----------
const scene = id => (PK.story.scenes[id] || []).slice();
function dayScene(S) { const d = PK.story.day; return { dream: d.dreams[S.day] || null, line: d.lines[S.day] || null, tour: S.day === days() && !S.cycleDone ? (d.tour || []) : [] }; }
function trigger(S, mapId, visibleIds) {
  for (const t of PK.story.triggers || []) {
    if (t.map !== mapId || S.flags[t.once] || !C(S, t.when)) continue;
    if (t.visible && !visibleIds.includes(t.visible)) continue;
    return t;
  }
  return null;
}
const stepOk = (S, st) => !st.when || C(S, st.when);

const Core = { API, usePack, pack, days, newState, clock, chron, dec, C, val, E, fill, remember, done, memText, forgotten, refreshMemory, nameOf, met, woodNeed,
  npcsFor, objectsFor, resolveMap, R, talk, markFor, choose, keepResult, useObject, useItem, sleep, faint, mirrorRows, fates, voices, selfRows, scene, dayScene, trigger, stepOk, isSet };
if (typeof module !== 'undefined' && module.exports) module.exports = Core; else root.InkoraCore = Core;
})(typeof self !== 'undefined' ? self : this);
