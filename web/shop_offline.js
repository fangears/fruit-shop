importScripts('offline_manifest.js');

const scope = self.registration.scope;
const prefix = `fruit-shop:${scope}:`;
const cacheName = prefix + self.fruitShopRelease.version;

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(cacheName).then((cache) => cache.addAll(
    self.fruitShopRelease.files.map((path) => new Request(new URL(path, scope), {
      cache: 'reload',
    })),
  )));
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith(prefix) && key !== cacheName) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET' || !request.url.startsWith(scope)) return;
  const url = new URL(request.url);
  const index = new URL('index.html', scope);
  const key = request.mode === 'navigate' &&
    (url.pathname === new URL(scope).pathname || url.pathname === index.pathname)
    ? index
    : request;

  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    return await cache.match(key) ?? fetch(request);
  })());
});
