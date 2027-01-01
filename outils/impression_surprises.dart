part of 'impression_test.dart';

// Troisième PDF : campagne, doudou géant, dés, décor à plier et récompenses.

const _bleu = Color(0xFF2F6DAB);
const _bois = Color(0xFF9A6B2F);

Paint _trait(Color c, [double l = 2]) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = l;
Paint _plein(Color c) => Paint()..color = c;

/// Languette à coller le long du bord [a]-[b], du côté gauche en allant de a vers b.
void _languette(Canvas c, Offset a, Offset b, double largeur) {
  final u = (b - a) / (b - a).distance;
  final dehors = Offset(u.dy, -u.dx) * largeur;
  final forme = Path()
    ..addPolygon([a, a + dehors + u * largeur, b + dehors - u * largeur, b], true);
  c
    ..drawPath(forme, _plein(const Color(0xFFF1F1EE)))
    ..drawPath(forme, _trait(_gris, 1.2));
}

void _ecrireAuCentre(Canvas c, String s, TextStyle st, Offset o) {
  final p = TextPainter(
    text: TextSpan(text: s, style: st),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout();
  p.paint(c, o - Offset(p.width / 2, p.height / 2));
}

// --- Campagne -----------------------------------------------------------------------

typedef _Repere = (IconData icone, double x, double y, Color teinte);

class _Operation {
  const _Operation(this.nom, this.histoire, this.mise, this.gagner, this.reperes);
  final String nom;
  final String histoire;
  final String mise;
  final String gagner;
  final List<_Repere> reperes;
}

const _camp1 = Color(0xFF4F8A3C);
const _camp2 = Color(0xFFC9483B);
const _campagne = [
  _Operation(
    'L\'entraînement',
    'Premier jour à la caserne. Le sergent veut voir qui sait viser !',
    '5 soldats chacun : 1 éclaireur, 2 assauts, 1 mitrailleur, 1 médecin. Ni véhicule, '
        'ni caisse, ni carte, ni mission. Parfait pour apprendre.',
    'Élimine 3 soldats adverses avant les autres.',
    [
      (Icons.park, 0.36, 0.3, _camp1),
      (Icons.park, 0.64, 0.7, _camp1),
      (Icons.home, 0.5, 0.5, _bois),
    ],
  ),
  _Operation(
    'Le drapeau volé',
    'Cette nuit, quelqu\'un a pris votre drapeau. Il faut le récupérer !',
    'Armées complètes. Chacun plante son drapeau au milieu de son camp. Un soldat qui touche le '
        'drapeau adverse le porte, mais pas en véhicule. S\'il est éliminé, le drapeau reste sur place.',
    'Ramène le drapeau adverse dans ton camp.',
    [
      (Icons.flag, 0.07, 0.5, _camp1),
      (Icons.flag, 0.93, 0.5, _camp2),
      (Icons.home, 0.5, 0.25, _bois),
      (Icons.inventory_2, 0.35, 0.75, _bois),
      (Icons.inventory_2, 0.65, 0.75, _bois),
    ],
  ),
  _Operation(
    'La colline',
    'De là-haut on voit tout. Celui qui tient la colline tient la région.',
    'Pose le disque « Zone à tenir » sur un gros livre, au centre. Du terrain difficile autour '
        '(une serviette). Les soldats sur le livre ont +20 cm de portée.',
    'Tiens la colline 3 de tes tours de suite.',
    [
      (Icons.terrain, 0.5, 0.45, _bleu),
      (Icons.grass, 0.36, 0.7, _camp1),
      (Icons.grass, 0.64, 0.7, _camp1),
      (Icons.inventory_2, 0.5, 0.88, _bois),
    ],
  ),
  _Operation(
    'Le convoi',
    'Un camion rempli de bonbons doit traverser la vallée...',
    'Un joueur prend le convoi : 6 soldats et 1 blindé renforcé, qui résiste à 6 dégâts. L\'autre tend le '
        'piège : 6 soldats sans véhicule, où il veut mais à plus de 40 cm du blindé. Puis échangez les rôles.',
    'Traverse la table avec le blindé. Celui dont le blindé va le plus loin en 6 tours gagne.',
    [
      (Icons.local_shipping, 0.09, 0.5, _camp1),
      (Icons.arrow_forward, 0.3, 0.5, Teintes.action),
      (Icons.arrow_forward, 0.7, 0.5, Teintes.action),
      (Icons.landscape, 0.5, 0.17, _bois),
      (Icons.landscape, 0.5, 0.83, _bois),
    ],
  ),
  _Operation(
    'La nuit noire',
    'Pas de lune, pas un bruit. On ne voit pas plus loin que le bout de son nez.',
    'Baissez un peu la lumière ! Aucun tir au-delà de 20 cm, même pour le sniper et même en '
        'hauteur. Mets 5 caisses au lieu de 4. La partie dure 8 tours.',
    'Le plus de soldats en vie à la fin du 8e tour.',
    [
      (Icons.nightlight, 0.5, 0.2, _bleu),
      (Icons.home, 0.5, 0.55, _bois),
      (Icons.inventory_2, 0.25, 0.2, _bois),
      (Icons.inventory_2, 0.25, 0.8, _bois),
      (Icons.inventory_2, 0.75, 0.2, _bois),
      (Icons.inventory_2, 0.75, 0.8, _bois),
      (Icons.inventory_2, 0.5, 0.85, _bois),
    ],
  ),
  _Operation(
    'Le doudou géant',
    'Le sol tremble. Une ombre énorme... et toute douce. Les ennemis d\'hier font équipe !',
    'Tous les joueurs ensemble contre une peluche. Pose-la au centre et prends la page '
        '« Le doudou géant ».',
    'Endormez le doudou avant qu\'il n\'attrape tout le monde.',
    [
      (Icons.pets, 0.5, 0.5, _bois),
      (Icons.park, 0.28, 0.25, _camp1),
      (Icons.park, 0.72, 0.75, _camp1),
      (Icons.inventory_2, 0.28, 0.8, _bois),
      (Icons.inventory_2, 0.72, 0.2, _bois),
    ],
  ),
];

Widget _plan(_Operation o) => Container(
  width: 72 * mm,
  height: 44 * mm,
  decoration: BoxDecoration(
    color: const Color(0xFFF1F4EA),
    border: Border.all(color: _vert),
  ),
  child: Stack(
    children: [
      for (final (cote, teinte) in [
        (Alignment.centerLeft, _camp1),
        (Alignment.centerRight, _camp2),
      ])
        Align(
          alignment: cote,
          child: Container(width: 10 * mm, color: teinte.withValues(alpha: 0.28)),
        ),
      for (final (icone, x, y, teinte) in o.reperes)
        Align(
          alignment: Alignment(x * 2 - 1, y * 2 - 1),
          child: Icon(icone, size: 9 * mm, color: teinte),
        ),
    ],
  ),
);

Widget _fiche(int numero, _Operation o) => Container(
  margin: const EdgeInsets.only(bottom: 4 * mm),
  padding: const EdgeInsets.all(4 * mm),
  decoration: BoxDecoration(
    border: Border.all(color: _vert, width: 3),
    borderRadius: BorderRadius.circular(3 * mm),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('$numero. ${o.nom}', style: _titre(17)),
      const SizedBox(height: 1 * mm),
      Text(o.histoire, style: _t(11.5, c: Teintes.encreDouce)),
      const SizedBox(height: 3 * mm),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _plan(o),
          const SizedBox(width: 4 * mm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.mise, style: _t(10.5)),
                const SizedBox(height: 2 * mm),
                Text('Pour gagner', style: _titre(11, Teintes.danger)),
                Text(o.gagner, style: _t(11, g: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 2.5 * mm),
      Text(
        'Gagné par : ........................................  le : ....................',
        style: _t(10),
      ),
    ],
  ),
);

Widget _pageCampagne(int debut) => _page(
  debut == 0 ? 'La campagne' : 'La campagne (suite)',
  sousTitre: debut == 0
      ? 'Six opérations à jouer dans l\'ordre, une par jour ou toutes d\'un coup. Les plans montrent la '
            'table vue de dessus, avec un camp de chaque côté.'
      : 'À 3 ou 4 joueurs, prenez aussi les deux autres bords. Le convoi se joue alors en deux équipes.',
  [for (var i = debut; i < debut + 3; i++) _fiche(i + 1, _campagne[i])],
);

// --- Le doudou géant --------------------------------------------------------------------

/// Ce que fait le doudou à son tour, face par face du dé.
const _actionsDoudou = [
  (Icons.bedtime, 'Il bâille', 'Il ne fait rien. Ouf !'),
  (
    Icons.directions_walk,
    'Il marche',
    'Il avance de 20 cm vers le soldat le plus proche et écrase tout sur son passage.',
  ),
  (
    Icons.directions_walk,
    'Il marche',
    'Il avance de 20 cm vers le soldat le plus proche et écrase tout sur son passage.',
  ),
  (Icons.keyboard_double_arrow_up, 'Il bondit', 'Pareil, mais il avance de 40 cm.'),
  (
    Icons.brightness_high,
    'Il tape du pied',
    'Pose le disque « Boum » contre lui, du côté du soldat le plus proche.',
  ),
  (
    Icons.favorite,
    'Gros câlin',
    'Il attrape le soldat le plus proche, à 30 cm au maximum. Un ami qui touche le doudou le libère.',
  ),
];

class _Doudou extends CustomPainter {
  @override
  void paint(Canvas c, Size t) {
    c.scale(t.width / 100);
    const poil = Color(0xFFC08A52);
    const clair = Color(0xFFEBCFA6);
    final bord = _trait(const Color(0xFF6B4520), 2.2);
    void rond(double x, double y, double rx, double ry, Color teinte) {
      final r = Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2);
      c
        ..drawOval(r, _plein(teinte))
        ..drawOval(r, bord);
    }

    for (final x in [28.0, 72.0]) {
      rond(x, 14, 11, 11, poil);
      rond(x, 14, 5.5, 5.5, clair);
    }
    rond(15, 68, 10, 15, poil);
    rond(85, 68, 10, 15, poil);
    rond(50, 78, 30, 27, poil);
    rond(50, 80, 18, 17, clair);
    rond(29, 103, 13, 10, poil);
    rond(71, 103, 13, 10, poil);
    rond(50, 34, 30, 26, poil);
    rond(50, 43, 13, 10, clair);
    for (final x in [38.0, 62.0]) {
      c.drawCircle(Offset(x, 29), 3.6, _plein(Teintes.encre));
      c.drawCircle(Offset(x + 1.2, 27.8), 1.2, _plein(Colors.white));
    }
    c
      ..drawOval(const Rect.fromLTRB(46, 37, 54, 42), _plein(Teintes.encre))
      ..drawArc(const Rect.fromLTRB(44, 40, 56, 50), 0.3, pi - 0.6, false, bord);
  }

  @override
  bool shouldRepaint(_Doudou a) => false;
}

