import 'dart:async';
import 'dart:math';

import 'models.dart';
import 'room.dart';

class MP {
  Role role = Role.citizen;
  bool alive = true;
  String? pick;
  String? lastSave;
  bool selfSaved = false;
  String? vote;
  final List<Map<String, dynamic>> probes = [];
}

class MafiaGame extends Game {
  MafiaGame(this.room, {required this.mafiaCount, required this.revealDead});
  final Room room;
  final int mafiaCount;
  final bool revealDead;
  final _rnd = Random.secure();
  final Map<String, MP> mp = {};

  String phase = 'roles'; // roles night morning day voteResult over
  int round = 0;
  bool voteOpen = false;
  String? winner;
  Map<String, dynamic>? night, dayRes;
  final log = <String>[];
  bool _autoNight = false, _autoVote = false, _dead = false;

  @override
  String get id => 'mafia';
  @override
  String get title => 'المافيا';
  @override
  bool get isOver => phase == 'over';

  List<Slot> get slots => room.slots;
  MP m(Slot s) => mp[s.id]!;
  MP mi(String id) => mp[id]!;
  String _n(String? id) => room.nameOf(id);
  void _push() => room.push();

  @override
  void dispose() {
    _dead = true;
  }

  // ------------------------------------------------------------------ roles

  @override
  String? start() {
    if (slots.length < 4) return 'يلزم 4 لاعبين على الأقل';
    final roles = <Role>[
      for (var i = 0; i < mafiaCount; i++) Role.mafia,
      Role.doctor,
      Role.detective,
    ];
    while (roles.length < slots.length) {
      roles.add(Role.citizen);
    }
    roles.shuffle(_rnd);
    mp.clear();
    for (var i = 0; i < slots.length; i++) {
      final p = MP();
      p.role = roles[i];
      mp[slots[i].id] = p;
    }
    round = 0;
    winner = null;
    night = null;
    dayRes = null;
    voteOpen = false;
    phase = 'roles';
    log
      ..clear()
      ..add('🎲 لعبة جديدة: ${slots.length} لاعبين، $mafiaCount مافيا')
      ..add('الأدوار: ${slots.map((s) => '${s.name}=${m(s).role.ar}').join('، ')}');
    return null;
  }

  void redeal() {
    if (phase != 'over') return;
    start();
    _push();
  }

  // ------------------------------------------------------------------ view

  @override
  Map<String, dynamic> view(Slot s) {
    final me = m(s);
    final over = phase == 'over';
    final g = <String, dynamic>{
      'phase': phase,
      'round': round,
      'winner': winner,
      'revealDead': revealDead,
      'role': me.role.name,
      'alive': me.alive,
      'players': [
        for (final p in slots)
          {
            'id': p.id,
            'alive': m(p).alive,
            if (over || (revealDead && !m(p).alive)) 'role': m(p).role.name,
          }
      ],
    };
    if (me.role == Role.mafia) {
      g['allies'] = [
        for (final p in slots)
          if (p != s && m(p).role == Role.mafia) {'id': p.id, 'alive': m(p).alive}
      ];
    }
    if (phase == 'night' && me.alive) {
      var kind = 'fake';
      var opts = <String>[];
      switch (me.role) {
        case Role.mafia:
          kind = 'kill';
          opts = [for (final p in slots) if (m(p).alive && m(p).role != Role.mafia) p.id];
        case Role.doctor:
          kind = 'save';
          opts = [for (final p in slots) if (m(p).alive && !(p == s && me.selfSaved) && p.id != me.lastSave) p.id];
        case Role.detective:
          kind = 'probe';
          opts = [for (final p in slots) if (m(p).alive && p != s) p.id];
        case Role.citizen:
          kind = 'fake';
          opts = [for (final p in slots) if (m(p).alive && p != s) p.id];
      }
      g['prompt'] = {'kind': kind, 'options': opts, 'picked': me.pick};
      if (me.role == Role.mafia) {
        String? ap;
        for (final p in slots) {
          if (p != s && m(p).role == Role.mafia && m(p).alive) ap = m(p).pick;
        }
        g['allyPick'] = ap;
      }
    }
    if (me.role == Role.detective) g['probes'] = me.probes;
    final nt = night;
    if (nt != null && (phase == 'morning' || phase == 'day' || phase == 'voteResult' || over)) {
      g['night'] = {'killed': nt['killed'], 'saved': nt['saved'] == true};
    }
    if (phase == 'day') {
      g['vote'] = {
        'open': voteOpen,
        'voted': me.vote,
        'options': me.alive ? [for (final p in slots) if (m(p).alive && p != s) p.id] : <String>[],
      };
    }
    final dr = dayRes;
    if (dr != null && (phase == 'voteResult' || over)) g['dayRes'] = {'out': dr['out'], 'tie': dr['tie']};
    return g;
  }

