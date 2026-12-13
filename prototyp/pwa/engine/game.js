// Inkora im Browser: Darstellung, Ton, Oberfläche. Alle Inhalte kommen aus dem Pack (packs/<id>/).
(async function () {
'use strict';
const $ = id => document.getElementById(id);
if (!window.THREE) { $('titleMsg').textContent = 'Die Grafik-Bibliothek konnte nicht geladen werden. Bitte mit Internet neu öffnen.'; throw new Error('no three'); }
const Core = window.InkoraCore, World = window.InkoraWorld;
const S_ = World.S, { N, W, HALF, C, idx, wx, cell, exitInfo, inCorridor, OPP } = World;
const S = S_;
// ---------- Pack laden ----------
async function loadPack(base) {
  const get = async f => { const r = await fetch(base + f, { cache: 'no-cache' }); if (!r.ok) throw new Error(f + ' (' + r.status + ')'); return r.json(); };
  const p = await get('pack.json');
  p.maps = await Promise.all(p.files.maps.map(get));
  p.characters = await Promise.all((p.files.characters || []).map(get));
  p.story = Object.assign({ predicates: await get(p.files.predicates) }, p.files.story ? await get(p.files.story) : {});
  p.book = p.files.book ? await get(p.files.book) : null;
  return p;
}
const wantPack = (new URLSearchParams(location.search).get('pack') || 'inkora').replace(/[^a-z0-9-]/g, '');
let PACK;
try { PACK = Core.usePack(await loadPack('packs/' + wantPack + '/')); }
catch (e) { $('titleMsg').textContent = 'Die Geschichte konnte nicht geladen werden: ' + e.message; throw e; }
const DAYS = PACK.cycle.days, HOUR_SEC = PACK.cycle.hourSeconds, SAVE_V = PACK.saveVersion, BED = PACK.bed, ITEMS = PACK.items, NEEDS = PACK.needs, FIRE = PACK.fire;
const MAPS = {}; for (const m of PACK.maps) MAPS[m.id] = m;
const CHAR = {}; for (const c of PACK.characters) CHAR[c.id] = c;
const num = h => typeof h === 'number' ? h : parseInt(String(h).replace('#', ''), 16);
const LOOK = { player: [0x2c5aa8, 0x4a2e16, 0xe6b88c, 0x3a3022, 1, null] };
for (const c of PACK.characters) LOOK[c.id] = [num(c.look.shirt), num(c.look.hair), num(c.look.skin), num(c.look.legs), c.look.scale || 1, c.look.coat ? num(c.look.coat) : null];
const VOICE = {}; for (const c of PACK.characters) if (c.voice) VOICE[c.id] = [c.voice.freq, c.voice.wave];
const { newState, clock, chron, remember, memText, forgotten, refreshMemory, woodNeed, npcsFor, objectsFor, talk, markFor, choose, keepResult, mirrorRows, fates, voices } = Core;
const sick = () => Core.isSet(G.flags[NEEDS.sickFlag]);
const esc = t => String(t).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const md = t => esc(t).replace(/\*\*(.+?)\*\*/g, '<b>$1</b>');
// Titel und Einführung aus dem Pack
document.title = PACK.name + ' – ' + PACK.subtitle;
$('title').querySelector('h1').textContent = PACK.name.toUpperCase();
$('title').querySelector('.sub').textContent = PACK.subtitle;
$('titleMsg').textContent = '';
$('introBody').innerHTML = '<h2>' + esc(PACK.intro.title) + '</h2><p>' + md(PACK.intro.lead) + '</p><ul>' + PACK.intro.points.map(p => '<li>' + md(p) + '</li>').join('') + '</ul>';

// ---------- Speichern ----------
const SAVE_KEY = 'inkora-pwa-save', SET_KEY = 'inkora-pwa-settings';
const store = {
  get(k) { try { return localStorage.getItem(k); } catch (e) { return null; } },
  set(k, v) { try { localStorage.setItem(k, v); return true; } catch (e) { return false; } }
};
let G = null, saveBlocked = false, saveProblem = '';
function loadSave() {
  const raw = store.get(SAVE_KEY);
  if (!raw) return null;
  try {
    const d = JSON.parse(raw);
    if (!d || typeof d !== 'object' || typeof d.v !== 'number') throw new Error('kaputt');
    if (d.pack && d.pack !== PACK.id) { saveBlocked = true; saveProblem = 'Der Spielstand gehört zu einer anderen Geschichte und wurde nicht geladen.'; return null; }
    if (d.v > SAVE_V) { saveBlocked = true; saveProblem = 'Dein Spielstand stammt aus einer neueren Version und wurde nicht geladen. Er bleibt unverändert.'; return null; }
    if (d.v < SAVE_V) { saveBlocked = true; saveProblem = 'Dein Spielstand stammt aus einer älteren Fassung des Spiels. Er bleibt gesichert; bitte beginne neu.'; return null; }
    const base = newState();
    return Object.assign(base, d, { flags: Object.assign({}, d.flags), taken: Object.assign(base.taken, d.taken) });
  } catch (e) { saveBlocked = true; saveProblem = 'Dein Spielstand ist beschädigt und wurde nicht geladen. Er bleibt unverändert gesichert.'; return null; }
}
function save() { if (!G || saveBlocked || inTitle) return; G.x = P.x; G.z = P.z; store.set(SAVE_KEY, JSON.stringify(G)); }
const settings = Object.assign({ music: 55, sfx: 80, shadows: true, marks: true, scenes: true }, (() => { try { return JSON.parse(store.get(SET_KEY)) || {}; } catch (e) { return {}; } })());
const saveSettings = () => store.set(SET_KEY, JSON.stringify(settings));

// ---------- Ton (alles erzeugt, keine Dateien) ----------
const Snd = (() => {
  let ctx = null, master, mus, sfx, amb, noiseBuf, musF, windG, waterG, started = false, nextT = 0, step = 0, ambTimer = 0;
  const env = (g, t, a, peak, d) => { g.gain.setValueAtTime(.0001, t); g.gain.exponentialRampToValueAtTime(Math.max(.0002, peak), t + a); g.gain.exponentialRampToValueAtTime(.0001, t + a + d); };
  const conn = (...n) => { for (let i = 0; i < n.length - 1; i++) n[i].connect(n[i + 1]); };
  function tone(freq, dur, type, peak, dest, t0, slideTo, att = .01) {
    const o = ctx.createOscillator(), g = ctx.createGain(); o.type = type; o.frequency.setValueAtTime(freq, t0);
    if (slideTo) o.frequency.exponentialRampToValueAtTime(slideTo, t0 + dur);
    env(g, t0, att, peak, dur); conn(o, g, dest); o.start(t0); o.stop(t0 + att + dur + .05);
  }
  function noise(dur, type, freq, q, peak, dest, t0) {
    const s = ctx.createBufferSource(); s.buffer = noiseBuf; const f = ctx.createBiquadFilter(); f.type = type; f.frequency.value = freq; f.Q.value = q;
    const g = ctx.createGain(); env(g, t0, .005, peak, dur); conn(s, f, g, dest); s.start(t0, Math.random() * 1.5); s.stop(t0 + dur + .05);
  }
  function loop(type, freq, q, dest) {
    const s = ctx.createBufferSource(); s.buffer = noiseBuf; s.loop = true; const f = ctx.createBiquadFilter(); f.type = type; f.frequency.value = freq; f.Q.value = q;
    const g = ctx.createGain(); g.gain.value = 0; conn(s, f, g, dest); s.start(); return g;
  }
  function apply() { if (!ctx) return; mus.gain.value = settings.music / 100 * .5; sfx.gain.value = settings.sfx / 100; amb.gain.value = settings.sfx / 100 * .8; }
  function unlock() {
    if (!ctx) {
      const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;
      ctx = new AC(); master = ctx.createGain(); master.gain.value = .9; master.connect(ctx.destination);
      mus = ctx.createGain(); musF = ctx.createBiquadFilter(); musF.type = 'lowpass'; musF.frequency.value = 1600; conn(mus, musF, master);
      sfx = ctx.createGain(); sfx.connect(master); amb = ctx.createGain(); amb.connect(master);
      noiseBuf = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate); const ch = noiseBuf.getChannelData(0); for (let i = 0; i < ch.length; i++) ch[i] = Math.random() * 2 - 1;
      windG = loop('bandpass', 450, .8, amb); waterG = loop('lowpass', 700, .5, amb);
      apply();
    }
    if (ctx.state === 'suspended') ctx.resume();
    started = true;
  }
  const KEYS = { fallback: { base: 220, scale: [0, 2, 4, 7, 9], prog: [0, 9, 5, 7] } };
  const hz = (b, s) => b * Math.pow(2, s / 12);
  const mood = { map: '', music: null, night: false, quiet: false, tense: false };
  function schedule() {
    if (!ctx || !started) return;
    const now = ctx.currentTime, spb = mood.tense ? .3 : .34;
    if (nextT < now) nextT = now + .05;
    while (nextT < now + .4) {
      const K = mood.music || KEYS.fallback, bar = Math.floor(step / 16) % 4, s = step % 16, root = K.prog[bar];
      if (!mood.quiet) {
        if (s === 0 || s === 8) tone(hz(K.base / 2, root + (s === 8 ? 7 : 0)), spb * 6, 'triangle', .22, mus, nextT, 0, .04);
        if (mood.tense && s % 4 === 2) tone(hz(K.base / 2, root), spb * .8, 'triangle', .08, mus, nextT, 0, .01);
        const r = ((step * 2654435761) >>> 0) % 1000 / 1000, prob = mood.night ? .22 : .55;
        if (s % 2 === 0 && r < prob) {
          const deg = K.scale[Math.floor(r * 997) % K.scale.length] + (r > .5 ? 12 : 0);
          tone(hz(K.base, root % 12 + deg), spb * 1.6, mood.night ? 'sine' : 'square', mood.night ? .07 : .045, mus, nextT, 0, .01);
        }
      }
      nextT += spb; step++;
    }
  }
  function ambience(dt, info) {
    if (!ctx || !started) return;
    const t = ctx.currentTime;
    windG.gain.setTargetAtTime((info.snow ? .1 : .05) + .05 * Math.sin(t * .23) + .03 * Math.sin(t * .71), t, .5);
    waterG.gain.setTargetAtTime(info.water * .09, t, .3);
    ambTimer -= dt;
    if (ambTimer <= 0) {
      ambTimer = .6 + Math.random() * 2.2;
      if (!info.night && !info.snow && !info.lake && Math.random() < .6) { const f0 = 2400 + Math.random() * 1600; for (let i = 0; i < 2 + (Math.random() * 3 | 0); i++) tone(f0, .07, 'sine', .05, amb, t + i * .11, f0 * (1.2 + Math.random() * .4)); }
      if (!info.night && info.lake && Math.random() < .3) tone(900, .25, 'sine', .03, amb, t, 600);
      if (info.night && !info.snow && Math.random() < .8) for (let i = 0; i < 4; i++) tone(4300, .03, 'square', .012, amb, t + i * .06, 0, .003);
      if (info.sheep && Math.random() < .25) { const o = ctx.createOscillator(), g = ctx.createGain(), v = ctx.createOscillator(), vg = ctx.createGain(); o.type = 'sawtooth'; o.frequency.value = 330; v.frequency.value = 18; vg.gain.value = 22; conn(v, vg); vg.connect(o.frequency); env(g, t, .05, .035, .5); const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 1400; conn(o, lp, g, amb); o.start(t); v.start(t); o.stop(t + .6); v.stop(t + .6); }
      if (info.childCough && Math.random() < .14) { noise(.09, 'bandpass', 1300, 2, .09, amb, t); noise(.08, 'bandpass', 1200, 2, .07, amb, t + .18); noise(.08, 'bandpass', 1250, 2, .06, amb, t + .36); }
      if (info.sick && Math.random() < .12) { noise(.12, 'bandpass', 700, 1.5, .25, sfx, t); noise(.1, 'bandpass', 600, 1.5, .2, sfx, t + .22); }
    }
  }
  const fx = {
    step() { if (!ctx) return; noise(.06, 'bandpass', 300 + Math.random() * 200, 1.2, .12, sfx, ctx.currentTime); },
    voice(f, type) { if (!ctx) return; tone(f * (.9 + Math.random() * .2), .045, type, type === 'sawtooth' ? .025 : .04, sfx, ctx.currentTime); },
    cough() { if (!ctx) return; const t = ctx.currentTime; noise(.12, 'bandpass', 650, 1.5, .3, sfx, t); noise(.1, 'bandpass', 560, 1.5, .25, sfx, t + .2); noise(.14, 'bandpass', 600, 1.5, .22, sfx, t + .42); },
    bleat() { if (!ctx) return; const t = ctx.currentTime, o = ctx.createOscillator(), g = ctx.createGain(), v = ctx.createOscillator(), vg = ctx.createGain(), lp = ctx.createBiquadFilter(); o.type = 'sawtooth'; o.frequency.value = 420; v.frequency.value = 17; vg.gain.value = 30; conn(v, vg); vg.connect(o.frequency); lp.type = 'lowpass'; lp.frequency.value = 1600; env(g, t, .05, .09, .7); conn(o, lp, g, sfx); o.start(t); v.start(t); o.stop(t + .8); v.stop(t + .8); },
    pick() { if (!ctx) return; const t = ctx.currentTime; tone(660, .08, 'square', .08, sfx, t); tone(990, .12, 'square', .08, sfx, t + .07); },
    wood() { if (!ctx) return; const t = ctx.currentTime; noise(.05, 'lowpass', 900, 1, .4, sfx, t); noise(.08, 'bandpass', 400, 2, .3, sfx, t + .06); },
    reed() { if (!ctx) return; const t = ctx.currentTime; for (let i = 0; i < 4; i++) noise(.12, 'highpass', 2500, .7, .07, sfx, t + i * .05); },
    shell() { if (!ctx) return; const t = ctx.currentTime; tone(2200, .05, 'sine', .1, sfx, t); tone(2900, .08, 'sine', .08, sfx, t + .05); },
    herb() { if (!ctx) return; const t = ctx.currentTime; [0, 7, 12].forEach((s, i) => tone(hz(523, s), .4, 'sine', .06, sfx, t + i * .08)); },
    eat() { if (!ctx) return; const t = ctx.currentTime; for (let i = 0; i < 3; i++) noise(.05, 'bandpass', 1800, 2, .18, sfx, t + i * .09); },
    drink() { if (!ctx) return; const t = ctx.currentTime; for (let i = 0; i < 4; i++) tone(500 + i * 70, .07, 'sine', .1, sfx, t + i * .1, 900 + i * 60); },
    click() { if (!ctx) return; tone(1200, .03, 'square', .04, sfx, ctx.currentTime); },
    memo() { if (!ctx) return; const t = ctx.currentTime; tone(880, .25, 'sine', .04, sfx, t, 0, .02); tone(1320, .35, 'sine', .03, sfx, t + .1, 0, .02); },
    chime() { if (!ctx) return; const t = ctx.currentTime; [0, 4, 7, 12].forEach((s, i) => tone(hz(440, s), .9, 'sine', .07, sfx, t + i * .12, 0, .02)); },
    whoosh() { if (!ctx) return; const t = ctx.currentTime; const s = ctx.createBufferSource(); s.buffer = noiseBuf; const f = ctx.createBiquadFilter(); f.type = 'bandpass'; f.Q.value = 1; f.frequency.setValueAtTime(300, t); f.frequency.exponentialRampToValueAtTime(2000, t + .35); const g = ctx.createGain(); env(g, t, .15, .2, .3); conn(s, f, g, sfx); s.start(t); s.stop(t + .6); },
    fire() { if (!ctx) return; const t = ctx.currentTime; for (let i = 0; i < 10; i++) noise(.03, 'bandpass', 1500 + Math.random() * 2000, 3, .12, sfx, t + i * .09 + Math.random() * .05); },
    sleep() { if (!ctx) return; const t = ctx.currentTime; [12, 9, 7, 4, 2, 0].forEach((s, i) => tone(hz(330, s), .8, 'triangle', .08, sfx, t + i * .28, 0, .02)); },
    row() { if (!ctx) return; const t = ctx.currentTime; tone(hz(392, [0, 3, 7, 10, 12][Math.floor(Math.random() * 5)]), 1.4, 'sine', .035, sfx, t, 0, .05); },
    mirror() { if (!ctx) return; const t = ctx.currentTime; [0, 7, 12, 16, 19].forEach((s, i) => tone(hz(196, s), 2.5, 'sine', .06, sfx, t + i * .4, 0, .3)); }
  };
  return { unlock, apply, fx, schedule, ambience, setMood: m => { Object.assign(mood, m); if (musF) musF.frequency.value = mood.night ? 900 : 1600; } };
// Testzugang (nur mit ?test in der Adresse)
if (new URLSearchParams(location.search).has('test')) window.__inkora = { get G() { return G; }, get M() { return M; }, get level() { return level; }, get cine() { return cine; }, get talking() { return talking; }, get switching() { return switching; }, P, useDyn, act, skipScene, cineTap, pickItem, goSleep, loadMap, startNew, closeDlg, sceneTriggers, Core, PACK, $ };
})();

// ---------- Darstellung ----------
const canvas = $('c');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: false });
renderer.setPixelRatio(1);
renderer.shadowMap.enabled = settings.shadows;
renderer.shadowMap.type = THREE.PCFShadowMap;
const scene = new THREE.Scene();
const bg = new THREE.Color(0x2a2014); scene.background = bg;
const hemi = new THREE.HemisphereLight(0xfff2d8, 0x5a4a30, .5); scene.add(hemi);
const sun = new THREE.DirectionalLight(0xfff0d0, .85);
sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048);
Object.assign(sun.shadow.camera, { left: -32, right: 32, top: 32, bottom: -32, near: 1, far: 120 });
sun.shadow.bias = -.0004; sun.shadow.normalBias = .03;
scene.add(sun); scene.add(sun.target);

