// Inkora PWA – Offline-Zwischenspeicher. Version erhöhen, wenn sich Dateien ändern.
const CACHE = 'inkora-pwa-v12';
const CORE = [
  './',
  './index.html',
  './manifest.webmanifest',
  './engine/world.js',
  './engine/core.js',
  './engine/game.js',
  './packs/inkora/pack.json',
  './packs/inkora/book.json',
  './packs/inkora/maps/dorf.json',
  './packs/inkora/maps/wald.json',
  './packs/inkora/maps/see.json',
  './packs/inkora/characters/mara.json',
  './packs/inkora/characters/lio.json',
  './packs/inkora/characters/bero.json',
  './packs/inkora/characters/tomas.json',
  './packs/inkora/characters/ena.json',
  './packs/inkora/characters/fremder.json',
  './packs/inkora/predicates.json',
  './packs/inkora/story.json',
  './icons/icon-192.png',
  './icons/icon-512.png',
  './icons/apple-touch-icon.png',
  'https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js'
];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => Promise.all(CORE.map(u => c.add(u).catch(() => null)))).then(() => self.skipWaiting()));
});

self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});

// Eigene Dateien (Seite, Engine, Packs): zuerst Netz, damit Updates ankommen, sonst Cache.
// Fremde Dateien (three.js): zuerst Cache.
self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const isPage = req.mode === 'navigate';
  if (isPage) {
    e.respondWith(fetch(req).then(r => { const copy = r.clone(); caches.open(CACHE).then(c => c.put('./index.html', copy)); return r; })
      .catch(() => caches.match('./index.html')));
    return;
  }
  if (new URL(req.url).origin === location.origin) {
    e.respondWith(fetch(req).then(r => { if (r && r.ok) { const copy = r.clone(); caches.open(CACHE).then(c => c.put(req, copy)); } return r; })
      .catch(() => caches.match(req, { ignoreSearch: true })));
    return;
  }
  e.respondWith(caches.match(req).then(hit => hit || fetch(req).then(r => {
    if (r && (r.ok || r.type === 'opaque')) { const copy = r.clone(); caches.open(CACHE).then(c => c.put(req, copy)); }
    return r;
  })));
});
