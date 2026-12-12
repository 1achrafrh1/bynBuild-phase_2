import 'dart:async';
import 'dart:math';

import 'room.dart';

const List<String> kDrawWords = [
  // حيوانات
  'قطة', 'أسد', 'فيل', 'سمكة', 'حصان',
  // طبيعة
  'شجرة', 'شمس', 'قمر', 'جبل', 'وردة',
  // أشياء
  'بيت', 'كتاب', 'ساعة', 'هاتف', 'كرسي', 'باب', 'نظارات', 'مفتاح', 'مظلة',
  // مواصلات
  'سيارة', 'طائرة', 'دراجة', 'قارب',
  // أكل
  'تفاحة', 'موزة', 'بطيخ', 'خبز',
  // أخرى
  'كرة', 'قلب', 'قبعة',
];

String arNorm(String s) {
  var t = s.trim().toLowerCase();
  t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '');
  t = t.replaceAll(RegExp('[أإآٱ]'), 'ا');
  t = t.replaceAll('ى', 'ي').replaceAll('ة', 'ه').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  return t.replaceAll(RegExp(r'\s+'), '');
}

int _lev(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = min(min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
    }
    prev = cur;
  }
  return prev[b.length];
}

class DrawGame extends Game {
  DrawGame(this.room, {required this.cycles});
  final Room room;
  final int cycles;
  final _rnd = Random.secure();

  List<String> order = [];
  final Map<String, int> pts = {};
  final Set<String> used = {};
  String phase = 'ready'; // ready choose draw reveal over
  int turn = 0, turnId = 0;
  String word = '';
  List<String> choices = [];
  int left = 0, dur = 0, _elapsed = 0, drawerGain = 0;
  final Set<int> revealed = {};
  final Map<String, int> guessed = {};
  final List<Map<String, dynamic>> strokes = [];
  final List<Map<String, String>> feed = [];
  Timer? _timer;
  bool _dead = false;

  @override
  String get id => 'draw';
  @override
  String get title => 'ارسم وخمّن';
  @override
  bool get isOver => phase == 'over';

  List<Slot> get slots => room.slots;
  int get totalTurns => order.length * cycles;
  String get drawerId => order[turn % order.length];
  String get drawerName => room.nameOf(drawerId);

  @override
  void dispose() {
    _dead = true;
    _timer?.cancel();
  }

  void _sys(String t) {
    feed.add({'k': 'sys', 't': t});
    if (feed.length > 60) feed.removeAt(0);
  }

  // ------------------------------------------------------------------ flow

  @override
  String? start() {
    if (slots.length < 3) return 'يلزم 3 لاعبين على الأقل';
    order = [for (final s in slots) s.id]..shuffle(_rnd);
    pts.clear();
    for (final s in slots) {
      pts[s.id] = 0;
    }
    used.clear();
    feed.clear();
    strokes.clear();
    guessed.clear();
    revealed.clear();
    turn = 0;
    turnId = 0;
    phase = 'ready';
    word = '';
    choices = [];
    left = 0;
    dur = 0;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    return null;
  }

  void redeal() {
    if (phase != 'over') return;
    start();
    room.push();
  }

  void begin() {
    if (phase != 'ready') return;
    _beginTurn();
  }

  void _beginTurn() {
    turnId++;
    strokes.clear();
    guessed.clear();
    revealed.clear();
    drawerGain = 0;
    word = '';
    final pool = kDrawWords.where((w) => !used.contains(w)).toList()..shuffle(_rnd);
    choices = pool.take(3).toList();
    phase = 'choose';
    left = 15;
    dur = 15;
    _sys('🎨 الدور على $drawerName');
    room.push();
  }

  void _pick(int i) {
    if (phase != 'choose' || i < 0 || i >= choices.length) return;
    word = choices[i];
    used.add(word);
    phase = 'draw';
    left = 80;
    dur = 80;
    _elapsed = 0;
    room.push();
  }

  void _hint() {
    final chars = word.split('');
    final hidden = <int>[
      for (var i = 0; i < chars.length; i++)
        if (chars[i] != ' ' && !revealed.contains(i)) i
    ];
    if (hidden.length > 1) revealed.add(hidden[_rnd.nextInt(hidden.length)]);
  }

  void _tick() {
    if (_dead) return;
    if (phase == 'choose') {
      left--;
      if (left <= 0) {
        _pick(0);
        return;
      }
      room.push();
    } else if (phase == 'draw') {
      left--;
      _elapsed++;
      if (_elapsed == 40 || _elapsed == 60) _hint();
      if (left <= 0) {
        _endTurn();
        return;
      }
      room.push();
    } else if (phase == 'reveal') {
      left--;
      if (left <= 0) {
        nextTurn();
        return;
      }
      room.push();
    }
  }

  /// Host button: finish the current turn immediately.
  void endTurnNow() {
    if (phase == 'choose') _pick(0);
    if (phase == 'draw') _endTurn();
  }

  void _endTurn() {
    if (phase != 'draw') return;
    phase = 'reveal';
    left = 7;
    dur = 7;
    _sys('الكلمة كانت: $word');
    room.push();
  }

  void nextTurn() {
    if (phase != 'reveal') return;
    turn++;
    if (turn >= totalTurns) {
      _finish();
    } else {
      _beginTurn();
    }
  }