const boxGeo = { g: new THREE.BoxGeometry(S, S, S), p: new THREE.BoxGeometry(.25, .25, .25) };
const matCache = {};
const mat = c => matCache[c] || (matCache[c] = new THREE.MeshLambertMaterial({ color: c }));
// Durchblick: Kronen und Dächer zwischen Kamera und Figur ausblenden
const cutU = { uT: { value: new THREE.Vector3() }, uF: { value: new THREE.Vector3(0, 1, 0) }, uR: { value: 3.2 } };
const addCut = m => { m.onBeforeCompile = sh => {
  Object.assign(sh.uniforms, cutU);
  sh.vertexShader = 'varying vec3 vWP;\n' + sh.vertexShader.replace('#include <project_vertex>', '#include <project_vertex>\nvec4 wp4 = vec4(transformed, 1.0);\n#ifdef USE_INSTANCING\nwp4 = instanceMatrix * wp4;\n#endif\nvWP = (modelMatrix * wp4).xyz;');
  sh.fragmentShader = 'uniform vec3 uT;\nuniform vec3 uF;\nuniform float uR;\nvarying vec3 vWP;\n' + sh.fragmentShader.replace('void main() {', 'void main() {\nvec3 dp = vWP - uT;\nif (vWP.y > uT.y + 1.0 && dot(dp, uF) > -0.8 && length(cross(dp, uF)) < uR) discard;');
}; m.customProgramCacheKey = () => 'cut'; return m; };
const makeInst = (list, geo, cast, cut) => {
  const m = new THREE.InstancedMesh(geo, cut ? addCut(new THREE.MeshLambertMaterial()) : new THREE.MeshLambertMaterial(), Math.max(1, list.length));
  const o = new THREE.Object3D(), c = new THREE.Color();
  list.forEach((v, i) => { o.position.set(v[0], v[1], v[2]); o.updateMatrix(); m.setMatrixAt(i, o.matrix); m.setColorAt(i, c.setHex(v[3])); });
  m.count = list.length; m.instanceMatrix.needsUpdate = true; if (m.instanceColor) m.instanceColor.needsUpdate = true;
  m.castShadow = cast; m.receiveShadow = true; return m;
};
const box = (g, w, h, d, x, y, z, col) => { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat(col)); m.position.set(x, y, z); m.castShadow = true; g.add(m); return m; };
const shownName = id => Core.nameOf(G, id);
const figure = key => {
  const [shirt, hair, skin, legs, sc] = LOOK[key], g = new THREE.Group();
  const lL = box(g, .16, .34, .16, -.09, .17, 0, legs), lR = box(g, .16, .34, .16, .09, .17, 0, legs);
  box(g, .4, .38, .26, 0, .52, 0, shirt); box(g, .3, .3, .3, 0, .86, 0, skin); box(g, .34, .1, .34, 0, 1.04, 0, hair);
  if (LOOK[key][5]) box(g, .46, .5, .3, 0, .48, -.02, LOOK[key][5]);
  g.scale.setScalar(sc); g.userData.legs = [lL, lR]; return g;
};
const player = figure('player'); scene.add(player);
const marker = new THREE.Mesh(new THREE.BoxGeometry(.5, .06, .5), new THREE.MeshBasicMaterial({ color: 0xe8c45a }));
marker.visible = false; scene.add(marker);
const markMesh = kind => {
  const g = new THREE.Group(), m = new THREE.MeshBasicMaterial({ color: kind === '!' ? 0xffc83a : 0x9ad8ff });
  const a = new THREE.Mesh(new THREE.BoxGeometry(.14, .36, .14), m), b = new THREE.Mesh(new THREE.BoxGeometry(.14, .14, .14), m);
  a.position.y = .28; g.add(a, b); return g;
};
const makeObj = kind => {
  const g = new THREE.Group();
  if (kind === 'bird') { box(g, .12, .1, .26, 0, .07, 0, 0x9a6a3a); box(g, .1, .1, .1, 0, .14, .12, 0x9a6a3a); box(g, .2, .03, .1, .14, .1, 0, 0x8a5a2a); box(g, .04, .04, .06, 0, .14, .2, 0xd8a040); }
  if (kind === 'lamb') { box(g, .34, .24, .46, 0, .3, 0, 0xf2ece0); box(g, .16, .16, .18, 0, .42, .28, 0xe8dcc8); for (const [a, b] of [[-.1, -.15], [.1, -.15], [-.1, .15], [.1, .15]]) box(g, .06, .18, .06, a, .09, b, 0x3a3430); box(g, .04, .3, .04, -.3, .15, .3, 0x7a5430); }
  if (kind === 'campfire') { for (let i = 0; i < 6; i++) box(g, .22, .14, .22, Math.cos(i) * .32, .07, Math.sin(i) * .32, 0x5a5650); box(g, .3, .06, .1, 0, .05, 0, 0x2a2420); box(g, .1, .06, .3, 0, .08, 0, 0x2a2420); }
  if (kind === 'shawl') { box(g, .5, .04, .4, 0, .02, 0, 0x6a3a6a); box(g, .2, .04, .3, .2, .05, .1, 0x7a4a7a); }
  if (kind === 'coat') { box(g, .7, .1, .45, 0, .05, 0, 0x3a3a36); box(g, .5, .04, .3, .05, .12, 0, 0xf4f4f8); }
  if (kind === 'blanket') { box(g, .5, .12, .34, 0, .06, 0, 0x9a2a26); box(g, .5, .03, .34, 0, .13, 0, 0xb83a30); }
  if (kind === 'deer') { box(g, .3, .34, .7, 0, .6, 0, 0x8a5a30); box(g, .16, .4, .16, 0, .92, .3, 0x8a5a30); box(g, .14, .16, .26, 0, 1.12, .42, 0x7a4e28); for (const [a, b] of [[-.1, -.25], [.1, -.25], [-.1, .25], [.1, .25]]) box(g, .07, .44, .07, a, .22, b, 0x5a3a20); box(g, .1, .1, .06, 0, .7, -.36, 0xf0e8d8); }
  if (kind === 'sheep' || kind === 'lambflock') { const s = kind === 'sheep' ? 1 : .7; box(g, .5 * s, .32 * s, .7 * s, 0, .38 * s, 0, 0xeae4d6); box(g, .22 * s, .22 * s, .24 * s, 0, .5 * s, .42 * s, 0x3a3430); for (const [a, b] of [[-.15, -.22], [.15, -.22], [-.15, .22], [.15, .22]]) box(g, .08 * s, .22 * s, .08 * s, a * s, .11 * s, b * s, 0x3a3430); }
  if (kind === 'smoke') { g.userData.puffs = []; for (let i = 0; i < 6; i++) { const m = box(g, .25, .25, .25, 0, i * .45, 0, 0xc8c4bc); m.castShadow = false; g.userData.puffs.push(m); } }
  return g;
};
const ITEM_COL = {}; for (const [id, it] of Object.entries(ITEMS)) if (it.mark) ITEM_COL[id] = num(it.mark);
const addItemMark = (g, kind) => {
  if (ITEM_COL[kind] === undefined) return;
  const m = new THREE.Mesh(new THREE.BoxGeometry(.17, .17, .17), new THREE.MeshBasicMaterial({ color: ITEM_COL[kind], depthTest: false, transparent: true, opacity: .95 }));
  m.rotation.set(Math.PI / 4, 0, Math.PI / 4); m.renderOrder = 999; m.position.y = .75; m.visible = settings.marks; g.add(m); g.userData.mk = m;
};
const makeItem = kind => {
  const g = new THREE.Group();
  if (kind === 'apple') box(g, .25, .25, .25, 0, 0, 0, C.apple);
  if (kind === 'wood') { box(g, .62, .1, .1, 0, -.07, 0, 0x6a4a2a); box(g, .1, .1, .52, .1, -.02, .05, 0x7a5432); box(g, .5, .08, .08, -.05, .04, -.08, 0x5a3a20); }
  if (kind === 'reed') { for (let i = 0; i < 4; i++) { box(g, .06, .7, .06, (i % 2) * .12 - .06, .22, (i >> 1) * .12 - .06, 0xd8c878); box(g, .08, .16, .08, (i % 2) * .12 - .06, .6, (i >> 1) * .12 - .06, 0x7a4a2a); } }
  if (kind === 'shell') { box(g, .2, .06, .16, 0, -.09, 0, 0xf4dcd0); box(g, .12, .05, .1, 0, -.04, 0, 0xe8b0a0); }
  if (kind === 'berry') { box(g, .22, .12, .22, 0, -.06, 0, 0x3a6a2a); for (let i = 0; i < 5; i++) box(g, .08, .08, .08, (i % 3 - 1) * .07, .04 + (i > 2 ? .05 : 0), ((i * 7) % 3 - 1) * .06, i % 2 ? 0x8a2a6a : 0xb03a7a); }
  if (kind === 'mushroom') { box(g, .07, .14, .07, 0, -.06, 0, 0xe8dcc4); box(g, .22, .07, .22, 0, .04, 0, 0xb07a4a); box(g, .14, .05, .14, 0, .09, 0, 0xc08a5a); }
  if (kind === 'nut') { for (let i = 0; i < 4; i++) box(g, .09, .08, .09, (i % 2) * .11 - .05, -.08, (i >> 1) * .11 - .05, i % 2 ? 0x8a5a2a : 0xa06a34); }
  if (kind === 'root') { box(g, .14, .26, .14, 0, -.02, 0, 0xd8603a); box(g, .08, .1, .08, 0, -.17, 0, 0xc0502e); box(g, .05, .16, .05, -.03, .18, 0, 0x4a8a3a); box(g, .05, .12, .05, .04, .16, .02, 0x5a9a42); }
  if (kind === 'herb') { box(g, .05, .34, .05, 0, 0, 0, 0x3a7a30); box(g, .2, .05, .07, 0, -.04, 0, 0x4a8a3a); box(g, .16, .12, .16, 0, .2, 0, 0x5a7ae8); box(g, .08, .08, .08, .1, .1, .06, 0x6a8af0); }
  return g;
};

