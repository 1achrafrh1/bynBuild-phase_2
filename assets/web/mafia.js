(function () {
  var ROLES = {
    mafia: { ar: 'مافيا', em: '🔪', rgb: '239,83,80', hint: 'في الليل تختار من تقتله. في النهار تتظاهر أنك بريء.' },
    doctor: { ar: 'طبيب', em: '🩺', rgb: '38,166,154', hint: 'في الليل تختار من تحميه من القتل. تحمي نفسك مرة واحدة فقط، ولا تحمي نفس الشخص ليلتين متتاليتين.' },
    detective: { ar: 'محقق', em: '🔎', rgb: '66,165,245', hint: 'في الليل تسأل عن شخص تشك أنه مافيا، والنظام يجيبك بنعم أو لا.' },
    citizen: { ar: 'مواطن صالح', em: '🙂', rgb: '242,184,75', hint: 'ليس لك قدرة ليلية. ناقش وصوّت في النهار لكشف المافيا.' }
  };
  function role(k) { return ROLES[k] || ROLES.citizen; }

  function top(st) {
    var g = st.g, r = role(g.role);
    return '<div class="top"><span>' + (g.alive ? '❤️' : '💀') + '</span><b class="nm">' + esc(st.room.you.name) +
      '</b><button class="mini" data-a="peek">' + r.em + ' دوري</button></div>';
  }

  function roleCard(g) {
    var r = role(g.role), show = !!App.ui.hold, al = [];
    var a = g.allies || [];
    for (var i = 0; i < a.length; i++) al.push(esc(App.name(a[i].id)) + (a[i].alive ? '' : ' (ميت)'));
    return '<div class="rcard' + (show ? ' show' : '') + '" data-hold="1" style="--rgb:' + r.rgb + '">' +
      '<div class="face back"><div class="big">🎭</div><div class="t">اضغط مع الاستمرار<br>لإظهار دورك</div>' +
      '<div class="s">تأكد أن لا أحد يرى شاشتك</div></div>' +
      '<div class="face front"><div class="big">' + r.em + '</div><div class="rn">' + r.ar + '</div><p>' + r.hint + '</p>' +
      (g.role === 'mafia' && al.length ? '<div class="ally">🤝 زميلك في المافيا: ' + al.join('، ') + '</div>' : '') +
      '</div></div>';
  }

  function picks(ids, sel, act) {
    var h = '';
    for (var i = 0; i < ids.length; i++) {
      h += '<button class="pick' + (ids[i] === sel ? ' sel' : '') + '" data-a="' + act + '" data-id="' + ids[i] + '">' +
        esc(App.name(ids[i])) + '</button>';
    }
    return h;
  }

  function roleLine(g, id) {
    if (!g.revealDead) return null;
    for (var i = 0; i < g.players.length; i++) {
      if (g.players[i].id === id && g.players[i].role) return 'كان دوره: ' + role(g.players[i].role).ar;
    }
    return null;
  }

  function night(st) {
    var g = st.g;
    if (!g.alive) return center('💀', 'أنت خارج اللعبة', 'الليل جارٍ... تابع كمتفرج.');
    var pr = g.prompt;
    if (!pr) return center('🌙', 'الليل...', 'انتظر.');
    var titles = { kill: '🔪 من تريد أن تقتل؟', save: '🩺 من تريد أن تحمي؟', probe: '🔎 هل تشك أن أحدًا هو المافيا؟ اختر شخصًا', fake: '🌙 اختر من تشك فيه' };
    var h = '<h2>' + (titles[pr.kind] || titles.fake) + '</h2>';
    if (pr.kind === 'kill') {
      var al = g.allies || [], names = [];
      for (var i = 0; i < al.length; i++) names.push(esc(App.name(al[i].id)) + (al[i].alive ? '' : ' (ميت)'));
      if (names.length) {
        h += '<p class="muted" style="text-align:center;color:#ff8a80">زميلك: ' + names.join('، ') +
          (g.allyPick ? '<br>اختياره: ' + esc(App.name(g.allyPick)) : '<br>لم يختر بعد') + '</p>';
      }
    }
    if (pr.kind === 'probe') {
      var ps = g.probes || [];
      for (var j = 0; j < ps.length; j++) {
        if (ps[j].round === g.round) {
          h += '<div class="res">النتيجة: ' + esc(ps[j].name) + ' ← ' + (ps[j].mafia ? 'نعم، مافيا 🔪' : 'لا، ليس مافيا ✅') + '</div>';
        }
      }
    }
    h += picks(pr.options, pr.picked, 'act');
    if (pr.picked) h += '<div class="ok">✓ تم الاختيار — يمكنك التغيير قبل نهاية الليل</div>';
    return h;
  }

  function morning(st) {
    var g = st.g, n = g.night || {}, k = n.killed;
    if (!k) return center('☀️', 'صباح الخير!', n.saved ? 'لا أحد مات.<br>🛡 نجا شخص من محاولة اغتيال بفضل الطبيب!' : 'مرت الليلة بسلام، لا أحد مات.');
    var me = k === st.room.you.id;
    return center('💀', me ? 'لقد قُتلت هذه الليلة' : 'مات: ' + App.name(k),
      me ? 'أنت الآن خارج اللعبة، تابع كمتفرج.' : (roleLine(g, k) || 'قتلته المافيا هذه الليلة.'));
  }

  function day(st) {
    var g = st.g, v = g.vote || {};
    if (!v.open) {
      var c = '';
      for (var i = 0; i < g.players.length; i++) {
        var p = g.players[i];
        c += '<span class="chip' + (p.alive ? '' : ' dead') + '">' + esc(App.name(p.id)) + '</span>';
      }
      return center('🗣', 'وقت النقاش', 'ناقشوا من تشكون فيه. المسير سيفتح التصويت.', '<div class="chips">' + c + '</div>');
    }
    if (!g.alive) return center('🗳', 'التصويت جارٍ', 'أنت خارج اللعبة، لا يمكنك التصويت.');
    return '<h2>🗳 من تريد إخراجه؟</h2>' + picks(v.options || [], v.voted, 'vote') +
      (v.voted ? '<div class="ok">✓ تم تسجيل صوتك — يمكنك التغيير</div>' : '');
  }

  function over(st) {
    var g = st.g, w = g.winner, h = '<div class="center" style="flex:0 0 auto"><div class="icon">' + (w === 'mafia' ? '🔪' : '🏆') +
      '</div><h1>' + (w === 'mafia' ? 'فازت المافيا!' : 'فاز المواطنون!') + '</h1></div><div style="margin-top:14px">';
    for (var i = 0; i < g.players.length; i++) {
      var p = g.players[i], r = role(p.role);
      h += '<div class="row"><span>' + (p.alive ? '❤️' : '💀') + '</span><span class="nm">' + esc(App.name(p.id)) +
        '</span><span class="tag" style="color:rgb(' + r.rgb + ')">' + r.em + ' ' + r.ar + '</span></div>';
    }
    return h + '</div><p class="muted" style="text-align:center">في انتظار المسير لبدء لعبة جديدة...</p>';
  }

  H.peek = function () { App.ui.peek = true; App.draw(); };
  H.unpeek = function () { App.ui.peek = false; App.ui.hold = false; App.draw(); };
  H.act = function (d) { App.act({ a: 'act', target: d.id }); };
  H.vote = function (d) { App.act({ a: 'vote', target: d.id }); };

  Games.mafia = {
    render: function (st) {
      var g = st.g, ph = g.phase, key = 'mafia-' + ph, body = '';
      if (ph === 'roles') body = '<div class="center">' + roleCard(g) + '<p class="muted">في انتظار المسير ليبدأ الليل...</p></div>';
      else if (ph === 'night') { body = night(st); key += '-' + g.round + (g.alive ? 'a' : 'd'); }
      else if (ph === 'morning') body = morning(st);
      else if (ph === 'day') { body = day(st); key += (g.vote && g.vote.open ? '-v' : '-d') + g.round; }
      else if (ph === 'voteResult') {
        var dr = g.dayRes || {};
        body = dr.out ? center('🚪', 'خرج من اللعبة: ' + App.name(dr.out), roleLine(g, dr.out) || 'قرر الجمهور.')
          : center('🤝', 'تعادل في التصويت', 'لم يخرج أحد.');
      } else if (ph === 'over') body = over(st);
      var html = top(st) + body;
      if (App.ui.peek) {
        html += '<div class="over">' + roleCard(g) + '<button class="btn ghost" style="max-width:330px" data-a="unpeek">إغلاق</button></div>';
        key += '-peek';
      }
      return { key: key, html: html };
    }
  };
})();
