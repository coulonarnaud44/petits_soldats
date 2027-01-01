// Dessine les pages de la version sans écran (A4, 300 points par pouce) :
//   flutter test outils/impression_test.dart && python outils/impression.py
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petits_soldats/composants/communs.dart';
import 'package:petits_soldats/composants/figurine.dart';
import 'package:petits_soldats/composants/insigne.dart';
import 'package:petits_soldats/logique/caserne.dart';
import 'package:petits_soldats/logique/modeles.dart';
import 'package:petits_soldats/theme.dart';

import '../test/outils/police_roboto.dart';

part 'impression_notice.dart';
part 'impression_plateau.dart';
part 'impression_surprises.dart';

/// Un millimètre sur le papier.
const mm = 4.0;
const cm = 10 * mm;
const _vert = Teintes.table;
const _gris = Color(0xFF9A9A90);

TextStyle _t(double points, {Color c = Teintes.encre, FontWeight g = FontWeight.w400}) =>
    TextStyle(fontFamily: 'Roboto', fontSize: points * 1.41, color: c, fontWeight: g, height: 1.25);
TextStyle _titre(double points, [Color c = Teintes.encre]) => styleTitre(points * 1.41, c);

Widget _boite(double l, double h, Widget w) => SizedBox(width: l, height: h, child: w);

// Sur le papier on parle en centimètres et avec le matériel imprimé.
String _texteClasse(Classe c) =>
    c == Classe.assaut ? '+1 dégât si la cible est à moins de 10 cm.' : c.detail;

String _texteCarte(Carte c) => switch (c) {
  Carte.frappe =>
    'Pose la cible sur la table. Au début de ton prochain tour, tous les soldats qui la touchent encore sont éliminés.',
  Carte.fumigene =>
    'Pose le nuage sur la table. Aucun tir ne passe à travers jusqu\'au début de ton prochain tour.',
  Carte.radio =>
    'Donne le jeton à un adversaire : ses véhicules ne bougent pas à son prochain tour.',
  Carte.embuscade => c.detail,
};

String _texteBonus(Bonus b) => switch (b) {
  Bonus.adrenaline => '+20 cm de déplacement pendant ce tour.',
  Bonus.lunette => '+20 cm de portée jusqu\'à la fin de la partie.',
  _ => b.detail,
};

// --- Cartes 63 x 88 mm -------------------------------------------------------

const _lc = 63 * mm;
const _hc = 88 * mm;

Widget _carte(String famille, Color teinte, Widget image, String nom, String texte) => Container(
  width: _lc,
  height: _hc,
  decoration: BoxDecoration(
    color: Colors.white,
    border: Border.all(color: _gris, width: 0.8),
  ),
  padding: const EdgeInsets.all(3 * mm),
  child: Container(
    decoration: BoxDecoration(
      border: Border.all(color: teinte, width: 3),
      borderRadius: BorderRadius.circular(3 * mm),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Container(
          color: teinte,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 1.3 * mm),
          child: Text(
            famille,
            textAlign: TextAlign.center,
            style: _titre(10, teinte.computeLuminance() > 0.24 ? Teintes.encre : Colors.white),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3 * mm),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                image,
                if (nom.isNotEmpty) Text(nom, textAlign: TextAlign.center, style: _titre(14)),
                Text(texte, textAlign: TextAlign.center, style: _t(nom.isEmpty ? 13 : 10.5)),
              ],
            ),
          ),
        ),
      ],
    ),
  ),
);

Widget _carteVide(String famille, Color teinte) => _carte(
  famille,
  teinte,
  Container(
    height: 26 * mm,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      border: Border.all(color: _gris),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text('Ton dessin', style: _t(9, c: _gris)),
  ),
  'À toi d\'inventer',
  '\n....................................\n\n....................................\n',
);

Widget _dos(String famille, IconData icone, Color teinte) => Container(
  width: _lc,
  height: _hc,
  decoration: BoxDecoration(
    color: Colors.white,
    border: Border.all(color: _gris, width: 0.8),
  ),
  padding: const EdgeInsets.all(3 * mm),
  child: Container(
    decoration: BoxDecoration(
      border: Border.all(color: teinte, width: 3),
      borderRadius: BorderRadius.circular(3 * mm),
    ),
    clipBehavior: Clip.antiAlias,
    child: CustomPaint(
      painter: _Rayures(teinte.withValues(alpha: 0.28)),
      child: Center(
        child: Container(
          width: 42 * mm,
          height: 42 * mm,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: teinte, width: 3),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icone, size: 17 * mm, color: teinte),
              Text(famille, textAlign: TextAlign.center, style: _titre(12)),
            ],
          ),
        ),
      ),
    ),
  ),
);