// Schnee (ab Tag 5)
const SNOW_N = 220, snow = new THREE.InstancedMesh(new THREE.BoxGeometry(.07, .07, .07), new THREE.MeshBasicMaterial({ color: 0xffffff }), SNOW_N);
const snowP = Array.from({ length: SNOW_N }, () => [Math.random() * 24 - 12, Math.random() * 12, Math.random() * 24 - 12]);
snow.visible = false; scene.add(snow);
const snowO = new THREE.Object3D();

// ---------- Kamera ----------
const cam = new THREE.OrthographicCamera(-1, 1, 1, -1, .1, 400);
const VIEW_H = 11, TILT = 30 * Math.PI / 180;
let yawStep = 1, yaw = Math.PI / 4, zoom = 1;
const target = new THREE.Vector3();
const updateProj = () => {
  const vh = VIEW_H * zoom * Math.max(.75, Math.min(1.25, innerHeight / Math.max(innerWidth, 1) * 1.1));
  const a = innerWidth / Math.max(1, innerHeight);
  cam.left = -vh * a / 2; cam.right = vh * a / 2; cam.top = vh / 2; cam.bottom = -vh / 2;
  cam.updateProjectionMatrix(); cam.userData.vh = vh;
};
let zoomGoal = 1;
const setZoom = z => { zoomGoal = Math.max(.45, Math.min(2.6, z)); };
const resize = () => { renderer.setSize(innerWidth, innerHeight, false); updateProj(); };
addEventListener('resize', resize); resize();
let follow = true;
const setFollow = f => { follow = f; $('bCenter').classList.toggle('on', !f); };

// ---------- Karte laden ----------
const followPos = {}; let chatterT = 6, faintWarn = 0, talkObj = null;
let M = null, level = null, dynSig = '', inTitle = true, paused = true, talking = false, switching = false;
const P = { x: 0, z: 0, y: 0, face: Math.PI };
let path = [], pending = null;
const itemGone = it => ITEMS[it.kind] && ITEMS[it.kind].permanent ? G.gone.includes(M.id + ':' + it.id) : G.taken[M.id].includes(it.id);
function clearLevel() { if (!level) return; for (const o of level.objs) scene.remove(o); clearDyn(); }
function loadMap(id, spawn, quiet) {
  clearLevel();
  G.map = id;
  M = World.genMap(Core.resolveMap(G, id));
  const objs = [makeInst(M.ground, boxGeo.g, false), makeInst(M.props, boxGeo.p, true, true), makeInst(M.canopy, boxGeo.p, true, true)];
  const itemMeshes = M.items.map(it => { const g = makeItem(ITEMS[it.kind].model || it.kind); addItemMark(g, it.kind); g.position.set(it.x, it.y, it.z); g.rotation.y = (it.x * 7 + it.z * 3) % 6; g.visible = !itemGone(it); objs.push(g); return g; });
  const sheep = M.sheepSpawn.map(s => { const g = makeObj(s.lamb ? 'lambflock' : 'sheep'); g.position.set(s.x, M.topY(s.x, s.z), s.z); objs.push(g); return { g, tx: s.x, tz: s.z, wait: Math.random() * 3 }; });
  const deer = M.deerSpawn.map(s => { const g = makeObj('deer'); g.position.set(s.x, M.topY(s.x, s.z), s.z); objs.push(g); return { g, hx: s.x, hz: s.z, tx: s.x, tz: s.z, wait: 2 }; });
  for (const o of objs) scene.add(o);
  level = { objs, itemMeshes, sheep, deer, dyn: [] };
  P.x = spawn.x; P.z = spawn.z; P.y = M.topY(P.x, P.z); G.x = P.x; G.z = P.z;
  path = []; pending = null; dynSig = '';
  target.set(P.x, P.y + .5, P.z); setFollow(true);
  $('place').textContent = M.def.name;
  if (!G.visited.includes(id)) G.visited.push(id);
  refreshDyn(); drawMapBase(); drawMini();
  Snd.setMood({ map: id, music: MAPS[id].music || null });
  if (!quiet) { if (MAPS[id].firstVisit && !(G.flags['seen_' + id])) { G.flags['seen_' + id] = true; pendingScene = sceneFirst(id); } else banner(M.def.name); }
}
function clearDyn() { if (!level) return; for (const d of level.dyn) scene.remove(d.g); level.dyn = []; }
function refreshDyn() {
  if (!level) return;
  const npcs = npcsFor(G, M.id), objs = objectsFor(G, M.id);
  for (const n of npcs) n.mark = markFor(G, n.id);
  for (const o of objs) if (o.def.markAs) o.mark = markFor(G, o.def.markAs);
  const sig = JSON.stringify([npcs, objs.map(o => [o.kind, o.x, o.z, o.mark || ''])]);
  if (sig === dynSig) return;
  dynSig = sig; clearDyn();
  const addMark = (g, mk, h) => { if (!mk) return; const m = markMesh(mk); m.position.y = h; g.add(m); g.userData.mark = m; };
  for (const n of npcs) { const g = figure(n.id); let x = n.x, z = n.z; if (n.follow && followPos[n.id] && followPos[n.id].map === M.id) { x = followPos[n.id].x; z = followPos[n.id].z; }
    if (n.pose === 'sit') { g.userData.legs.forEach(l => { l.rotation.x = -Math.PI / 2; l.position.z = .15; l.position.y = .08; }); g.children.forEach(c => { if (!g.userData.legs.includes(c)) c.position.y -= .2; }); }
    g.position.set(x, M.topY(x, z), z); addMark(g, n.mark, 1.5 / LOOK[n.id][4]); scene.add(g); level.dyn.push({ type: 'npc', id: n.id, x, z, g, mark: n.mark, pose: n.pose, follow: n.follow }); }
  for (const o of objs) {
    let g;
    g = o.model === 'none' ? new THREE.Group() : makeObj(o.model);
    let y = M.topY(o.x, o.z);
    y += o.def.lift || 0;
    g.position.set(o.x, y, o.z); addMark(g, o.mark, 1.2); scene.add(g); level.dyn.push({ type: 'obj', id: o.kind, def: o.def, model: o.model, x: o.x, z: o.z, g, mark: o.mark });
  }
  for (const n of npcs) { const sf = CHAR[n.id].seenFlag; if (sf && Core.C(G, sf.when)) G.flags[sf.flag] = true; }
  renderMind();
}

// ---------- Oberfläche ----------
const sheets = ['sIntro', 'sPause', 'sConfirm', 'sMap', 'sBook', 'sSet', 'sHelp', 'sAbout', 'sLearn', 'mirror'];
let sheetStack = [];
function showSheet(id) {
  for (const s of sheets) $(s).style.display = s === id ? 'flex' : 'none';
  if (id === 'sMap') drawBigMap();
  if (id === 'sBook') drawMemory();
  if (id === 'sSet') { $('vMusic').value = settings.music; $('vSfx').value = settings.sfx; $('cShadow').checked = settings.shadows; $('cMarks').checked = settings.marks; $('cScenes').checked = settings.scenes; }
  const f = id && $(id).querySelector('button'); if (f) f.focus({ preventScroll: true });
}
function openSheet(id) { sheetStack.push(id); showSheet(id); paused = true; Snd.fx.click(); }
function backSheet() { sheetStack.pop(); const top = sheetStack[sheetStack.length - 1]; showSheet(top || null); if (!top) { paused = inTitle; save(); } Snd.fx.click(); }
function closeAll() { sheetStack = []; showSheet(null); paused = inTitle; }
$('bMenu').addEventListener('click', () => openSheet('sPause'));
$('bBook').addEventListener('click', () => openSheet('sBook'));
$('mind').addEventListener('click', () => openSheet('sBook'));
$('mini').addEventListener('click', () => openSheet('sMap'));
for (const b of document.querySelectorAll('[data-close]')) b.addEventListener('click', () => { closeAll(); save(); });
for (const b of document.querySelectorAll('[data-back]')) b.addEventListener('click', backSheet);
for (const b of document.querySelectorAll('[data-open]')) b.addEventListener('click', () => openSheet(b.dataset.open));
$('vMusic').addEventListener('input', e => { settings.music = +e.target.value; Snd.apply(); saveSettings(); });
$('vSfx').addEventListener('input', e => { settings.sfx = +e.target.value; Snd.apply(); saveSettings(); });
$('cMarks').addEventListener('change', e => { settings.marks = e.target.checked; saveSettings(); });
$('cScenes').addEventListener('change', e => { settings.scenes = e.target.checked; saveSettings(); });
$('cShadow').addEventListener('change', e => { settings.shadows = e.target.checked; renderer.shadowMap.enabled = settings.shadows; for (const k in matCache) matCache[k].needsUpdate = true; if (level) for (const o of level.objs) if (o.material) o.material.needsUpdate = true; saveSettings(); });
$('pTitle').addEventListener('click', () => { save(); closeAll(); toTitle(); });
// „Mehr erfahren“: das Buch zum Spiel, erst nach dem Zyklus offen (ADR-022)
function drawLearn() {
  const B = PACK.book, el = $('learnList'); el.innerHTML = '';
  $('learnTitle').textContent = B.title; $('learnLead').textContent = G.cycleDone ? B.lead : B.lockedText;
  if (!G.cycleDone) return;
  const list = B.entries.map(e => ({ e, seen: !e.seen || !e.seen.length || Core.C(G, e.seen) }));
  list.sort((a, b) => b.seen - a.seen);
  for (const { e, seen } of list) {
    const d = document.createElement('details'), sm = document.createElement('summary');
    sm.textContent = e.title;
    if (seen && e.seen && e.seen.length) { const t = document.createElement('span'); t.className = 'seen'; t.textContent = 'in deinem Tal'; sm.appendChild(t); }
    d.appendChild(sm);
    const add = (cls, txt) => { const p = document.createElement('div'); p.className = cls; p.textContent = txt; d.appendChild(p); return p; };
    add('q', e.question); add('ig', 'Im Tal: ' + e.inGame);
    for (const p of e.positions) { const b = document.createElement('div'); b.className = 'pos'; const h = document.createElement('b'); h.textContent = p.who + ' '; const w = document.createElement('small'); w.textContent = '(' + p.when + ')'; h.appendChild(w); b.appendChild(h); b.append(p.text); d.appendChild(b); }
    if (e.read) add('rd', 'Zum Weiterlesen: ' + e.read);
    el.appendChild(d);
  }
}
$('pLearn').style.display = PACK.book ? '' : 'none';
$('pLearn').addEventListener('click', () => { openSheet('sLearn'); drawLearn(); });
$('mLearn').style.display = PACK.book ? '' : 'none';
$('mLearn').addEventListener('click', () => { openSheet('sLearn'); drawLearn(); });
$('pMirror').addEventListener('click', () => { openSheet('mirror'); drawMirror(false); });
$('cYes').addEventListener('click', () => { closeAll(); startNew(); });

