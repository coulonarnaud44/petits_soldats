part of 'impression_test.dart';

// Quatrième PDF : 10 plateaux de 4 x 6 cases (4 feuilles A4 chacun) à assembler
// librement. Pour que tout se raccorde :
// - la route sort toujours au même endroit sur chacun des 4 côtés ;
// - les autres décors s'arrêtent avant le bord du plateau.

const _case = 90 * mm;
const _largeurPlateau = 4;
const _hauteurPlateau = 6;

/// Colonne où la route sort en haut et en bas, rangée où elle sort à gauche et à droite.
const _sortieColonne = 1;
const _sortieRangee = 2;

enum _Terrain {
  plaine('Plaine', 'Rien de spécial.'),
  route('Route', 'Un véhicule qui fait tout son trajet sur la route avance d\'1 case de plus.'),
  pont('Pont', 'C\'est de la route : on passe au-dessus de l\'eau.'),
  foret(
    'Forêt',
    'Y entrer compte pour 2 cases, sauf en 4x4. Dedans, on ne peut te tirer dessus que d\'une case voisine.',
  ),
  colline('Colline', 'Tu tires 2 cases plus loin.'),
  eau('Eau', 'On n\'y entre pas, mais on peut tirer par-dessus.'),
  ruines('Ruines', 'On ne peut te tirer dessus que d\'une case voisine. Pas de véhicule dedans.'),
  caisse('Caisse', 'Pose une caisse ici au début. Le soldat qui y entre la gagne.');

  const _Terrain(this.nom, this.regle);
  final String nom;
  final String regle;

  bool get roulable => this == route || this == pont;
}

const _lettres = {
  '.': _Terrain.plaine,
  'r': _Terrain.route,
  'B': _Terrain.pont,
  'F': _Terrain.foret,
  'C': _Terrain.colline,
  'E': _Terrain.eau,
  'R': _Terrain.ruines,
  'X': _Terrain.caisse,
};

const _plateaux = [
  ('Le carrefour', ['.r.F', 'Rr.F', 'rrrr', '.r..', 'CrX.', '.r.R']),
  ('La rivière', ['Fr..', '.r.C', 'rrrr', '.r..', 'EBEE', '.rXF']),
  ('Le tour du lac', ['.rrr', 'FrEr', 'rrEr', '.rEr', 'Xrrr', 'Cr.F']),
  ('La grande forêt', ['Fr.F', 'FrFF', 'rr.r', 'X..r', 'Frrr', 'FrF.']),
  ('Le village en ruines', ['RrR.', '.r.R', 'rrrr', 'Rr.R', '.rrX', 'Rr..']),
  ('Les collines', ['Cr.C', '.rX.', 'rrrr', '.Cr.', 'FrrC', '.r..']),
  ('Les deux virages', ['.r.C', '.rrr', 'rEEr', 'rrE.', 'Xr.F', '.r.R']),
  ('Les deux ponts', ['.rE.', 'FrEC', 'rrBr', '.rE.', 'rrBr', 'XrEF']),
  ('Le rond-point', ['Rr.R', 'Fr..', 'rrrr', '.r.C', '.r..', 'RrXF']),
  ('Le vieux fort', ['Cr.X', '.r..', 'rrrr', '..r.', 'RRrF', 'Rrr.']),
];

/// Seule case dessinée en rond-point.
const _rondPoint = 'Le rond-point';

/// Dessine un plateau d'un seul tenant : une feuille n'en montre ensuite qu'un quart.
class _PeintrePlateau extends CustomPainter {
  _PeintrePlateau(this.rangees, this.graine, {this.sorties = true, this.rondPoint = false});
  final List<String> rangees;
  final int graine;
  final bool sorties;
  final bool rondPoint;

  int get _l => rangees.first.length;
  int get _h => rangees.length;

  _Terrain? _en(int x, int y) =>
      x < 0 || y < 0 || x >= _l || y >= _h ? null : _lettres[rangees[y][x]]!;

  /// Les côtés par lesquels la route quitte cette case.
  List<Offset> _bras(int x, int y) => [
    for (final (dx, dy) in [(0, -1), (1, 0), (0, 1), (-1, 0)])
      if ((_en(x + dx, y + dy)?.roulable ?? false) ||
          (sorties &&
              _en(x + dx, y + dy) == null &&
              (dx == 0 ? x == _sortieColonne : y == _sortieRangee)))
        Offset(dx.toDouble(), dy.toDouble()),
  ];