class _Rayures extends CustomPainter {
  const _Rayures(this.couleur);
  final Color couleur;
  @override
  void paint(Canvas c, Size t) {
    final p = Paint()
      ..color = couleur
      ..strokeWidth = 5;
    for (var x = -t.height; x < t.width; x += 18) {
      c.drawLine(Offset(x, t.height), Offset(x + t.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_Rayures a) => false;
}

Widget _grille(List<Widget> cartes) => Center(
  child: SizedBox(
    width: 3 * _lc + 0.5,
    child: Wrap(children: cartes),
  ),
);

// --- Armées, demi-cartes 63 x 44 mm --------------------------------------------

const _cmPoint = 10;

Widget _valeur(IconData i, String v) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(i, size: 3.8 * mm, color: Teintes.encreDouce),
    const SizedBox(width: 2),
    Text(v, style: _t(8.5, g: FontWeight.w700)),
  ],
);

Widget _demi(
  Color teinte,
  Widget image,
  String nom,
  List<Widget> valeurs,
  String texte, {
  Widget? coin,
  Widget? milieu,
}) => Container(
  width: _lc,
  height: 44 * mm,
  padding: const EdgeInsets.all(2 * mm),
  decoration: BoxDecoration(
    color: Colors.white,
    border: Border.all(color: _gris, width: 0.8),
  ),
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 2 * mm, vertical: 1 * mm),
    decoration: BoxDecoration(
      border: Border.all(color: teinte, width: 4),
      borderRadius: BorderRadius.circular(2.5 * mm),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            _boite(17 * mm, 17 * mm, Center(child: image)),
            const SizedBox(width: 1.5 * mm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(nom, style: _titre(9))),
                      ?coin,
                    ],
                  ),
                  const SizedBox(height: 1 * mm),
                  Wrap(spacing: 1.6 * mm, runSpacing: 0.6 * mm, children: valeurs),
                ],
              ),
            ),
          ],
        ),
        ?milieu,
        SizedBox(
          width: double.infinity,
          child: Text(texte, style: _t(milieu == null ? 9.2 : 7.8)),
        ),
      ],
    ),
  ),
);

Widget _demiSoldat(Classe c, Color teinte) => _demi(
  teinte,
  Figurine(classe: c, couleur: teinte, taille: 16.5 * mm),
  c.court,
  [
    _valeur(Icons.directions_run, '${c.deplacement * _cmPoint} cm'),
    _valeur(Icons.straighten, '${c.portee * _cmPoint} cm'),
    _valeur(Icons.flash_on, '${c.degats}'),
  ],
  _texteClasse(c),
  // Numéro de la figurine, à écrire au crayon
  coin: Container(
    width: 7 * mm,
    height: 7 * mm,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: teinte, width: 2),
    ),
    child: Text('n°', style: _t(6, c: _gris)),
  ),
);

Widget _demiVehicule(TypeVehicule v, Color teinte) => _demi(
  teinte,
  DessinVehicule(type: v, couleur: teinte, taille: 17 * mm),
  v.nom,
  [
    _valeur(Icons.directions_run, '${v.deplacement * _cmPoint} cm'),
    _valeur(Icons.groups, '${v.places}'),
  ],
  '${v.detail} Tout est couvert ? Il explose !',
  milieu: Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < v.resistance; i++)
        Container(
          width: 8.5 * mm,
          height: 8.5 * mm,
          margin: const EdgeInsets.symmetric(horizontal: 1 * mm),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Teintes.danger, width: 2),
          ),
        ),
    ],
  ),
);

// --- Zones à l'échelle réelle ----------------------------------------------------

Widget _disque(double diametreCm, Color teinte, Widget contenu, {bool eclats = false}) =>
    CustomPaint(
      painter: _PeintreDisque(teinte, eclats),
      child: _boite(diametreCm * cm, diametreCm * cm, Center(child: contenu)),
    );

class _PeintreDisque extends CustomPainter {
  const _PeintreDisque(this.teinte, this.eclats);
  final Color teinte;
  final bool eclats;
  @override
  void paint(Canvas c, Size t) {
    final o = t.center(Offset.zero);
    final r = t.width / 2 - 1.5;
    c.drawCircle(o, r, Paint()..color = Color.lerp(teinte, Colors.white, 0.84)!);
    if (eclats) {
      for (final (rayon, melange) in [(r * 0.97, 0.55), (r * 0.74, 0.3)]) {
        final etoile = [
          for (var i = 0; i < 36; i++)
            o +
                Offset(cos(i * pi / 18), sin(i * pi / 18)) *
                    (i.isEven ? rayon : rayon * (i % 4 == 1 ? 0.72 : 0.8)),
        ];
        c.drawPath(
          Path()..addPolygon(etoile, true),
          Paint()..color = Color.lerp(teinte, Colors.white, melange)!,
        );
      }
    }
    c.drawCircle(
      o,
      r,
      Paint()
        ..color = teinte
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_PeintreDisque a) => false;
}

class _Cible extends CustomPainter {
  @override
  void paint(Canvas c, Size t) {
    final o = t.center(Offset.zero);
    final p = Paint()
      ..color = Teintes.danger
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (final r in [0.26, 0.4]) {
      c.drawCircle(o, t.width * r, p);
    }
    for (var i = 0; i < 4; i++) {
      final d = Offset(cos(i * pi / 2), sin(i * pi / 2));
      c.drawLine(o + d * t.width * 0.26, o + d * t.width * 0.49, p);
    }
  }

