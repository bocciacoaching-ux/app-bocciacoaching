// Se carga antes que Flutter (ver index.html). Sin scripts en línea, para que la CSP
// pueda exigir script-src 'self'.
(function () {
  'use strict';

  // 1. La app ya no usa service worker: se desinstala el de versiones anteriores y se
  //    borran sus cachés para que nadie se quede con una versión vieja. Se conserva el
  //    de las notificaciones push (Firebase Cloud Messaging).
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.getRegistrations().then(function (regs) {
      regs.forEach(function (r) {
        var w = r.active || r.waiting || r.installing;
        if (w && w.scriptURL.indexOf('firebase-messaging-sw.js') !== -1) return;
        r.unregister();
      });
    });
  }
  if (window.caches) {
    caches.keys().then(function (keys) {
      keys.forEach(function (k) { caches.delete(k); });
    });
  }

  // 2. Pantalla de carga: se quita cuando Flutter dibuja su primer cuadro.
  var boot = document.getElementById('boot');
  if (!boot) return;

  // Si tarda mucho (red lenta o error), se avisa en vez de dejar la pantalla quieta.
  var slowTimer = setTimeout(function () { boot.classList.add('slow'); }, 20000);

  window.addEventListener('flutter-first-frame', function () {
    clearTimeout(slowTimer);
    boot.classList.add('done');
    boot.removeAttribute('role');
    var reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    setTimeout(function () { boot.remove(); }, reduce ? 0 : 350);
  }, { once: true });
})();