  /// Réunit les cases voisines d'un même décor en une forme aux bords arrondis.
  Path _tache(bool Function(_Terrain?) dedans, double u) {
    const m = 4.0;
    var forme = Path();
    void ajouter(double x, double y, double l, double h, [double r = 0]) => forme = Path.combine(
      PathOperation.union,
      forme,
      Path()..addRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x * u, y * u, l * u, h * u), Radius.circular(r * u)),
      ),
    );
    for (var y = 0; y < _h; y++) {
      for (var x = 0; x < _l; x++) {
        if (!dedans(_en(x, y))) continue;
        final droite = dedans(_en(x + 1, y)), bas = dedans(_en(x, y + 1));
        ajouter(x * 90 + m, y * 90 + m, 90 - 2 * m, 90 - 2 * m, 18);
        if (droite) ajouter(x * 90 + 45, y * 90 + m, 90, 90 - 2 * m);
        if (bas) ajouter(x * 90 + m, y * 90 + 45, 90 - 2 * m, 90);
        if (droite && bas && dedans(_en(x + 1, y + 1))) {
          ajouter(x * 90 + 45, y * 90 + 45, 90, 90);
        }
      }
    }
    return forme;
  }

  @override
  void paint(Canvas c, Size t) {
    final u = t.width / (90 * _l);
    c
      ..save()
      ..clipRect(Offset.zero & t)
      ..drawRect(Offset.zero & t, _plein(const Color(0xFFE3EDCF)));
    for (var y = 0; y < _h; y++) {
      for (var x = 0; x < _l; x++) {
        if (_en(x, y) != _Terrain.plaine) continue;
        _herbe(c, Random(graine * 100 + y * 10 + x), u, Offset(x * 90 * u, y * 90 * u), 13);
      }
    }

    for (final (terrain, fond, bord) in [
      (_Terrain.foret, const Color(0xFFC9DFB4), const Color(0xFFA9C78E)),
      (_Terrain.ruines, const Color(0xFFE2DED4), const Color(0xFFC6C0B1)),
    ]) {
      final tache = _tache((a) => a == terrain, u);
      c
        ..drawPath(tache, _plein(fond))
        ..drawPath(tache, _trait(bord, 0.8 * u));
    }

    // L'eau passe aussi sous les ponts
    final eau = _tache((a) => a == _Terrain.eau || a == _Terrain.pont, u);
    c
      ..drawPath(eau, _plein(const Color(0xFFC4DFF0)))
      ..save()
      ..clipPath(eau);
    for (var y = 10.0; y < 90 * _h; y += 11.25) {
      final vague = Path()..moveTo(0, y * u);
      for (var x = 0; x < 6 * _l; x++) {
        vague
          ..relativeQuadraticBezierTo(3.75 * u, -3.5 * u, 7.5 * u, 0)
          ..relativeQuadraticBezierTo(3.75 * u, 3.5 * u, 7.5 * u, 0);
      }
      c.drawPath(vague, _trait(const Color(0xFF8CC0E0), 0.8 * u));
    }
    c
      ..restore()
      ..drawPath(eau, _trait(const Color(0xFFD9C48F), 3 * u))
      ..drawPath(eau, _trait(const Color(0xFF6FAED6), 0.8 * u));

    _routes(c, u);

    for (var y = 0; y < _h; y++) {
      for (var x = 0; x < _l; x++) {
        c
          ..save()
          ..translate(x * 90 * u, y * 90 * u);
        _decor(c, _en(x, y)!, graine * 100 + y * 10 + x, u);
        c.restore();
      }
    }

    final grille = _trait(const Color(0x9966705A), 0.45 * u);
    for (var x = 0; x <= _l; x++) {
      c.drawLine(Offset(x * 90 * u, 0), Offset(x * 90 * u, t.height), grille);
    }
    for (var y = 0; y <= _h; y++) {
      c.drawLine(Offset(0, y * 90 * u), Offset(t.width, y * 90 * u), grille);
    }
    c.restore();
  }

  void _routes(Canvas c, double u) {
    const bord = Color(0xFFA39C8C), chaussee = Color(0xFFD3CEC3);
    final traces = Path(), pointilles = Path(), ponts = Path();
    final ronds = <Offset>[], bouts = <Offset>[];
    for (var y = 0; y < _h; y++) {
      for (var x = 0; x < _l; x++) {
        if (!_en(x, y)!.roulable) continue;
        final centre = Offset(x * 90 + 45, y * 90 + 45) * u;
        final bras = _bras(x, y);
        Offset cote(Offset b) => centre + b * 45 * u;
        if (bras.length == 2 && bras[0] + bras[1] != Offset.zero) {
          // Virage : un quart de cercle d'un côté à l'autre
          final virage = Path()..moveTo(cote(bras[0]).dx, cote(bras[0]).dy);
          final croix = bras[0].dx * bras[1].dy - bras[0].dy * bras[1].dx;
          virage.arcToPoint(cote(bras[1]), radius: Radius.circular(45 * u), clockwise: croix < 0);
          traces.addPath(virage, Offset.zero);
          _pointiller(pointilles, virage, 4);
          continue;
        }
        for (final b in bras) {
          final trait = Path()
            ..moveTo(cote(b).dx, cote(b).dy)
            ..lineTo(centre.dx, centre.dy);
          traces.addPath(trait, Offset.zero);
          // Aux croisements, les pointillés s'arrêtent avant le milieu
          _pointiller(pointilles, trait, 2.5, jusqua: bras.length == 2 ? 1 : 0.5);
          if (_en(x, y) == _Terrain.pont) ponts.addPath(trait, Offset.zero);
        }
        if (rondPoint && bras.length == 4) ronds.add(centre);
        if (bras.length == 1) bouts.add(centre);
      }
    }
    Paint large(Color teinte, double l) => _trait(teinte, l * u)..strokeCap = StrokeCap.butt;
    // Tous les bords d'abord, puis toutes les chaussées : aucun trait en travers
    c
      ..drawPath(traces, large(bord, 50)..strokeJoin = StrokeJoin.round)
      ..drawPath(ponts, large(const Color(0xFF7A5222), 60));
    for (final o in ronds) {
      c.drawCircle(o, 42 * u, _plein(bord));
    }
    for (final o in bouts) {
      c.drawCircle(o, 25 * u, _plein(bord));
    }
    for (final o in bouts) {
      c.drawCircle(o, 23.5 * u, _plein(chaussee));
    }
    c
      ..drawPath(traces, large(chaussee, 47))
      ..drawPath(ponts, large(const Color(0xFFD9B98A), 54))
      ..drawPath(pointilles, large(Colors.white, 2.2));
    for (final o in ronds) {
      c
        ..drawCircle(o, 40.5 * u, _plein(chaussee))
        ..drawCircle(o, 14 * u, _plein(const Color(0xFFC9DFB4)))
        ..drawCircle(o, 14 * u, _trait(bord, 1.5 * u));
    }
  }

  /// Ajoute [n] tirets le long de [trace]. Un demi-tiret à chaque bout : il se
  /// complète avec celui de la case ou du plateau voisin.
  void _pointiller(Path vers, Path trace, double n, {double jusqua = 1}) {
    for (final m in trace.computeMetrics()) {
      final pas = m.length / n;
      for (var i = 0; i * pas <= m.length * jusqua + 0.01; i++) {
        final debut = max(0.0, (i - 0.25) * pas), fin = min(m.length, (i + 0.25) * pas);
        if (fin > debut) vers.addPath(m.extractPath(debut, fin), Offset.zero);
      }
    }
  }

  void _herbe(Canvas c, Random alea, double u, Offset ici, int n) {
    for (var i = 0; i < n; i++) {
      final o = ici + Offset(6 + alea.nextDouble() * 78, 8 + alea.nextDouble() * 76) * u;
      for (final dx in [-1.6, 0.0, 1.6]) {
        c.drawLine(o, o + Offset(dx, -3.2) * u, _trait(const Color(0xFF9DB97B), 0.5 * u));
      }
    }
  }

  void _decor(Canvas c, _Terrain terrain, int graine, double u) {
    final alea = Random(graine);
    Offset p(double x, double y) => Offset(x * u, y * u);
    void herbe(int n) => _herbe(c, alea, u, Offset.zero, n);

    switch (terrain) {
      case _Terrain.plaine || _Terrain.route || _Terrain.pont || _Terrain.eau:
        break;
      case _Terrain.foret:
        herbe(6);
        // Sapins sur le tour : le milieu reste libre pour les figurines
        for (final (x, y, r) in [
          (15.0, 19.0, 9.0),
          (34.0, 13.0, 7.5),
          (74.0, 17.0, 10.0),
          (13.0, 46.0, 7.5),
          (78.0, 45.0, 7.5),
          (17.0, 74.0, 10.0),
          (46.0, 79.0, 7.0),
          (74.0, 74.0, 9.0),
        ]) {
          c.drawCircle(p(x + 1, y + 1.4), r * u, _plein(const Color(0x33000000)));
          for (final (k, teinte) in [
            (1.0, const Color(0xFF4F8A3C)),
            (0.66, const Color(0xFF6BA455)),
            (0.33, const Color(0xFF8BC173)),
          ]) {
            final pointes = [
              for (var i = 0; i < 20; i++)
                p(x, y) +
                    Offset(cos(i * pi / 10), sin(i * pi / 10)) * r * k * u * (i.isEven ? 1 : .78),
            ];
            c.drawPath(Path()..addPolygon(pointes, true), _plein(teinte));
          }
        }
      case _Terrain.colline:
        for (final (i, k) in [1.0, 0.74, 0.48].indexed) {
          final forme = Path();
          for (var a = 0; a <= 60; a++) {
            final angle = a * pi / 30;
            final r = 38 * k * (1 + 0.07 * sin(3 * angle + graine));
            final o = p(45, 45) + Offset(cos(angle), sin(angle) * 0.9) * r * u;
            a == 0 ? forme.moveTo(o.dx, o.dy) : forme.lineTo(o.dx, o.dy);
          }
          c
            ..drawPath(
              forme,
              _plein(
                [const Color(0xFFDFCB94), const Color(0xFFD3B976), const Color(0xFFE9D9A9)][i],
              ),
            )
            ..drawPath(forme, _trait(const Color(0xFFA98A45), 0.6 * u));
        }
        _ecrireAuCentre(c, '+2', _titre(14 * u, const Color(0xFF7A5F24)), p(45, 45));
      case _Terrain.ruines:
        for (var i = 0; i < 24; i++) {
          final o = p(12 + alea.nextDouble() * 66, 12 + alea.nextDouble() * 66);
          c.drawRect(
            Rect.fromCenter(center: o, width: 3 * u, height: 2 * u),
            _plein(const Color(0xFFBDB6A6)),
          );
        }
        // Murs écroulés vus de dessus, avec des ouvertures
        for (final (x1, y1, x2, y2) in [
          (12.0, 12.0, 50.0, 12.0),
          (66.0, 12.0, 78.0, 12.0),
          (12.0, 12.0, 12.0, 34.0),
          (12.0, 54.0, 12.0, 78.0),
          (78.0, 12.0, 78.0, 56.0),
          (12.0, 78.0, 36.0, 78.0),
          (58.0, 78.0, 78.0, 78.0),
        ]) {
          c
            ..drawLine(p(x1, y1), p(x2, y2), _trait(const Color(0xFF6E675A), 6 * u))
            ..drawLine(p(x1, y1), p(x2, y2), _trait(const Color(0xFFA59C8A), 4.4 * u));
        }
      case _Terrain.caisse:
        herbe(9);
        final r = Rect.fromCenter(center: p(45, 45), width: 27 * u, height: 27 * u);
        c
          ..drawRect(r, _plein(const Color(0xFFF1DDB6)))
          ..drawRect(r, _trait(_bois, 1.2 * u))
          ..drawLine(r.topLeft, r.bottomRight, _trait(_bois, 0.8 * u))
          ..drawLine(r.topRight, r.bottomLeft, _trait(_bois, 0.8 * u));
    }
  }

  @override
  bool shouldRepaint(_PeintrePlateau a) => false;
}

