import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Dé 20 qui roule puis s'arrête sur [valeur] ; [onFini] à l'arrêt.
class DeVingt extends StatelessWidget {
  const DeVingt({super.key, required this.valeur, required this.gagne, required this.onFini});
  final int valeur;
  final bool gagne;
  final VoidCallback onFini;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 1000),
    curve: Curves.easeOutCubic,
    onEnd: onFini,
    builder: (_, v, _) => Transform.rotate(
      angle: (1 - v) * 3 * pi,
      child: CustomPaint(
        painter: _PeintreDe(v == 1 && gagne ? Teintes.action : Teintes.table),
        child: SizedBox.square(
          dimension: 124,
          child: Center(
            child: Text(
              '${v < 1 ? (v * 57).floor() % 20 + 1 : valeur}',
              style: styleTitre(36, v == 1 && gagne ? Teintes.encre : Teintes.carton),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PeintreDe extends CustomPainter {
  const _PeintreDe(this.couleur);
  final Color couleur;

  @override
  void paint(Canvas toile, Size t) {
    final c = t.center(Offset.zero);
    Offset point(double rayon, double degres) =>
        c + Offset(cos(degres * pi / 180), sin(degres * pi / 180)) * rayon;
    final bord = [for (var i = 0; i < 6; i++) point(t.width / 2 - 2, i * 60 - 90)];
    final face = [for (var i = 0; i < 3; i++) point(t.width * 0.36, i * 120 - 90)];
    toile.drawPath(Path()..addPolygon(bord, true), Paint()..color = couleur);
    final arete = Paint()
      ..color = Color.lerp(couleur, Colors.white, 0.4)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    toile
      ..drawPath(Path()..addPolygon(bord, true), arete)
      ..drawPath(Path()..addPolygon(face, true), arete);
    for (var i = 0; i < 3; i++) {
      for (final b in [i * 2 - 1, i * 2, i * 2 + 1]) {
        toile.drawLine(face[i], bord[b % 6], arete);
      }
    }
  }

  @override
  bool shouldRepaint(_PeintreDe a) => a.couleur != couleur;
}

/// Pluie de confettis, une seule fois.
class Confettis extends StatelessWidget {
  const Confettis({super.key, required this.couleurs});
  final List<Color> couleurs;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 4500),
      builder: (_, v, _) =>
          CustomPaint(size: Size.infinite, painter: _PeintreConfettis(v, couleurs)),
    ),
  );
}

class _PeintreConfettis extends CustomPainter {
  const _PeintreConfettis(this.avance, this.couleurs);
  final double avance;
  final List<Color> couleurs;

  @override
  void paint(Canvas toile, Size t) {
    if (avance == 1) return;
    final alea = Random(4);
    for (var i = 0; i < 110; i++) {
      final x = alea.nextDouble();
      final retard = alea.nextDouble() * 0.45;
      final vitesse = 1.7 + alea.nextDouble();
      final phase = alea.nextDouble() * 6;
      final taille = 6 + alea.nextDouble() * 6;
      final v = (avance - retard) * vitesse;
      if (v < 0) continue;
      toile
        ..save()
        ..translate(x * t.width + sin(v * 9 + phase) * 16, v * (t.height + 40) - 20)
        ..rotate(v * 14 + phase)
        ..drawRect(
          Rect.fromCenter(center: Offset.zero, width: taille, height: taille * 0.55),
          Paint()..color = couleurs[i % couleurs.length],
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PeintreConfettis a) => a.avance != avance;
}

/// Fait sauter son contenu à l'arrivée, et de nouveau à chaque toucher.
class Rebond extends StatefulWidget {
  const Rebond({super.key, required this.child, this.sauts = 1, this.onTap, this.auDepart = true});
  final Widget child;
  final int sauts;
  final VoidCallback? onTap;
  final bool auDepart;

  @override
  State<Rebond> createState() => _RebondState();
}

class _RebondState extends State<Rebond> with SingleTickerProviderStateMixin {
  late final _saut = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 420 * widget.sauts),
  );

  @override
  void initState() {
    super.initState();
    if (widget.auDepart) _saut.forward();
  }

  @override
  void dispose() {
    _saut.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: widget.onTap == null
        ? null
        : () {
            widget.onTap!();
            _saut.forward(from: 0);
          },
    child: AnimatedBuilder(
      animation: _saut,
      builder: (_, enfant) => Transform.translate(
        offset: Offset(
          0,
          -22 * sin(_saut.value * widget.sauts * pi).abs() * (1 - _saut.value * 0.6),
        ),
        child: enfant,
      ),
      child: widget.child,
    ),
  );
}
