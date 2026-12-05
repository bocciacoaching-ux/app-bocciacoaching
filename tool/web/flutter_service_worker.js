// Reemplaza el service worker que registraban versiones anteriores de la app:
// borra sus cachés, se desinstala y recarga las pestañas abiertas para que
// nadie quede atado a una versión vieja.
self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.map((k) => caches.delete(k)));
    await self.registration.unregister();
    const clients = await self.clients.matchAll({ type: 'window' });
    for (const c of clients) c.navigate(c.url);
  })());
});