  @override
  bool shouldRepaint(_Cible a) => false;
}

Widget get _explosion => _disque(
  15,
  Teintes.action,
  Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('BOUM !', style: _titre(30)),
      const SizedBox(height: 2 * mm),
      Container(
        width: 75 * mm,
        height: 35 * mm,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Teintes.encre, width: 2),
          borderRadius: BorderRadius.circular(8 * mm),
        ),
        child: Text(
          'Pose l\'épave ici',
          textAlign: TextAlign.center,
          style: _t(11, g: FontWeight.w700),
        ),
      ),
      const SizedBox(height: 2 * mm),
      Text(
        'Tout soldat qui touche\nle disque est éliminé',
        textAlign: TextAlign.center,
        style: _t(11, g: FontWeight.w700),
      ),
    ],
  ),
  eclats: true,
);

Widget get _frappe => _disque(
  12,
  Teintes.danger,
  CustomPaint(
    painter: _Cible(),
    child: _boite(
      12 * cm,
      12 * cm,
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.flight, size: 17 * mm, color: Teintes.danger),
          Text('Frappe\naérienne', textAlign: TextAlign.center, style: _titre(13)),
          Text('Tombe au tour suivant', style: _t(9, g: FontWeight.w700)),
        ],
      ),
    ),
  ),
);

Widget get _zone => _disque(
  12,
  const Color(0xFF3F7FC1),
  Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.flag, size: 20 * mm, color: Color(0xFF3F7FC1)),
      Text('Zone à tenir', style: _titre(18)),
      const SizedBox(height: 2 * mm),
      Text(
        'Un soldat à toi dessus,\naucun ennemi : 1 tour gagné',
        textAlign: TextAlign.center,
        style: _t(10.5, g: FontWeight.w700),
      ),
    ],
  ),
);

class _Nuage extends CustomPainter {
  @override
  void paint(Canvas c, Size t) {
    Path? forme;
    for (final (x, y, r) in [
      (0.17, 0.60, 0.150),
      (0.33, 0.36, 0.170),
      (0.55, 0.30, 0.165),
      (0.75, 0.40, 0.150),
      (0.85, 0.64, 0.130),
      (0.66, 0.70, 0.165),
      (0.42, 0.71, 0.165),
      (0.5, 0.5, 0.2),
    ]) {
      final bulle = Path()
        ..addOval(Rect.fromCircle(center: Offset(x * t.width, y * t.height), radius: r * t.width));
      forme = forme == null ? bulle : Path.combine(PathOperation.union, forme, bulle);
    }
    c
      ..drawPath(forme!, Paint()..color = const Color(0xFFE6EAEC))
      ..drawPath(
        forme,
        Paint()
          ..color = const Color(0xFF6B7780)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
  }

  @override
  bool shouldRepaint(_Nuage a) => false;
}

Widget get _fumee => CustomPaint(
  painter: _Nuage(),
  child: _boite(
    17 * cm,
    12 * cm,
    Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('Fumigène', style: _titre(24)),
        Text(
          'Aucun tir ne passe à travers\npendant 1 tour',
          textAlign: TextAlign.center,
          style: _t(12, g: FontWeight.w700),
        ),
      ],
    ),
  ),
);

/// Trait de contrôle : si l'imprimante réduit la page, on le voit tout de suite.
Widget get _controle => Row(
  mainAxisAlignment: MainAxisAlignment.center,
  children: [
    Container(
      width: 10 * cm,
      height: 3 * mm,
      decoration: const BoxDecoration(
        border: Border(
          left: BorderSide(width: 2),
          right: BorderSide(width: 2),
          bottom: BorderSide(width: 2),
        ),
      ),
    ),
    const SizedBox(width: 3 * mm),
    Text('Ce trait doit mesurer 10 cm', style: _t(9)),
  ],
);

// --- Réglettes ----------------------------------------------------------------------

/// Morceau de 20 cm (2 points) ; quatre morceaux collés font 80 cm.
Widget _reglette(int morceau) => CustomPaint(
  painter: _PeintreReglette(morceau),
  child: const SizedBox(width: 22 * mm, height: 20 * cm),
);

