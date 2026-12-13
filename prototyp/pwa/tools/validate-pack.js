#!/usr/bin/env node
// Prüft ein Story-Pack, bevor es im Spiel landet.
// Aufruf: node tools/validate-pack.js packs/inkora
// Fehler (✗) brechen ab, Hinweise (!) nicht.
'use strict';
const fs = require('fs'), path = require('path');
const World = require('../engine/world.js');
const Core = require('../engine/core.js');

const dir = process.argv[2] || 'packs/inkora';
const errors = [], warnings = [];
const err = (where, msg) => errors.push(where + ': ' + msg);
const warn = (where, msg) => warnings.push(where + ': ' + msg);

// ---------- Laden ----------
function readJson(f) {
  try { return JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8')); }
  catch (e) { err(f, 'kann nicht gelesen werden (' + e.message + ')'); return null; }
}
const pack = readJson('pack.json');
if (!pack) finish();
if (pack.api !== Core.API) err('pack.json', 'api ' + pack.api + ' passt nicht zur Engine (api ' + Core.API + ')');
for (const k of ['id', 'name', 'saveVersion', 'files', 'start', 'cycle', 'bed', 'items', 'needs'])
  if (pack[k] === undefined) err('pack.json', 'Feld „' + k + '“ fehlt');
if (!/^[a-z0-9-]+$/.test(pack.id || '')) err('pack.json', 'id darf nur a-z, 0-9 und - enthalten');
pack.maps = (pack.files.maps || []).map(readJson).filter(Boolean);
pack.characters = (pack.files.characters || []).map(readJson).filter(Boolean);
pack.story = Object.assign({ predicates: readJson(pack.files.predicates) || {} }, pack.files.story ? readJson(pack.files.story) || {} : {});
pack.book = pack.files.book ? readJson(pack.files.book) : null;
if (errors.length) finish();

const MAPS = {}, CHARS = {};
for (const m of pack.maps) { if (MAPS[m.id]) err('maps', 'Karte ' + m.id + ' doppelt'); MAPS[m.id] = m; }
for (const c of pack.characters) { if (CHARS[c.id]) err('characters', 'Figur ' + c.id + ' doppelt'); CHARS[c.id] = c; }
const ITEMS = pack.items || {};
const PREDS = pack.story.predicates || {};
const SCENES = pack.story.scenes || {};
const STORY_DIALOGS = pack.story.dialogs || {};

// ---------- Bekannte Schlüssel ----------
const COND = new Set(['flag', 'is', 'not', 'in', 'notIn', 'set', 'day', 'hour', 'since', 'until', 'within', 'have', 'lacks', 'met', 'map', 'cycle', 'pred', 'notPred', 'any', 'all', 'unless']);
const EFFECT = new Set(['when', 'set', 'setIf', 'decide', 'unset', 'give', 'food', 'water', 'hours', 'meet', 'bond', 'chron', 'remember', 'done', 'score']);

function checkCond(where, c) {
  if (c === undefined || c === null) return;
  if (Array.isArray(c)) { c.forEach((x, i) => checkCond(where, x)); return; }
  if (typeof c !== 'object') { err(where, 'Bedingung ist kein Objekt: ' + JSON.stringify(c)); return; }
  for (const k of Object.keys(c)) if (!COND.has(k)) err(where, 'unbekannter Bedingungsschlüssel „' + k + '“');
  if (c.pred && !PREDS[c.pred]) err(where, 'unbekanntes Prädikat „' + c.pred + '“');
  if (c.notPred && !PREDS[c.notPred]) err(where, 'unbekanntes Prädikat „' + c.notPred + '“');
  if (c.map && !MAPS[c.map]) err(where, 'unbekannte Karte „' + c.map + '“');
  if (c.met && !CHARS[c.met]) err(where, 'unbekannte Figur „' + c.met + '“');
  if (c.have) for (const id of Object.keys(c.have)) if (!ITEMS[id]) err(where, 'unbekannter Gegenstand „' + id + '“');
  if (c.lacks && !ITEMS[c.lacks]) err(where, 'unbekannter Gegenstand „' + c.lacks + '“');
  for (const k of ['any', 'all', 'unless']) if (c[k]) checkCond(where, c[k]);
}
function checkEffects(where, list) {
  if (!list) return;
  if (!Array.isArray(list)) { err(where, 'Wirkungen müssen eine Liste sein'); return; }
  for (const e of list) {
    for (const k of Object.keys(e)) if (!EFFECT.has(k)) err(where, 'unbekannte Wirkung „' + k + '“');
    if (e.when) checkCond(where, e.when);
    if (e.setIf) for (const c of Object.values(e.setIf)) checkCond(where, c);
    if (e.give) for (const id of Object.keys(e.give)) if (!ITEMS[id]) err(where, 'unbekannter Gegenstand „' + id + '“');
    if (e.meet && !CHARS[e.meet]) err(where, 'unbekannte Figur „' + e.meet + '“');
    if (e.bond && !CHARS[e.bond]) err(where, 'unbekannte Figur „' + e.bond + '“');
    if (e.remember && typeof e.remember.text !== 'string') err(where, 'remember ohne Text');
    if (e.score) for (const p of e.score.parts || []) checkCond(where, p.when);
  }
}
// Wertelisten [{when,value},…,{value}]
function checkPick(where, v) {
  if (Array.isArray(v) && v.length && typeof v[0] === 'object' && v[0] && 'value' in v[0]) {
    for (const o of v) if (o.when) checkCond(where, o.when);
    if (v[v.length - 1].when) warn(where, 'Auswahlliste ohne Rückfallwert am Ende');
  }
}
const talkable = id => !!(CHARS[id] || STORY_DIALOGS[id]);
function checkScene(where, id) { if (!SCENES[id]) err(where, 'unbekannte Szene „' + id + '“'); }

// ---------- Prädikate ----------
for (const [id, c] of Object.entries(PREDS)) checkCond('predicates/' + id, c);

// ---------- Gegenstände ----------
for (const [id, it] of Object.entries(ITEMS)) {
  const w = 'items/' + id;
  if (!it.name) err(w, 'name fehlt');
  if (it.mark && !/^#[0-9a-f]{6}$/i.test(it.mark)) err(w, 'mark muss eine Farbe #rrggbb sein');
  if (it.mapWhen) checkCond(w, it.mapWhen);
  if (it.use) checkEffects(w + '/use', it.use.do);
}
for (const id of (pack.hud && pack.hud.eatOrder) || []) if (!ITEMS[id] || !ITEMS[id].food) err('hud.eatOrder', '„' + id + '“ ist keine Nahrung');
for (const id of (pack.hud && pack.hud.main) || []) if (!ITEMS[id]) err('hud.main', 'unbekannter Gegenstand „' + id + '“');
for (const e of (pack.hud && pack.hud.extra) || []) { if (e.item && !ITEMS[e.item]) err('hud.extra', 'unbekannter Gegenstand „' + e.item + '“'); if (e.when) checkCond('hud.extra', e.when); }
for (const s of (pack.hud && pack.hud.status) || []) { checkCond('hud.status', s.when); if (s.useItem && !(ITEMS[s.useItem] && ITEMS[s.useItem].use)) err('hud.status', 'Gegenstand „' + s.useItem + '“ hat kein use'); }
if (pack.fire && !ITEMS[pack.fire.item]) err('fire', 'unbekannter Gegenstand „' + pack.fire.item + '“');
for (const id of Object.keys((pack.start && pack.start.inventory) || {})) if (!ITEMS[id]) err('start.inventory', 'unbekannter Gegenstand „' + id + '“');
if (!MAPS[pack.start.map]) err('start', 'unbekannte Karte „' + pack.start.map + '“');
if (!MAPS[pack.bed.map]) err('bed', 'unbekannte Karte „' + pack.bed.map + '“');

// ---------- Figuren ----------
for (const c of pack.characters) {
  const w = 'characters/' + c.id;
  for (const k of ['name', 'look']) if (!c[k]) err(w, k + ' fehlt');
  for (const a of c.appear || []) { if (!MAPS[a.map]) err(w + '/appear', 'unbekannte Karte „' + a.map + '“'); checkCond(w + '/appear', a.when); checkPick(w + '/appear.pose', a.pose); if (a.follow) checkCond(w + '/appear.follow', a.follow); }
  if (c.pale) checkCond(w + '/pale', c.pale);
  if (c.seenFlag) checkCond(w + '/seenFlag', c.seenFlag.when);
  checkDialogs(w, c.dialogs || []);
  if (c.remembers) { checkCond(w + '/remembers', c.remembers.if); for (const l of c.remembers.lines || []) checkCond(w + '/remembers', l.when); }
}
function checkDialogs(w, nodes) {
  const ids = new Set();
  for (const n of nodes) {
    const wn = w + '/' + (n.id || '?');
    if (!n.id) err(wn, 'Dialog ohne id');
    if (ids.has(n.id)) err(wn, 'Dialog-id doppelt'); ids.add(n.id);
    if (!['intro', 'offer', 'dilemma', 'chat', undefined].includes(n.kind)) err(wn, 'unbekannte Art „' + n.kind + '“');
    checkCond(wn, n.when);
    if (n.scene) checkScene(wn, n.scene.id);
    for (const ch of n.choices || []) {
      const wc = wn + '/„' + ch.label + '“';
      if (!ch.label) err(wn, 'Wahl ohne label');
      if (ch.need) checkCond(wc, ch.need);
      checkEffects(wc, ch.do);
      if (ch.scene) checkScene(wc, ch.scene);
      if (ch.result && ch.result.who && !CHARS[ch.result.who] && typeof ch.result.who !== 'string') err(wc, 'result.who ungültig');
    }
    if (n.kind === 'dilemma' && (n.choices || []).length < 2) warn(wn, 'Dilemma mit weniger als zwei Wahlen');
  }
}
for (const [id, d] of Object.entries(STORY_DIALOGS)) checkDialogs('story/dialogs/' + id, d.dialogs || []);

// ---------- Szenen ----------
const STEP = new Set(['cam', 'zoom', 'dur', 'card', 'sub', 'dream', 'say', 'text', 'walk', 'from', 'to', 'speed', 'follow', 'sfx', 'do', 'talk', 'wait', 'when', 'zoomNow', 'look']);
for (const [id, steps] of Object.entries(SCENES)) {
  const w = 'scenes/' + id;
  if (!Array.isArray(steps)) { err(w, 'Szene muss eine Liste sein'); continue; }
  for (const st of steps) {
    for (const k of Object.keys(st)) if (!STEP.has(k)) err(w, 'unbekannter Schritt „' + k + '“');
    if (st.when) checkCond(w, st.when);
    if (st.do) checkEffects(w, st.do);
    if (st.talk && !talkable(st.talk)) err(w, 'talk mit unbekanntem Gegenüber „' + st.talk + '“');
    if (st.say && typeof st.say === 'string' && !CHARS[st.say] && st.say !== 'player') warn(w, 'say „' + st.say + '“ ist keine Figur (wird als Name angezeigt)');
  }
}
for (const t of pack.story.triggers || []) {
  const w = 'triggers/' + t.scene;
  checkScene(w, t.scene); if (!MAPS[t.map]) err(w, 'unbekannte Karte „' + t.map + '“'); if (!t.once) err(w, 'once-Flag fehlt'); checkCond(w, t.when);
  if (t.visible && !CHARS[t.visible]) err(w, 'visible: unbekannte Figur „' + t.visible + '“');
}
for (const k of ['onSleep', 'onCycleEnd', 'onDayStart']) for (const r of pack.story[k] || []) { checkCond('story/' + k, r.when); checkEffects('story/' + k, r.do); }
for (const k of ['opening', 'mirrorIntro']) if (!SCENES[k]) err('scenes', 'Pflichtszene „' + k + '“ fehlt');

// ---------- Buch „Mehr erfahren“ ----------
if (pack.book) {
  const ids = new Set();
  for (const k of ['title', 'lead', 'lockedText', 'entries']) if (!pack.book[k]) err('book', 'Feld „' + k + '“ fehlt');
  for (const e of pack.book.entries || []) {
    const w = 'book/' + e.id;
    if (ids.has(e.id)) err(w, 'id doppelt'); ids.add(e.id);
    for (const k of ['title', 'question', 'inGame', 'positions']) if (!e[k]) err(w, 'Feld „' + k + '“ fehlt');
    if ((e.positions || []).length < 2) err(w, 'mindestens zwei Positionen nötig (das Buch urteilt nicht)');
    for (const p of e.positions || []) if (!p.who || !p.when || !p.text) err(w, 'Position braucht who, when und text');
    if (!e.read) warn(w, 'keine Quelle zum Weiterlesen');
    checkCond(w, e.seen);
  }
}

// ---------- Karten: Ausgänge und Erreichbarkeit ----------
for (const m of pack.maps) {
  const w = 'maps/' + m.id;
  for (const ex of m.exits || []) {
    if (!MAPS[ex.to]) { err(w, 'Ausgang zu unbekannter Karte „' + ex.to + '“'); continue; }
    const back = (MAPS[ex.to].exits || []).find(e => e.to === m.id);
    if (!back) err(w, 'Ausgang nach ' + ex.to + ' hat keinen Rückweg');
    else if (back.side !== World.OPP[ex.side]) err(w, 'Ausgang ' + ex.side + ' nach ' + ex.to + ' passt nicht zu dessen Seite ' + back.side);
  }
  for (const o of m.objects || []) { checkCond(w + '/' + o.id, o.when); if (o.use) { checkEffects(w + '/' + o.id, o.use.do); if (o.use.talk && !talkable(o.use.talk)) err(w + '/' + o.id, 'talk mit unbekanntem Gegenüber „' + o.use.talk + '“'); if (o.use.sleep && o.use.sleep.before) { checkCond(w + '/' + o.id, o.use.sleep.before.when); if (!talkable(o.use.sleep.before.talk)) err(w + '/' + o.id, 'unbekannter Dialog „' + o.use.sleep.before.talk + '“'); } } if (o.markAs && !talkable(o.markAs)) warn(w + '/' + o.id, 'markAs „' + o.markAs + '“ hat keinen Dialog'); }
  for (const a of m.ambient || []) checkCond(w + '/ambient', a.when);
  for (const fo of (m.items && m.items.forage) || []) { if (!ITEMS[fo.kind]) err(w, 'forage: unbekannter Gegenstand „' + fo.kind + '“'); if (typeof fo.count === 'string' && !(m.vars || {})[fo.count.slice(1)]) err(w, 'forage: unbekannte Variable ' + fo.count); }
  for (const [k, v] of Object.entries(m.vars || {})) checkPick(w + '/vars.' + k, v);
}

// Erreichbarkeit: jede Karte im Startzustand und an jedem Tag erzeugen und prüfen,
// ob Ausgänge, Figuren und Objekte vom Eingang aus zu Fuß erreichbar sind.
Core.usePack(pack);
function reach(M, si, sk) {
  const seen = new Uint8Array(World.N * World.N), q = [[si, sk]];
  seen[World.idx(si, sk)] = 1;
  while (q.length) {
    const [i, k] = q.pop();
    for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const ii = i + a, kk = k + b;
      if (ii < 0 || kk < 0 || ii >= World.N || kk >= World.N) continue;
      const j = World.idx(ii, kk);
      if (seen[j] || M.blocked[j]) continue;
      if (Math.abs(M.H[j] - M.H[World.idx(i, k)]) > 1) continue;
      seen[j] = 1; q.push([ii, kk]);
    }
  }
  return seen;
}
const near = (seen, x, z, r) => { const ci = World.cell(x), ck = World.cell(z); for (let a = -r; a <= r; a++) for (let b = -r; b <= r; b++) { const i = ci + a, k = ck + b; if (i >= 0 && k >= 0 && i < World.N && k < World.N && seen[World.idx(i, k)]) return true; } return false; };
const reported = new Set();
const once = (key, f) => { if (!reported.has(key)) { reported.add(key); f(); } };
for (let day = 1; day <= pack.cycle.days; day++) {
  for (const m of pack.maps) {
    const S = Core.newState(); S.day = day; S.map = m.id;
    let M;
    try { M = World.genMap(Core.resolveMap(S, m.id)); } catch (e) { once('gen' + m.id, () => err('maps/' + m.id, 'Karte lässt sich nicht erzeugen: ' + e.message)); continue; }
    // Startpunkt: Bett, Spielstart oder der erste Ausgang
    let si, sk;
    if (m.id === pack.start.map) { si = World.cell(pack.start.x); sk = World.cell(pack.start.z); }
    else { const ex = M.exits[0]; if (!ex) continue; si = ex.ei; sk = ex.ek; }
    if (M.blocked[World.idx(si, sk)]) { once('start' + m.id, () => err('maps/' + m.id, 'Startpunkt liegt auf einem gesperrten Feld')); continue; }
    const seen = reach(M, si, sk);
    for (const ex of M.exits) if (!near(seen, World.wx(ex.ei), World.wx(ex.ek), 1)) once('ex' + m.id + ex.to, () => err('maps/' + m.id, 'Ausgang nach ' + ex.to + ' ist an Tag ' + day + ' nicht erreichbar'));
    for (const o of m.objects || []) if (!o.noUse && !near(seen, o.x, o.z, 2)) once('o' + m.id + o.id, () => err('maps/' + m.id + '/' + o.id, 'Objekt ist an Tag ' + day + ' nicht erreichbar (' + o.x + ', ' + o.z + ')'));
    for (const c of pack.characters) for (const a of c.appear || []) if (a.map === m.id && !near(seen, a.x, a.z, 2)) once('c' + c.id + m.id + a.x, () => err('characters/' + c.id, 'Platz auf ' + m.id + ' (' + a.x + ', ' + a.z + ') ist an Tag ' + day + ' nicht erreichbar'));
    for (const it of M.items) if (!near(seen, it.x, it.z, 1)) once('i' + m.id + it.kind + it.id, () => warn('maps/' + m.id, it.kind + ' bei (' + it.x.toFixed(1) + ', ' + it.z.toFixed(1) + ') ist an Tag ' + day + ' nicht erreichbar'));
  }
}

finish();
function finish() {
  for (const w of warnings) console.log('! ' + w);
  for (const e of errors) console.log('✗ ' + e);
  console.log(errors.length ? '\n' + errors.length + ' Fehler, ' + warnings.length + ' Hinweise.' : '\nPack „' + (pack && pack.id) + '“ ist in Ordnung (' + warnings.length + ' Hinweise).');
  process.exit(errors.length ? 1 : 0);
}