Widget
get _pageDoudou => _page('Le doudou géant', sousTitre: 'Tous ensemble contre une peluche !', [
  Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 3 * mm),
        child: CustomPaint(painter: _Doudou(), size: const Size(44 * mm, 50 * mm)),
      ),
      const SizedBox(width: 5 * mm),
      Expanded(
        child: _bloc('Préparer', const [
          'Pose une vraie peluche au centre de la table. Chaque joueur prend 6 soldats et 1 véhicule, au bord.',
          'Pas de missions secrètes. Les caisses et les cartes événements restent.',
          'Après le tour de CHAQUE joueur, le doudou joue : lance son dé.',
        ]),
      ),
    ],
  ),
  _tableau(
    const [0.7, 2, 6],
    [
      [
        for (final s in ['Dé', 'Action', 'Effet']) _cel(s, gras: true),
      ],
      for (final (i, (icone, nom, effet)) in _actionsDoudou.indexed)
        [
          Text('${i + 1}', style: _titre(13)),
          Row(
            children: [
              Icon(icone, size: 5.5 * mm, color: _bois),
              const SizedBox(width: 1.5 * mm),
              _cel(nom, gras: true),
            ],
          ),
          _cel(effet),
        ],
    ],
  ),
  const SizedBox(height: 4 * mm),
  _bloc('Se battre', const [
    'Quand le doudou avance, il va jusqu\'au bout. Chaque soldat touché est éliminé, chaque véhicule touché prend 1 dégât.',
    'Restez éparpillés, et reculez après avoir tiré !',
    'Chaque dégât lui enlève 1 énergie. Un bélier lui en enlève 2, une frappe aérienne qui le touche 5.',
    'Fumigène : pose le nuage sur lui, il passe son prochain tour. Radio brouillée : pareil, il écoute de la musique.',
    'Embuscade : un de tes soldats tire pendant le tour du doudou.',
    'Plus d\'énergie ? Il s\'endort et vous avez gagné. Plus un seul soldat debout ? Le doudou a gagné... et il a droit à un câlin.',
  ]),
  Text('Son énergie', style: _titre(13, Teintes.danger)),
  Text(
    'Une ligne par joueur : barre les autres. Coche un cœur par dégât. Pour les plus petits, barre aussi '
    '2 cœurs par ligne. Pour les champions, ajoutes-en 2 par joueur.',
    style: _t(10),
  ),
  const SizedBox(height: 2 * mm),
  for (var ligne = 0; ligne < 4; ligne++)
    Padding(
      padding: const EdgeInsets.only(bottom: 1.2 * mm),
      child: Row(
        children: [
          SizedBox(
            width: 26 * mm,
            child: Text('Joueur ${ligne + 1}', style: _titre(12)),
          ),
          for (var i = 0; i < _energieDoudou; i++)
            const Icon(Icons.favorite_border, size: 13 * mm, color: Teintes.danger),
        ],
      ),
    ),
]);