function banner(text, sub) { const b = $('banner'); b.innerHTML = ''; b.append(text); if (sub) { const s = document.createElement('small'); s.textContent = sub; b.appendChild(s); } b.style.opacity = 1; clearTimeout(banner.t); banner.t = setTimeout(() => { b.style.opacity = 0; }, 2200); }
const dayLabel = () => G.cycleDone ? 'Tag ' + G.day : 'Tag ' + G.day + ' von ' + DAYS;
const snowLabel = () => G.cycleDone ? 'Der Winter ist da' : G.day >= DAYS ? 'Heute fällt der erste Schnee' : 'Noch ' + (DAYS - G.day) + (DAYS - G.day === 1 ? ' Tag' : ' Tage') + ' bis zum Schnee';
// Essen: in der Reihenfolge aus dem Pack (zuerst, was verdirbt), sonst jede Nahrung
const EAT_ORDER = (PACK.hud.eatOrder || []).concat(Object.keys(ITEMS).filter(k => ITEMS[k].food && !(PACK.hud.eatOrder || []).includes(k)));
const nextFood = () => EAT_ORDER.find(k => (G.inv[k] || 0) > 0);
function statusNow() { return (PACK.hud.status || []).find(s => Core.C(G, s.when)) || null; }
function updateHud() {
  $('bFood').style.width = G.food + '%'; $('bWater').style.width = G.water + '%';
  $('bFood').parentNode.parentNode.classList.toggle('low', G.food < 20);
  $('bWater').parentNode.parentNode.classList.toggle('low', G.water < 20);
  const inv = $('invMain'); inv.innerHTML = '';
  PACK.hud.main.forEach((id, i) => { if (i) inv.append(' · '); inv.append(ITEMS[id].hud + ' '); const b = document.createElement('b'); b.textContent = G.inv[id] || 0; inv.appendChild(b); });
  { const nf = nextFood(); $('bEat').textContent = 'essen'; $('bEat').disabled = !nf || G.food >= 100; $('bEat').title = nf ? ITEMS[nf].name : ''; }
  const extra = [];
  for (const e of PACK.hud.extra || []) {
    if (e.item) { const n = G.inv[e.item] || 0; if (n > 0) extra.push(ITEMS[e.item].noCount ? ITEMS[e.item].hud : ITEMS[e.item].hud + ' ' + n); }
    else if (Core.C(G, e.when)) extra.push(e.label);
  }
  $('iMore').textContent = extra.join(' · '); $('iMore').style.display = extra.length ? 'block' : 'none';
  const st = statusNow();
  $('sickRow').style.display = st ? 'flex' : 'none';
  if (st) { $('sickText').textContent = st.text; $('bHerb').textContent = st.button; $('bHerb').disabled = (G.inv[st.useItem] || 0) < 1; }
  $('clock').textContent = dayLabel() + ' · ' + clock(G);
  $('pMirror').style.display = G.cycleDone ? '' : 'none';
}
$('bEat').addEventListener('click', () => { const k = nextFood(); if (!k) return; G.inv[k]--; G.food = Math.min(100, G.food + ITEMS[k].food); Snd.fx.eat(); if (ITEMS[k].eatText) ping(ITEMS[k].eatText); updateHud(); });
$('bHerb').addEventListener('click', () => { const st = statusNow(); if (st && Core.useItem(G, st.useItem)) { Snd.fx.herb(); const u = ITEMS[st.useItem].use; if (u.ping) ping(u.ping); updateHud(); refreshDyn(); renderMind(); save(); } });

// „Woran du denkst“: Feuer für die Nacht und offene Erinnerungen
function renderMind() {
  if (!G) return;
  const el = $('mindList'); el.innerHTML = '';
  const wood = G.inv[FIRE.item] || 0, need = woodNeed(G), have = Math.min(wood, need), fx = PACK.hud.fireExtra;
  const fire = document.createElement('div'); fire.className = 'mi' + (wood >= need ? ' ok' : '');
  fire.textContent = (wood >= need ? '✓ ' : '• ') + PACK.hud.fire + ' ' + have + '/' + need + (fx && Core.C(G, fx.when) ? fx.text : '');
  el.appendChild(fire);
  const open = G.mem.filter(e => e.task && !e.done && !forgotten(e)).slice(-3).reverse();
  for (const e of open) { const d = document.createElement('div'); d.className = 'mi'; d.textContent = '• ' + memText(e); d.style.opacity = (.35 + .65 * e.ink).toFixed(2); el.appendChild(d); }
}
function ping(text) { const p = $('ping'); p.textContent = text; p.style.opacity = 1; clearTimeout(ping.t); ping.t = setTimeout(() => { p.style.opacity = 0; }, 2600); }
let toastTimer = 0;
function toast(text) { $('toastT').textContent = text; $('toast').style.display = 'flex'; toastTimer = 4.5; }
function entryEl(e, plain) {
  const d = document.createElement('div'), s = document.createElement('small'), t = document.createElement('div');
  d.className = 'entry'; s.textContent = 'Tag ' + e.day + ', ' + e.t + (e.where ? ' · ' + e.where : '');
  t.textContent = plain ? e.text : memText(e);
  if (!plain) { t.style.opacity = (.25 + .75 * e.ink).toFixed(2); if (e.task && e.done) t.style.textDecoration = 'line-through'; }
  d.append(s, t); return d;
}
function drawMemory() {
  const list = $('journalList'); list.innerHTML = '';
  if (!G.mem.length) { const p = document.createElement('p'); p.textContent = 'Noch nichts.'; list.appendChild(p); return; }
  for (const e of G.mem.slice().reverse()) list.appendChild(entryEl(e));
}
let mirrorTimer = null, mirrorSteps = [], mirrorIdx = 0;
function drawLioPic() {
  const c = $('mPic'), x = c.getContext('2d'); x.imageSmoothingEnabled = false;
  const px = (col, a, b, w, h) => { x.fillStyle = col; x.fillRect(a, b, w, h); };
  px('#f1e6c8', 0, 0, 64, 44); px('#9ac2e0', 0, 0, 64, 16);
  px('#f4c430', 50, 3, 7, 7); px('#7aaa48', 0, 32, 64, 12);
  px('#b0784a', 8, 20, 16, 13); px('#c8402a', 6, 15, 20, 5); px('#c8402a', 10, 12, 12, 3); px('#5a3a20', 14, 26, 4, 7);
  px('#9a9a9a', 20, 7, 3, 3); px('#b8b8b8', 22, 3, 3, 3); px('#d0d0d0', 21, 0, 3, 2);
  px('#2c5aa8', 34, 22, 5, 8); px('#e6b88c', 34, 17, 5, 5); px('#4a2e16', 34, 16, 5, 2); px('#3a3022', 34, 30, 2, 4); px('#3a3022', 37, 30, 2, 4);
  px('#c8602a', 43, 25, 4, 6); px('#e6b88c', 43, 21, 4, 4); px('#8a4a1a', 43, 20, 4, 2); px('#3a3022', 43, 31, 1, 3); px('#3a3022', 46, 31, 1, 3);
  px('#e6b88c', 39, 25, 4, 1);
  px('#9a6a3a', 48, 18, 4, 2); px('#9a6a3a', 47, 17, 2, 1);
}
function drawMirror(animate) {
  clearInterval(mirrorTimer); mirrorTimer = null;
  const rows = $('mRows'), fts = $('mFates'); rows.innerHTML = ''; fts.innerHTML = '';
  const steps = [];
  for (const { fact, mem } of mirrorRows(G)) {
    const d = document.createElement('div'); d.className = 'mrow';
    const L = document.createElement('div'), Rt = document.createElement('div');
    const ls = document.createElement('small'), lt = document.createElement('div');
    ls.textContent = mem ? 'Tag ' + mem.day + ', ' + mem.t : '';
    lt.className = 'mm' + (!mem ? ' none' : mem.ink < .5 ? ' vague' : '');
    lt.textContent = mem ? memText(mem) : '—';
    if (mem) lt.style.opacity = (.35 + .65 * mem.ink).toFixed(2);
    L.append(ls, lt);
    const rs = document.createElement('small'), rt = document.createElement('div'); rs.textContent = 'Tag ' + fact.day + ', ' + fact.t; rt.className = 'mf'; rt.textContent = fact.text; Rt.append(rs, rt);
    d.append(L, Rt); rows.appendChild(d); steps.push({ el: d, snd: 'row' });
  }
  steps.push({ el: $('mSnowH'), wait: 1 });
  for (const t of fates(G)) { const d = document.createElement('div'); d.className = 'mfate'; d.textContent = t; fts.appendChild(d); steps.push({ el: d, snd: 'row' }); }
  const vs = $('mVoices'); vs.innerHTML = '';
  const voiceList = voices(G);
  $('mVoiceH').style.display = voiceList.length ? '' : 'none';
  if (voiceList.length) steps.push({ el: $('mVoiceH'), wait: 1 });
  for (const v of voiceList) {
    const d = document.createElement('div'), b = document.createElement('b'), t = document.createElement('span');
    d.className = 'mvoice' + (v.text ? '' : ' silent'); b.textContent = v.name; t.textContent = v.text || '—';
    d.append(b, t); vs.appendChild(d); steps.push({ el: d, snd: 'row' });
  }
  const me = $('mSelf'); me.innerHTML = '';
  steps.push({ el: $('mSelfH'), wait: 1 });
  for (const row of Core.selfRows()) {
    const d = document.createElement('div'); d.className = 'mrow';
    const L = document.createElement('div'), Rt = document.createElement('div'), lt = document.createElement('div'), rt = document.createElement('div');
    lt.className = 'mm'; lt.textContent = row.mem; rt.className = 'mf'; rt.textContent = row.fact; L.appendChild(lt); Rt.appendChild(rt);
    d.append(L, Rt); me.appendChild(d); steps.push({ el: d, snd: 'row' });
  }
  const pic = !!(PACK.hud.picture && Core.C(G, PACK.hud.picture.when)); $('mPic').style.display = pic ? 'block' : 'none';
  if (pic) { drawLioPic(); steps.push({ el: $('mPic'), wait: 1 }); }
  steps.push({ el: $('mBtns') });
  mirrorSteps = steps; mirrorIdx = 0;
  for (const st of steps) st.el.classList.remove('show');
  if (!animate) { for (const st of steps) st.el.classList.add('show'); $('mTap').style.display = 'none'; return; }
  $('mTap').style.display = '';
  Snd.setMood({ quiet: true });
  const next = () => {
    if (mirrorIdx >= mirrorSteps.length) { clearInterval(mirrorTimer); mirrorTimer = null; $('mTap').style.display = 'none'; return; }
    const st = mirrorSteps[mirrorIdx++]; st.el.classList.add('show'); if (st.snd) Snd.fx.row();
    if (st.el.scrollIntoView) st.el.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
  };
  mirrorTimer = setInterval(next, 1900); setTimeout(next, 800);
  $('mBox').onclick = e => { if (e.target.tagName !== 'BUTTON' && mirrorTimer) next(); };
}
$('mGo').addEventListener('click', () => { clearInterval(mirrorTimer); mirrorTimer = null; closeAll(); banner(dayLabel(), snowLabel()); save(); });
$('mNew').addEventListener('click', () => { clearInterval(mirrorTimer); mirrorTimer = null; closeAll(); startNew(); });

