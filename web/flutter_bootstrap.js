{{flutter_js}}
{{flutter_build_config}}

async function prepareOfflineShop() {
  if (!('serviceWorker' in navigator)) return;
  const scope = new URL('./', document.baseURI);
  const currentRegistration = await navigator.serviceWorker.getRegistration(scope);
  if (currentRegistration?.scope === scope.href) {
    if (navigator.onLine) await currentRegistration.update().catch(() => {});
    return;
  }
  if (navigator.onLine && currentRegistration?.active?.scriptURL ===
      new URL('/shop_offline.js', scope).href) {
    currentRegistration.update().catch(() => {});
  }

  // The release build script generates this file. Debug builds run without a worker.
  const manifest = await fetch(new URL('offline_manifest.js', scope));
  if (!manifest.ok || !manifest.headers.get('Content-Type')?.includes('javascript')) return;
  const registration = await navigator.serviceWorker.register(
    new URL('shop_offline.js', scope),
    { scope: scope.href, updateViaCache: 'none' },
  );
  const worker = registration.installing ?? registration.waiting ?? registration.active;
  if (!worker) return;
  const activated = await new Promise((resolve) => {
    const observeState = () => {
      if (worker.state !== 'activated' && worker.state !== 'redundant') return;
      worker.removeEventListener('statechange', observeState);
      resolve(worker.state === 'activated');
    };
    worker.addEventListener('statechange', observeState);
    observeState();
  });
  if (!activated) return;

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
}

window.addEventListener('fruit-shop-ready', () => {
  prepareOfflineShop().catch((error) => console.error('Preparing offline Fruit Shop:', error));
}, { once: true });

function showOpeningError(error) {
  console.error('Opening Fruit Shop:', error);
  window.dispatchEvent(new Event('fruit-shop-load-error'));
}

_flutter.loader.load({
  onEntrypointLoaded: async (engineInitializer) => {
    try {
      const app = await engineInitializer.initializeEngine();
      await app.runApp();
    } catch (error) {
      showOpeningError(error);
    }
  },
}).catch(showOpeningError);