// --- Dés en papier ----------------------------------------------------------------------

/// Numéros du dé 20 : rangée du haut, milieu pointe en bas, milieu pointe en
/// haut, rangée du bas. Deux faces opposées font 21, comme sur un vrai dé :
/// la face i du haut est à l'opposé de la face i + 2 du bas, et de même au milieu.
const _hautDe = [1, 14, 5, 18, 9];
const _milieuDe = [19, 4, 15, 8, 11];
List<List<int>> get _facesDe20 => [
  _hautDe,
  _milieuDe,
  [for (var i = 0; i < 5; i++) 21 - _milieuDe[(i + 3) % 5]],
  [for (var i = 0; i < 5; i++) 21 - _hautDe[(i + 3) % 5]],
];

class _PatronDe20 extends CustomPainter {
  static const arete = 32 * mm;
  static final hauteur = arete * sqrt(3) / 2;

  @override
  void paint(Canvas c, Size t) {
    final faces = _facesDe20;
    Offset p(double x, int rang) => Offset(x * arete, rang * hauteur);
    const languette = 5 * mm;
    // Languettes d'abord, pour que les faces passent par-dessus
    for (var i = 0; i < 5; i++) {
      _languette(c, p(i + 0.5, 0), p(i + 1, 1), languette);
      _languette(c, p(i + 1.5, 2), p(i + 1, 3), languette);
    }
    _languette(c, p(5, 1), p(5.5, 2), languette);
    void face(List<Offset> s, int n) {
      final centre = (s[0] + s[1] + s[2]) / 3;
      final forme = Path()..addPolygon(s, true);
      // Les faces qui font ouvrir une caisse sont en orange
      c
        ..drawPath(forme, _plein(n >= seuilDeCaisse ? const Color(0xFFF6C9A6) : Colors.white))
        ..drawPath(forme, _trait(Teintes.encre, 1.6));
      _ecrireAuCentre(c, n == 6 || n == 9 ? '$n.' : '$n', _titre(19), centre);
    }

    for (var i = 0; i < 5; i++) {
      final x = i.toDouble();
      face([p(x + 0.5, 0), p(x + 1, 1), p(x, 1)], faces[0][i]);
      face([p(x, 1), p(x + 1, 1), p(x + 0.5, 2)], faces[1][i]);
      face([p(x + 0.5, 2), p(x + 1, 1), p(x + 1.5, 2)], faces[2][i]);
      face([p(x + 0.5, 2), p(x + 1.5, 2), p(x + 1, 3)], faces[3][i]);
    }
  }