  // ------------------------------------------------------------------ actions

  @override
  void action(Slot s, Map<String, dynamic> msg) {
    switch (msg['a']) {
      case 'act':
        _onAct(s, msg['target'] as String?);
      case 'vote':
        _onVote(s, msg['target'] as String?);
    }
  }

  void startNight() {
    if (phase != 'roles' && phase != 'voteResult') return;
    round++;
    for (final p in mp.values) {
      p.pick = null;
      p.vote = null;
    }
    night = null;
    dayRes = null;
    voteOpen = false;
    phase = 'night';
    _push();
  }

  void _onAct(Slot s, String? target) {
    final me = m(s);
    if (phase != 'night' || !me.alive || target == null) return;
    final t = room.slotById(target);
    if (t == null || !mi(target).alive) return;
    switch (me.role) {
      case Role.mafia:
        if (mi(target).role == Role.mafia) return room.err(s, 'ما يمكنش تقتل فرد من المافيا');
      case Role.doctor:
        if (t == s && me.selfSaved) return room.err(s, 'استعملت حماية نفسك من قبل');
        if (target == me.lastSave) return room.err(s, 'ما يمكنش تحمي نفس الشخص ليلتين متتاليتين');
      case Role.detective:
        if (t == s) return;
        me.probes.removeWhere((p) => p['round'] == round);
        me.probes.add({'name': t.name, 'mafia': mi(target).role == Role.mafia, 'round': round});
      case Role.citizen:
        if (t == s) return;
    }
    me.pick = target;
    _push();
    _checkNightDone();
  }

  bool _nightDone() {
    for (final p in slots) {
      final x = m(p);
      if (!x.alive || x.role == Role.citizen) continue;
      if (x.pick == null) return false;
    }
    return true;
  }

  void _checkNightDone() {
    if (phase != 'night' || _autoNight || !_nightDone()) return;
    _autoNight = true;
    Timer(const Duration(milliseconds: 1800), () {
      _autoNight = false;
      if (!_dead && phase == 'night' && _nightDone()) endNight();
    });
  }

  Slot? _byRole(Role r) {
    for (final s in slots) {
      if (m(s).role == r) return s;
    }
    return null;
  }

  String? _win() {
    final mf = slots.where((p) => m(p).alive && m(p).role == Role.mafia).length;
    final o = slots.where((p) => m(p).alive && m(p).role != Role.mafia).length;
    if (mf == 0) return 'town';
    if (mf >= o) return 'mafia';
    return null;
  }