class _PeintreReglette extends CustomPainter {
  const _PeintreReglette(this.morceau);
  final int morceau;
  @override
  void paint(Canvas c, Size t) {
    final trait = Paint()
      ..color = Teintes.encre
      ..strokeWidth = 2;
    for (var i = 0; i < 2; i++) {
      c.drawRect(
        Rect.fromLTWH(0, i * 10 * cm, t.width, 10 * cm),
        Paint()..color = i.isEven ? const Color(0xFFDDE8D3) : Colors.white,
      );
    }
    for (var x = 0; x <= 20; x++) {
      final l = x % 10 == 0 ? t.width : (x % 5 == 0 ? 9 * mm : 4 * mm);
      c.drawLine(Offset(0, x * cm), Offset(l, x * cm), trait);
    }
    c.drawRect(Offset.zero & t, trait..style = PaintingStyle.stroke);
    void ecrire(String s, TextStyle st, double y) {
      final p = TextPainter(
        text: TextSpan(text: s, style: st),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(c, Offset(t.width - p.width - 2 * mm, y));
    }

    for (var i = 0; i < 2; i++) {
      final point = morceau * 2 + i + 1;
      ecrire('$point', _titre(26, _vert), i * 10 * cm + 6 * cm);
      ecrire('${point * 10} cm', _t(8.5, g: FontWeight.w700), i * 10 * cm + 9 * cm + 2 * mm);
    }
  }

  @override
  bool shouldRepaint(_PeintreReglette a) => false;
}

// --- Jetons -------------------------------------------------------------------------

Widget _jeton(IconData i, String nom, Color teinte) => Container(
  width: 25 * mm,
  height: 25 * mm,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: Color.lerp(teinte, Colors.white, 0.86),
    border: Border.all(color: teinte, width: 3),
  ),
  child: Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(i, size: 9.5 * mm, color: teinte),
      Text(
        nom,
        textAlign: TextAlign.center,
        style: _t(7.5, g: FontWeight.w700),
      ),
    ],
  ),
);

Widget _numero(int n, Color teinte) => Container(
  width: 15 * mm,
  height: 15 * mm,
  alignment: Alignment.center,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: Colors.white,
    border: Border.all(color: teinte, width: 6),
  ),
  child: Text('$n', style: _titre(16)),
);

Widget _drapeau(Color teinte) => Container(
  width: 86 * mm,
  height: 26 * mm,
  decoration: BoxDecoration(border: Border.all(color: _gris, width: 0.8)),
  child: Row(
    children: [
      for (var i = 0; i < 2; i++) ...[
        if (i == 1)
          Container(
            width: 8 * mm,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              border: Border.symmetric(vertical: BorderSide(color: _gris, width: 0.8)),
            ),
            child: RotatedBox(quarterTurns: 3, child: Text('colle le bâton', style: _t(6.5))),
          ),
        Expanded(
          child: Container(
            color: teinte,
            alignment: Alignment.center,
            child: const Icon(Icons.star, color: Colors.white, size: 14 * mm),
          ),
        ),
      ],
    ],
  ),
);

/// Patron d'une petite caisse en volume, faces de 2 cm.
class _Patron extends CustomPainter {
  const _Patron();

  @override
  void paint(Canvas c, Size t) {
    const f = 20 * mm;
    final bord = Paint()
      ..color = Teintes.encre
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    const languette = 4.5 * mm;
    void patte(Offset a, Offset b, Offset dehors) {
      final l = b - a;
      c.drawPath(
        Path()..addPolygon([a, a + l * 0.15 + dehors, b - l * 0.15 + dehors, b], true),
        bord,
      );
    }

    c.translate(languette, 0);
    const haut = Offset(0, -languette);
    const bas = Offset(0, languette);
    // Pattes des deux faces de côté, qui se collent sous les faces voisines
    for (final x in [0.0, 2 * f]) {
      patte(Offset(x, f), Offset(x + f, f), haut);
      patte(Offset(x, 2 * f), Offset(x + f, 2 * f), bas);
      final dehors = Offset(x == 0 ? -languette : languette, 0);
      final bordX = x == 0 ? 0.0 : 3 * f;
      patte(Offset(bordX, f), Offset(bordX, 2 * f), dehors);
    }
    patte(const Offset(f, 4 * f), const Offset(2 * f, 4 * f), bas);
    for (final (x, y) in [(1, 0), (0, 1), (1, 1), (2, 1), (1, 2), (1, 3)]) {
      final r = Rect.fromLTWH(x * f, y * f, f, f);
      c
        ..drawRect(r, Paint()..color = const Color(0xFFE2C48F))
        ..drawRect(r, bord);
      final planche = Paint()
        ..color = const Color(0xFF9A6B2F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5;
      final d = r.deflate(2.2 * mm);
      c
        ..drawRect(d, planche)
        ..drawLine(d.topLeft, d.bottomRight, planche);
    }
  }

  @override
  bool shouldRepaint(_Patron a) => false;
}

// --- Pages de texte --------------------------------------------------------------------

Widget _page(String titre, List<Widget> contenu, {String? sousTitre}) => Padding(
  padding: const EdgeInsets.all(11 * mm),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(titre, style: _titre(22)),
      if (sousTitre != null) Text(sousTitre, style: _t(10, c: Teintes.encreDouce)),
      const SizedBox(height: 4 * mm),
      ...contenu,
    ],
  ),
);