Widget _dessinPlateau(int n, double cote) => CustomPaint(
  painter: _PeintrePlateau(_plateaux[n].$2, n + 1, rondPoint: _plateaux[n].$1 == _rondPoint),
  size: Size(_largeurPlateau * cote, _hauteurPlateau * cote),
);

/// Une feuille : le quart [q] du plateau [n], dans l'ordre A B / C D.
Widget _pagePlateau(int n, int q) => Stack(
  children: [
    // Position fixe : impression.py découpe l'aperçu au même endroit
    Positioned(
      left: 15 * mm,
      top: 12 * mm,
      width: 2 * _case,
      height: 3 * _case,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -(q % 2) * 2 * _case,
              top: -(q ~/ 2) * 3 * _case,
              child: _dessinPlateau(n, _case),
            ),
            Positioned(
              right: 2 * mm,
              bottom: 1.5 * mm,
              child: Row(
                children: [
                  const Icon(Icons.arrow_upward, size: 4 * mm, color: Color(0xFF66705A)),
                  Text(
                    '${n + 1}${'ABCD'[q]}',
                    style: _t(9, c: const Color(0xFF66705A), g: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    Positioned(
      left: 15 * mm,
      right: 15 * mm,
      top: 283 * mm,
      child: Text(
        'Plateau ${n + 1}, ${_plateaux[n].$1} : feuille ${'ABCD'[q]}. Découpe au bord du dessin.',
        textAlign: TextAlign.center,
        style: _t(8, c: _gris),
      ),
    ),
  ],
);

/// Un assemblage de plateaux en miniature, rangée par rangée.
Widget _assemblage(List<List<int>> rangees, double cote) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    for (final r in rangees)
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final n in r)
            Stack(
              alignment: Alignment.center,
              children: [
                _dessinPlateau(n - 1, cote),
                Container(
                  width: _largeurPlateau * cote,
                  height: _hauteurPlateau * cote,
                  decoration: BoxDecoration(border: Border.all(color: _vert, width: 1.2)),
                ),
              ],
            ),
        ],
      ),
  ],
);

