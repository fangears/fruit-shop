{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  onEntrypointLoaded: async (engineInitializer) => {
    const app = await engineInitializer.initializeEngine();
    await app.runApp();
    if (!('serviceWorker' in navigator)) return;
    if (navigator.serviceWorker.controller) {
      const registration = await navigator.serviceWorker.getRegistration();
      if (registration && navigator.onLine) {
        await registration.update().catch(() => {});
      }
      return;
    }

    // The release build script generates this file. Debug builds run without a worker.
    const manifest = await fetch(new URL('offline_manifest.js', document.baseURI));
    if (!manifest.ok || !manifest.headers.get('Content-Type')?.includes('javascript')) return;
    const registration = await navigator.serviceWorker.register(
      new URL('shop_offline.js', document.baseURI),
      { updateViaCache: 'none' },
    );
    if (!registration.active) await navigator.serviceWorker.ready;

    const status = document.createElement('div');
    status.setAttribute('role', 'status');
    status.textContent = '可离线使用';
    Object.assign(status.style, {
      position: 'fixed',
      zIndex: '10',
      bottom: 'max(18px, env(safe-area-inset-bottom))',
      left: '50%',
      transform: 'translateX(-50%)',
      padding: '8px 14px',
      borderRadius: '14px',
      background: '#fff1d7',
      color: '#59341d',
      font: '16px system-ui, sans-serif',
      pointerEvents: 'none',
    });
    document.body.append(status);
    setTimeout(() => status.remove(), 3500);
  },
}).catch((error) => console.error('Opening Fruit Shop:', error));