Widget _bloc(String titre, List<String> lignes, {double taille = 11.4}) => Padding(
  padding: const EdgeInsets.only(bottom: 3.6 * mm),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(titre, style: _titre(13, Teintes.danger)),
      const SizedBox(height: 0.8 * mm),
      for (final l in lignes)
        Padding(
          padding: const EdgeInsets.only(bottom: 0.7 * mm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ', style: _t(taille)),
              Expanded(child: Text(l, style: _t(taille))),
            ],
          ),
        ),
    ],
  ),
);

Widget _tableau(List<double> parts, List<List<Widget>> lignes) => Table(
  border: TableBorder.all(color: _gris),
  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
  columnWidths: {for (final (i, p) in parts.indexed) i: FlexColumnWidth(p)},
  children: [
    for (final (i, l) in lignes.indexed)
      TableRow(
        decoration: i == 0 ? const BoxDecoration(color: Color(0xFFDDE8D3)) : null,
        children: [
          for (final w in l)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.6 * mm, vertical: 1 * mm),
              child: w,
            ),
        ],
      ),
  ],
);

Widget _cel(String s, {bool gras = false}) =>
    Text(s, style: _t(9.5, g: gras ? FontWeight.w700 : FontWeight.w400));

/// Pour l'adulte qui imprime : quoi, combien et sur quel papier.
Widget get _sommaire => _page('Avant d\'imprimer', sousTitre: 'Pour l\'adulte de service', [
  _bloc('Les réglages', const [
    'Format A4, taille réelle ou 100 %, jamais « ajuster à la page ». Contrôle le trait de 10 cm.',
    'Cartes et notices (PDF 1 et 5) : recto verso, bord long. Les autres PDF : recto seul.',
    'Papier épais, 160 à 200 g, pour les cartes et le décor. Papier normal pour les règles et la caserne.',
  ]),
  const SizedBox(height: 2 * mm),
  _tableau(
    const [2.4, 1.5, 5.4],
    [
      [
        for (final s in ['PDF et page', 'Combien', 'Quoi']) _cel(s, gras: true),
      ],
      for (final l in const [
        ['PDF 1, tout', '1 fois', 'Cartes événements, bonus et missions'],
        ['PDF 2, page 2', '1 fois', 'Les règles'],
        ['PDF 2, page 3', '1 par joueur', 'Aide-mémoire et compteurs'],
        [
          'PDF 2, pages 4 à 7',
          '1 par joueur',
          'Une armée par couleur : vert foncé, sable, vert clair, rouge foncé',
        ],
        ['PDF 2, pages 8 à 10', '1 fois', 'Explosion, frappes, zone à tenir, fumigènes'],
        ['PDF 2, page 11', '1 fois', 'Deux réglettes de 80 cm'],
        ['PDF 2, page 12', '1 fois', 'Jetons'],
        ['PDF 2, page 13', '1 ou 2 fois', 'Numéros, drapeaux, 2 caisses par feuille'],
        ['PDF 2, page 14', '1 par joueur', 'La caserne, à garder d\'une partie à l\'autre'],
        ['PDF 3, pages 1 et 2', '1 fois', 'La campagne en six opérations'],
        ['PDF 3, page 3', '1 fois', 'Le dé 20 en papier'],
        ['PDF 3, pages 4 à 7', 'à volonté', 'Décor à plier : murets, tentes, maison, tour, sapins'],
        ['PDF 3, page 8', '1 par joueur', 'Diplôme et médailles'],
        ['PDF 4, au choix', '1 fois', '10 plateaux à cases à assembler : remplacent les réglettes'],
        ['PDF 5, tout', '1 fois', 'Les notices des joueurs : une feuille pour quatre'],
      ])
        [_cel(l[0], gras: true), _cel(l[1]), _cel(l[2])],
    ],
  ),
  const SizedBox(height: 6 * mm),
  _bloc('Pour une première partie rapide à deux', const [
    'PDF 2 : pages 2, 4, 7, 11 et 12. PDF 3 : page 1. Jouez l\'opération « L\'entraînement ».',
    'Il faut aussi : des figurines, des ciseaux, de la colle, un dé 20 ou deux dés normaux.',
  ]),
  const SizedBox(height: 4 * mm),
  _controle,
]);