Widget get _pageReglesPlateau => _page(
  'Le plateau à cases',
  sousTitre: 'Plus besoin de mesurer : on compte les cases. 10 cm = 1 case.',
  [
    _bloc('Monter le plateau', const [
      'Choisis tes plateaux à la page suivante : il y en a 10, de 4 feuilles chacun.',
      'Découpe les 4 feuilles au bord du dessin et scotche-les au dos : A et B en haut, C et D en bas.',
      'Pose les plateaux côte à côte, dans l\'ordre que tu veux, toutes les flèches vers le haut : les routes se raccordent toujours.',
    ]),
    _bloc('Compter les cases', const [
      'On avance et on tire dans tous les sens, aussi en diagonale.',
      'Une case peut accueillir 4 soldats, ou 1 véhicule et 2 soldats.',
      'Ton camp est la rangée de cases au bord du plateau, devant toi. À 3 ou 4 joueurs, chacun prend un coin de 2 x 2 cases.',
      'Sur un grand terrain, rapprochez les camps : 8 cases entre les deux, c\'est bien.',
    ]),
    Table(
      border: TableBorder.all(color: _gris),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FixedColumnWidth(18 * mm),
        1: FixedColumnWidth(24 * mm),
        2: FlexColumnWidth(),
      },
      children: [
        for (final t in _Terrain.values)
          TableRow(
            children: [
              Center(
                child: Padding(padding: const EdgeInsets.all(1 * mm), child: _legende(t)),
              ),
              Padding(padding: const EdgeInsets.all(2 * mm), child: _cel(t.nom, gras: true)),
              Padding(padding: const EdgeInsets.all(2 * mm), child: _cel(t.regle)),
            ],
          ),
      ],
    ),
    const SizedBox(height: 4 * mm),
    _bloc('Ce qui change', const [
      'Soldats et véhicules : 40 cm devient 4 cases, 10 cm devient 1 case.',
      'Le bonus de l\'assaut marche dans sa case et dans les cases voisines.',
      'Explosion : tous ceux qui sont dans la même case que le véhicule sont éliminés.',
      'Barrière : pose-la sur le trait entre deux cases, elle protège la case de derrière.',
      'Bidon d\'essence : dans sa case et les cases voisines, soldats éliminés, véhicules une vie en moins.',
      'Frappe aérienne et fumigène : ils visent une case entière.',
    ]),
  ],
);