// Karten-Bilder
const base = document.createElement('canvas'); base.width = N; base.height = N;
function drawMapBase() {
  const ctx = base.getContext('2d'), img = ctx.createImageData(N, N);
  let lo = 99, hi = 0; for (let n = 0; n < N * N; n++) { lo = Math.min(lo, M.H[n]); hi = Math.max(hi, M.H[n]); }
  for (let i = 0; i < N; i++) for (let k = 0; k < N; k++) {
    const c = M.topCol[idx(i, k)], sh = M.blocked[idx(i, k)] === 2 ? 1 : .8 + .35 * (M.H[idx(i, k)] - lo) / Math.max(1, hi - lo), o = (k * N + i) * 4;
    img.data[o] = Math.min(255, (c >> 16 & 255) * sh); img.data[o + 1] = Math.min(255, (c >> 8 & 255) * sh); img.data[o + 2] = Math.min(255, (c & 255) * sh); img.data[o + 3] = 255;
  }
  ctx.putImageData(img, 0, 0);
}
const drawOverlay = (ctx, sc, labels) => {
  const dot = (x, z, col, r) => { ctx.fillStyle = col; ctx.fillRect(cell(x) * sc - r, cell(z) * sc - r, r * 2, r * 2); };
  const label = (txt, x, z, col, dy) => { ctx.font = 'bold 14px Georgia'; ctx.textAlign = 'center'; ctx.lineWidth = 3; ctx.strokeStyle = '#000'; ctx.fillStyle = col; ctx.strokeText(txt, cell(x) * sc, cell(z) * sc + dy); ctx.fillText(txt, cell(x) * sc, cell(z) * sc + dy); };
  for (const ex of M.exits) dot(wx(ex.ei), wx(ex.ek), '#e8c45a', sc * 2 + 1);
  for (const it of M.items) { const d = ITEMS[it.kind]; if (d.mapWhen && Core.C(G, d.mapWhen) && !itemGone(it)) { dot(it.x, it.z, d.mark || '#7a9aff', sc + 1.5); if (labels) label(d.mapLabel || d.name, it.x, it.z, '#c8d4ff', -8); } }
  for (const d of level.dyn) if (d.type === 'npc' || (d.def && d.def.markAs)) {
    dot(d.x, d.z, d.mark === '!' ? '#ffc83a' : d.mark === '?' ? '#9ad8ff' : '#b060c0', sc + (d.mark ? 2 : 1));
    if (labels) label((d.mark ? d.mark + ' ' : '') + (d.type === 'npc' ? shownName(d.id) : (d.def.name || '')), d.x, d.z, '#f0d8ff', -8);
  }
  if (M.id === BED.map) { dot(BED.x, BED.z, '#ff9a3a', sc + 1); if (labels) label(BED.label || '', BED.x, BED.z, '#ffd8a0', 22); }
  ctx.fillStyle = '#000'; ctx.fillRect(cell(P.x) * sc - sc - 2.5, cell(P.z) * sc - sc - 2.5, sc * 2 + 5, sc * 2 + 5);
  dot(P.x, P.z, '#ffffff', sc + 1.5);
};
const miniCtx = $('miniC').getContext('2d');
function drawMini() { miniCtx.imageSmoothingEnabled = false; miniCtx.drawImage(base, 0, 0, 96, 96); drawOverlay(miniCtx, 96 / N, false); }
function drawBigMap() {
  const c = $('mapBig'), s = 4; c.width = N * s; c.height = N * s;
  const ctx = c.getContext('2d'); ctx.imageSmoothingEnabled = false; ctx.drawImage(base, 0, 0, N * s, N * s); drawOverlay(ctx, s, true);
  ctx.font = 'bold 15px Georgia'; ctx.fillStyle = '#fff'; ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.textAlign = 'center';
  for (const ex of M.exits) {
    const label = 'nach ' + MAPS[ex.to].name;
    const tx = Math.min(N * s - 80, Math.max(80, ex.ei * s + ex.di * 70)), tz = Math.min(N * s - 10, Math.max(22, ex.ek * s + ex.dk * 34));
    ctx.strokeText(label, tx, tz); ctx.fillText(label, tx, tz);
  }
  $('mapTitle').textContent = 'Karte · ' + M.def.name;
  const pos = {}; for (const m of PACK.maps) pos[m.id] = m.graphPos || [50, 50];
  const seen = new Set(); let lines = '';
  for (const m of PACK.maps) for (const e of m.exits || []) { const k = [m.id, e.to].sort().join('|'); if (seen.has(k) || !pos[e.to]) continue; seen.add(k); lines += 'M' + pos[m.id][0] + ' ' + pos[m.id][1] + ' L' + pos[e.to][0] + ' ' + pos[e.to][1] + ' '; }
  let html = '<svg viewBox="0 0 100 100" preserveAspectRatio="none"><path d="' + lines + '" stroke="#563c22" stroke-width="1.5" stroke-dasharray="3 2" fill="none"/></svg>';
  for (const k of Object.keys(MAPS)) html += '<div class="n' + (k === M.id ? ' here' : '') + '" style="left:' + pos[k][0] + '%;top:' + pos[k][1] + '%">' + esc(G.visited.includes(k) ? MAPS[k].name : '???') + '</div>';
  $('graph').innerHTML = html;
}

// ---------- Dialog ----------
const dlg = $('dlg'), hint = $('hint');
let talkingTo = null;
function showNode(n) {
  if (!n) { closeDlg(); return; }
  talking = true; document.body.classList.add('cine'); dlg.style.display = 'block';
  const spk = talkingTo && CHAR[talkingTo] && CHAR[talkingTo].name === n.who ? talkingTo : ((PACK.characters.find(c => c.name === n.who) || {}).id || null);
  $('dlgWho').textContent = spk && spk === talkingTo ? shownName(spk) : n.who;
  drawPortrait(spk);
  if (!cine) { const d = level.dyn.find(e => e.id === (talkingTo || talkObj || '')); talkCam = d ? { x: (P.x + d.x) / 2, z: (P.z + d.z) / 2, zoom: .62 } : { x: P.x, z: P.z, zoom: .7 }; }
  const ch = $('dlgCh'); ch.innerHTML = '';
  const btn = (label, fn) => { const b = document.createElement('button'); b.textContent = label; b.addEventListener('click', e => { e.stopPropagation(); fn(); }); ch.appendChild(b); return b; };
  if (n.dilemma) Snd.fx.chime();
  if (n.mem) { const e = keepResult(G, n, talkingTo ? [talkingTo] : []); e.x = P.x; e.z = P.z; Snd.fx.memo(); ping('Du merkst dir: ' + n.mem[0]); }
  const choices = () => {
    if (n.choices) {
      for (const c of n.choices) {
        const b = btn(c.label, () => {
          Snd.fx.click(); const before = JSON.stringify(Core.resolveMap(G, M.id).features); G.x = P.x; G.z = P.z;
          const nx = choose(G, c);
          updateHud(); save();
          if (JSON.stringify(Core.resolveMap(G, M.id).features) !== before) reloadHere();
          if (c.scene) pendingScene = Core.scene(c.scene);
          if (!cine) refreshDyn(); showNode(nx);
        });
        if (c.need && !c.need(G)) { b.disabled = true; b.textContent += ' (fehlt noch)'; }
      }
    } else btn('Weiter', () => { Snd.fx.click(); closeDlg(); });
    const f = ch.querySelector('button:not(:disabled)'); if (f) f.focus({ preventScroll: true });
  };
  typeInto($('dlgText'), n.text, spk, choices);
}
dlg.addEventListener('click', () => { if (typing && talking) typing.finish(); });
function closeDlg() { talking = false; dlg.style.display = 'none'; talkCam = null; if (!cine) { document.body.classList.remove('cine'); refreshDyn(); } updateHud(); renderMind(); save(); if (pendingSleep) { pendingSleep = false; goSleep(false); } }
function reloadHere() { const x = P.x, z = P.z; loadMap(M.id, { x, z }, true); }

// ---------- Handeln ----------
const nearDyn = r => { let best = null, bd = r; for (const d of level.dyn) { if (d.def && d.def.noUse) continue; const dd = Math.hypot(P.x - d.x, P.z - d.z); if (dd < bd) { bd = dd; best = d; } } return best; };
const nearItem = () => { let best = -1, bd = 1.1; M.items.forEach((it, i) => { if (itemGone(it)) return; const d = Math.hypot(P.x - it.x, P.z - it.z); if (d < bd) { bd = d; best = i; } }); return best; };
const nearWater = () => { const i = cell(P.x), k = cell(P.z); for (let a = -2; a <= 2; a++) for (let b = -2; b <= 2; b++) { const ii = i + a, kk = k + b; if (ii >= 0 && kk >= 0 && ii < N && kk < N && M.blocked[idx(ii, kk)] === 2) return true; } return false; };
function pickItem(i) {
  const it = M.items[i], def = ITEMS[it.kind];
  if (def.permanent) G.gone.push(M.id + ':' + it.id); else G.taken[M.id].push(it.id);
  level.itemMeshes[i].visible = false;
  G.inv[it.kind] = (G.inv[it.kind] || 0) + 1;
  if (def.sfx && Snd.fx[def.sfx]) Snd.fx[def.sfx](); else Snd.fx.pick();
  if (def.ping) ping(Core.fill(G, def.ping));
  updateHud(); refreshDyn(); renderMind(); save();
}
function act(kindHint) {
  if (talking || paused || switching || cine) return;
  const ii = nearItem();
  if (ii >= 0 && (!kindHint || kindHint === 'item')) return pickItem(ii);
  const d = nearDyn(1.8);
  if (d && kindHint !== 'water') return useDyn(d);
  if (nearWater()) { G.water = Math.min(100, G.water + (NEEDS.water.drink || 40)); Snd.fx.drink(); updateHud(); ping('Du hast getrunken.'); }
}
function openTalk(id) {
  const n = talk(G, id);
  if (n && n.scene && !G.flags[n.scene.once]) { G.flags[n.scene.once] = true; return runScene(Core.scene(n.scene.id)); }
  return showNode(n);
}
function useDyn(d) {
  talkingTo = d.type === 'npc' ? d.id : null; talkObj = null;
  if (d.type === 'npc') { P.face = Math.atan2(d.x - P.x, d.z - P.z); return openTalk(d.id); }
  if (!d.def.use) return;
  const out = Core.useObject(G, d.def);
  if (d.def.use.sfx && Snd.fx[d.def.use.sfx]) Snd.fx[d.def.use.sfx]();
  if (out.sleep) return goSleep(false);
  if (out.talk) { talkObj = d.id; talkingTo = CHAR[out.as] ? out.as : null; if (out.thenSleep) pendingSleep = true; return openTalk(out.talk); }
  if (out.changed) { refreshDyn(); updateHud(); renderMind(); save(); }
  if (out.toast) toast(out.toast);
  if (out.node) return showNode(out.node);
}
function goSleep(collapsed) {
  if (switching) return; switching = true; talking = false; dlg.style.display = 'none';
  const fade = $('fade'); fade.classList.add('slow'); fade.style.opacity = 1; Snd.fx.sleep(); path = [];
  setTimeout(() => {
    const res = Core.sleep(G, collapsed);
    loadMap(BED.map, { x: G.x, z: G.z }, true);
    updateHud(); renderMind(); save();
    if (res.warm) Snd.fx.fire();
    fade.style.opacity = 0;
    setTimeout(() => {
      fade.classList.remove('slow'); switching = false;
      if (res.result === 'mirror') runScene(Core.scene('mirrorIntro'), () => { Snd.fx.mirror(); openSheet('mirror'); drawMirror(true); });
      else runScene(sceneDay(res, collapsed));
    }, 1300);
  }, 1300);
}
function doFaint(what) {
  if (switching) return; switching = true; talking = false; dlg.style.display = 'none'; path = [];
  const fade = $('fade'); fade.classList.add('slow'); fade.style.opacity = 1;
  setTimeout(() => { Core.faint(G, what); loadMap(BED.map, { x: G.x, z: G.z }, true); updateHud(); renderMind(); save(); fade.style.opacity = 0;
    setTimeout(() => { fade.classList.remove('slow'); switching = false; faintWarn = 0; banner('Zusammengebrochen', 'Du wachst in deiner Hütte auf. ' + clock(G)); }, 1300); }, 1300);
}
function changeMap(ex) {
  if (switching) return; switching = true; Snd.fx.whoosh();
  const fade = $('fade'); fade.style.opacity = 1;
  setTimeout(() => { loadMap(ex.to, exitInfo(OPP[ex.side]).spawn); save(); fade.style.opacity = 0; setTimeout(() => { switching = false; }, 350); }, 360);
}