Widget get _regles => _page('Petits Soldats & Véhicules', sousTitre: 'La version sans écran', [
  _bloc('Avant de jouer', const [
    'Chaque joueur prend les cartes d\'armée de sa couleur et choisit 6 à 8 soldats, dont au moins 2 d\'assaut (conseil : 1 sniper et 1 médecin au maximum), puis jusqu\'à 3 véhicules.',
    'Colle un numéro sous chaque figurine et écris-le sur sa carte.',
    'Ton camp est la bande de 20 cm le long de ton bord de table. Place-y toute ton armée. Laisse au moins 80 cm entre deux camps.',
    'Pose le décor et 3 ou 4 caisses à découvert, loin des camps. Mélange les trois paquets : événements, bonus, missions.',
    'Chacun pioche une mission et la garde secrète. Le plus jeune commence.',
  ], taille: 9.6),
  _bloc('Ton tour', const [
    'Lance le dé 20 : à 15 ou plus, pioche une carte bonus et donne-la à un de tes soldats. Un 20 pile ? Pioche en plus une carte événement, à jouer quand tu veux. Pas de dé 20 ? Lance 2 dés normaux : 9 ou plus pour le bonus, double six pour les deux.',
    'Chaque soldat peut bouger une fois et tirer une fois. Chaque véhicule peut rouler une fois. Mesure avec la réglette.',
    'Pose un jeton « A joué » si tu as peur de te tromper.',
  ], taille: 9.6),
  _bloc('Tirer', const [
    'La cible doit être à portée et visible. Les dégâts donnent le nombre d\'ennemis éliminés.',
    'Soldat éliminé : couche la figurine et retourne sa carte. S\'il revient en jeu, retourne-la dans l\'autre sens.',
    'En hauteur (livre, coussin, marche) : +20 cm de portée. À couvert derrière un décor ou un véhicule : on ne peut pas être touché.',
    'Barrière : elle protège les soldats derrière, sauf du bazooka et des véhicules : ils passent et la cassent. Couche-la pendant un tour de table, puis relève-la.',
    'Terrain difficile (tapis épais, gravier) : on avance deux fois moins loin, sauf en 4x4.',
    'Bidon d\'essence : un soldat peut tirer dessus. Il explose : tous les soldats à 10 cm ou moins sont éliminés, même ceux de l\'équipe qui a tiré, et les véhicules perdent une vie. Retire ensuite le bidon.',
  ], taille: 9.6),
  _bloc('Les caisses', const [
    'Un soldat qui passe dessus pioche une carte bonus et la pose sur sa carte. Un seul bonus à la fois ; défausse-le quand il a servi.',
    'L\'adrénaline ne dure que le tour. Enlève la caisse de la table une fois ramassée.',
  ], taille: 9.6),
  _bloc('Les véhicules', const [
    'Les passagers ne tirent pas et ne peuvent pas être visés. Seul l\'éclaireur peut monter et descendre dans le même tour.',
    'Bélier : foncer sur un ennemi l\'élimine. Pose le jeton « Choc » : 10 cm de moins au tour suivant.',
    'Chaque dégât reçu par un véhicule couvre un rond rouge avec un jeton « Touché ». Quand tout est couvert, il explose : pose le disque « Boum » sous l\'épave. Les passagers et tous ceux qui touchent le disque sont éliminés.',
  ], taille: 9.6),
  _bloc('Les cartes événements', const [
    'Frappe aérienne : pose la cible. Elle tombe au début de ton prochain tour sur tous ceux qui la touchent encore.',
    'Fumigène : pose le nuage, et retire-le au début de ton prochain tour.',
    'Embuscade : pendant le tour d\'un adversaire, ton soldat caché derrière un décor tire le premier sur l\'ennemi qui s\'approche.',
    'Radio brouillée : donne le jeton à un adversaire ; ses véhicules ne bougent pas à son prochain tour. Il rend ensuite le jeton.',
    'Une carte jouée va à la défausse. Paquet vide ? Mélange la défausse.',
  ], taille: 9.6),
  _bloc('Les missions secrètes', const [
    'Réussie ? Montre-la aux autres : tu gagnes une carte événement et tu pioches une nouvelle mission. Trop dure ? Tu peux l\'échanger une fois par tour. Mission de véhicule mais plus de véhicule ? Échange-la tout de suite, c\'est gratuit.',
  ], taille: 9.6),
]);

Widget get _aide => _page('Aide-mémoire', sousTitre: '1 point = 10 cm sur la table', [
  _tableau(
    const [2.1, 1.3, 1.2, 1, 5],
    [
      [
        for (final s in ['Soldat', 'Avance', 'Portée', 'Dégâts', 'Capacité']) _cel(s, gras: true),
      ],
      for (final c in Classe.values)
        [
          _cel(c.court, gras: true),
          _cel('${c.deplacement * _cmPoint} cm'),
          _cel('${c.portee * _cmPoint} cm'),
          _cel('${c.degats}'),
          _cel(_texteClasse(c)),
        ],
    ],
  ),
  const SizedBox(height: 5 * mm),
  _tableau(
    const [2.1, 1.3, 1.2, 1, 5],
    [
      [
        for (final s in ['Véhicule', 'Avance', 'Résist.', 'Places', 'À savoir'])
          _cel(s, gras: true),
      ],
      for (final v in TypeVehicule.values)
        [
          _cel(v.nom, gras: true),
          _cel('${v.deplacement * _cmPoint} cm'),
          _cel('${v.resistance}'),
          _cel('${v.places}'),
          _cel(v.detail),
        ],
    ],
  ),
  const SizedBox(height: 6 * mm),
  _bloc('Choisissez comment gagner', [
    for (final m in ModeVictoire.values) '${m.nom} : ${m.detail}',
    'Pour prendre un drapeau, un soldat à pied le touche. S\'il est éliminé, le drapeau reste sur place.',
    'Dans tous les cas, éliminer tous les adversaires fait gagner.',
  ]),
  const SizedBox(height: 2 * mm),
  Text('Compteur de tours', style: _titre(13, Teintes.danger)),
  Text('Avance un pion à chaque tour de table complet.', style: _t(10)),
  const SizedBox(height: 2 * mm),
  Wrap(
    children: [
      for (var i = 1; i <= 20; i++)
        Container(
          width: 18.7 * mm,
          height: 16 * mm,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: _vert),
            color: i.isEven ? const Color(0xFFDDE8D3) : null,
          ),
          child: Text('$i', style: _titre(18)),
        ),
    ],
  ),
  const SizedBox(height: 5 * mm),
  Text('Zone tenue : tours d\'affilée', style: _titre(13, Teintes.danger)),
  Text('Un pion par joueur. Il revient au départ dès que la zone est perdue.', style: _t(10)),
  const SizedBox(height: 2 * mm),
  Row(
    children: [
      for (final s in ['Départ', '1', '2', '3 Gagné !'])
        Expanded(
          child: Container(
            height: 20 * mm,
            alignment: Alignment.center,
            decoration: BoxDecoration(border: Border.all(color: _vert)),
            child: Text(s, style: _titre(15)),
          ),
        ),
    ],
  ),
]);