/// Une case seule pour la légende ; le pont est montré avec l'eau de chaque côté.
Widget _legende(_Terrain t, [double cote = 12 * mm]) {
  final lettre = _lettres.entries.firstWhere((e) => e.value == t).key;
  final rangees = switch (t) {
    _Terrain.route => ['.r.', '.r.', '.r.'],
    _Terrain.pont => ['.r.', 'EBE', '.r.'],
    _ => [lettre],
  };
  return CustomPaint(painter: _PeintrePlateau(rangees, 3, sorties: false), size: Size.square(cote));
}

Widget get _pageChoixPlateau => _page(
  'Choisis tes plateaux',
  sousTitre: 'Imprime seulement ceux que tu veux : les pages sont notées sous chaque plateau.',
  [
    for (final debut in [0, 5])
      Padding(
        padding: const EdgeInsets.only(bottom: 3 * mm),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var n = debut; n < debut + 5; n++)
              SizedBox(
                width: 36 * mm,
                child: Column(
                  children: [
                    _dessinPlateau(n, 8 * mm),
                    const SizedBox(height: 1 * mm),
                    Text(
                      '${n + 1}. ${_plateaux[n].$1}',
                      textAlign: TextAlign.center,
                      style: _t(9, g: FontWeight.w700),
                    ),
                    Text('pages ${3 + n * 4} à ${6 + n * 4}', style: _t(9)),
                  ],
                ),
              ),
          ],
        ),
      ),
    const SizedBox(height: 2 * mm),
    Text('Quelle taille de terrain ?', style: _titre(13, Teintes.danger)),
    const SizedBox(height: 3 * mm),
    Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (nom, taille, rangees) in const [
          (
            'Petit',
            '2 plateaux\n72 x 54 cm',
            [
              [1, 2],
            ],
          ),
          (
            'Moyen',
            '4 plateaux\n72 x 108 cm',
            [
              [1, 3],
              [4, 2],
            ],
          ),
          (
            'Grand',
            '6 plateaux\n108 x 108 cm',
            [
              [6, 2, 4],
              [9, 7, 5],
            ],
          ),
          (
            'Géant',
            '10 plateaux\n180 x 108 cm',
            [
              [1, 8, 3, 4, 5],
              [6, 7, 2, 9, 10],
            ],
          ),
        ])
          Column(
            children: [
              _assemblage(rangees, 3.1 * mm),
              const SizedBox(height: 1.5 * mm),
              Text(nom, style: _titre(12)),
              Text(taille, textAlign: TextAlign.center, style: _t(9)),
            ],
          ),
      ],
    ),
  ],
);