  @override
  bool shouldRepaint(_PatronDe20 a) => false;
}

Widget get _pageDes => _page('Les dés à plier', [
  _bloc('Le dé 20', const [
    'Découpe le contour avec les languettes grises. Marque tous les plis avec une règle.',
    'Colle d\'abord les 5 pointes du haut, puis ferme le tour, et finis par les 5 pointes du bas.',
    'Les faces orange (15 à 20) font ouvrir une caisse. Un dé en papier est moins juste qu\'un vrai : il dépanne.',
  ]),
  const SizedBox(height: 4 * mm),
  Center(
    child: CustomPaint(
      painter: _PatronDe20(),
      size: Size(5.5 * _PatronDe20.arete, 3 * _PatronDe20.hauteur),
    ),
  ),
  const SizedBox(height: 9 * mm),
  _bloc('Le dé du doudou', const [
    'Il remplace un dé normal : les dessins sont ceux du tableau « Le doudou géant ». Plie et colle comme une caisse.',
  ]),
  const SizedBox(height: 2 * mm),
  Center(
    child: CustomPaint(
      painter: _Patron(icones: [for (final (i, _, _) in _actionsDoudou) i]),
      size: const Size(69 * mm, 85 * mm),
    ),
  ),
]);

// --- Décor à plier -----------------------------------------------------------------------

