(function () {
  var W = 1000, HH = 750;
  var COLORS = ['#111111', '#e53935', '#fb8c00', '#fdd835', '#43a047', '#1e88e5', '#8e24aa', '#6d4c41', '#ec407a', '#9e9e9e'];
  var SIZES = [6, 14, 28];
  var D = {
    strokes: [], turnId: null, cv: null, ctx: null, color: '#111111', size: 14, eraser: false,
    cur: null, buf: [], flushT: null, endAt: 0, dur: 80, needSync: true, canDraw: false, tmr: null, keyed: false
  };
  var MEDALS = ['🥇', '🥈', '🥉'];

  function score(g, id) {
    for (var i = 0; i < g.scores.length; i++) if (g.scores[i].id === id) return g.scores[i].pts;
    return 0;
  }
  function ranked(g) {
    var a = g.scores.slice();
    a.sort(function (x, y) { return y.pts - x.pts; });
    return a;
  }
  function top(st) {
    var g = st.g;
    return '<div class="top"><span>🎨</span><b class="nm">' + esc(st.room.you.name) + '</b><span class="chip" id="sc">⭐ ' +
      score(g, st.room.you.id) + '</span></div>';
  }
  function timer() {
    return '<div class="tm"><div class="tmb"><i id="tmb"></i></div><span id="tmt"></span></div>';
  }
  function maskHtml(g) {
    if (g.word) return '<span class="wd">' + esc(g.word) + '</span>' + (g.isDrawer ? '<div class="hint">ارسم هذه الكلمة بدون كتابة!</div>' : '');
    var m = g.mask || [], h = '';
    for (var i = 0; i < m.length; i++) {
      h += m[i] === ' ' ? '<span class="gap"></span>' : '<span class="lb">' + esc(m[i]) + '</span>';
    }
    return h + '<div class="hint">' + m.length + ' حروف</div>';
  }
  function chatHtml(feed) {
    var h = '';
    for (var i = 0; i < feed.length; i++) {
      var f = feed[i];
      if (f.k === 'ok') h += '<div class="msg ok">✅ ' + esc(f.n) + ' خمّن الكلمة! ' + esc(f.t) + '</div>';
      else if (f.k === 'g') h += '<div class="msg"><b>' + esc(f.n) + ':</b> ' + esc(f.t) + '</div>';
      else h += '<div class="msg sys">' + esc(f.t) + '</div>';
    }
    return h;
  }
  function board(g, gains) {
    var r = ranked(g), h = '';
    for (var i = 0; i < r.length; i++) {
      var gain = gains && gains[r[i].id];
      h += '<div class="row"><span class="medal">' + (i < 3 ? MEDALS[i] : (i + 1)) + '</span><span class="nm">' + esc(App.name(r[i].id)) +
        '</span>' + (gain ? '<span class="gain">+' + gain + '</span>' : '') + '<span class="tag gold">' + r[i].pts + '</span></div>';
    }
    return h;
  }

  // ------------------------------------------------------------ canvas
  function clearCanvas() {
    if (!D.ctx) return;
    D.ctx.fillStyle = '#ffffff';
    D.ctx.fillRect(0, 0, W, HH);
  }
  function seg(c, w, prev, p) {
    var x = D.ctx;
    if (!x) return;
    x.strokeStyle = c; x.fillStyle = c; x.lineWidth = w; x.lineCap = 'round'; x.lineJoin = 'round';
    var i = 0;
    if (!prev) {
      x.beginPath(); x.arc(p[0], p[1], w / 2, 0, 6.2832); x.fill();
      prev = [p[0], p[1]]; i = 2;
    }
    x.beginPath(); x.moveTo(prev[0], prev[1]);
    for (; i < p.length; i += 2) x.lineTo(p[i], p[i + 1]);
    x.stroke();
  }
  function redrawAll() {
    clearCanvas();
    for (var i = 0; i < D.strokes.length; i++) {
      var s = D.strokes[i];
      if (s.p.length >= 2) seg(s.c, s.w, null, s.p);
    }
  }
  function last(s) { var n = s.p.length; return n >= 2 ? [s.p[n - 2], s.p[n - 1]] : null; }
  function find(id) {
    for (var i = D.strokes.length - 1; i >= 0; i--) if (D.strokes[i].id === id) return D.strokes[i];
    return null;
  }

  function pt(e) {
    var r = D.cv.getBoundingClientRect();
    return [Math.max(0, Math.min(W, Math.round((e.clientX - r.left) / r.width * W))),
            Math.max(0, Math.min(HH, Math.round((e.clientY - r.top) / r.height * HH)))];
  }
  function flush() {
    clearTimeout(D.flushT); D.flushT = null;
    if (!D.buf.length || !D.cur) return;
    var m = { a: 'seg', id: D.cur.id, c: D.cur.c, w: D.cur.w, p: D.buf };
    if (D.cur.first) { m.n = 1; D.cur.first = false; }
    App.act(m);
    D.buf = [];
  }
  function addPt(p) {
    var s = D.cur;
    seg(s.c, s.w, last(s), p);
    s.p.push(p[0], p[1]);
    D.buf.push(p[0], p[1]);
    if (D.buf.length >= 60) flush();
    else if (!D.flushT) D.flushT = setTimeout(flush, 50);
  }
  function down(e) {
    if (!D.canDraw || D.cur) return;
    if (e.preventDefault) e.preventDefault();
    try { D.cv.setPointerCapture(e.pointerId); } catch (x) { }
    var c = D.eraser ? '#ffffff' : D.color, w = D.eraser ? 36 : D.size;
    var id = 's' + Date.now().toString(36) + Math.floor(Math.random() * 1000);
    var s = { id: id, c: c, w: w, p: [], first: true };
    D.strokes.push(s);
    D.cur = s;
    addPt(pt(e));
  }
  function move(e) {
    if (!D.cur) return;
    if (e.preventDefault) e.preventDefault();
    var evs = e.getCoalescedEvents ? e.getCoalescedEvents() : null;
    if (!evs || !evs.length) evs = [e];
    for (var i = 0; i < evs.length; i++) addPt(pt(evs[i]));
  }
  function up() {
    if (!D.cur) return;
    flush();
    D.cur = null;
  }

  function markTools() {
    var els = document.querySelectorAll('[data-a="color"]');
    for (var i = 0; i < els.length; i++) {
      var on = !D.eraser && els[i].getAttribute('data-c') === D.color;
      els[i].className = 'sw' + (on ? ' sel' : '');
    }
    var ss = document.querySelectorAll('[data-a="size"]');
    for (var j = 0; j < ss.length; j++) {
      var on2 = !D.eraser && Number(ss[j].getAttribute('data-s')) === D.size;
      ss[j].className = 'tb' + (on2 ? ' sel' : '');
    }
    var er = $('#eraser');
    if (er) er.className = 'tb' + (D.eraser ? ' sel' : '');
  }

  H.color = function (d) { D.color = d.c; D.eraser = false; markTools(); };
  H.size = function (d) { D.size = Number(d.s); D.eraser = false; markTools(); };
  H.eraser = function () { D.eraser = !D.eraser; markTools(); };
  H.undo = function () {
    if (!D.canDraw || D.cur) return;
    if (D.strokes.length) { D.strokes.pop(); redrawAll(); App.act({ a: 'undo' }); }
  };
  H.clear = function () {
    if (!D.canDraw || D.cur) return;
    D.strokes = []; redrawAll(); App.act({ a: 'clear' });
  };
  H.pick = function (d) { App.act({ a: 'pick', i: Number(d.i) }); };
  H.guess = function () {
    var el = $('#gs');
    if (!el) return;
    var v = (el.value || '').trim();
    if (!v) return;
    App.act({ a: 'guess', text: v });
    el.value = '';
    if (el.focus) el.focus();
  };

  // ------------------------------------------------------------ screens
  function tools() {
    var h = '<div class="tools">';
    for (var i = 0; i < COLORS.length; i++) {
      h += '<button class="sw" data-a="color" data-c="' + COLORS[i] + '" style="background:' + COLORS[i] + '"></button>';
    }
    h += '</div><div class="tools">';
    for (var j = 0; j < SIZES.length; j++) {
      h += '<button class="tb" data-a="size" data-s="' + SIZES[j] + '">' + ['●', '⬤', '⚫'][j] + '</button>';
    }
    return h + '<button class="tb" id="eraser" data-a="eraser">🧽 ممحاة</button><button class="tb" data-a="undo">↩️ تراجع</button>' +
      '<button class="tb" data-a="clear">🗑 مسح</button></div>';
  }

  function render(st) {
    var g = st.g, ph = g.phase, id = st.room.you.id, key, h = top(st);
    if (ph === 'ready') {
      var names = [];
      for (var i = 0; i < g.order.length; i++) names.push(esc(App.name(g.order[i])));
      return { key: 'draw-ready', html: h + App.center('🎨', 'ارسم وخمّن', 'كل لاعب يرسم كلمة والباقي يخمّنون.<br>كلما خمّنت أسرع، ربحت نقاطًا أكثر!' +
        '<br><br><span class="gold">ترتيب الرسم:</span><br>' + names.join(' ← ') + '<br><br>في انتظار المسير ليبدأ...') };
    }
    if (ph === 'choose') {
      key = 'draw-choose-' + g.turnId + (g.isDrawer ? 'd' : 'g');
      if (g.isDrawer) {
        var b = '<h2>✏️ اختر كلمة لترسمها</h2>' + timer();
        for (var k = 0; k < (g.choices || []).length; k++) {
          b += '<button class="pick" data-a="pick" data-i="' + k + '">' + esc(g.choices[k]) + '</button>';
        }
        return { key: key, html: h + b };
      }
      return { key: key, html: h + timer() + App.center('✏️', App.name(g.drawer) + ' يختار كلمة...', 'استعد للتخمين!') };
    }
    if (ph === 'draw') {
      key = 'draw-play-' + g.turnId;
      var body = timer() + '<div id="mask" class="mask"></div><div class="cvw"><canvas id="cv" width="' + W + '" height="' + HH + '"></canvas></div>';
      if (g.isDrawer) body += tools();
      else body += '<div class="gbar" id="gbar"><input id="gs" maxlength="30" autocomplete="off" placeholder="اكتب تخمينك..."><button class="btn" data-a="guess">إرسال</button></div>' +
        '<div class="ok" id="okbar" style="display:none">✅ خمّنت الكلمة! انتظر باقي اللاعبين...</div>';
      body += '<div class="chat" id="chat"></div>';
      return { key: key, html: h + body };
    }
    if (ph === 'reveal') {
      key = 'draw-reveal-' + g.turnId;
      return { key: key, html: h + '<h2>الكلمة: <span class="gold">' + esc(g.word) + '</span></h2><div class="cvw"><canvas id="cv" width="' + W + '" height="' + HH +
        '"></canvas></div><div style="margin-top:12px">' + board(g, g.gains) + '</div><p class="muted" style="text-align:center">الدور التالي بعد لحظات...</p>' };
    }
    var r = ranked(g), w = r.length ? r[0] : null;
    return { key: 'draw-over', html: h + '<div class="center" style="flex:0 0 auto"><div class="icon">🏆</div><h1>' +
      (w ? esc(App.name(w.id)) + ' فاز!' : 'انتهت اللعبة') + '</h1></div><div style="margin-top:12px">' + board(g, null) +
      '</div><p class="muted" style="text-align:center">في انتظار المسير لبدء لعبة جديدة...</p>' };
  }

  function setTimer(g) {
    D.endAt = Date.now() + (g.left || 0) * 1000;
    D.dur = g.dur || 1;
    tick();
  }
  function tick() {
    var st = App.st;
    if (!st || st.room.game !== 'draw' || !st.g) return;
    var rem = Math.max(0, Math.ceil((D.endAt - Date.now()) / 1000));
    var t = $('#tmt'); if (t) t.textContent = rem;
    var b = $('#tmb'); if (b) b.style.width = Math.min(100, rem / (D.dur || 1) * 100) + '%';
  }
  function ensureTimer() { if (!D.tmr) D.tmr = setInterval(tick, 250); }

  function dyn(st) {
    var g = st.g;
    setTimer(g);
    var m = $('#mask'); if (m) m.innerHTML = maskHtml(g);
    var c = $('#chat'); if (c) { c.innerHTML = chatHtml(g.feed || []); c.scrollTop = c.scrollHeight; }
    var sc = $('#sc'); if (sc) sc.textContent = '⭐ ' + score(g, st.room.you.id);
    var gb = $('#gbar'), ok = $('#okbar');
    if (gb) gb.style.display = g.guessed ? 'none' : 'flex';
    if (ok) ok.style.display = g.guessed ? 'block' : 'none';
  }

  function after(st) {
    var g = st.g;
    ensureTimer();
    D.cur = null; D.buf = [];
    var cv = $('#cv');
    D.cv = cv || null;
    D.ctx = cv && cv.getContext ? cv.getContext('2d') : null;
    D.canDraw = g.phase === 'draw' && g.isDrawer;
    if (D.ctx) {
      if (D.turnId !== g.turnId || D.needSync) {
        D.strokes = []; D.turnId = g.turnId; D.needSync = false;
        clearCanvas();
        App.act({ a: 'sync' });
      } else redrawAll();
      if (D.canDraw) {
        cv.addEventListener('pointerdown', down);
        cv.addEventListener('pointermove', move);
        cv.addEventListener('pointerup', up);
        cv.addEventListener('pointercancel', up);
      }
    }
    if (!D.keyed) {
      D.keyed = true;
      document.addEventListener('keydown', function (e) { if (e.key === 'Enter' && e.target && e.target.id === 'gs') H.guess(); });
    }
    markTools();
    dyn(st);
  }

  function update(st) {
    var g = st.g;
    D.canDraw = g.phase === 'draw' && g.isDrawer;
    if (D.needSync && D.ctx) {
      D.strokes = []; D.turnId = g.turnId; D.needSync = false; clearCanvas();
      App.act({ a: 'sync' });
    }
    dyn(st);
  }

  function onEv(m) {
    if (m.k === 'sync') {
      D.strokes = [];
      var s = m.strokes || [];
      for (var i = 0; i < s.length; i++) D.strokes.push({ id: s[i].id, c: s[i].c, w: s[i].w, p: s[i].p || [] });
      D.turnId = m.turn; D.needSync = false;
      redrawAll();
      return;
    }
    if (m.turn !== D.turnId) { D.needSync = true; return; }
    if (m.k === 'seg') {
      var st = find(m.id);
      if (!st) { st = { id: m.id, c: m.c, w: m.w, p: [] }; D.strokes.push(st); }
      seg(st.c, st.w, last(st), m.p);
      for (var j = 0; j < m.p.length; j++) st.p.push(m.p[j]);
    } else if (m.k === 'undo') { D.strokes.pop(); redrawAll(); }
    else if (m.k === 'clear') { D.strokes = []; redrawAll(); }
  }

  Games.draw = {
    render: render, after: after, update: update, onEv: onEv,
    reset: function () { D.needSync = true; D.cur = null; D.buf = []; }
  };
})();