Map<String, Widget> get _plateau => {
  'plateau_01': _pageReglesPlateau,
  'plateau_02': _pageChoixPlateau,
  for (var n = 0; n < _plateaux.length; n++)
    for (var q = 0; q < 4; q++) 'plateau_${'${3 + n * 4 + q}'.padLeft(2, '0')}': _pagePlateau(n, q),
};

/// Ce qui garantit que n'importe quel plateau se pose à côté de n'importe quel autre.
void _testerPlateaux() {
  for (final (nom, r) in _plateaux) {
    test('$nom : les 4 sorties sont là et chaque route en rejoint une', () {
      expect(r.length, _hauteurPlateau);
      expect(r.every((l) => l.length == _largeurPlateau), isTrue);
      bool route(int x, int y) =>
          x >= 0 && y >= 0 && x < _largeurPlateau && y < _hauteurPlateau && 'rB'.contains(r[y][x]);
      final sorties = [
        (_sortieColonne, 0),
        (_sortieColonne, _hauteurPlateau - 1),
        (0, _sortieRangee),
        (_largeurPlateau - 1, _sortieRangee),
      ];
      for (final (x, y) in sorties) {
        expect(route(x, y), isTrue, reason: 'sortie $x,$y');
      }
      final vues = {...sorties}, file = [...sorties];
      while (file.isNotEmpty) {
        final (x, y) = file.removeLast();
        for (final v in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]) {
          if (route(v.$1, v.$2) && vues.add(v)) file.add(v);
        }
      }
      expect(vues.length, r.join().split('').where('rB'.contains).length);
    });
  }
}