/// Bande pliée en triangle : deux pentes, un dessous et une languette.
/// La seconde pente est dessinée à l'envers, pour être droite une fois pliée.
class _Prisme extends CustomPainter {
  const _Prisme(this.pente, this.dessous, this.dessin);
  final double pente;
  final double dessous;
  final void Function(Canvas c, Size t) dessin;

  @override
  void paint(Canvas c, Size t) {
    final face = Size(t.width, pente);
    c
      ..save()
      ..clipRect(Offset.zero & face);
    dessin(c, face);
    c
      ..restore()
      ..save()
      ..translate(t.width, 2 * pente)
      ..rotate(pi)
      ..clipRect(Offset.zero & face);
    dessin(c, face);
    c.restore();
    final bas = Rect.fromLTWH(0, 2 * pente, t.width, dessous);
    c
      ..drawRect(bas, _plein(const Color(0xFFF1F1EE)))
      ..drawRect(Offset.zero & face, _trait(Teintes.encre, 1.4))
      ..drawRect(Rect.fromLTWH(0, pente, t.width, pente), _trait(Teintes.encre, 1.4))
      ..drawRect(bas, _trait(Teintes.encre, 1.4));
    _ecrireAuCentre(c, 'dessous', _t(8, c: _gris), bas.center);
    _languette(c, bas.bottomRight, bas.bottomLeft, 6 * mm);
  }

  @override
  bool shouldRepaint(_Prisme a) => false;
}

/// Rangées décalées : sacs de sable (coins ronds) ou briques.
void _rangees(Canvas c, Size t, double l, double h, Color a, Color b, double rayon) {
  c.drawRect(Offset.zero & t, _plein(Color.lerp(a, Colors.black, 0.35)!));
  final lignes = (t.height / h).ceil();
  for (var y = 0; y < lignes; y++) {
    for (var x = -1; x * l < t.width + l; x++) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x * l + (y.isOdd ? l / 2 : 0), t.height - (y + 1) * h, l, h).deflate(1.5),
        Radius.circular(rayon),
      );
      c.drawRRect(r, _plein((x * 7 + y * 3) % 4 == 0 ? b : a));
    }
  }
}

void _sacs(Canvas c, Size t) =>
    _rangees(c, t, 15 * mm, 7 * mm, const Color(0xFFD9BE8A), const Color(0xFFCBAC72), 3 * mm);
void _briques(Canvas c, Size t) =>
    _rangees(c, t, 11 * mm, 5.25 * mm, const Color(0xFFC2694E), const Color(0xFFAD5840), 2);

void _toile(Canvas c, Size t) {
  c.drawRect(Offset.zero & t, _plein(const Color(0xFF7C8B57)));
  final alea = Random(4);
  for (var i = 0; i < 46; i++) {
    c.drawOval(
      Rect.fromCenter(
        center: Offset(alea.nextDouble() * t.width, alea.nextDouble() * t.height),
        width: (8 + alea.nextDouble() * 14) * mm,
        height: (4 + alea.nextDouble() * 6) * mm,
      ),
      _plein([const Color(0xFF5B6B3C), const Color(0xFF9A9A66), const Color(0xFF6F5A3A)][i % 3]),
    );
  }
}

