const CACHE_NAME = 'hushfren-shell-v18';
const SHELL_ASSETS = [
  '/',
  '/tentang/',
  '/privacy/',
  '/pwa/manifest.webmanifest',
  '/assets/icons/icon-192.png',
  '/assets/icons/icon-512.png',
  '/assets/icons/icon-512-maskable.png',
  '/assets/icons/apple-touch-icon.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) =>
      Promise.allSettled(
        SHELL_ASSETS.map((asset) =>
          fetch(asset, { cache: 'reload' }).then((res) => {
            if (res && res.ok && !res.redirected) {
              return cache.put(asset, res);
            }
            return undefined;
          })
        )
      )
    )
  );
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys
          .filter((key) => key !== CACHE_NAME)
          .map((key) => caches.delete(key))
      )
    )
  );
  self.clients.claim();
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return;

  const url = new URL(request.url);

  // Never intercept Supabase API / Realtime / Auth or third-party requests
  if (url.origin !== self.location.origin) {
    return;
  }

  // Network-first for HTML navigations so app updates always arrive immediately
  if (
    request.mode === 'navigate' ||
    url.pathname.endsWith('.html') ||
    url.pathname === '/' ||
    url.pathname === '/tentang' ||
    url.pathname === '/tentang/' ||
    url.pathname === '/privacy' ||
    url.pathname === '/privacy/'
  ) {
    event.respondWith(
      fetch(request)
        .then((response) => {
          if (response && response.ok && !response.redirected) {
            const copy = response.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(request, copy));
          }
          return response;
        })
        .catch(() =>
          caches
            .match(request)
            .then((cached) => cached || caches.match('/'))
        )
    );
    return;
  }

  // Stale-while-revalidate for static local assets (icons, manifest)
  event.respondWith(
    caches.match(request).then((cached) => {
      const fetchPromise = fetch(request)
        .then((response) => {
          if (response && response.ok && !response.redirected) {
            const copy = response.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(request, copy));
          }
          return response;
        })
        .catch(() => cached);
      return cached || fetchPromise;
    })
  );
});

// =============================================================================
// WEB PUSH NOTIFICATIONS (VAPID)
// =============================================================================

self.addEventListener('push', (event) => {
  let payload = {
    title: 'Hushfren',
    body: 'You have a new notification.',
    url: '/',
    tag: 'hushfren-general',
    icon: '/assets/icons/icon-192.png',
    badge: '/assets/icons/icon-192.png',
  };

  if (event.data) {
    try {
      const parsed = event.data.json();
      payload = { ...payload, ...parsed };
    } catch {
      payload.body = event.data.text() || payload.body;
    }
  }

  event.waitUntil(
    self.registration.showNotification(String(payload.title || 'Hushfren'), {
      body: String(payload.body || 'You have a new notification.'),
      icon: '/assets/icons/icon-192.png',
      badge: '/assets/icons/icon-192.png',
      tag: String(payload.tag || 'hushfren-general'),
      renotify: true,
      data: {
        url: typeof payload.url === 'string' ? payload.url : '/',
      },
    })
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  let targetUrl = `${self.location.origin}/`;
  try {
    const parsed = new URL(
      event.notification?.data?.url || '/',
      self.location.origin
    );
    if (parsed.origin === self.location.origin) {
      targetUrl = parsed.href;
    }
  } catch {
    // Fallback to app root on malformed URLs
  }

  event.waitUntil(
    self.clients
      .matchAll({ type: 'window', includeUncontrolled: true })
      .then((clientList) => {
        for (const client of clientList) {
          if (client.url.startsWith(self.location.origin) && 'focus' in client) {
            client.postMessage({ type: 'HUSHFREN_OPEN_URL', url: targetUrl });
            return client.focus();
          }
        }
        if (self.clients.openWindow) {
          return self.clients.openWindow(targetUrl);
        }
        return undefined;
      })
  );
});
