import 'dart:math';

import 'package:flutter/material.dart';

enum Role { mafia, doctor, detective, citizen }

extension RoleX on Role {
  String get ar => switch (this) {
        Role.mafia => 'مافيا',
        Role.doctor => 'طبيب',
        Role.detective => 'محقق',
        Role.citizen => 'مواطن صالح',
      };
  String get emoji => switch (this) {
        Role.mafia => '🔪',
        Role.doctor => '🩺',
        Role.detective => '🔎',
        Role.citizen => '🙂',
      };
  Color get color => switch (this) {
        Role.mafia => const Color(0xFFEF5350),
        Role.doctor => const Color(0xFF26A69A),
        Role.detective => const Color(0xFF42A5F5),
        Role.citizen => const Color(0xFFF2B84B),
      };
}

Role roleOf(String? k) {
  for (final r in Role.values) {
    if (r.name == k) return r;
  }
  return Role.citizen;
}

const int kPort = 8080;

String randStr(Random r, int n) {
  const a = 'abcdefghjkmnpqrstuvwxyz23456789';
  return String.fromCharCodes(List<int>.generate(n, (_) => a.codeUnitAt(r.nextInt(a.length))));
}

// Gold on navy theme
const navy0 = Color(0xFF0A1128);
const navy1 = Color(0xFF121C3D);
const navy2 = Color(0xFF1B2A57);
const gold = Color(0xFFF2B84B);
const goldDark = Color(0xFFC98A1B);