// ---------- Wege (A*) ----------
const ray = new THREE.Raycaster(), ndc = new THREE.Vector2(), sp3 = new THREE.Vector3();
const toScreen = (x, y, z) => { sp3.set(x, y, z).project(cam); return [(sp3.x + 1) / 2 * innerWidth, (1 - sp3.y) / 2 * innerHeight]; };
const free = (i, k) => i >= 0 && k >= 0 && i < N && k < N && !M.blocked[idx(i, k)];
const canStep = (i, k, fromH) => free(i, k) && Math.abs(M.H[idx(i, k)] - fromH) <= 2;
function findPath(si, sk, gi, gk) {
  const s0 = idx(si, sk), goal = idx(gi, gk);
  if (s0 === goal) return [];
  const g = new Float32Array(N * N).fill(Infinity), came = new Int32Array(N * N).fill(-1), closed = new Uint8Array(N * N), open = [];
  const hf = (i, k) => { const a = Math.abs(i - gi), b = Math.abs(k - gk); return Math.max(a, b) + .414 * Math.min(a, b); };
  const push = (n, f) => { open.push([f, n]); let c = open.length - 1; while (c > 0) { const q = (c - 1) >> 1; if (open[q][0] <= open[c][0]) break; [open[q], open[c]] = [open[c], open[q]]; c = q; } };
  const pop = () => { const t = open[0], e = open.pop(); if (open.length) { open[0] = e; let c = 0; for (;;) { const l = c * 2 + 1, r = l + 1; let m = c; if (l < open.length && open[l][0] < open[m][0]) m = l; if (r < open.length && open[r][0] < open[m][0]) m = r; if (m === c) break; [open[m], open[c]] = [open[c], open[m]]; c = m; } } return t; };
  g[s0] = 0; push(s0, hf(si, sk));
  let guard = 0;
  while (open.length && guard++ < 30000) {
    const n = pop()[1];
    if (n === goal) break;
    if (closed[n]) continue; closed[n] = 1;
    const i = Math.floor(n / N), k = n % N, hh = M.H[n];
    for (let di = -1; di <= 1; di++) for (let dk = -1; dk <= 1; dk++) {
      if (!di && !dk) continue;
      const ni = i + di, nk = k + dk;
      if (!canStep(ni, nk, hh)) continue;
      if (di && dk && (!canStep(i + di, k, hh) || !canStep(i, k + dk, hh))) continue;
      const m = idx(ni, nk), cost = g[n] + (di && dk ? 1.414 : 1);
      if (cost < g[m]) { g[m] = cost; came[m] = n; push(m, cost + hf(ni, nk)); }
    }
  }
  if (came[goal] < 0) return null;
  const out = []; for (let n = goal; n !== s0; n = came[n]) out.push(n);
  return out.reverse().map(n => ({ x: wx(Math.floor(n / N)), z: wx(n % N) }));
}
// Falls die Figur doch einmal auf einem gesperrten Feld steht: zum nächsten freien Feld setzen
function unstick() {
  if (free(cell(P.x), cell(P.z))) return;
  for (let r = 1; r < 8; r++) for (let a = -r; a <= r; a++) for (let b = -r; b <= r; b++) { const i = cell(P.x) + a, k = cell(P.z) + b; if (free(i, k)) { P.x = wx(i); P.z = wx(k); return; } }
}
function goTo(x, z) {
  unstick();
  const gi = cell(x), gk = cell(z); let best = null, bd = 1e9;
  for (let r = 0; r <= 6 && !best; r++) for (let a = -r; a <= r; a++) for (let b = -r; b <= r; b++) {
    const i = gi + a, k = gk + b; if (!free(i, k)) continue;
    const d = Math.hypot(wx(i) - x, wx(k) - z); if (d < bd) { bd = d; best = [i, k]; }
  }
  if (!best) return;
  const pth = findPath(cell(P.x), cell(P.z), best[0], best[1]);
  if (!pth) { path = []; toast('Dorthin führt kein Weg.'); return; }
  path = pth;
  if (path.length && best[0] === gi && best[1] === gk) path[path.length - 1] = { x, z };
  const end = path.length ? path[path.length - 1] : { x: P.x, z: P.z };
  marker.position.set(end.x, M.topY(end.x, end.z) + .03, end.z);
  if (!path.length) arrive();
}
function arrive() {
  path = [];
  const p = pending; pending = null;
  if (!p) return;
  if (p.kind === 'dyn') { const d = level.dyn.find(e => e.id === p.id); if (d && Math.hypot(P.x - d.x, P.z - d.z) < 2.2) useDyn(d); return; }
  if (p.kind === 'item' && nearItem() >= 0) act('item');
  if (p.kind === 'water' && nearWater()) act('water');
}
function onTap(cx, cy) {
  if (talking || paused || switching || cine) return;
  Snd.unlock();
  let best = null, bd = 46;
  for (const d of level.dyn) {
    if (d.def && d.def.noUse) continue;
    const h = d.type === 'npc' ? .6 : (d.def && d.def.tapLift !== undefined ? d.def.tapLift : .2);
    const [sx, sy] = toScreen(d.x, M.topY(d.x, d.z) + h, d.z), dd = Math.hypot(cx - sx, cy - sy);
    if (dd < bd) { bd = dd; best = d; }
  }
  if (best) { pending = { kind: 'dyn', id: best.id }; const off = (best.def && best.def.approach) || .9; return goTo(best.x, best.z + off); }
  let bi = -1, bdi = 36;
  M.items.forEach((it, i) => { if (itemGone(it)) return; const [ax, ay] = toScreen(it.x, it.y, it.z), d = Math.hypot(cx - ax, cy - ay); if (d < bdi) { bdi = d; bi = i; } });
  if (bi >= 0) { pending = { kind: 'item' }; return goTo(M.items[bi].x, M.items[bi].z); }
  ndc.set(cx / innerWidth * 2 - 1, -(cy / innerHeight) * 2 + 1);
  ray.setFromCamera(ndc, cam);
  const o = ray.ray.origin, d = ray.ray.direction;
  for (let t = 0; t < 220; t += .05) {
    const x = o.x + d.x * t, y = o.y + d.y * t, z = o.z + d.z * t, i = cell(x), k = cell(z);
    if (i < 0 || k < 0 || i >= N || k >= N) continue;
    const isWater = M.blocked[idx(i, k)] === 2;
    if (y <= (isWater ? (W + 1) * S - .12 : M.topY(x, z))) { pending = isWater ? { kind: 'water' } : null; return goTo(x, z); }
  }
}
const walkable = (x, z, fromY) => free(cell(x), cell(z)) && Math.abs(M.topY(x, z) - fromY) <= S * 2 + .01;
const clearLine = (x0, z0, x1, z1) => {
  const n = Math.ceil(Math.hypot(x1 - x0, z1 - z0) / .2); let y = M.topY(x0, z0);
  for (let s = 1; s <= n; s++) { const x = x0 + (x1 - x0) * s / n, z = z0 + (z1 - z0) * s / n; if (!walkable(x, z, y)) return false; y = M.topY(x, z); }
  return true;
};

// ---------- Eingabe ----------
const keys = {};
const rotate = d => { yawStep = (yawStep + d + 8) % 8; Snd.fx.click(); };
addEventListener('keydown', e => {
  const k = e.key.toLowerCase();
  if (inTitle) return;
  if (k === 'escape') { if (talking) return; sheetStack.length ? backSheet() : openSheet('sPause'); return; }
  if (k === 'm' && !talking) { sheetStack.length ? closeAll() : openSheet('sMap'); return; }
  if (k === 'j' && !talking) { sheetStack.length ? closeAll() : openSheet('sBook'); return; }
  if (paused) return;
  if (k === 'q') rotate(-1); else if (k === 'e') rotate(1);
  else if (k === ' ' || k === 'f') { if (!talking) { e.preventDefault(); act(); } }
  else keys[k] = true;
});
addEventListener('keyup', e => { keys[e.key.toLowerCase()] = false; });
for (const b of document.querySelectorAll('#act [data-r]')) b.addEventListener('click', () => rotate(+b.dataset.r));
for (const b of document.querySelectorAll('#act [data-z]')) b.addEventListener('click', () => setZoom(zoom * (+b.dataset.z > 0 ? 1 / 1.25 : 1.25)));
$('bCenter').addEventListener('click', () => setFollow(true));
addEventListener('wheel', e => { if (paused) return; e.preventDefault(); setZoom(zoom * Math.exp(e.deltaY * .0015)); }, { passive: false });
const pts = new Map(); let pinch = null, tap = null, drag = null;
canvas.addEventListener('pointerdown', e => {
  try { canvas.setPointerCapture(e.pointerId); } catch (err) {}
  pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
  if (pts.size === 1) { tap = { x: e.clientX, y: e.clientY, t: performance.now() }; drag = { x: e.clientX, y: e.clientY, on: false }; }
  else { tap = null; drag = null; const [a, b] = [...pts.values()]; pinch = { d: Math.max(10, Math.hypot(a.x - b.x, a.y - b.y)), z: zoom }; }
});
canvas.addEventListener('pointermove', e => {
  if (!pts.has(e.pointerId)) return;
  pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
  if (pinch && pts.size >= 2) { const [a, b] = [...pts.values()]; const d = Math.hypot(a.x - b.x, a.y - b.y); if (d > 10) setZoom(pinch.z * pinch.d / d); }
  if (drag && pts.size === 1 && !paused) {
    if (!drag.on && Math.hypot(e.clientX - drag.x, e.clientY - drag.y) > 10) { drag.on = true; tap = null; setFollow(false); }
    if (drag.on) pan(e.clientX - drag.x, e.clientY - drag.y);
    drag.x = e.clientX; drag.y = e.clientY;
  }
});
canvas.addEventListener('pointerup', e => {
  if (tap && pts.size === 1 && performance.now() - tap.t < 500) onTap(e.clientX, e.clientY);
  pts.delete(e.pointerId); if (pts.size < 2) pinch = null; if (!pts.size) { tap = null; drag = null; }
});
canvas.addEventListener('pointercancel', e => { pts.delete(e.pointerId); pinch = null; tap = null; drag = null; });
function pan(dx, dy) {
  const wpp = cam.userData.vh / innerHeight, st = Math.sin(TILT);
  target.x -= Math.cos(yaw) * dx * wpp + Math.sin(yaw) * dy * wpp / st;
  target.z -= -Math.sin(yaw) * dx * wpp + Math.cos(yaw) * dy * wpp / st;
  const lim = HALF - 2; target.x = Math.max(-lim, Math.min(lim, target.x)); target.z = Math.max(-lim, Math.min(lim, target.z));
}
document.addEventListener('pointerdown', () => Snd.unlock(), { capture: true });


// ---------- Zwischenszenen ----------
// Kinobalken, Kamerafahrten, Schrifttafeln, Figuren laufen, Stimmen. Antippen geht weiter, „Überspringen“ springt zur nächsten Entscheidung.

