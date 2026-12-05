importScripts('offline_manifest.js');

const scope = self.registration.scope;
const prefix = `fruit-shop:${scope}:`;
const cacheName = prefix + self.fruitShopRelease.version;
const downloadsPath = new URL('downloads/', scope).pathname;

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    const files = self.fruitShopRelease.files;
    const batchSize = 2;
    for (let i = 0; i < files.length; i += batchSize) {
      await cache.addAll(files.slice(i, i + batchSize).map((path) =>
        new Request(new URL(path, scope), { cache: 'reload', priority: 'low' }),
      ));
    }
  })());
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
  if (url.pathname.startsWith(downloadsPath)) return;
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
