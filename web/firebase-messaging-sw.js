// Service worker de Firebase Cloud Messaging (notificaciones push en la web).
// Lo registra el SDK de Firebase con su propio alcance
// (/firebase-cloud-messaging-push-scope): no interfiere con la app ni con la caché.
// Los avisos con "notification" los muestra el SDK solo, con el ícono y la
// insignia que envía la API (web/icons/notification-*.png).
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyByf1jIUCYIhfjvwdf9QcztmCBUDPyLQWM',
  appId: '1:492594867983:web:9c63ad0f2bb59530aa187a',
  messagingSenderId: '492594867983',
  projectId: 'boccia-coaching',
  authDomain: 'boccia-coaching.firebaseapp.com',
  storageBucket: 'boccia-coaching.firebasestorage.app',
});

const messaging = firebase.messaging();

// Mensajes solo de datos (sin "notification"): se muestran aquí.
messaging.onBackgroundMessage((payload) => {
  if (payload.notification) return;
  const d = payload.data || {};
  if (!d.title) return;
  self.registration.showNotification(d.title, {
    body: d.body || '',
    icon: '/icons/notification-icon-192.png',
    badge: '/icons/notification-badge-96.png',
    tag: d.referenceId || undefined,
    data: d,
  });
});

// Al tocar la notificación: enfoca una pestaña abierta de la app o abre una nueva.
self.addEventListener('notificationclick', (event) => {
  // Las que muestra el SDK (llevan FCM_MSG) las abre el propio SDK con el enlace de la API.
  if (event.notification.data && event.notification.data.FCM_MSG) return;
  event.notification.close();
  event.waitUntil((async () => {
    const all = await clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const c of all) {
      if (new URL(c.url).origin === self.location.origin && 'focus' in c) return c.focus();
    }
    // Destino de la notificación en la consulta: la app lo abre al cargar.
    const d = event.notification.data || {};
    const q = new URLSearchParams();
    if (d.notificationId) q.set('nid', d.notificationId);
    if (d.kind) q.set('nk', d.kind);
    if (d.referenceId) q.set('nr', d.referenceId);
    if (d.target) q.set('nt', d.target);
    const qs = q.toString();
    return clients.openWindow(qs ? '/?' + qs : '/');
  })());
});