  void endNight() {
    if (phase != 'night') return;
    final picks = <String>[
      for (final s in slots)
        if (m(s).alive && m(s).role == Role.mafia && m(s).pick != null) m(s).pick!
    ];
    final target = picks.isEmpty ? null : picks[_rnd.nextInt(picks.length)];
    final doc = _byRole(Role.doctor), det = _byRole(Role.detective);
    final prot = (doc != null && m(doc).alive) ? m(doc).pick : null;
    final probeT = (det != null && m(det).alive) ? m(det).pick : null;
    String? killed;
    var saved = false;
    if (target != null) {
      if (prot == target) {
        saved = true;
      } else {
        killed = target;
        mi(target).alive = false;
      }
    }
    if (doc != null && m(doc).alive) {
      m(doc).lastSave = prot;
      if (prot != null && prot == doc.id) m(doc).selfSaved = true;
    }
    final probeMafia = probeT == null ? null : mi(probeT).role == Role.mafia;
    night = {
      'tried': target,
      'protected': prot,
      'killed': killed,
      'saved': saved,
      'probeTarget': probeT,
      'probeMafia': probeMafia,
    };
    log.add('— الليلة $round —');
    log.add('🔪 المافيا استهدفت: ${target == null ? 'لا أحد' : _n(target)}');
    log.add('🩺 الطبيب حمى: ${prot == null ? 'لا أحد' : _n(prot)}');
    log.add('🔎 المحقق سأل عن: ${probeT == null ? 'لا أحد' : '${_n(probeT)} → ${probeMafia == true ? 'نعم مافيا' : 'لا'}'}');
    log.add(killed != null
        ? '💀 مات: ${_n(killed)} (${mi(killed).role.ar})'
        : (saved ? '✅ لا أحد مات، الطبيب أنقذ ${_n(target)}' : '✅ لا أحد مات'));
    winner = _win();
    phase = 'morning';
    _push();
  }

  void afterMorning() {
    if (phase != 'morning') return;
    if (winner != null) {
      _finish();
      return;
    }
    phase = 'day';
    voteOpen = false;
    _push();
  }

  void openVote() {
    if (phase != 'day' || voteOpen) return;
    for (final p in mp.values) {
      p.vote = null;
    }
    voteOpen = true;
    _push();
  }

  void _onVote(Slot s, String? target) {
    final me = m(s);
    if (phase != 'day' || !voteOpen || !me.alive || target == null || target == s.id) return;
    if (room.slotById(target) == null || !mi(target).alive) return;
    me.vote = target;
    _push();
    if (_autoVote) return;
    if (slots.where((p) => m(p).alive).every((p) => m(p).vote != null)) {
      _autoVote = true;
      Timer(const Duration(milliseconds: 1500), () {
        _autoVote = false;
        if (!_dead && phase == 'day' && voteOpen) endVote();
      });
    }
  }

  Map<String, int> tally() {
    final t = <String, int>{};
    for (final s in slots) {
      final x = m(s);
      if (x.alive && x.vote != null) t[x.vote!] = (t[x.vote!] ?? 0) + 1;
    }
    return t;
  }

  int get votedCount => slots.where((s) => m(s).alive && m(s).vote != null).length;
  int get aliveCount => slots.where((s) => m(s).alive).length;

  void endVote() {
    if (phase != 'day' || !voteOpen) return;
    final t = tally();
    String? out;
    var tie = false;
    if (t.isNotEmpty) {
      final top = t.values.reduce((a, b) => a > b ? a : b);
      final tops = t.entries.where((e) => e.value == top).toList();
      if (tops.length == 1) {
        out = tops.first.key;
      } else {
        tie = true;
      }
    }
    if (out != null) mi(out).alive = false;
    dayRes = {'out': out, 'tie': tie, 'tally': t};
    log.add('— النهار $round —');
    log.add('🗳 الأصوات: ${t.isEmpty ? 'لا أحد صوّت' : t.entries.map((e) => '${_n(e.key)}=${e.value}').join('، ')}');
    log.add(out != null ? '🚪 خرج: ${_n(out)} (${mi(out).role.ar})' : '🤝 تعادل، لم يخرج أحد');
    voteOpen = false;
    winner = _win();
    phase = 'voteResult';
    _push();
  }

  void afterVote() {
    if (phase != 'voteResult') return;
    if (winner != null) {
      _finish();
    } else {
      startNight();
    }
  }

  void _finish() {
    phase = 'over';
    voteOpen = false;
    for (final s in slots) {
      final mafiaSide = m(s).role == Role.mafia;
      final win = (winner == 'mafia') == mafiaSide;
      room.recordResult(s, win: win, points: win ? 1 : 0);
    }
    log.add(winner == 'mafia' ? '🏁 فازت المافيا' : '🏁 فاز المواطنون');
    room.history.add({
      'game': 'المافيا',
      'title': winner == 'mafia' ? 'فازت المافيا' : 'فاز المواطنون',
      'rounds': round,
      'log': List<String>.from(log),
    });
    _push();
  }
}