Widget get _caserne => _page('La caserne', [
  Text('Armée de : ..................................................', style: _t(14)),
  const SizedBox(height: 3 * mm),
  Text(
    'À la fin de chaque partie, colorie une étoile pour chaque soldat en vie, une si ton équipe a '
    'gagné et une si tu as réussi une mission. Un grade ne rend pas plus fort : c\'est pour la fierté !',
    style: _t(10.5),
  ),
  const SizedBox(height: 3 * mm),
  Wrap(
    spacing: 5 * mm,
    runSpacing: 1.5 * mm,
    children: [
      for (final g in Grade.values.skip(1))
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Insigne(g, taille: 6 * mm),
            const SizedBox(width: 1.5 * mm),
            Text('${g.nom} : ${g.etoiles}', style: _t(10, g: FontWeight.w700)),
          ],
        ),
    ],
  ),
  const SizedBox(height: 4 * mm),
  for (var i = 1; i <= 8; i++)
    Container(
      height: 23.5 * mm,
      padding: const EdgeInsets.symmetric(horizontal: 3 * mm),
      decoration: BoxDecoration(border: Border.all(color: _gris)),
      child: Row(
        children: [
          Text('$i', style: _titre(20)),
          const SizedBox(width: 4 * mm),
          SizedBox(
            width: 62 * mm,
            child: Text(
              'Surnom : .................................\n\nClasse : ..................................',
              style: _t(10),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final debut in [1, 12])
                Row(
                  children: [
                    for (var e = debut; e < debut + 11; e++)
                      Icon(
                        Icons.star_border,
                        size: 9 * mm,
                        // Les étoiles qui donnent un grade sont en orange
                        color: Grade.values.any((g) => g.etoiles == e) ? Teintes.action : _gris,
                      ),
                  ],
                ),
            ],
          ),
        ],
      ),
    ),
]);

