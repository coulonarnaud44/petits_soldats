import 'dart:math';

import 'package:flutter/material.dart';

import '../logique/caserne.dart';

/// Insigne du grade : un à trois chevrons, puis une à trois étoiles.
class Insigne extends StatelessWidget {
  const Insigne(this.grade, {super.key, this.taille = 18});
  final Grade grade;
  final double taille;

  @override
  Widget build(BuildContext context) => grade == Grade.recrue
      ? const SizedBox.shrink()
      : Semantics(
          label: grade.nom,
          child: CustomPaint(size: Size.square(taille), painter: _PeintreInsigne(grade.index)),
        );
}

class _PeintreInsigne extends CustomPainter {
  const _PeintreInsigne(this.niveau);
  final int niveau;

  @override
  void paint(Canvas toile, Size t) {
    toile.scale(t.width / 24);
    toile.drawRRect(
      RRect.fromLTRBR(0, 0, 24, 24, const Radius.circular(5)),
      Paint()..color = const Color(0xFF34402A),
    );
    if (niveau <= 3) {
      final trait = Paint()
        ..color = const Color(0xFFF2C14E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8;
      for (var i = 0; i < niveau; i++) {
        final y = 12 + (i - (niveau - 1) / 2) * 5.2 - 2;
        toile.drawPath(
          Path()
            ..moveTo(5, y + 4)
            ..lineTo(12, y)
            ..lineTo(19, y + 4),
          trait,
        );
      }
      return;
    }
    final centres = switch (niveau) {
      4 => [const Offset(12, 12.5)],
      5 => [const Offset(7, 12), const Offset(17, 12)],
      _ => [const Offset(12, 7), const Offset(6.5, 16.5), const Offset(17.5, 16.5)],
    };
    final rayon = niveau == 4 ? 8.5 : 5.2;
    for (final c in centres) {
      final etoile = [
        for (var i = 0; i < 10; i++)
          c +
              Offset(cos(i * pi / 5 - pi / 2), sin(i * pi / 5 - pi / 2)) *
                  (i.isEven ? rayon : rayon * 0.45),
      ];
      toile.drawPath(Path()..addPolygon(etoile, true), Paint()..color = const Color(0xFFF2C14E));
    }
  }

  @override
  bool shouldRepaint(_PeintreInsigne a) => a.niveau != niveau;
}