let cine = null, talkCam = null, typing = null, pendingScene = null, pendingSleep = false;
const hex = h => '#' + h.toString(16).padStart(6, '0');
function drawPortrait(id) {
  const c = $('dlgPic');
  if (!id || !LOOK[id]) { c.style.display = 'none'; return; }
  c.style.display = 'block';
  const x = c.getContext('2d'), [shirt, hair, skin] = LOOK[id], px = (col, a, b, w, h) => { x.fillStyle = col; x.fillRect(a, b, w, h); };
  px('#cdb98c', 0, 0, 16, 16); px(hex(shirt), 2, 12, 12, 4); px(hex(skin), 4, 4, 8, 8);
  px(hex(hair), 3, 2, 10, 3); px(hex(hair), 3, 4, 1, 4); px(hex(hair), 12, 4, 1, 4);
  px('#1e140a', 6, 7, 1, 1); px('#1e140a', 9, 7, 1, 1); px('#9a5a4a', 7, 10, 2, 1);
  for (const [col, a, b, w, h] of (CHAR[id] && CHAR[id].portrait) || []) px(col === 'hair' ? hex(hair) : col, a, b, w, h);
  if (CHAR[id] && CHAR[id].pale && Core.C(G, CHAR[id].pale)) px('#d8c8b0', 4, 4, 8, 2);
}
function typeInto(el, text, who, done) {
  if (typing) clearInterval(typing.iv);
  el.textContent = ''; let i = 0; const v = VOICE[who];
  const t = { finish() { clearInterval(t.iv); el.textContent = text; if (typing === t) typing = null; if (done) done(); } };
  t.iv = setInterval(() => { i++; el.textContent = text.slice(0, i); const ch = text[i - 1]; if (v && i % 2 === 0 && /[A-Za-zÄÖÜäöüß]/.test(ch)) Snd.fx.voice(v[0], v[1]); if (i >= text.length) t.finish(); }, 26);
  typing = t;
}
function showCard(text, sub) { const c = $('card'); c.innerHTML = ''; c.append(text); if (sub) { const s = document.createElement('small'); s.textContent = sub; c.appendChild(s); } c.classList.add('on'); }
function hideCard() { $('card').classList.remove('on'); }
function sayLine(who, text) {
  dlg.style.display = 'block'; $('dlgWho').textContent = CHAR[who] ? shownName(who) : who; drawPortrait(who);
  $('dlgCh').innerHTML = '';
  typeInto($('dlgText'), text, who, () => { const m = document.createElement('div'); m.id = 'dlgMore'; m.textContent = '▸ weiter'; $('dlgCh').appendChild(m); });
}
function runScene(steps, onEnd) {
  steps = steps.filter(s => Core.stepOk(G, s));
  if (!settings.scenes) steps = steps.filter(s => s.talk || s.do || s.zoomNow);
  cine = { steps, i: -1, onEnd, cam: null, zoom: zoom, wait: 0, waitTap: false, walk: null, waitTalk: false, follow: false };
  document.body.classList.add('cine'); path = []; pending = null; marker.visible = false; $('skip').classList.add('show');
  nextStep();
}
function nextStep() {
  if (!cine) return;
  hideCard(); if (!talking) dlg.style.display = 'none';
  cine.i++; cine.waitTap = false; cine.wait = 0; cine.walk = null; cine.waitTalk = false; cine.saying = false;
  const st = cine.steps[cine.i];
  if (!st) return endScene();
  if (st.zoomNow) { zoom = st.zoomNow; updateProj(); if (st.look) target.set(st.look[0], 3, st.look[1]); return nextStep(); }
  if (st.cam) { cine.cam = st.cam === 'player' ? { x: P.x, z: P.z } : { x: st.cam[0], z: st.cam[1] }; if (st.zoom) cine.zoom = st.zoom === 'user' ? zoomGoal : st.zoom; cine.wait = st.dur !== undefined ? st.dur : 1.3; if (cine.wait <= 0) return nextStep(); }
  else if (st.card) { showCard(st.card, st.sub); $('card').classList.toggle('dream', !!st.dream); cine.wait = st.dur || 3.2; cine.waitTap = true; }
  else if (st.say) { sayLine(st.say, st.text); cine.waitTap = true; cine.saying = true; }
  else if (st.walk) {
    const d = level.dyn.find(e => e.id === st.walk); if (!d) return nextStep();
    if (st.from) { d.x = st.from[0]; d.z = st.from[1]; d.g.position.set(d.x, M.topY(d.x, d.z), d.z); }
    cine.walk = { d, x: st.to[0], z: st.to[1], sp: st.speed || 1.8 }; cine.follow = !!st.follow; if (cine.follow) cine.cam = { x: d.x, z: d.z };
  }
  else if (st.sfx) { if (Snd.fx[st.sfx]) Snd.fx[st.sfx](); return nextStep(); }
  else if (st.do) { Core.E(G, st.do); return nextStep(); }
  else if (st.talk) { talkingTo = CHAR[st.talk] ? st.talk : null; talkObj = CHAR[st.talk] ? null : st.talk; const n = talk(G, st.talk); if (!n) return nextStep(); showNode(n); cine.waitTalk = true; }
  else if (st.wait) cine.wait = st.wait;
  else return nextStep();
}
function endScene() {
  const cb = cine && cine.onEnd; cine = null; hideCard(); $('skip').classList.remove('show');
  if (!talking) { document.body.classList.remove('cine'); dlg.style.display = 'none'; }
  setFollow(true); refreshDyn(); if (cb) cb();
}
function skipScene() {
  if (!cine) return;
  if (typing) typing.finish();
  if (cine.walk) { const w = cine.walk; w.d.x = w.x; w.d.z = w.z; w.d.g.position.set(w.x, M.topY(w.x, w.z), w.z); cine.walk = null; }
  if (cine.waitTalk) return;
  for (;;) {
    const st = cine.steps[cine.i + 1];
    if (!st || st.talk) break;
    cine.i++;
    if (st.zoomNow) { zoom = st.zoomNow; updateProj(); }
    if (st.walk) { const d = level.dyn.find(e => e.id === st.walk); if (d) { d.x = st.to[0]; d.z = st.to[1]; d.g.position.set(d.x, M.topY(d.x, d.z), d.z); } }
    if (st.cam && st.zoom) cine.zoom = st.zoom === 'user' ? zoomGoal : st.zoom;
    if (st.do) Core.E(G, st.do);
  }
  nextStep();
}
function cineTap() {
  if (typing) { typing.finish(); return; }
  if (cine && cine.waitTap) nextStep();
}
function tickScene(dt) {
  if (!cine) return;
  if (cine.waitTalk) { if (!talking) nextStep(); return; }
  if (cine.walk) {
    const w = cine.walk, d = w.d, dx = w.x - d.x, dz = w.z - d.z, dd = Math.hypot(dx, dz);
    if (dd < .05) { cine.walk = null; nextStep(); return; }
    const st = Math.min(dd, w.sp * dt); d.x += dx / dd * st; d.z += dz / dd * st;
    d.g.position.set(d.x, M.topY(d.x, d.z), d.z); d.g.rotation.y = Math.atan2(dx, dz);
    d.walkT = (d.walkT || 0) + dt * 11; const L = d.g.userData.legs; if (L) { L[0].position.y = .17 + Math.max(0, Math.sin(d.walkT)) * .1; L[1].position.y = .17 + Math.max(0, -Math.sin(d.walkT)) * .1; }
    if (cine.follow) cine.cam = { x: d.x, z: d.z };
    return;
  }
  if (cine.saying) return;
  if (cine.wait > 0) { cine.wait -= dt; if (cine.wait <= 0) nextStep(); }
}
$('skip').addEventListener('pointerup', e => { e.stopPropagation(); skipScene(); });
document.addEventListener('pointerup', e => { if (cine && !talking && !e.target.closest('.sheet')) cineTap(); });

// Szenen
function sceneDay(res, collapsed) {
  const d = Core.dayScene(G);
  const s = [{ zoomNow: 2.3 }, { cam: 'player', zoom: 2.3, dur: .2 },
    { card: dayLabel(), sub: (res && !res.warm ? (collapsed ? 'Erschöpft eingeschlafen, ohne Feuer. ' : 'Eine kalte Nacht. ') : '') + snowLabel(), dur: 2.8 }];
  if (d.dream && !G.cycleDone) s.push({ card: d.dream, dur: 3.4, dream: true });
  if (d.line && !G.cycleDone) s.push({ card: d.line, dur: 2.6 });
  s.push(...d.tour);
  s.push({ cam: 'player', zoom: 'user', dur: 1.4 });
  return s;
}
const sceneFirst = id => [{ cam: 'player', zoom: 2, dur: 1.6 }, { card: MAPS[id].firstVisit.title, sub: MAPS[id].firstVisit.sub, dur: 3.4 }, { cam: 'player', zoom: 'user', dur: 1.2 }];

// ---------- Titel, Start ----------
function toTitle() {
  inTitle = true; paused = true; document.body.classList.add('nohud');
  $('title').style.display = 'flex';
  $('tCont').style.display = G && !saveBlocked && store.get(SAVE_KEY) ? '' : 'none';
  $('titleMsg').textContent = saveProblem;
}
function enterGame() { inTitle = false; paused = false; $('title').style.display = 'none'; document.body.classList.remove('nohud'); updateHud(); renderMind(); }
function startNew() {
  if (saveBlocked) { const raw = store.get(SAVE_KEY); if (raw) store.set(SAVE_KEY + '-gesichert-' + Date.now(), raw); saveBlocked = false; saveProblem = ''; }
  G = newState(); loadMap(G.map, { x: G.x, z: G.z }, true);
  enterGame(); save(); updateHud();
  runScene(Core.scene('opening'), () => openSheet('sIntro'));
}
$('tNew').addEventListener('click', () => { Snd.unlock(); if (G && store.get(SAVE_KEY) && !saveBlocked && G.chron.length + G.mem.length > 0) { inTitle = false; $('title').style.display = 'none'; document.body.classList.remove('nohud'); openSheet('sConfirm'); } else startNew(); });
$('tCont').addEventListener('click', () => { Snd.unlock(); enterGame(); banner(dayLabel(), snowLabel()); });
$('tSet').addEventListener('click', () => { Snd.unlock(); openSheet('sSet'); });
$('tAbout').addEventListener('click', () => { Snd.unlock(); openSheet('sAbout'); });
$('introGo').addEventListener('click', () => { closeAll(); });
addEventListener('visibilitychange', () => { if (document.hidden) save(); });
addEventListener('pagehide', save);

// ---------- Licht über den Tag ----------
const cA = new THREE.Color(), cB = new THREE.Color();
function applyLight(h, cold) {
  const day = h < 18 ? 1 : h < 21.5 ? 1 - (h - 18) / 3.5 * .72 : .28;
  const morning = h < 9 ? (9 - h) / 2 : 0, dusk = h >= 17 && h < 21 ? Math.sin((h - 17) / 4 * Math.PI) : 0;
  sun.intensity = .85 * day * (1 - cold * .25); hemi.intensity = .5 * (.45 + .55 * day);
  cA.setHex(0xfff0d0); cB.setHex(0xffa860); sun.color.copy(cA).lerp(cB, Math.min(1, dusk * .8 + morning * .4));
  cA.setHex(0xfff2d8); cB.setHex(0x5a6aa8); hemi.color.copy(cA).lerp(cB, Math.min(1, 1 - day + cold * .35));
  cA.setHex(0x2a2014); cB.setHex(0x0c1020); bg.copy(cA).lerp(cB, 1 - day);
}