void main() {
  setUpAll(chargerPoliceRoboto);

  final evenements = [
    for (final c in Carte.values)
      for (var i = 0; i < 4; i++)
        _carte(
          'Événement',
          Teintes.action,
          Icon(iconeCarte(c), size: 24 * mm, color: Teintes.action),
          c.nom,
          _texteCarte(c),
        ),
    for (var i = 0; i < 2; i++) _carteVide('Événement', Teintes.action),
  ];
  const bleu = Color(0xFF2F6DAB);
  final bonus = [
    for (final b in Bonus.values)
      for (var i = 0; i < 3; i++)
        _carte(
          'Bonus',
          bleu,
          Icon(iconeBonus(b), size: 24 * mm, color: bleu),
          b.nom,
          _texteBonus(b),
        ),
    for (var i = 0; i < 3; i++) _carteVide('Bonus', bleu),
  ];
  final secrets = [
    for (final m in missions)
      _carte(
        'Mission secrète',
        _vert,
        Icon(m.vehicule ? Icons.directions_car : Icons.star, size: 18 * mm, color: _vert),
        '',
        m.texte,
      ),
    for (var i = 0; i < 3; i++) _carteVide('Mission secrète', _vert),
  ];
  final dos = {
    'Événement': _dos('Événement', Icons.campaign, Teintes.action),
    'Bonus': _dos('Bonus', Icons.inventory_2, bleu),
    'Mission\nsecrète': _dos('Mission\nsecrète', Icons.lock, _vert),
  };

  const armee = [
    (Classe.eclaireur, 2),
    (Classe.assaut, 4),
    (Classe.mitrailleur, 2),
    (Classe.bazooka, 2),
    (Classe.sniper, 2),
    (Classe.medecin, 2),
  ];
  const espace = SizedBox(height: 4 * mm);

  final pages = <String, Widget>{
    for (final (i, (nom, paquet)) in [
      ('Événement', evenements),
      ('Bonus', bonus),
      ('Mission\nsecrète', secrets),
    ].indexed)
      for (var k = 0; k < 2; k++) ...{
        'cartes_${i * 4 + k * 2 + 10}': _grille(paquet.sublist(k * 9, k * 9 + 9)),
        'cartes_${i * 4 + k * 2 + 11}': _grille(List.filled(9, dos[nom]!)),
      },
    'materiel_09': _sommaire,
    'materiel_10': _regles,
    'materiel_11': _aide,
    for (var a = 0; a < 4; a++)
      'materiel_${12 + a}': _grille([
        for (final (c, n) in armee)
          for (var i = 0; i < n; i++) _demiSoldat(c, couleurArmee(a)),
        for (final v in TypeVehicule.values) _demiVehicule(v, couleurArmee(a)),
      ]),
    'materiel_16': Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _explosion,
        const SizedBox(height: 1 * mm),
        _frappe,
        _controle,
      ],
    ),
    'materiel_17': Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [_frappe, espace, _zone, espace, _controle],
    ),
    'materiel_18': Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [_fumee, espace, _fumee, espace, _controle],
    ),
    'materiel_19': _page(
      'Les réglettes',
      sousTitre:
          'Colle bout à bout les morceaux 1-2, 3-4, 5-6 et 7-8 : tu as deux règles de '
          '80 cm. Chaque grand chiffre est un point de déplacement ou de portée.',
      [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [for (var i = 0; i < 8; i++) _reglette(i % 4)],
        ),
        const SizedBox(height: 6 * mm),
        _controle,
      ],
    ),
    'materiel_20': _page('Les jetons', [
      Text('Petits jetons « Touché », à poser sur les ronds rouges des véhicules', style: _t(10)),
      const SizedBox(height: 2 * mm),
      Wrap(
        spacing: 1.7 * mm,
        runSpacing: 2 * mm,
        children: [
          for (var i = 0; i < 36; i++)
            Container(
              width: 8.5 * mm,
              height: 8.5 * mm,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Teintes.danger),
              child: const Icon(Icons.local_fire_department, color: Colors.white, size: 6 * mm),
            ),
        ],
      ),
      const SizedBox(height: 4 * mm),
      Wrap(
        spacing: 1.6 * mm,
        runSpacing: 2.5 * mm,
        children: [
          for (final (n, i, nom, c) in [
            (28, Icons.check, 'A joué', _vert),
            (7, Icons.terrain, 'Hauteur\n+20 cm', bleu),
            (3, Icons.car_crash, 'Choc\n-10 cm', Teintes.action),
            (4, Icons.wifi_off, 'Radio\nbrouillée', Teintes.encre),
            (4, Icons.inventory_2, 'Caisse', Color(0xFF9A6B2F)),
            (3, Icons.star, 'À inventer', _gris),
          ])
            for (var k = 0; k < n; k++) _jeton(i, nom, c),
        ],
      ),
    ]),
    'materiel_21': _page('Numéros, drapeaux et caisses', [
      Text('Colle un numéro sous chaque figurine.', style: _t(10)),
      const SizedBox(height: 2 * mm),
      for (var a = 0; a < 4; a++)
        Padding(
          padding: const EdgeInsets.only(bottom: 2 * mm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (var n = 1; n <= 8; n++) _numero(n, couleurArmee(a))],
          ),
        ),
      const SizedBox(height: 2 * mm),
      Text('Plie chaque drapeau autour d\'un cure-dent et colle.', style: _t(10)),
      const SizedBox(height: 2 * mm),
      Wrap(
        spacing: 8 * mm,
        runSpacing: 3 * mm,
        children: [for (var a = 0; a < 4; a++) _drapeau(couleurArmee(a))],
      ),
      const SizedBox(height: 4 * mm),
      Text(
        'Découpe avec les languettes, plie sur les traits et colle : une caisse de 2 cm.',
        style: _t(10),
      ),
      const SizedBox(height: 3 * mm),
      Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var i = 0; i < 2; i++)
              CustomPaint(painter: const _Patron(), size: const Size(69 * mm, 85 * mm)),
          ],
        ),
      ),
    ]),
    'materiel_22': _caserne,
  };

  pages
    ..addAll(_surprises)
    ..addAll(_plateau)
    ..addAll(_notice);

  test('le dé 20 en papier porte chaque numéro une seule fois', () {
    expect(_facesDe20.expand((f) => f).toList()..sort(), [for (var n = 1; n <= 20; n++) n]);
  });

  _testerPlateaux();

  for (final e in pages.entries) {
    testWidgets(e.key, (t) async {
      t.view.physicalSize = const Size(210 * mm, 297 * mm);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final cle = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: creerTheme(),
          home: RepaintBoundary(
            key: cle,
            child: Material(
              color: Colors.white,
              child: SizedBox.expand(child: e.value),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.runAsync(() async {
        final b = cle.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await b.toImage(pixelRatio: 300 / 25.4 / mm);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/impression/${e.key}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    });
  }
}