Widget _pliage(double l, double pente, double dessous, void Function(Canvas, Size) dessin) =>
    CustomPaint(
      painter: _Prisme(pente, dessous, dessin),
      size: Size(l, 2 * pente + dessous + 6 * mm),
    );

/// Bâtiment sans fond : quatre murs, un toit plat et ses languettes.
class _Batiment extends CustomPainter {
  const _Batiment(this.mur, this.maison);
  final double mur;
  final bool maison;
  static const cote = 45 * mm;

  @override
  void paint(Canvas c, Size t) {
    const l = 6 * mm;
    c.translate(0, cote + l);
    const toit = Rect.fromLTWH(cote, -cote, cote, cote);
    _languette(c, toit.topLeft, toit.topRight, l);
    _languette(c, toit.topRight, toit.bottomRight, l);
    _languette(c, toit.bottomLeft, toit.topLeft, l);
    _languette(c, Offset(4 * cote, 0), Offset(4 * cote, mur), l);
    c
      ..drawRect(toit, _plein(maison ? const Color(0xFFB9B4A6) : const Color(0xFFC79A5B)))
      ..drawRect(toit, _trait(Teintes.encre, 1.4));
    if (!maison) {
      for (var i = 1; i < 6; i++) {
        c.drawLine(
          toit.topLeft + Offset(0, i * cote / 6),
          toit.topRight + Offset(0, i * cote / 6),
          _trait(_bois),
        );
      }
    }
    _ecrireAuCentre(c, '+20 cm\nde portée', _t(10, g: FontWeight.w700), toit.center);
    for (var i = 0; i < 4; i++) {
      final r = Rect.fromLTWH(i * cote, 0, cote, mur);
      c
        ..save()
        ..clipRect(r)
        ..translate(r.left, 0);
      maison ? _murMaison(c, i) : _murTour(c, i);
      c
        ..restore()
        ..drawRect(r, _trait(Teintes.encre, 1.4));
    }
  }

  void _murMaison(Canvas c, int i) {
    _briques(c, Size(cote, mur));
    void ouverture(Rect r, Color teinte) => c
      ..drawRect(r, _plein(teinte))
      ..drawRect(r, _trait(const Color(0xFFF3EDDC), 6));
    if (i == 1) {
      ouverture(Rect.fromLTRB(cote / 2 - 8 * mm, mur - 32 * mm, cote / 2 + 8 * mm, mur + 6), _bois);
      c.drawCircle(Offset(cote / 2 + 5 * mm, mur - 15 * mm), 4, _plein(Teintes.encre));
    } else {
      final fenetre = Rect.fromCenter(
        center: Offset(cote / 2, mur * 0.42),
        width: 20 * mm,
        height: 18 * mm,
      );
      ouverture(fenetre, const Color(0xFF3D4A55));
      c
        ..drawLine(fenetre.topCenter, fenetre.bottomCenter, _trait(const Color(0xFFF3EDDC), 4))
        ..drawLine(fenetre.centerLeft, fenetre.centerRight, _trait(const Color(0xFFF3EDDC), 4));
    }
  }

  void _murTour(Canvas c, int i) {
    c.drawRect(Rect.fromLTWH(0, 0, cote, mur), _plein(const Color(0xFFC79A5B)));
    for (var x = 1; x < 6; x++) {
      c.drawLine(Offset(x * cote / 6, 0), Offset(x * cote / 6, mur), _trait(_bois));
    }
    final poutre = _trait(const Color(0xFF7A5222), 3.5 * mm);
    c
      ..drawLine(Offset.zero, Offset(cote, mur), poutre)
      ..drawLine(const Offset(cote, 0), Offset(0, mur), poutre)
      ..drawRect(Rect.fromLTWH(0, 0, cote, mur).deflate(1.7 * mm), poutre);
    if (i == 1) {
      // Échelle
      final barreau = _trait(Teintes.encre, 1.3 * mm);
      for (final x in [cote / 2 - 6 * mm, cote / 2 + 6 * mm]) {
        c.drawLine(Offset(x, 0), Offset(x, mur), barreau);
      }
      for (var y = 5 * mm; y < mur; y += 7 * mm) {
        c.drawLine(Offset(cote / 2 - 6 * mm, y), Offset(cote / 2 + 6 * mm, y), barreau);
      }
    }
  }

