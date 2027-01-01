part of 'impression_test.dart';

// Cinquième PDF : la notice de chaque joueur, en A6 recto verso (4 par feuille A4).

const _armees = ['Vert foncé', 'Sable', 'Vert clair', 'Rouge foncé'];

/// Les pouvoirs en quelques mots. 1 = 1 case du plateau, ou 10 cm sans plateau.
String _pouvoirCourt(Classe c) => switch (c) {
  Classe.eclaireur => 'Monte et descend de voiture au même tour.',
  Classe.assaut => '+1 dégât si la cible est à 1 ou moins.',
  Classe.mitrailleur => 'Peut toucher 2 cibles côte à côte.',
  Classe.bazooka => 'Casse les barrières. Véhicule : 2 vies en moins.',
  Classe.sniper => 'Bouge ou tire, jamais les deux.',
  Classe.medecin => 'Au lieu de tirer, relève un soldat à côté de lui.',
};

String _atoutCourt(TypeVehicule v) => switch (v) {
  TypeVehicule.voiture => 'Transporte la troupe.',
  TypeVehicule.moto => 'Rapide, mais fragile.',
  TypeVehicule.quatreQuatre => 'Pas ralenti par la forêt.',
  TypeVehicule.blinde => 'Lent, mais très solide.',
};

Widget _faceNotice(int a, {required bool verso}) {
  final teinte = couleurArmee(a);
  return Container(
    width: 105 * mm,
    height: 148.5 * mm,
    // Marge large : beaucoup d'imprimantes n'atteignent pas le bord de la feuille
    padding: const EdgeInsets.all(6.5 * mm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 10 * mm,
          padding: const EdgeInsets.symmetric(horizontal: 3 * mm),
          decoration: BoxDecoration(color: teinte, borderRadius: BorderRadius.circular(2 * mm)),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  verso ? 'Mon armée' : 'À ton tour !',
                  style: _titre(15, _surTeinte(teinte)),
                ),
              ),
              Text(
                _armees[a],
                style: _t(9, c: _surTeinte(teinte), g: FontWeight.w700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2 * mm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: verso ? _versoNotice(teinte) : _rectoNotice(teinte),
          ),
        ),
      ],
    ),
  );
}

Color _surTeinte(Color c) => c.computeLuminance() > 0.24 ? Teintes.encre : Colors.white;

Widget _intertitre(String s) => Text(s, style: _titre(11, Teintes.danger));

Widget _ligneNotice(Widget image, String titre, String texte) => Row(
  children: [
    SizedBox(
      width: 9 * mm,
      child: Center(child: image),
    ),
    const SizedBox(width: 2 * mm),
    Expanded(
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$titre  ',
              style: _t(9.5, g: FontWeight.w700),
            ),
            TextSpan(text: texte, style: _t(9)),
          ],
        ),
      ),
    ),
  ],
);

List<Widget> _rectoNotice(Color teinte) => [
  for (final (i, (titre, texte)) in const [
    (
      'Lance le dé 20.',
      '$seuilDeCaisse ou plus : un bonus pour un de tes soldats. 20 pile : une carte événement en plus.',
    ),
    ('Bouge.', 'Chaque soldat et chaque véhicule, une fois.'),
    ('Tire.', 'Chaque soldat, une fois, si la cible est visible et à portée.'),
    ('Dis « fini ».', 'C\'est au joueur suivant.'),
  ].indexed)
    _ligneNotice(
      CircleAvatar(
        radius: 4 * mm,
        backgroundColor: teinte,
        child: Text('${i + 1}', style: _titre(13, _surTeinte(teinte))),
      ),
      titre,
      texte,
    ),
  _intertitre('À retenir'),
  for (final (icone, titre, texte) in const [
    (Icons.close, 'Touché = éliminé.', 'Couche la figurine.'),
    (Icons.shield, 'Caché = protégé.', 'Derrière un décor ou un véhicule.'),
    (
      Icons.fence,
      'Barrière :',
      'elle protège aussi, mais bazooka et véhicules la cassent. Couche-la un tour.',
    ),
    (Icons.terrain, 'En hauteur,', 'tu tires à 2 de plus.'),
    (
      Icons.inventory_2,
      'Caisse sur la table :',
      'passe dessus avec un soldat. Un seul bonus par soldat.',
    ),
    (
      Icons.double_arrow,
      'Bélier :',
      'foncer sur un ennemi l\'élimine. Le véhicule avance de 1 de moins au tour suivant.',
    ),
    (
      Icons.local_fire_department,
      'Véhicule détruit : boum !',
      'À bord ou collés à lui, tous éliminés.',
    ),
    (
      Icons.oil_barrel,
      'Bidon d\'essence :',
      'boum à 1 autour ! Soldats éliminés, même les tiens. Véhicules : 1 vie en moins.',
    ),
    (Icons.lock, 'Mission réussie ?', 'Montre-la : une carte événement et une nouvelle mission.'),
    (
      Icons.emoji_events,
      'Pour gagner :',
      'élimine tous les autres, ou atteins le but choisi ensemble.',
    ),
  ])
    _ligneNotice(Icon(icone, size: 6.5 * mm, color: _vert), titre, texte),
];

