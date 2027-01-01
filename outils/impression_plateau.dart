part of 'impression_test.dart';

// Quatrième PDF : un plateau à cases, en 12 feuilles à mélanger.

const _case = 90 * mm;

enum _Terrain {
  plaine('Plaine', 'Rien de spécial.', Color(0xFFE3EDCF)),
  foret(
    'Forêt',
    'Y entrer compte pour 2 cases, sauf en 4x4. Dedans, on ne peut te tirer dessus que d\'une case voisine.',
    Color(0xFFC9DFB4),
  ),
  colline('Colline', 'Tu tires 2 cases plus loin.', Color(0xFFEBDDB5)),
  eau('Eau', 'On n\'y entre pas, mais on peut tirer par-dessus.', Color(0xFFC4DFF0)),
  ruines(
    'Ruines',
    'On ne peut te tirer dessus que d\'une case voisine. Pas de véhicule dedans.',
    Color(0xFFE2DED4),
  ),
  caisse(
    'Caisse',
    'Pose une caisse ici au début. Le soldat qui y entre la gagne.',
    Color(0xFFE3EDCF),
  );

  const _Terrain(this.nom, this.regle, this.fond);
  final String nom;
  final String regle;
  final Color fond;
}

const _lettres = {
  'P': _Terrain.plaine,
  'F': _Terrain.foret,
  'C': _Terrain.colline,
  'E': _Terrain.eau,
  'R': _Terrain.ruines,
  'X': _Terrain.caisse,
};

/// Chaque feuille : 2 cases de large, 3 de haut, lues de gauche à droite.
const _feuilles = [
  'PPFPPP',
  'PPPCPP',
  'PRPPXP',
  'PPPEPE',
  'PXPPFF',
  'CPPPPR',
  'PPRRPP',
  'PPPXPP',
  'FPFPPP',
  'PPEPPX',
  'PPCPPP',
  'PRPPPF',
];

class _PeintreCase extends CustomPainter {
  const _PeintreCase(this.terrain, this.graine);
  final _Terrain terrain;
  final int graine;

  @override
  void paint(Canvas c, Size t) {
    final u = t.width / 90;
    final alea = Random(graine);
    c
      ..save()
      ..clipRect(Offset.zero & t)
      ..drawRect(Offset.zero & t, _plein(terrain.fond));
    Offset p(double x, double y) => Offset(x * u, y * u);
    void herbe(int n, Color teinte) {
      for (var i = 0; i < n; i++) {
        final o = p(6 + alea.nextDouble() * 78, 8 + alea.nextDouble() * 76);
        for (final dx in [-1.6, 0.0, 1.6]) {
          c.drawLine(o, o + p(dx, -3.2), _trait(teinte, 0.5 * u));
        }
      }
    }

    switch (terrain) {
      case _Terrain.plaine:
        herbe(13, const Color(0xFF9DB97B));
      case _Terrain.foret:
        herbe(6, const Color(0xFF8BAE6B));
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
            final r = 40 * k * (1 + 0.07 * sin(3 * angle + graine));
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
      case _Terrain.eau:
        for (var y = 10.0; y < 88; y += 11) {
          final vague = Path()..moveTo(0, y * u);
          for (var x = 0.0; x < 90; x += 15) {
            vague.relativeQuadraticBezierTo(3.75 * u, -3.5 * u, 7.5 * u, 0);
            vague.relativeQuadraticBezierTo(3.75 * u, 3.5 * u, 7.5 * u, 0);
          }
          c.drawPath(vague, _trait(const Color(0xFF6FAED6), 0.8 * u));
        }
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
        herbe(9, const Color(0xFF9DB97B));
        final r = Rect.fromCenter(center: p(45, 45), width: 27 * u, height: 27 * u);
        c
          ..drawRect(r, _plein(const Color(0xFFF1DDB6)))
          ..drawRect(r, _trait(_bois, 1.2 * u))
          ..drawLine(r.topLeft, r.bottomRight, _trait(_bois, 0.8 * u))
          ..drawLine(r.topRight, r.bottomLeft, _trait(_bois, 0.8 * u));
    }
    c
      ..restore()
      ..drawRect(Offset.zero & t, _trait(const Color(0xFF66705A), 0.45 * u));
  }

  @override
  bool shouldRepaint(_PeintreCase a) => false;
}

Widget _dessinFeuille(int n, double cote) => SizedBox(
  width: 2 * cote,
  child: Wrap(
    children: [
      for (final (i, l) in _feuilles[n].split('').indexed)
        CustomPaint(painter: _PeintreCase(_lettres[l]!, n * 6 + i), size: Size.square(cote)),
    ],
  ),
);

Widget _pagePlateau(int n) => Column(
  mainAxisAlignment: MainAxisAlignment.center,
  children: [
    _dessinFeuille(n, _case),
    const SizedBox(height: 1 * mm),
    Text('Feuille ${n + 1} sur 12. Découpe au bord du dessin.', style: _t(8, c: _gris)),
  ],
);

Widget get _pageReglesPlateau => _page(
  'Le plateau à cases',
  sousTitre: 'Plus besoin de mesurer : on compte les cases. 10 cm = 1 case.',
  [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(border: Border.all(color: _vert, width: 2)),
          child: Column(
            children: [
              for (var y = 0; y < 3; y++)
                Row(children: [for (var x = 0; x < 4; x++) _dessinFeuille(y * 4 + x, 10 * mm)]),
            ],
          ),
        ),
        const SizedBox(width: 5 * mm),
        Expanded(
          child: _bloc('Monter le plateau', const [
            'Découpe les 12 feuilles au bord du dessin.',
            'Pose-les en 3 rangées de 4, dans l\'ordre que tu veux et dans les deux sens : le terrain change à chaque partie !',
            'Un peu de pâte à fixer ou de scotch au dos les empêche de glisser.',
            'Plateau fini : 72 x 81 cm.',
          ]),
        ),
      ],
    ),
    const SizedBox(height: 3 * mm),
    _bloc('Compter les cases', const [
      'On avance et on tire dans tous les sens, aussi en diagonale.',
      'Une case peut accueillir 4 soldats, ou 1 véhicule et 2 soldats.',
      'Ton camp est la rangée de cases au bord du plateau, devant toi. À 3 ou 4 joueurs, chacun prend un coin de 2 x 2 cases.',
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
                child: Padding(
                  padding: const EdgeInsets.all(1 * mm),
                  child: CustomPaint(painter: _PeintreCase(t, 3), size: const Size.square(13 * mm)),
                ),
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
      'Frappe aérienne et fumigène : ils visent une case entière.',
    ]),
  ],
);

Map<String, Widget> get _plateau => {
  'plateau_09': _pageReglesPlateau,
  for (var n = 0; n < 12; n++) 'plateau_${10 + n}': _pagePlateau(n),
};
