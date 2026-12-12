'use strict';
var Games = {};
var H = {};
var App = {
  st: null, joined: false, fatal: null, online: false, ws: null,
  lastKey: '', lastMsg: Date.now(), ui: {}, slot: null, tok: null, key: null
};

function esc(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
    return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
  });
}
function $(s) { return document.querySelector(s); }
function rnd(n) {
  var a = 'abcdefghjkmnpqrstuvwxyz23456789', r = '';
  for (var i = 0; i < n; i++) r += a.charAt(Math.floor(Math.random() * a.length));
  return r;
}
function sget(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }
function sset(k, v) { try { localStorage.setItem(k, v); } catch (e) { } }

App.init = function () {
  var q;
  try { q = new URLSearchParams(location.search); } catch (e) { q = { get: function () { return null; } }; }
  App.slot = q.get('s');
  App.tok = q.get('t');
  if (App.slot) {
    var k = sget('pg_key_' + App.slot);
    if (!k) { k = rnd(16); sset('pg_key_' + App.slot, k); }
    App.key = k;
  }
};

App.send = function (o) {
  try { if (App.ws && App.ws.readyState === 1) App.ws.send(JSON.stringify(o)); } catch (e) { }
};
App.act = function (o) { o.t = 'g'; App.send(o); };

App.name = function (id) {
  var ps = (App.st && App.st.room && App.st.room.players) || [];
  for (var i = 0; i < ps.length; i++) if (ps[i].id === id) return ps[i].name || '—';
  return '—';
};

App.toast = function (msg) {
  var t = $('#toast');
  if (!t) return;
  t.textContent = msg;
  t.className = 'show';
  clearTimeout(App.toastT);
  App.toastT = setTimeout(function () { t.className = ''; }, 2800);
};

App.connect = function () {
  if (App.fatal || !App.slot || !App.tok) return;
  var proto = location.protocol === 'https:' ? 'wss://' : 'ws://';
  var ws;
  try { ws = new WebSocket(proto + location.host + '/ws'); }
  catch (e) { setTimeout(App.connect, 2000); return; }
  App.ws = ws;
  ws.onopen = function () {
    App.online = true;
    App.lastMsg = Date.now();
    if (Games.draw && Games.draw.reset) Games.draw.reset();
    App.send({ t: 'join', slot: App.slot, tok: App.tok, key: App.key });
    App.draw();
  };
  ws.onmessage = function (ev) {
    var m;
    try { m = JSON.parse(ev.data); } catch (e) { return; }
    App.lastMsg = Date.now();
    App.onMsg(m);
  };
  ws.onclose = function () {
    if (App.ws !== ws) return;
    App.online = false;
    App.draw();
    if (!App.fatal) setTimeout(App.connect, 1500);
  };
  ws.onerror = function () { try { ws.close(); } catch (e) { } };
};

App.onMsg = function (m) {
  if (m.t === 'joined') { App.joined = true; }
  else if (m.t === 'err') {
    if (m.fatal) { App.fatal = m.msg || 'تعذر الدخول'; try { App.ws.close(); } catch (e) { } App.draw(); }
    else App.toast(m.msg || 'خطأ');
  } else if (m.t === 'state') {
    App.st = m;
    App.draw();
  } else if (m.t === 'ev') {
    var G = App.st && Games[App.st.room.game];
    if (G && G.onEv) G.onEv(m);
  }
};

function view(key, html) {
  var app = $('#app');
  var enter = key !== App.lastKey;
  app.innerHTML = '<div class="screen' + (enter ? ' enter' : '') + '">' + html + '</div>';
  App.lastKey = key;
}
function center(icon, title, sub, extra) {
  return '<div class="center"><div class="icon">' + icon + '</div><h1>' + esc(title) + '</h1>' +
    (sub ? '<p class="muted">' + sub + '</p>' : '') + (extra || '') + '</div>';
}
App.center = center;

function nameHtml(title) {
  var v = App.ui.nmv || '';
  return center('👋', title || 'أهلًا بك!', 'اكتب اسمك الذي سيظهر للجميع',
    '<div style="width:100%;margin-top:10px"><input id="nm" maxlength="14" autocomplete="off" placeholder="اسمك" value="' + esc(v) + '">' +
    '<button class="btn" data-a="setname">دخول</button></div>');
}

