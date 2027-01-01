import 'package:flutter/material.dart';

import '../logique/modeles.dart';

/// Un morceau de figurine : soit un trait épais arrondi, soit une forme.
class _Piece {
  _Piece.trait(List<Offset> points, this.epaisseur)
    : chemin = Path()..addPolygon(points, false),
      pleine = false;
  _Piece.forme(this.chemin) : epaisseur = 0, pleine = true;

  final Path chemin;
  final double epaisseur;
  final bool pleine;

  void dessiner(Canvas toile, Color couleur, double contour) {
    final pinceau = Paint()
      ..color = couleur
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (pleine) {
      toile.drawPath(chemin, pinceau);
      if (contour > 0) {
        toile.drawPath(
          chemin,
          pinceau
            ..style = PaintingStyle.stroke
            ..strokeWidth = contour * 2,
        );
      }
    } else {
      toile.drawPath(
        chemin,
        pinceau
          ..style = PaintingStyle.stroke
          ..strokeWidth = epaisseur + contour * 2,
      );
    }
  }
}

Offset _p(double x, double y) => Offset(x, y);

/// Tête et casque, centrés en (x, y).
List<_Piece> _tete(double x, double y) => [
  _Piece.forme(Path()..addOval(Rect.fromCircle(center: _p(x, y + 2), radius: 9))),
  _Piece.forme(
    Path()
      ..moveTo(x - 14, y + 1)
      ..arcToPoint(_p(x + 14, y + 1), radius: const Radius.circular(13.5))
      ..close(),
  ),
];

Path _rect(double g, double h, double l, double ht, [double r = 3]) =>
    Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(g, h, l, ht), Radius.circular(r)));

void _peindre(Canvas toile, List<_Piece> pieces, Color couleur) {
  final sombre = Color.lerp(couleur, Colors.black, 0.5)!;
  for (final p in pieces) {
    p.dessiner(toile, sombre, 2.6);
  }
  for (final p in pieces) {
    p.dessiner(toile, couleur, 0);
  }
}

/// Petit soldat en plastique, avec la pose de sa classe.
class Figurine extends StatelessWidget {
  const Figurine({
    super.key,
    required this.classe,
    required this.couleur,
    this.taille = 64,
    this.vivant = true,
  });

  final Classe classe;
  final Color couleur;
  final double taille;
  final bool vivant;

  @override
  Widget build(BuildContext context) => Semantics(
    label: classe.nom,
    // Bascule quand le soldat est éliminé, se relève quand il revient
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: vivant ? 0 : 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeIn,
      builder: (_, chute, _) =>
          CustomPaint(size: Size.square(taille), painter: _PeintreSoldat(classe, couleur, chute)),
    ),
  );
}

class _PeintreSoldat extends CustomPainter {
  const _PeintreSoldat(this.classe, this.couleur, this.chute);
  final Classe classe;
  final Color couleur;

  /// 0 debout, 1 renversé.
  final double chute;

  @override
  void paint(Canvas toile, Size taille) {
    toile.scale(taille.width / 120);
    final teinte = Color.lerp(couleur, const Color(0xFF9A9A90), 0.75 * chute)!;
    toile
      ..translate(8 * chute, 104 * chute)
      ..rotate(-1.45 * chute)
      ..scale(1 - 0.08 * chute)
      ..translate(-14 * chute, -8 * chute);
    final couche = classe == Classe.sniper;
    _peindre(toile, [
      _Piece.forme(
        Path()..addOval(Rect.fromCenter(center: _p(60, 109), width: couche ? 112 : 74, height: 14)),
      ),
    ], Color.lerp(teinte, Colors.black, 0.15)!);
    _peindre(toile, _pieces(), teinte);
    _reflets(toile, teinte);
  }