List<Widget> _versoNotice(Color teinte) {
  Widget nombre(String s) => Text(s, textAlign: TextAlign.center, style: _titre(13));
  Widget tete(IconData i, String s) => Column(
    children: [
      Icon(i, size: 4 * mm, color: Teintes.encre),
      Text(s, style: _t(7, g: FontWeight.w700)),
    ],
  );
  Widget tableau(List<Widget> titres, List<List<Widget>> lignes) => Table(
    border: TableBorder(horizontalInside: BorderSide(color: _gris.withValues(alpha: .6))),
    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
    columnWidths: const {
      0: FixedColumnWidth(10 * mm),
      1: FixedColumnWidth(21 * mm),
      2: FixedColumnWidth(10.5 * mm),
      3: FixedColumnWidth(10.5 * mm),
      4: FixedColumnWidth(10.5 * mm),
      5: FlexColumnWidth(),
    },
    children: [
      for (final l in [titres, ...lignes])
        TableRow(
          children: [
            for (final w in l)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 0.35 * mm),
                child: w,
              ),
          ],
        ),
    ],
  );

  return [
    Text('Les chiffres : 1 = 1 case du plateau, ou 10 cm sans plateau.', style: _t(8.5)),
    tableau(
      [
        const SizedBox(),
        _intertitre('Soldats'),
        tete(Icons.directions_run, 'Avance'),
        tete(Icons.straighten, 'Tire à'),
        tete(Icons.flash_on, 'Dégâts'),
        const SizedBox(),
      ],
      [
        for (final c in Classe.values)
          [
            Center(
              child: Figurine(classe: c, couleur: teinte, taille: 6.3 * mm),
            ),
            Text(c.court, style: _t(9, g: FontWeight.w700)),
            nombre('${c.deplacement}'),
            nombre('${c.portee}'),
            nombre('${c.degats}'),
            Text(_pouvoirCourt(c), style: _t(7.6)),
          ],
      ],
    ),
    tableau(
      [
        const SizedBox(),
        _intertitre('Véhicules'),
        tete(Icons.directions_run, 'Avance'),
        tete(Icons.favorite, 'Vies'),
        tete(Icons.groups, 'Places'),
        const SizedBox(),
      ],
      [
        for (final v in TypeVehicule.values)
          [
            Center(
              child: DessinVehicule(type: v, couleur: teinte, taille: 9 * mm),
            ),
            Text(v.nom, style: _t(9, g: FontWeight.w700)),
            nombre('${v.deplacement}'),
            nombre('${v.resistance}'),
            nombre('${v.places}'),
            Text(_atoutCourt(v), style: _t(7.6)),
          ],
      ],
    ),
    _intertitre('Sur le plateau'),
    Wrap(
      spacing: 2 * mm,
      runSpacing: 1.2 * mm,
      children: [
        for (final (t, texte) in const [
          (_Terrain.route, 'véhicule : 1 case de plus s\'il y reste.'),
          (_Terrain.colline, 'tu tires 2 cases plus loin.'),
          (_Terrain.foret, 'y entrer coûte 2 cases. Visé seulement d\'à côté.'),
          (_Terrain.ruines, 'pas de véhicule. Visé seulement d\'à côté.'),
          (_Terrain.eau, 'interdit, mais on tire par-dessus.'),
          (_Terrain.caisse, 'pose une caisse ici au début.'),
        ])
          SizedBox(
            width: 45 * mm,
            child: Row(
              children: [
                _legende(t, 7.5 * mm),
                const SizedBox(width: 1.5 * mm),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${t.nom} : ',
                          style: _t(8, g: FontWeight.w700),
                        ),
                        TextSpan(text: texte, style: _t(7.6)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  ];
}

Widget _pageNotice({required bool verso}) => CustomPaint(
  foregroundPainter: const _Coupes(),
  child: Column(
    children: [
      // Au verso, gauche et droite sont échangées : chaque dos tombe derrière sa face
      for (final rangee
          in verso
              ? const [
                  [1, 0],
                  [3, 2],
                ]
              : const [
                  [0, 1],
                  [2, 3],
                ])
        Row(children: [for (final a in rangee) _faceNotice(a, verso: verso)]),
    ],
  ),
);

/// Les deux traits de coupe, au milieu de la feuille.
class _Coupes extends CustomPainter {
  const _Coupes();

  @override
  void paint(Canvas c, Size t) {
    final trait = _trait(_gris, 1);
    for (var x = 0.0; x < t.width; x += 4 * mm) {
      c.drawLine(Offset(x, t.height / 2), Offset(x + 2 * mm, t.height / 2), trait);
    }
    for (var y = 0.0; y < t.height; y += 4 * mm) {
      c.drawLine(Offset(t.width / 2, y), Offset(t.width / 2, y + 2 * mm), trait);
    }
  }

  @override
  bool shouldRepaint(_Coupes a) => false;
}

Map<String, Widget> get _notice => {
  'notice_1': _pageNotice(verso: false),
  'notice_2': _pageNotice(verso: true),
};
