/* =====================================================
   App instalável: registra o service worker e mostra,
   no celular, um aviso de como instalar o portal na tela
   inicial (Android: botão Instalar; iPhone: passo a passo).
   ===================================================== */
(function () {
  if ('serviceWorker' in navigator && location.protocol !== 'file:') {
    window.addEventListener('load', function () {
      navigator.serviceWorker.register('sw.js').catch(function () {});
    });
  }

  var CHAVE = 'portal-aviso-instalar';
  var instalado = matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;
  var celular = matchMedia('(pointer: coarse)').matches;
  var ultimoFechado = Number(localStorage.getItem(CHAVE) || 0);
  var fechadoRecente = Date.now() - ultimoFechado < 30 * 24 * 3600 * 1000;
  if (instalado || !celular || fechadoRecente) return;

  var ua = navigator.userAgent;
  var ios = /iPhone|iPad|iPod/.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  var safari = ios && !/CriOS|FxiOS|EdgiOS|OPiOS/.test(ua);
  var pedido = null;

  var css = document.createElement('style');
  css.textContent =
    '.pwa-aviso{position:fixed;left:50%;transform:translateX(-50%);bottom:calc(84px + env(safe-area-inset-bottom));' +
    'width:calc(100% - 24px);max-width:456px;background:#fff;color:#16202c;border-radius:14px;' +
    'box-shadow:0 10px 40px rgba(16,36,62,.25);padding:14px 14px 14px 12px;display:flex;gap:12px;align-items:flex-start;z-index:30;font-size:14px}' +
    '.pwa-aviso img{width:44px;height:44px;border-radius:10px;flex:none}' +
    '.pwa-aviso b{display:block;margin-bottom:2px}' +
    '.pwa-aviso p{margin:0;color:#4a5a6e;font-size:13px;line-height:1.4}' +
    '.pwa-aviso .pwa-acoes{display:flex;gap:8px;margin-top:10px}' +
    '.pwa-aviso button{border:0;border-radius:9px;padding:8px 14px;font:inherit;font-size:13.5px;font-weight:600;cursor:pointer}' +
    '.pwa-aviso .pwa-sim{background:#33479a;color:#fff}' +
    '.pwa-aviso .pwa-nao{background:#eef1f6;color:#4a5a6e}' +
    '@media print{.pwa-aviso{display:none!important}}';

  function fechar(el) {
    localStorage.setItem(CHAVE, String(Date.now()));
    el.remove();
  }

  function mostrar(texto, comBotao) {
    if (document.querySelector('.pwa-aviso')) return;
    document.head.appendChild(css);
    var el = document.createElement('div');
    el.className = 'pwa-aviso';
    el.setAttribute('role', 'dialog');
    el.setAttribute('aria-label', 'Instalar o app');
    el.innerHTML =
      '<img src="icones/icone-192.png" alt="">' +
      '<div><b>Instale o Portal no celular</b><p>' + texto + '</p>' +
      '<div class="pwa-acoes">' +
      (comBotao ? '<button class="pwa-sim" type="button">Instalar</button>' : '') +
      '<button class="pwa-nao" type="button">' + (comBotao ? 'Agora não' : 'Entendi') + '</button></div></div>';
    el.querySelector('.pwa-nao').onclick = function () { fechar(el); };
    var sim = el.querySelector('.pwa-sim');
    if (sim) sim.onclick = function () {
      if (!pedido) return fechar(el);
      pedido.prompt();
      pedido.userChoice.then(function () { pedido = null; el.remove(); });
    };
    document.body.appendChild(el);
  }

  // Android (Chrome, Edge, Samsung Internet): o navegador avisa quando dá para instalar.
  window.addEventListener('beforeinstallprompt', function (e) {
    e.preventDefault();
    pedido = e;
    setTimeout(function () {
      mostrar('Ele fica com ícone na tela inicial e abre como um aplicativo.', true);
    }, 2500);
  });
  window.addEventListener('appinstalled', function () {
    var el = document.querySelector('.pwa-aviso');
    if (el) el.remove();
  });

  // iPhone: o Safari não tem botão de instalar, então explicamos o caminho.
  if (ios) {
    setTimeout(function () {
      mostrar(safari
        ? 'Toque em <b style="display:inline">Compartilhar</b> (o quadrado com a seta para cima) e depois em <b style="display:inline">Adicionar à Tela de Início</b>.'
        : 'Abra este endereço no <b style="display:inline">Safari</b>, toque em Compartilhar e depois em Adicionar à Tela de Início.', false);
    }, 2500);
  }
})();