  void _finish() {
    phase = 'over';
    _timer?.cancel();
    var top = 0;
    for (final v in pts.values) {
      if (v > top) top = v;
    }
    final winners = <String>[];
    for (final s in slots) {
      final p = pts[s.id] ?? 0;
      final win = top > 0 && p == top;
      if (win) winners.add(s.name);
      room.recordResult(s, win: win, points: p);
    }
    final ranked = [...slots]..sort((a, b) => (pts[b.id] ?? 0).compareTo(pts[a.id] ?? 0));
    room.history.add({
      'game': 'ارسم وخمّن',
      'title': winners.isEmpty ? 'بدون فائز' : 'الفائز: ${winners.join('، ')}',
      'rounds': totalTurns,
      'log': ['النقاط:', for (final s in ranked) '${s.name}: ${pts[s.id] ?? 0}'],
    });
    room.push();
  }

  // ------------------------------------------------------------------ actions

  @override
  void action(Slot s, Map<String, dynamic> m) {
    switch (m['a']) {
      case 'pick':
        if (s.id == drawerId && phase == 'choose') _pick(((m['i'] as num?) ?? 0).toInt());
      case 'guess':
        _guess(s, (m['text'] as String?) ?? '');
      case 'seg':
        _seg(s, m);
      case 'undo':
        if (phase == 'draw' && s.id == drawerId && strokes.isNotEmpty) {
          strokes.removeLast();
          room.sendExcept(s, {'t': 'ev', 'k': 'undo', 'turn': turnId});
        }
      case 'clear':
        if (phase == 'draw' && s.id == drawerId) {
          strokes.clear();
          room.sendExcept(s, {'t': 'ev', 'k': 'clear', 'turn': turnId});
        }
      case 'sync':
        room.sendTo(s, {'t': 'ev', 'k': 'sync', 'turn': turnId, 'strokes': strokes});
    }
  }

  void _seg(Slot s, Map<String, dynamic> m) {
    if (phase != 'draw' || s.id != drawerId) return;
    final raw = m['p'];
    if (raw is! List || raw.isEmpty || raw.length > 400) return;
    final p = <int>[];
    for (final v in raw) {
      if (v is num) p.add(v.round().clamp(0, 1000).toInt());
    }
    if (p.length.isOdd) p.removeLast();
    if (p.isEmpty) return;
    final id = ((m['id'] as String?) ?? '').trim();
    if (id.isEmpty || id.length > 30) return;
    var c = (m['c'] as String?) ?? '#000000';
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c)) c = '#000000';
    final w = (((m['w'] as num?) ?? 10).round().clamp(2, 60)).toInt();
    Map<String, dynamic>? st;
    if (strokes.isNotEmpty && strokes.last['id'] == id) st = strokes.last;
    if (st == null) {
      st = {'id': id, 'c': c, 'w': w, 'p': <int>[]};
      strokes.add(st);
      if (strokes.length > 400) strokes.removeAt(0);
    }
    (st['p'] as List<int>).addAll(p);
    final isNew = m['n'] != null && m['n'] != 0 && m['n'] != false;
    room.sendExcept(s, {'t': 'ev', 'k': 'seg', 'turn': turnId, 'id': id, 'c': c, 'w': w, 'p': p, 'n': isNew ? 1 : 0});
  }

  void _guess(Slot s, String raw) {
    if (phase != 'draw' || s.id == drawerId || guessed.containsKey(s.id)) return;
    var t = raw.trim();
    if (t.isEmpty) return;
    if (t.length > 30) t = t.substring(0, 30);
    final g = arNorm(t), w = arNorm(word);
    if (g == w || g == 'ال$w') {
      final gain = 100 + left;
      pts[s.id] = (pts[s.id] ?? 0) + gain;
      guessed[s.id] = gain;
      pts[drawerId] = (pts[drawerId] ?? 0) + 50;
      drawerGain += 50;
      feed.add({'k': 'ok', 'n': s.name, 't': '+$gain'});
      if (feed.length > 60) feed.removeAt(0);
      final all = slots.where((x) => x.id != drawerId).every((x) => guessed.containsKey(x.id));
      if (all) {
        _endTurn();
      } else {
        room.push();
      }
    } else {
      feed.add({'k': 'g', 'n': s.name, 't': t});
      if (feed.length > 60) feed.removeAt(0);
      if (w.length >= 3 && _lev(g, w) <= 1) room.err(s, 'قريب جدًا! 🔥');
      room.push();
    }
  }

  // ------------------------------------------------------------------ view

  List<String> _mask() {
    final chars = word.split('');
    return [
      for (var i = 0; i < chars.length; i++) (chars[i] == ' ' || revealed.contains(i)) ? chars[i] : '',
    ];
  }

  @override
  Map<String, dynamic> view(Slot s) {
    final isDrawer = s.id == drawerId;
    final g = <String, dynamic>{
      'phase': phase,
      'turn': min(turn + 1, totalTurns),
      'total': totalTurns,
      'turnId': turnId,
      'drawer': drawerId,
      'isDrawer': isDrawer,
      'left': left,
      'dur': dur,
      'order': order,
      'scores': [
        for (final p in slots) {'id': p.id, 'pts': pts[p.id] ?? 0}
      ],
      'feed': feed.length > 40 ? feed.sublist(feed.length - 40) : feed,
    };
    if (phase == 'choose' && isDrawer) g['choices'] = choices;
    if (phase == 'draw') {
      final iGuessed = guessed.containsKey(s.id);
      g['guessed'] = iGuessed;
      if (isDrawer || iGuessed) {
        g['word'] = word;
      } else {
        g['mask'] = _mask();
      }
    }
    if (phase == 'reveal' || phase == 'over') {
      g['word'] = word;
      g['gains'] = guessed;
      g['drawerGain'] = drawerGain;
    }
    return g;
  }
}