  @override
  bool shouldRepaint(_Batiment a) => false;
}

Widget _batiment(double mur, bool maison) => CustomPaint(
  painter: _Batiment(mur, maison),
  size: Size(4 * _Batiment.cote + 6 * mm, _Batiment.cote + 6 * mm + mur),
);

/// Moitié de sapin : deux moitiés fendues s'emboîtent en croix.
class _Sapin extends CustomPainter {
  const _Sapin({required this.fenteEnHaut});
  final bool fenteEnHaut;

  @override
  void paint(Canvas c, Size t) {
    final m = t.width / 2;
    final h = t.height;
    final contour = [
      Offset(m, 0),
      for (final s in [1.0, -1.0])
        ...() {
          final cote = [
            Offset(m + s * m * 0.55, h * 0.3),
            Offset(m + s * m * 0.3, h * 0.3),
            Offset(m + s * m * 0.8, h * 0.57),
            Offset(m + s * m * 0.45, h * 0.57),
            Offset(m + s * m, h * 0.85),
            Offset(m + s * m * 0.5, h * 0.85),
            Offset(m + s * m * 0.5, h),
          ];
          return s > 0 ? cote : cote.reversed;
        }(),
    ];
    final forme = Path()..addPolygon(contour, true);
    c
      ..save()
      ..clipPath(forme)
      ..drawRect(Offset.zero & t, _plein(const Color(0xFF4F8A3C)))
      ..drawRect(Rect.fromLTRB(0, h * 0.85, t.width, h), _plein(_bois));
    final alea = Random(2);
    for (var i = 0; i < 60; i++) {
      final o = Offset(alea.nextDouble() * t.width, alea.nextDouble() * h * 0.8);
      c.drawLine(o, o + const Offset(9, 12), _trait(const Color(0xFF376B28), 3));
    }
    c
      ..restore()
      ..drawPath(forme, _trait(Teintes.encre, 1.4));
    // Fente de la largeur d'un papier épais
    final fente = fenteEnHaut
        ? Rect.fromLTRB(m - 1, 0, m + 1, h / 2)
        : Rect.fromLTRB(m - 1, h / 2, m + 1, h);
    c
      ..drawRect(fente.inflate(2), _plein(Colors.white))
      ..drawRect(fente, _plein(Teintes.danger));
  }

  @override
  bool shouldRepaint(_Sapin a) => false;
}

Widget get _pageMurets => _page(
  'Décor : les murets',
  sousTitre:
      'Découpe, plie en triangle et colle la languette. Un soldat caché derrière est à couvert.',
  [
    for (final dessin in [_sacs, _briques])
      Padding(
        padding: const EdgeInsets.only(bottom: 4 * mm),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [for (var i = 0; i < 2; i++) _pliage(91 * mm, 42 * mm, 24 * mm, dessin)],
        ),
      ),
  ],
);

Widget get _pageTentes => _page(
  'Décor : les tentes',
  sousTitre:
      'Plie en triangle et colle la languette. Les soldats peuvent dormir dedans : idéal pour marquer ton camp.',
  [
    const SizedBox(height: 4 * mm),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [for (var i = 0; i < 2; i++) _pliage(91 * mm, 70 * mm, 60 * mm, _toile)],
    ),
  ],
);

Widget get _pageBatiments => _page(
  'Décor : la maison et la tour',
  sousTitre:
      'Plie les murs en carré, colle le côté, puis rabats le toit. Un tireur peut monter dessus.',
  [
    Center(child: _batiment(56 * mm, true)),
    const SizedBox(height: 5 * mm),
    Center(child: _batiment(68 * mm, false)),
  ],
);

Widget get _pageForet => _page(
  'Décor : la forêt',
  sousTitre:
      'Six sapins. Colle la page sur du carton fin, découpe, fends les traits rouges, puis emboîte '
      'une moitié fendue en haut avec une moitié fendue en bas.',
  [
    for (var r = 0; r < 3; r++)
      Padding(
        padding: const EdgeInsets.only(bottom: 4 * mm),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < 4; i++)
              CustomPaint(
                painter: _Sapin(fenteEnHaut: i.isEven),
                size: const Size(45 * mm, 74 * mm),
              ),
          ],
        ),
      ),
  ],
);

