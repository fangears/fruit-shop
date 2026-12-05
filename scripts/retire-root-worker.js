// Serve this script at /shop_offline.js when moving the old root install.
const scope = new URL(self.registration.scope);
const cachePrefix = `fruit-shop:${scope.href}:`;

self.addEventListener('install', (event) => {
  event.waitUntil(self.skipWaiting());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    if (scope.pathname !== '/') return;
    const windows = await self.clients.matchAll({ type: 'window' });
    const keys = await caches.keys();
    await Promise.all(
      keys.filter((key) => key.startsWith(cachePrefix)).map((key) => caches.delete(key)),
    );
    await self.registration.unregister();
    for (const client of windows) {
      const url = new URL(client.url);
      if (url.pathname !== '/' && url.pathname !== '/index.html') continue;
      url.pathname = '/fruit-shop/';
      // The destination can install its own worker after this activation.
      client.navigate(url.href).catch(() => {});
    }
  })());
});
