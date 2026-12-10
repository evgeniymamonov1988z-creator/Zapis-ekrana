// Общие скрипты сайта: мобильное меню и cookie-баннер.
// Аналитика подключается только после явного согласия посетителя.
(function () {
  'use strict';

  // Владелец сайта помечен cookie mamonov_owner — его визиты и клики
  // не должны попадать в рекламные отчёты Microsoft.
  function isOwner() {
    try { return /(?:^|; )mamonov_owner=[^;]+/.test(document.cookie); }
    catch (e) { return false; }
  }

  // Яндекс.Метрика загружается у всех посетителей сразу (кроме владельца),
  // независимо от баннера cookie — нужно для учёта конверсий в Яндекс.Директе.
  function loadMetrika() {
    if (window.__ymLoaded) return;
    window.__ymLoaded = true;
    (function(m,e,t,r,i,k,a){
      m[i]=m[i]||function(){(m[i].a=m[i].a||[]).push(arguments)};
      m[i].l=1*new Date();
      for (var j = 0; j < document.scripts.length; j++) {if (document.scripts[j].src === r) { return; }}
      k=e.createElement(t),a=e.getElementsByTagName(t)[0],k.async=1,k.src=r,a.parentNode.insertBefore(k,a)
    })(window, document,'script','https://mc.yandex.ru/metrika/tag.js?id=112337107', 'ym');
    ym(112337107, 'init', {webvisor:true, clickmap:true, accurateTrackBounce:true, trackLinks:true});
  }

  // Анонимный счётчик посещений (без cookie и без IP) — для утреннего отчёта.
  try {
    var hitUrl = '/api/hit.php?p=' + encodeURIComponent(location.pathname || '/');
    if (navigator.sendBeacon) { navigator.sendBeacon(hitUrl); }
    else { var hitImg = new Image(); hitImg.src = hitUrl; }
  } catch (e) {}

  // Метрика — сразу для всех посетителей (кроме владельца сайта).
  // Посетитель отключил статистику ссылкой ?notrack=1 (см. политику ПД) — не грузим.
  var noTrack = /(?:^|; )mmnv_notrack=1/.test(document.cookie);
  if (!isOwner() && !noTrack) { loadMetrika(); }

  var burger = document.getElementById('burger');
  var nav = document.getElementById('nav');
  if (burger && nav) {
    burger.addEventListener('click', function () {
      var open = nav.classList.toggle('open');
      burger.setAttribute('aria-expanded', open ? 'true' : 'false');
    });
  }

  // Запоминаем выбранный язык при клике на переключатель RU/EN,
  // чтобы главная страница потом открывалась на нём (см. .htaccess).
  var langLinks = document.querySelectorAll('.lang a[hreflang]');
  for (var li = 0; li < langLinks.length; li++) {
    langLinks[li].addEventListener('click', function () {
      var lg = this.getAttribute('hreflang') === 'en' ? 'en' : 'ru';
      document.cookie = 'sitelang=' + lg + '; path=/; max-age=31536000; samesite=Lax';
    });
  }

  var KEY = 'mt-consent';
  var box = document.getElementById('cookie');
  if (!box) return;

  function save(v) {
    try { localStorage.setItem(KEY, v); } catch (e) {}
    box.classList.remove('show');
  }

  var saved = null;
  try { saved = localStorage.getItem(KEY); } catch (e) {}

  if (!saved) {
    box.classList.add('show');
  }

  var yes = document.getElementById('ck-yes');
  var no = document.getElementById('ck-no');
  // Единый выбор: передаём его и в Google Consent Mode (см. consent.js).
  function gUpdate(g) {
    try {
      if (typeof window.gtag === 'function') {
        var v = g ? 'granted' : 'denied';
        window.gtag('consent', 'update', { ad_storage: v, ad_user_data: v, ad_personalization: v, analytics_storage: v });
      }
    } catch (e) {}
  }
  if (yes) yes.addEventListener('click', function () { save('all'); gUpdate(true); loadStats(); });
  if (no) no.addEventListener('click', function () { save('min'); gUpdate(false); });

  function loadStats() {
    if (window.__statsLoaded) return;
    window.__statsLoaded = true;

    // Яндекс Метрика — уже загружена для всех выше; здесь только подстраховка.
    loadMetrika();

    // Google Analytics 4
    var gaId = 'G-D7DFHB98DV';
    var s = document.createElement('script');
    s.async = 1;
    s.src = 'https://www.googletagmanager.com/gtag/js?id=' + gaId;
    document.head.appendChild(s);
    window.dataLayer = window.dataLayer || [];
    function gtag(){dataLayer.push(arguments);}
    gtag('js', new Date());
    gtag('config', gaId);

    // Microsoft Clarity
    (function(c,l,a,r,i,t,y){
      c[a]=c[a]||function(){(c[a].q=c[a].q||[]).push(arguments)};
      t=l.createElement(r);t.async=1;t.src="https://www.clarity.ms/tag/"+i;
      y=l.getElementsByTagName(r)[0];y.parentNode.insertBefore(t,y);
    })(window, document, "clarity", "script", "yhpug9mvax");

    // Microsoft Advertising UET — считает переходы с рекламы Microsoft.
    // Для владельца сайта не загружаем (чтобы свои визиты не искажали статистику).
    if (!isOwner()) {
      (function(w,d,t,r,u){var f,n,i;w[u]=w[u]||[],f=function(){var o={ti:"187283659"};o.q=w[u],w[u]=new UET(o),w[u].push("pageLoad")},n=d.createElement(t),n.src=r,n.async=1,n.onload=n.onreadystatechange=function(){var s=this.readyState;s&&s!=="loaded"&&s!=="complete"||(f(),n.onload=n.onreadystatechange=null)},i=d.getElementsByTagName(t)[0],i.parentNode.insertBefore(n,i)})(window,document,"script","//bat.bing.com/bat.js","uetq");
    }
  }

  // Клик по кнопке «Скачать демо» = конверсия (Microsoft Ads + Яндекс.Метрика/Директ).
  document.addEventListener('click', function (ev) {
    var el = ev.target;
    var a = (el && el.closest) ? el.closest('a[href*="download.php"], a.js-demo') : null;
    if (!a || isOwner()) return;
    if (window.uetq && typeof window.uetq.push === 'function') {
      window.uetq.push('event', 'download', { 'event_category': 'demo' });
    }
    if (typeof window.ym === 'function') {
      window.ym(112337107, 'reachGoal', 'download_demo');
      var mProd = (a.getAttribute('href') || '').match(/[?&]product=([A-Za-z]+)/);
      var mGoals = { AE: 'download_demo_sr', AF: 'download_demo_kadrik', AG: 'download_demo_diktik' };
      var mGoal = mProd ? mGoals[mProd[1].toUpperCase()] : null;
      if (mGoal) { window.ym(112337107, 'reachGoal', mGoal); }
    }
  }, true);

  if (saved === 'all') loadStats();
})();