// --- Récompenses --------------------------------------------------------------------------

const _medailles = [
  (Icons.gps_fixed, 'Œil de lynx', 'le plus beau tir'),
  (Icons.shield, 'Dur à cuire', 'le dernier debout'),
  (Icons.medical_services, 'Grand cœur', 'le plus de sauvetages'),
  (Icons.directions_car, 'As du volant', 'la plus belle conduite'),
  (Icons.visibility_off, 'Roi de la cachette', 'jamais touché'),
  (Icons.handshake, 'Bon joueur', 'le plus sympa de la partie'),
];

Widget _medaille(IconData icone, String nom, String pour) => Column(
  children: [
    CustomPaint(
      painter: _Ruban(),
      child: Padding(
        padding: const EdgeInsets.only(top: 15 * mm),
        child: Container(
          width: 40 * mm,
          height: 40 * mm,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFF7DC8B),
            border: Border.all(color: const Color(0xFFC08A1E), width: 7),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icone, size: 14 * mm, color: Teintes.encre),
              SizedBox(
                width: 33 * mm,
                child: Text(nom, textAlign: TextAlign.center, style: _titre(9)),
              ),
            ],
          ),
        ),
      ),
    ),
    const SizedBox(height: 1 * mm),
    Text(pour, style: _t(9.5)),
  ],
);

class _Ruban extends CustomPainter {
  @override
  void paint(Canvas c, Size t) {
    final l = t.width * 0.44;
    for (final (i, teinte) in [_bleu, Colors.white, Teintes.danger].indexed) {
      c.drawRect(Rect.fromLTWH((t.width - l) / 2 + i * l / 3, 0, l / 3, 20 * mm), _plein(teinte));
    }
    c.drawRect(Rect.fromLTWH((t.width - l) / 2, 0, l, 20 * mm), _trait(Teintes.encre, 1.4));
  }

  @override
  bool shouldRepaint(_Ruban a) => false;
}

Widget get _pageRecompenses => Padding(
  padding: const EdgeInsets.all(11 * mm),
  child: Column(
    children: [
      Container(
        height: 132 * mm,
        width: double.infinity,
        padding: const EdgeInsets.all(3 * mm),
        decoration: BoxDecoration(border: Border.all(color: _vert, width: 8)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8 * mm),
          decoration: BoxDecoration(border: Border.all(color: Teintes.action, width: 3)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Figurine(classe: Classe.assaut, couleur: couleurArmee(0), taille: 24 * mm),
                  Text('Diplôme de\nbravoure', textAlign: TextAlign.center, style: _titre(28)),
                  Transform.flip(
                    flipX: true,
                    child: Figurine(
                      classe: Classe.assaut,
                      couleur: couleurArmee(3),
                      taille: 24 * mm,
                    ),
                  ),
                ],
              ),
              Text('remis à', style: _t(13)),
              Text('..............................................................', style: _t(15)),
              Text(
                'qui a terminé les six opérations de la campagne\net endormi le doudou géant.',
                textAlign: TextAlign.center,
                style: _t(13),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Le ..............................', style: _t(12)),
                  const Insigne(Grade.general, taille: 15 * mm),
                  Text('Signé : ..............................', style: _t(12)),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 5 * mm),
      Text('Les médailles, à voter ensemble après la partie', style: _titre(13, Teintes.danger)),
      const SizedBox(height: 3 * mm),
      Wrap(
        spacing: 17 * mm,
        runSpacing: 3 * mm,
        children: [
          for (final (i, n, p) in _medailles) _boite(50 * mm, 62 * mm, _medaille(i, n, p)),
        ],
      ),
    ],
  ),
);

Map<String, Widget> get _surprises => {
  'surprises_10': _pageCampagne(0),
  'surprises_11': _pageCampagne(3),
  'surprises_12': _pageDoudou,
  'surprises_13': _pageDes,
  'surprises_14': _pageMurets,
  'surprises_15': _pageTentes,
  'surprises_16': _pageBatiments,
  'surprises_17': _pageForet,
  'surprises_18': _pageRecompenses,
};