H.setname = function () {
  var el = $('#nm');
  var v = el ? el.value : '';
  App.ui.nmv = v;
  App.send({ t: 'name', name: v });
  App.ui.renaming = false;
};
H.rename = function () { App.ui.renaming = true; App.ui.nmv = App.st.room.you.name; App.lastKey = ''; App.draw(); };

App.draw = function () {
  var bar = $('#bar');
  if (bar) bar.innerHTML = (App.online || App.fatal) ? '' : '<div class="offline">🟠 انقطع الاتصال... جاري إعادة المحاولة</div>';
  if (App.fatal) { view('fatal', center('⚠️', 'تعذر الدخول', esc(App.fatal) + '<br>اطلب من المسير «إعادة فتح الرمز» ثم امسح الـ QR من جديد.')); return; }
  if (!App.slot || !App.tok) { view('nolink', center('🔗', 'افتح الرابط من الـ QR', 'امسح الـ QR الخاص بك من هاتف المسير.')); return; }
  if (!App.st) { view('load', '<div class="center"><div class="spin"></div><p class="muted">جاري الاتصال بالمسير...</p></div>'); return; }
  var room = App.st.room, you = room.you;
  if (!you.name || App.ui.renaming) {
    if (App.lastKey !== 'name') view('name', nameHtml(App.ui.renaming ? 'تغيير الاسم' : null));
    return;
  }
  if (room.phase === 'lobby') { view('lobby', lobbyHtml(room)); return; }
  var G = Games[room.game];
  if (!G) { view('nogame', center('🚧', 'هذه اللعبة غير مدعومة في هذه النسخة', '')); return; }
  var out = G.render(App.st);
  if (out.key === App.lastKey && G.update) { G.update(App.st); return; }
  view(out.key, out.html);
  if (G.after) G.after(App.st);
};

function lobbyHtml(room) {
  var ps = room.players, n = 0, rows = '';
  for (var i = 0; i < ps.length; i++) {
    var p = ps[i];
    if (p.joined && p.name) n++;
    rows += '<div class="row"><span>' + (p.online ? '🟢' : (p.joined ? '🟠' : '⚪')) + '</span><span class="nm">' +
      (p.name ? esc(p.name) : '<span class="muted">لم يدخل بعد</span>') + '</span></div>';
  }
  return '<div class="top"><span>✅</span><b class="nm">' + esc(room.you.name) + '</b><button class="mini" data-a="rename">✏️ الاسم</button></div>' +
    '<div class="center" style="flex:0 0 auto;padding:18px 0"><div class="logo">Party Games</div>' +
    '<p class="muted">في انتظار المسير ليبدأ اللعبة...<br>اللاعبون الجاهزون: <b class="gold">' + n + '/' + ps.length + '</b></p></div>' + rows;
}

App.start = function () {
  App.init();
  var app = $('#app');
  app.addEventListener('click', function (e) {
    var b = e.target.closest ? e.target.closest('[data-a]') : null;
    if (!b) return;
    var h = H[b.getAttribute('data-a')];
    if (h) h(b.dataset, b);
  });
  app.addEventListener('input', function (e) { if (e.target && e.target.id === 'nm') App.ui.nmv = e.target.value; });
  app.addEventListener('keydown', function (e) { if (e.key === 'Enter' && e.target && e.target.id === 'nm') H.setname(); });
  function holdOn(e) {
    var el = e.target.closest ? e.target.closest('[data-hold]') : null;
    if (!el) return;
    App.ui.hold = true;
    el.classList.add('show');
    if (e.preventDefault) e.preventDefault();
  }
  function holdOff() {
    if (!App.ui.hold) return;
    App.ui.hold = false;
    var els = document.querySelectorAll('[data-hold]');
    for (var i = 0; i < els.length; i++) els[i].classList.remove('show');
  }
  document.addEventListener('pointerdown', holdOn);
  document.addEventListener('pointerup', holdOff);
  document.addEventListener('pointercancel', holdOff);
  document.addEventListener('contextmenu', function (e) { e.preventDefault(); });
  setInterval(function () {
    if (App.online) {
      App.send({ t: 'ping' });
      if (Date.now() - App.lastMsg > 20000) { try { App.ws.close(); } catch (e) { } }
    }
  }, 6000);
  App.draw();
  App.connect();
};
