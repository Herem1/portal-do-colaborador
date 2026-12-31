/* =====================================================
   Service worker do Portal do Colaborador (app instalável).

   Regra: SEMPRE busca a versão nova na internet primeiro.
   A cópia guardada só é usada quando o celular está sem
   internet, para o app abrir e mostrar o aviso de conexão.

   - Só mexe nos arquivos do próprio site (index.html, app.js…).
   - NUNCA guarda nada do Supabase (login, ponto, holerites),
     nem de outros sites (fontes, bibliotecas): essas chamadas
     passam direto, como se o service worker não existisse.
   ===================================================== */
const CACHE = 'portal-v1';

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    for (const k of await caches.keys()) if (k !== CACHE) await caches.delete(k);
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (e) => {
  const req = e.request;
  const url = new URL(req.url);
  // Supabase, CDN, fontes e qualquer outro site: não intercepta.
  if (req.method !== 'GET' || url.origin !== self.location.origin) return;

  e.respondWith((async () => {
    try {
      // 'no-cache' faz o navegador conferir com o servidor se há versão nova.
      const res = await fetch(req, { cache: 'no-cache' });
      if (res.ok && res.type === 'basic') {
        const copia = res.clone();
        caches.open(CACHE).then((c) => c.put(req, copia)).catch(() => {});
      }
      return res;
    } catch (err) {
      const guardado = await caches.match(req, { ignoreSearch: true });
      if (guardado) return guardado;
      if (req.mode === 'navigate') {
        const inicio = await caches.match(new URL('./', self.registration.scope).href);
        if (inicio) return inicio;
      }
      throw err;
    }
  })());
});