// ---------- Schleife ----------
const fwd = new THREE.Vector3(), rgt = new THREE.Vector3(), up = new THREE.Vector3(), tmp = new THREE.Vector3(), snapped = new THREE.Vector3();
let last = performance.now(), walkT = 0, hudT = 0, stepT = 0, saveT = 20, lastHour = -1, sndT = 0, memT = 0;
let lastAmb = { water: 0, night: false, map: '', lake: false, sheep: false, sick: false, snow: false, childCough: false };
function tick(dt, now) {
  const goal = yawStep * Math.PI / 4, diff = ((goal - yaw + Math.PI * 3) % (Math.PI * 2)) - Math.PI;
  yaw += diff * Math.min(1, dt * 12); if (Math.abs(diff) < .001) yaw = goal;
  let moving = false;
  if (!paused && !switching && !talking && !cine) {
    G.hours += dt / HOUR_SEC;
    G.food = Math.max(0, G.food - dt / HOUR_SEC * NEEDS.food.perHour); G.water = Math.max(0, G.water - dt / HOUR_SEC * (sick() ? NEEDS.water.perHourSick : NEEDS.water.perHour));
    if (G.hours >= PACK.cycle.warnHour && G.nightToast < 1) { G.nightToast = 1; if ((G.inv[FIRE.item] || 0) < woodNeed(G)) toast('Es wird Abend. Für das Feuer heute Nacht fehlt noch Holz.'); }
    if (G.hours >= PACK.cycle.darkHour && G.nightToast < 2) { G.nightToast = 2; toast('Es wird dunkel. Schlafen kannst du an der Tür deiner Hütte.'); }
    if (G.hours >= PACK.cycle.tiredHour && G.nightToast < 3) { G.nightToast = 3; toast('Du bist sehr müde. Um Mitternacht schläfst du ein, wo du stehst.'); }
    if (G.hours >= 24) goSleep(true);
    const slow = (G.food <= 0 || G.water <= 0 ? .6 : 1) * (sick() ? NEEDS.sickSpeed : 1);
    let mx = (keys.d || keys.arrowright ? 1 : 0) - (keys.a || keys.arrowleft ? 1 : 0), mz = (keys.s || keys.arrowdown ? 1 : 0) - (keys.w || keys.arrowup ? 1 : 0);
    if (mx || mz) {
      path = []; pending = null; if (!follow) setFollow(true);
      const l = Math.hypot(mx, mz); mx /= l; mz /= l;
      const dx = Math.cos(yaw) * mx + Math.sin(yaw) * mz, dz = -Math.sin(yaw) * mx + Math.cos(yaw) * mz;
      const st = 3.6 * slow * dt, nx = P.x + dx * st, nz = P.z + dz * st;
      if (walkable(nx, nz, P.y)) { P.x = nx; P.z = nz; } else if (walkable(nx, P.z, P.y)) P.x = nx; else if (walkable(P.x, nz, P.y)) P.z = nz;
      P.face = Math.atan2(dx, dz); moving = true;
    } else if (path.length) {
      while (path.length > 1 && clearLine(P.x, P.z, path[1].x, path[1].z)) path.shift();
      const wp = path[0], dx = wp.x - P.x, dz = wp.z - P.z, d = Math.hypot(dx, dz), st = 3.6 * slow * dt;
      if (d <= st) { P.x = wp.x; P.z = wp.z; path.shift(); } else { P.x += dx / d * st; P.z += dz / d * st; }
      if (d > .001) P.face = Math.atan2(dx, dz);
      moving = true;
      if (pending && pending.kind === 'dyn') { const dd = level.dyn.find(e => e.id === pending.id); if (dd && Math.hypot(P.x - dd.x, P.z - dd.z) < 1.4) arrive(); }
      if (!path.length) arrive();
    }
    G.x = P.x; G.z = P.z;
    // Figuren, die dir folgen (z. B. ein Kind am ersten Tag)
    for (const L of level.dyn) {
      if (L.type !== 'npc' || !L.follow) continue;
      const dx = P.x - L.x, dz = P.z - L.z, dd = Math.hypot(dx, dz);
      if (dd > 1.6) { const sp = Math.min(dd - 1.6, 3.4 * dt) / dd, nx = L.x + dx * sp, nz = L.z + dz * sp; if (walkable(nx, nz, M.topY(L.x, L.z)) || dd > 6) { L.x = nx; L.z = nz; } L.g.rotation.y = Math.atan2(dx, dz); L.g.position.x = L.x; L.g.position.z = L.z; L.walk = (L.walk || 0) + dt * 11; L.g.userData.legs[0].position.y = .17 + Math.max(0, Math.sin(L.walk)) * .1; L.g.userData.legs[1].position.y = .17 + Math.max(0, -Math.sin(L.walk)) * .1; }
      if (!free(cell(L.x), cell(L.z))) { L.x = P.x; L.z = P.z; }
      followPos[L.id] = { x: L.x, z: L.z, map: M.id };
      const lines = CHAR[L.id].chatter;
      if (lines && lines.length) { chatterT -= dt; if (chatterT <= 0) { chatterT = 14 + Math.random() * 8; ping(CHAR[L.id].name + ': ' + lines[Math.floor(Math.random() * lines.length)]); } }
    }
    // Hunger und Durst: Warnung, dann Zusammenbruch
    if (G.food <= 0 || G.water <= 0) {
      G.faint += dt / HOUR_SEC;
      if (faintWarn < 2) { faintWarn = 2; toast(G.food <= 0 ? 'Dir ist schwindlig vor Hunger.' : 'Deine Zunge klebt am Gaumen. Du musst trinken.'); }
      if (G.faint >= NEEDS.faint.after) doFaint(G.food <= 0 ? 'Hunger' : 'Durst');
    } else { G.faint = 0; if ((G.food < 15 || G.water < 15) && faintWarn < 1) { faintWarn = 1; toast(G.food < 15 ? 'Du hast großen Hunger.' : 'Du hast großen Durst.'); } if (G.food >= 25 && G.water >= 25) faintWarn = 0; }
    const ci = cell(P.x), ck = cell(P.z);
    for (const ex of M.exits) {
      const atEdge = (ex.side === 'east' && ci >= N - 2) || (ex.side === 'west' && ci <= 1) || (ex.side === 'south' && ck >= N - 2) || (ex.side === 'north' && ck <= 1);
      if (atEdge && inCorridor(ci, ck, ex)) { changeMap(ex); break; }
    }
    if (moving) { stepT -= dt; if (stepT <= 0) { stepT = .3; Snd.fx.step(); } }
    if (Math.floor(G.hours) !== lastHour) { lastHour = Math.floor(G.hours); refreshDyn(); }
    memT -= dt;
    if (memT <= 0) {
      memT = .5;
      const persons = level.dyn.filter(d => d.type === 'npc' && Math.hypot(P.x - d.x, P.z - d.z) < 4).map(d => d.id);
      const back = refreshMemory(G, P.x, P.z, persons);
      if (back.length) { Snd.fx.memo(); ping('Dir fällt wieder ein: ' + back[0].text); renderMind(); }
    }
    saveT -= dt; if (saveT <= 0) { saveT = 20; save(); }
  }
  for (const s of level.sheep) {
    const g = s.g, dx = s.tx - g.position.x, dz = s.tz - g.position.z, d = Math.hypot(dx, dz);
    if (d < .1) { s.wait -= dt; if (s.wait < 0) { s.tx = g.position.x + (Math.random() - .5) * 5; s.tz = g.position.z + (Math.random() - .5) * 5; s.wait = 1 + Math.random() * 4; } }
    else { const nx = g.position.x + dx / d * dt * .8, nz = g.position.z + dz / d * dt * .8;
      if (walkable(nx, nz, g.position.y) && Math.hypot(nx - 2, nz + 2) > 6) { g.position.x = nx; g.position.z = nz; g.rotation.y = Math.atan2(dx, dz); } else { s.tx = g.position.x; s.tz = g.position.z; }
      g.position.y = M.topY(g.position.x, g.position.z); }
  }
  for (const r of level.deer) {
    const g = r.g, pd = Math.hypot(P.x - g.position.x, P.z - g.position.z);
    if (pd < 4) { const a = Math.atan2(g.position.x - P.x, g.position.z - P.z); r.tx = g.position.x + Math.sin(a) * 4; r.tz = g.position.z + Math.cos(a) * 4; r.run = 1; }
    else if (r.run && pd > 8) { r.run = 0; r.tx = r.hx; r.tz = r.hz; }
    const dx = r.tx - g.position.x, dz = r.tz - g.position.z, d = Math.hypot(dx, dz), sp = r.run ? 4 : .6;
    if (d > .1) { const nx = g.position.x + dx / d * dt * sp, nz = g.position.z + dz / d * dt * sp;
      if (walkable(nx, nz, g.position.y)) { g.position.x = nx; g.position.z = nz; g.rotation.y = Math.atan2(dx, dz); } else { r.tx = g.position.x; r.tz = g.position.z; }
      g.position.y = M.topY(g.position.x, g.position.z); }
    else { r.wait -= dt; if (r.wait < 0) { r.wait = 2 + Math.random() * 4; r.tx = r.hx + (Math.random() - .5) * 3; r.tz = r.hz + (Math.random() - .5) * 3; } }
  }
  for (const d of level.dyn) {
    if (d.type === 'npc') { if (Math.hypot(P.x - d.x, P.z - d.z) < 5) d.g.rotation.y = Math.atan2(P.x - d.x, P.z - d.z); d.g.position.y = M.topY(d.x, d.z) + (d.pose === 'hop' ? Math.abs(Math.sin(now / 250)) * .12 : 0); }
    if (d.g.userData.mark) { d.g.userData.mark.position.y = (d.type === 'npc' ? 1.5 / LOOK[d.id][4] : 1.2) + Math.sin(now / 300) * .08; d.g.userData.mark.rotation.y = -d.g.rotation.y + yaw; }
    if (d.id === 'smoke') d.g.userData.puffs.forEach((m, i) => { const t = ((now / 1000 * .35) + i / 6) % 1; m.position.set(Math.sin(t * 6 + i) * .15, t * 2.6, 0); m.scale.setScalar(.6 + t * 1.2); });
  }
  marker.visible = path.length > 0; if (marker.visible) marker.scale.setScalar(1 + Math.sin(now / 150) * .15);
  P.y += (M.topY(P.x, P.z) - P.y) * Math.min(1, dt * 14);
  walkT = moving ? walkT + dt * 11 : 0;
  player.position.set(P.x, P.y, P.z); player.rotation.y = P.face;
  player.userData.legs[0].position.y = .17 + Math.max(0, Math.sin(walkT)) * .1; player.userData.legs[1].position.y = .17 + Math.max(0, -Math.sin(walkT)) * .1;
  M.items.forEach((it, i) => { const g = level.itemMeshes[i]; if (!g.visible) return; if (it.kind === 'apple') g.position.y = it.y + Math.sin(now / 400 + i) * .03; const mk = g.userData.mk; if (mk) { mk.visible = settings.marks; mk.position.y = .75 + Math.sin(now / 350 + i) * .08; mk.rotation.y = now / 900; } });
  let h = '';
  if (!talking && !paused) {
    const ii = nearItem();
    if (ii >= 0) h = ITEMS[M.items[ii].kind].name + ' antippen zum Aufheben';
    else { const d = nearDyn(1.8); if (d) { const hd = d.def && d.def.hint; h = d.type === 'npc' ? shownName(d.id) + ' antippen' : !hd ? (d.model === 'deer' ? '' : 'Antippen zum Ansehen') : typeof hd === 'string' ? hd : (G.hours >= ((d.def.use.sleep || {}).minHour || 0) ? hd.ready : hd.early); }
      else if (nearWater()) h = 'Wasser antippen zum Trinken'; }
  }
  const toastOn = $('toast').style.display && $('toast').style.display !== 'none';
  hint.style.display = h && !toastOn ? 'block' : 'none'; hint.textContent = h;
  hudT -= dt; if (hudT <= 0 && !inTitle) { hudT = .25; updateHud(); drawMini(); }
  if (toastTimer > 0 && !paused) { toastTimer -= dt; if (toastTimer <= 0) $('toast').style.display = 'none'; }
  const snowing = G.day >= ((PACK.weather && PACK.weather.snowFromDay) || 1e9);
  applyLight(G.hours, snowing ? 1 : 0);
  snow.visible = snowing;
  if (snowing) { for (let i = 0; i < SNOW_N; i++) { const p = snowP[i]; p[1] -= dt * (1.2 + (i % 5) * .15); p[0] += Math.sin(now / 900 + i) * dt * .3; if (p[1] < 0) { p[1] = 12; p[0] = Math.random() * 24 - 12; p[2] = Math.random() * 24 - 12; } snowO.position.set(target.x + p[0], target.y + p[1] - 2, target.z + p[2]); snowO.updateMatrix(); snow.setMatrixAt(i, snowO.matrix); } snow.instanceMatrix.needsUpdate = true; }
  sndT -= dt;
  if (sndT <= 0) { sndT = .5; let wn = 0; const i0 = cell(P.x), k0 = cell(P.z); for (let a = -10; a <= 10 && !wn; a += 2) for (let b = -10; b <= 10; b += 2) { const ii = i0 + a, kk = k0 + b; if (ii >= 0 && kk >= 0 && ii < N && kk < N && M.blocked[idx(ii, kk)] === 2) { wn = 1; break; } }
    Snd.setMood({ night: G.hours >= 20.5, quiet: talking || sheetStack.includes('mirror'), tense: G.hours >= PACK.cycle.warnHour && (G.inv[FIRE.item] || 0) < woodNeed(G) });
    const MD = MAPS[M.id], sa = MD.sheepArea;
    for (const d of level.dyn) if (d.type === 'npc') { const nn = npcsFor(G, M.id).find(n => n.id === d.id); d.follow = !!(nn && nn.follow); }
    lastAmb = { water: wn, night: G.hours >= 20.5, map: M.id, lake: !!MD.lakeAmbience, sheep: !!sa && Math.hypot(P.x - sa.x, P.z - sa.z) < sa.r, sick: sick(), snow: snowing, childCough: (MD.ambient || []).some(a => a.sound === 'childCough' && Core.C(G, a.when)) }; }
  Snd.ambience(dt, lastAmb); Snd.schedule();
  tickScene(dt);
  const zt = cine ? cine.zoom : talkCam ? talkCam.zoom : zoomGoal;
  if (Math.abs(zt - zoom) > .001) { zoom += (zt - zoom) * Math.min(1, dt * (cine || talkCam ? 2.2 : 8)); updateProj(); }
  const focus = cine && cine.cam ? cine.cam : talkCam;
  if (focus) target.lerp(tmp.set(focus.x, M.topY(focus.x, focus.z) + .5, focus.z), Math.min(1, dt * 2.6));
  else if (follow) target.lerp(tmp.set(P.x, P.y + .5, P.z), Math.min(1, dt * 6));
  else target.y += (M.topY(target.x, target.z) + .5 - target.y) * Math.min(1, dt * 6);
  if (inTitle) yaw += dt * .05;
  fwd.set(Math.sin(yaw) * Math.cos(TILT), Math.sin(TILT), Math.cos(yaw) * Math.cos(TILT));
  rgt.set(Math.cos(yaw), 0, -Math.sin(yaw)); up.crossVectors(fwd, rgt).normalize();
  const upp = cam.userData.vh / innerHeight, tr = target.dot(rgt), tu = target.dot(up);
  snapped.copy(target).addScaledVector(rgt, Math.round(tr / upp) * upp - tr).addScaledVector(up, Math.round(tu / upp) * upp - tu);
  cam.position.copy(snapped).addScaledVector(fwd, 80); cam.up.set(0, 1, 0); cam.lookAt(snapped);
  sun.target.position.copy(snapped); sun.position.set(snapped.x + 22, snapped.y + 38, snapped.z + 14);
  cutU.uF.value.copy(fwd); if (follow) cutU.uT.value.set(P.x, P.y, P.z); else cutU.uT.value.set(target.x, target.y - .5, target.z); cutU.uR.value = 3.2 * Math.max(.8, Math.min(1.6, zoom));
}
// Szenen auslösen, wenn das Spiel frei ist
function sceneTriggers() {
  if (cine || talking || paused || switching || inTitle) return;
  if (pendingScene) { const sc = pendingScene; pendingScene = null; runScene(sc); return; }
  const t = Core.trigger(G, M.id, level.dyn.map(d => d.id));
  if (t) { G.flags[t.once] = true; return runScene(Core.scene(t.scene)); }
}
const loop = now => {
  const dt = Math.min(.05, (now - last) / 1000); last = now;
  try { tick(dt, now); sceneTriggers(); } catch (err) { console.error(err); }
  renderer.render(scene, cam);
  requestAnimationFrame(loop);
};

// ---------- Los ----------
G = loadSave();
const hadSave = !!G;
if (!G) G = newState();
loadMap(G.map, { x: G.x, z: G.z }, true);
updateHud();
toTitle();
if (!hadSave) $('tCont').style.display = 'none';
requestAnimationFrame(loop);
if ('serviceWorker' in navigator && location.protocol === 'https:') { try { navigator.serviceWorker.register('sw.js').catch(() => {}); } catch (e) {} }

// Testzugang (nur mit ?test in der Adresse)
if (new URLSearchParams(location.search).has('test')) window.__inkora = { get G() { return G; }, get M() { return M; }, get level() { return level; }, get cine() { return cine; }, get talking() { return talking; }, get switching() { return switching; }, P, useDyn, act, skipScene, cineTap, pickItem, goSleep, loadMap, startNew, closeDlg, sceneTriggers, Core, PACK, $ };
})();