// Памятка «что делать с предупреждением Windows» — своя страница для каждой
// программы. Открывается в новой вкладке по клику на кнопку скачивания демо.
// Один раз за сессию для каждой программы. Не зависит от метрики и владельца.
document.addEventListener('click', function (ev) {
  var a = (ev.target && ev.target.closest) ? ev.target.closest('a[href*="download.php"], a.js-demo') : null;
  if (!a) return;
  if (a.getAttribute('data-help') === 'off') return;
  var href = a.getAttribute('href') || '';
  var m = href.match(/[?&]product=([A-Za-z]{2})/);
  var p = m ? m[1].toUpperCase() : 'AE';
  var pages = {
    AE: '/kak-zapustit.html',
    AF: '/kak-zapustit-kadrik.html',
    AG: '/kak-zapustit-diktik.html'
  };
  var isEnglish = /^en\b/i.test(document.documentElement.lang || '') ||
    /^\/en\//i.test(window.location.pathname || '') || /[?&]lang=en(?:&|$)/i.test(href);
  var url = p === 'AE' && isEnglish ? '/en/kak-zapustit.html' : (pages[p] || pages.AE);
  var key = 'launchHelpOpened_' + p + (p === 'AE' && isEnglish ? '_en' : '');
  try {
    if (sessionStorage.getItem(key)) return;
    sessionStorage.setItem(key, '1');
  } catch (e) {}
  try {
    var w = window.open(url, '_blank');
    if (w) { try { w.opener = null; } catch (e) {} }
  } catch (e) {}
});

// Public download total: recorded demo requests, excluding owner and checks.
(function () {
  function updateDownloadCount() {
    var nodes = document.querySelectorAll('[data-dlcount]');
    if (!nodes.length) return;
    var link = document.querySelector('a[href*="download.php"][href*="product="]');
    if (!link) return;
    var match = (link.getAttribute('href') || '').match(/[?&]product=(AE|AF|AG)(?:&|$)/i);
    if (!match) return;
    var product = match[1].toUpperCase();
    fetch('/api/download-count.php?product=' + encodeURIComponent(product), {cache: 'no-store'})
      .then(function (response) { if (!response.ok) throw new Error('count'); return response.json(); })
      .then(function (data) {
        if (typeof data.count !== 'number' || data.count < 0) return;
        for (var i = 0; i < nodes.length; i++) nodes[i].textContent = String(data.count);
      }).catch(function () {});
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', updateDownloadCount);
  else updateDownloadCount();
  window.addEventListener('pageshow', updateDownloadCount);
  document.addEventListener('visibilitychange', function () { if (!document.hidden) updateDownloadCount(); });
  document.addEventListener('click', function (event) {
    var target = event.target.closest ? event.target.closest('a[href*="download.php"]') : null;
    if (target) setTimeout(updateDownloadCount, 1500);
  });
})();