  List<_Piece> _pieces() => switch (classe) {
    Classe.assaut => [
      _Piece.trait([_p(52, 68), _p(43, 86), _p(40, 105)], 11),
      _Piece.trait([_p(56, 68), _p(68, 86), _p(72, 105)], 11),
      _Piece.trait([_p(56, 44), _p(54, 66)], 21),
      _Piece.trait([_p(50, 46), _p(108, 42)], 5),
      _Piece.trait([_p(50, 47), _p(66, 46)], 8),
      _Piece.trait([_p(56, 44), _p(68, 57), _p(80, 46)], 8),
      ..._tete(58, 24),
    ],
    Classe.eclaireur => [
      _Piece.trait([_p(50, 68), _p(34, 84), _p(12, 82)], 11),
      _Piece.trait([_p(54, 68), _p(76, 78), _p(74, 104)], 11),
      _Piece.trait([_p(62, 44), _p(53, 66)], 20),
      _Piece.trait([_p(60, 44), _p(42, 52), _p(30, 42)], 8),
      _Piece.trait([_p(70, 66), _p(98, 40)], 5),
      _Piece.trait([_p(64, 44), _p(76, 60), _p(90, 48)], 8),
      ..._tete(68, 24),
    ],
    Classe.mitrailleur => [
      _Piece.trait([_p(92, 62), _p(82, 105)], 3.5),
      _Piece.trait([_p(92, 62), _p(103, 105)], 3.5),
      _Piece.trait([_p(44, 80), _p(34, 104), _p(14, 105)], 11),
      _Piece.trait([_p(48, 80), _p(68, 85), _p(66, 105)], 11),
      _Piece.trait([_p(50, 58), _p(46, 78)], 21),
      _Piece.forme(_rect(68, 62, 14, 17, 2)),
      _Piece.trait([_p(54, 62), _p(115, 58)], 5),
      _Piece.trait([_p(58, 62), _p(88, 60)], 11),
      _Piece.trait([_p(50, 58), _p(52, 74), _p(63, 66)], 8),
      ..._tete(50, 32),
    ],
    Classe.bazooka => [
      _Piece.trait([_p(50, 80), _p(38, 104), _p(18, 105)], 11),
      _Piece.trait([_p(54, 80), _p(78, 82), _p(78, 105)], 12),
      _Piece.trait([_p(54, 58), _p(52, 78)], 22),
      ..._tete(56, 34),
      _Piece.trait([_p(14, 54), _p(98, 48)], 12),
      _Piece.trait([_p(98, 48), _p(106, 47.4)], 18),
      _Piece.trait([_p(56, 62), _p(70, 70), _p(76, 54)], 8),
    ],
    Classe.sniper => [
      _Piece.trait([_p(32, 98), _p(8, 104)], 10),
      _Piece.trait([_p(32, 96), _p(14, 90)], 10),
      _Piece.trait([_p(58, 88), _p(32, 97)], 18),
      _Piece.trait([_p(88, 82), _p(84, 104)], 3.5),
      _Piece.trait([_p(88, 82), _p(97, 103)], 3.5),
      _Piece.trait([_p(66, 84), _p(116, 79)], 5),
      _Piece.trait([_p(76, 76), _p(90, 75)], 6),
      _Piece.trait([_p(58, 90), _p(70, 101), _p(80, 85)], 8),
      ..._tete(62, 70),
    ],
    Classe.medecin => [
      _Piece.forme(_rect(26, 40, 20, 30, 6)),
      _Piece.trait([_p(53, 70), _p(48, 88), _p(46, 105)], 11),
      _Piece.trait([_p(60, 70), _p(66, 88), _p(70, 105)], 11),
      _Piece.trait([_p(57, 45), _p(56, 68)], 21),
      _Piece.trait([_p(60, 45), _p(76, 54), _p(88, 62)], 8),
      _Piece.forme(_rect(76, 64, 28, 21, 4)),
      ..._tete(58, 25),
    ],
  };

  void _reflets(Canvas toile, Color teinte) {
    final clair = Paint()
      ..color = Color.lerp(teinte, Colors.white, 0.45)!
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final tete = switch (classe) {
      Classe.assaut => _p(58, 24),
      Classe.eclaireur => _p(68, 24),
      Classe.mitrailleur => _p(50, 32),
      Classe.bazooka => _p(56, 34),
      Classe.sniper => _p(62, 70),
      Classe.medecin => _p(58, 25),
    };
    toile.drawArc(Rect.fromCircle(center: tete, radius: 9.5), 3.5, 1.1, false, clair);
    if (classe == Classe.medecin) {
      toile.drawPath(_rect(80, 67.5, 20, 14, 2), Paint()..color = Colors.white);
      final croix = Paint()
        ..color = const Color(0xFFC62828)
        ..strokeWidth = 3.6;
      toile
        ..drawLine(_p(90, 69), _p(90, 80), croix)
        ..drawLine(_p(84.5, 74.5), _p(95.5, 74.5), croix);
    }
  }

