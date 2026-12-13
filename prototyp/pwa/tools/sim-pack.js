#!/usr/bin/env node
// Spielt ein Pack viele Male mit zufälligen Entscheidungen durch (ohne Grafik).
// Prüft: keine Abstürze, jeder Zyklus endet, Spiegel/Schicksale/Stimmen lassen sich bauen.
// Aufruf: node tools/sim-pack.js packs/inkora [Durchläufe]
'use strict';
const fs = require('fs'), path = require('path');
const Core = require('../engine/core.js');
const dir = process.argv[2] || 'packs/inkora', RUNS = +(process.argv[3] || 300);
const rd = f => JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8'));
const pack = rd('pack.json');
pack.maps = pack.files.maps.map(rd);
pack.characters = (pack.files.characters || []).map(rd);
pack.story = Object.assign({ predicates: rd(pack.files.predicates) }, pack.files.story ? rd(pack.files.story) : {});
Core.usePack(pack);

let seed = 1; const rnd = () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; // mulberry32
const pick = a => a[Math.floor(rnd() * a.length)];
const stats = { runs: 0, errors: 0, choices: {}, fates: {} };

function talkThrough(S, id, as) {
  let n = Core.talk(S, id), guard = 0;
  while (n && n.choices && guard++ < 12) {
    const ok = n.choices.filter(c => !c.need || Core.C(S, c.need));
    if (!ok.length) break;
    const c = pick(ok); stats.choices[(n.id || id) + ' → ' + c.label] = (stats.choices[(n.id || id) + ' → ' + c.label] || 0) + 1;
    n = Core.choose(S, c);
  }
  if (n && n.mem) Core.keepResult(S, n, as ? [as] : []);
}

for (let r = 0; r < RUNS; r++) {
  seed = r * 7919 + 1;
  try {
    const S = Core.newState();
    for (let guard = 0; guard < 400 && !S.cycleDone; guard++) {
      const m = pick(pack.maps); S.map = m.id;
      const roll = rnd();
      if (roll < .45) { const npcs = Core.npcsFor(S, m.id); if (npcs.length) { const n = pick(npcs); talkThrough(S, n.id, n.id); } }
      else if (roll < .7) { const objs = Core.objectsFor(S, m.id).filter(o => o.def.use); if (objs.length) { const o = pick(objs); const out = Core.useObject(S, o.def); if (out.talk) talkThrough(S, out.talk, out.as); if (out.node && out.node.mem) Core.keepResult(S, out.node, []); } }
      else if (roll < .85) { for (const id of Object.keys(pack.items)) if (rnd() < .5) S.inv[id] = (S.inv[id] || 0) + 1; for (const id of Object.keys(pack.items)) if (pack.items[id].use && rnd() < .2) Core.useItem(S, id); }
      else { S.hours += 1 + rnd() * 3; S.food = Math.max(20, S.food); S.water = Math.max(20, S.water); }
      Core.refreshMemory(S, 0, 0, Core.npcsFor(S, m.id).map(n => n.id));
      if (S.hours >= (pack.cycle.darkHour || 19)) {
        const bed = pack.maps.find(x => x.id === pack.bed.map).objects.find(o => o.use && o.use.sleep);
        const out = bed ? Core.useObject(S, bed.def || bed) : { sleep: true };
        if (out.talk) talkThrough(S, out.talk, out.as);
        Core.sleep(S, S.hours >= 24);
      }
    }
    if (!S.cycleDone) throw new Error('Zyklus endet nicht (Tag ' + S.day + ', ' + S.hours.toFixed(1) + ' Uhr, Karte ' + S.map + ')');
    Core.mirrorRows(S); Core.voices(S); Core.selfRows();
    for (const f of Core.fates(S)) { const k = (f.id || '') + ':' + (f.state || f.text || ''); stats.fates[k] = (stats.fates[k] || 0) + 1; }
    stats.runs++;
  } catch (e) { stats.errors++; if (stats.errors <= 5) console.log('✗ Durchlauf ' + r + ': ' + (e.stack || e).toString().split('\n').slice(0, 3).join(' | ')); }
}
const never = [];
for (const c of pack.characters) for (const n of c.dialogs || []) for (const ch of n.choices || []) if (!stats.choices[n.id + ' → ' + ch.label]) never.push(n.id + ' → ' + ch.label);
console.log(stats.runs + ' von ' + RUNS + ' Durchläufen ohne Fehler, ' + Object.keys(stats.choices).length + ' verschiedene Wahlen getroffen.');
if (never.length) console.log('Nie gewählt (' + never.length + '): ' + never.slice(0, 12).join(' · ') + (never.length > 12 ? ' …' : ''));
process.exit(stats.errors ? 1 : 0);
