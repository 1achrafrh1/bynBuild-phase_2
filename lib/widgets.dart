import 'dart:math';

import 'package:flutter/material.dart';

import 'models.dart';

/// "UNO" with the first letter flipped upside down: ∩NO
class UnoLogo extends StatelessWidget {
  const UnoLogo({super.key, this.size = 28, this.color = gold});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final st = TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: color, height: 1.0, letterSpacing: 1);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Transform.rotate(angle: pi, child: Text('U', style: st)),
        Text('NO', style: st),
      ]),
    );
  }
}

Widget goldCard(Widget child, {Color? color, EdgeInsets? margin}) => Container(
      margin: margin ?? const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color ?? navy1,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gold.withAlpha(60)),
      ),
      child: child,
    );

ButtonStyle goldButton({Color? bg}) => FilledButton.styleFrom(
      backgroundColor: bg ?? gold,
      foregroundColor: bg == null ? const Color(0xFF2A1A00) : Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 15),
      minimumSize: const Size.fromHeight(0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