  @override
  bool shouldRepaint(_PeintreSoldat a) =>
      a.classe != classe || a.couleur != couleur || a.chute != chute;
}

/// Petite voiture vue de profil.
class DessinVehicule extends StatelessWidget {
  const DessinVehicule({super.key, required this.type, required this.couleur, this.taille = 72});
  final TypeVehicule type;
  final Color couleur;
  final double taille;

  @override
  Widget build(BuildContext context) => Semantics(
    label: type.nom,
    child: CustomPaint(size: Size(taille, taille * 0.6), painter: _PeintreVehicule(type, couleur)),
  );
}

class _PeintreVehicule extends CustomPainter {
  const _PeintreVehicule(this.type, this.couleur);
  final TypeVehicule type;
  final Color couleur;

  void _roue(Canvas toile, double x, double y, double r) {
    toile
      ..drawCircle(_p(x, y), r, Paint()..color = const Color(0xFF20231C))
      ..drawCircle(_p(x, y), r * 0.45, Paint()..color = const Color(0xFFB9BDB2));
  }

  @override
  void paint(Canvas toile, Size taille) {
    toile.scale(taille.width / 120);
    final vitre = Paint()..color = const Color(0xFFCFE4EC);
    switch (type) {
      case TypeVehicule.voiture:
        _peindre(toile, [
          _Piece.forme(
            Path()
              ..moveTo(28, 34)
              ..quadraticBezierTo(38, 14, 48, 14)
              ..lineTo(70, 14)
              ..quadraticBezierTo(82, 16, 90, 34)
              ..close(),
          ),
          _Piece.forme(_rect(8, 32, 104, 22, 9)),
        ], couleur);
        toile
          ..drawPath(
            Path()..addPolygon([_p(38, 32), _p(47, 19), _p(58, 19), _p(58, 32)], true),
            vitre,
          )
          ..drawPath(
            Path()..addPolygon([_p(63, 32), _p(63, 19), _p(70, 19), _p(81, 32)], true),
            vitre,
          );
        _roue(toile, 32, 55, 11);
        _roue(toile, 90, 55, 11);
      case TypeVehicule.quatreQuatre:
        _peindre(toile, [
          _Piece.forme(_rect(20, 8, 62, 30, 5)),
          _Piece.forme(_rect(12, 28, 98, 24, 5)),
          _Piece.forme(_rect(5, 18, 8, 22, 3)),
        ], couleur);
        toile
          ..drawPath(_rect(28, 14, 20, 15, 2), vitre)
          ..drawPath(_rect(54, 14, 22, 15, 2), vitre);
        _roue(toile, 33, 54, 14);
        _roue(toile, 89, 54, 14);
      case TypeVehicule.moto:
        _roue(toile, 28, 52, 15);
        _roue(toile, 92, 52, 15);
        _peindre(toile, [
          _Piece.trait([_p(28, 52), _p(52, 48), _p(74, 32)], 6),
          _Piece.trait([_p(92, 52), _p(78, 20), _p(66, 17)], 5),
          _Piece.forme(_rect(50, 26, 26, 15, 7)),
          _Piece.trait([_p(28, 30), _p(48, 31)], 9),
          _Piece.forme(_rect(48, 42, 18, 13, 4)),
        ], couleur);
      case TypeVehicule.blinde:
        _peindre(toile, [
          _Piece.trait([_p(66, 20), _p(114, 15)], 6),
          _Piece.forme(_rect(36, 10, 40, 20, 8)),
          _Piece.forme(
            Path()..addPolygon([
              _p(8, 40),
              _p(20, 27),
              _p(98, 27),
              _p(112, 40),
              _p(104, 48),
              _p(14, 48),
            ], true),
          ),
        ], couleur);
        toile.drawPath(_rect(10, 43, 100, 22, 11), Paint()..color = const Color(0xFF20231C));
        for (var x = 22.0; x <= 100; x += 19) {
          toile.drawCircle(_p(x, 54), 6.5, Paint()..color = const Color(0xFF8D9385));
        }
    }
  }

  @override
  bool shouldRepaint(_PeintreVehicule a) => a.type != type || a.couleur != couleur;
}
