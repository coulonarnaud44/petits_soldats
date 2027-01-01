import 'package:flutter/material.dart';

import '../composants/communs.dart';
import '../composants/figurine.dart';
import '../composants/tirage.dart';
import '../logique/boite.dart';
import '../logique/modeles.dart';
import '../logique/plateau.dart';
import '../theme.dart';

/// Les règles, de la plus courte à la plus complète : un résumé à lire en une
/// minute, les chiffres à retrouver pendant la partie, puis tous les détails.
class EcranRegles extends StatelessWidget {
  const EcranRegles({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Règles du jeu'),
        bottom: const TabBar(
          labelColor: Teintes.carton,
          unselectedLabelColor: Teintes.cartonSombre,
          indicatorColor: Teintes.action,
          labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          tabs: [
            Tab(text: 'En bref'),
            Tab(text: 'Chiffres'),
            Tab(text: 'Détails'),
          ],
        ),
      ),
      body: FondCarte(child: TabBarView(children: [_bref, _chiffres, _details])),
    ),
  );

  static Widget _liste(List<Widget> contenu) =>
      ListView(padding: const EdgeInsets.all(12), children: contenu);

  static Widget get _bref => _liste([
    _section('À ton tour', const [
      _Etape(
        Icons.casino,
        'Lance le dé 20',
        '$seuilDeCaisse ou plus : ouvre une caisse. 20 pile : une carte événement en plus.',
      ),
      _Etape(Icons.directions_run, 'Bouge', 'Chaque soldat et chaque véhicule, une fois.'),
      _Etape(Icons.gps_fixed, 'Tire', 'Chaque soldat, une fois, s\'il voit sa cible.'),
      _Etape(Icons.pan_tool, 'Dis « fini »', 'C\'est au joueur suivant.'),
    ]),
    _section('À retenir', const [
      _Etape(Icons.close, 'Touché = éliminé', 'Couche la figurine. Le médecin peut la relever.'),
      _Etape(
        Icons.shield,
        'Caché = protégé',
        'Derrière un décor ou un véhicule, on ne te touche pas.',
      ),
      _Etape(
        Icons.fence,
        'Barrière',
        'Elle protège ceux qui sont derrière. Le bazooka et les véhicules la cassent : '
            'couche-la pendant un tour.',
      ),
      _Etape(Icons.terrain, 'En hauteur', '+20 cm de portée.'),
      _Etape(Icons.grass, 'Tapis épais', 'On avance deux fois moins loin, sauf en 4x4.'),
      _Etape(Icons.inventory_2, 'Caisse sur la table', 'Passe dessus avec un soldat : un bonus !'),
      _Etape(
        Icons.local_fire_department,
        'Véhicule détruit',
        'Il explose : tous ceux qui sont collés à lui sont éliminés.',
      ),
      _Etape(
        Icons.oil_barrel,
        'Bidon d\'essence',
        'Tire dessus : boum ! Les soldats à 10 cm ou moins sont éliminés, même les tiens. Les véhicules perdent une vie.',
      ),
    ]),
    _section('Pour commencer', [
      const _Etape(
        Icons.groups,
        '6 à 8 soldats chacun',
        'Dont au moins 2 d\'assaut. Et jusqu\'à 3 véhicules.',
      ),
      _Etape(
        Icons.straighten,
        'Chacun son camp',
        Plateau.enCases.value
            ? 'La rangée de cases devant toi, au bord du plateau.'
            : 'Une bande de 20 cm à ton bord de table, à 80 cm au moins des autres camps.',
      ),
      const _Etape(Icons.inventory_2, '3 ou 4 caisses', 'Posées à découvert, au milieu.'),
      const _Etape(
        Icons.emoji_events,
        'Pour gagner',
        'Élimine tous les autres, ou choisissez un autre but.',
      ),
    ]),
  ]);

  static Widget get _chiffres => _liste([
    _section('Les soldats', [
      _legende(const [
        (Icons.directions_run, 'avance'),
        (Icons.straighten, 'tire à'),
        (Icons.flash_on, 'dégâts'),
      ]),
      for (final c in Classe.values)
        _fiche(Figurine(classe: c, couleur: couleurArmee(0), taille: 58), c.nom, [
          (Icons.directions_run, '${c.deplacement * 10} cm'),
          (Icons.straighten, '${c.portee * 10} cm'),
          (Icons.flash_on, '${c.degats}'),
        ], texteClasse(c)),
    ]),
    _section('Les véhicules', [
      _legende(const [
        (Icons.directions_run, 'avance'),
        (Icons.favorite, 'résistance'),
        (Icons.groups, 'places'),
      ]),
      for (final t in TypeVehicule.values)
        _fiche(DessinVehicule(type: t, couleur: couleurArmee(2), taille: 58), t.nom, [
          (Icons.directions_run, '${t.deplacement * 10} cm'),
          (Icons.favorite, '${t.resistance}'),
          (Icons.groups, '${t.places}'),
        ], t.detail),
    ]),
  ]);

  static Widget _legende(List<(IconData, String)> valeurs) => _valeurs(valeurs, Teintes.encreDouce);

  static Widget _valeurs(List<(IconData, String)> valeurs, Color teinte) => Wrap(
    spacing: 14,
    runSpacing: 4,
    children: [
      for (final (icone, texte) in valeurs)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 20, color: teinte),
            const SizedBox(width: 4),
            Text(
              Plateau.dire(texte),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: teinte),
            ),
          ],
        ),
    ],
  );

  static Widget _fiche(Widget image, String nom, List<(IconData, String)> valeurs, String detail) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          image,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom, style: styleTitre(18)),
                const SizedBox(height: 4),
                _valeurs(valeurs, Teintes.encre),
                const SizedBox(height: 4),
                Text(Plateau.dire(detail), style: const TextStyle(fontSize: 15, height: 1.3)),
              ],
            ),
          ),
        ],
      );

  static Widget get _details => _liste([
    _section('Les soldats', [
      const Text(
        'Escouade de 6 à 8 soldats, avec au moins 2 soldats d\'assaut. '
        'Conseil : 1 sniper et 1 médecin au maximum.',
        style: _texte,
      ),
      for (final c in Classe.values)
        _ligne(
          Figurine(classe: c, couleur: couleurArmee(0), taille: 58),
          c.nom,
          'Avance ${c.deplacement * 10} cm, tire à ${c.portee * 10} cm, dégâts ${c.degats}\n'
          '${c.capacite} : ${texteClasse(c)}\nRepère : ${c.repere}.',
        ),
    ]),
    _section('Les caisses de ravitaillement', [
      const Text(
        'Pose 3 ou 4 marqueurs à découvert. Un soldat qui passe dessus gagne un bonus. '
        'Un seul bonus à la fois par soldat.',
        style: _texte,
      ),
      for (final b in Bonus.values) _ligne(_icone(iconeBonus(b)), b.nom, texteBonus(b)),
    ]),
    _section('Les véhicules', [
      for (final t in TypeVehicule.values)
        _ligne(
          DessinVehicule(type: t, couleur: couleurArmee(2), taille: 58),
          t.nom,
          'Avance ${t.deplacement * 10} cm, résistance ${t.resistance}, '
          'places ${t.places}\n${t.detail}',
        ),
      _ligne(
        _icone(Icons.groups),
        'Transport',
        'Les passagers ne peuvent pas tirer depuis l\'intérieur.',
      ),
      _ligne(
        _icone(Icons.double_arrow),
        'Bélier',
        'Foncer sur un ennemi l\'élimine, mais le véhicule avance de 10 cm de moins au tour suivant.',
      ),
      _ligne(
        _icone(Icons.shield),
        'Bouclier mobile',
        'Un soldat collé derrière un véhicule est à couvert.',
      ),
      _ligne(
        _icone(Icons.local_fire_department),
        'Explosion',
        'Un véhicule détruit explose : tout soldat collé à lui est éliminé, ami ou ennemi.',
      ),
    ]),
    _section('Les coups de théâtre', [
      const Text(
        'Quand tout le monde a joué, touchez le bouton. Le plus souvent il ne se passe rien, '
        'mais environ une fois sur trois un événement touche toute la table.',
        style: _texte,
      ),
      for (final t in Theatre.values.where((t) => t != Theatre.calme))
        _ligne(_icone(iconeSurprise(Surprise(Paquet.theatre, t.index))), t.nom, t.detail),
    ]),
    _section('Les cartes événements', [
      for (final c in Carte.values) _ligne(_icone(iconeCarte(c)), c.nom, c.detail),
    ]),
    _section('Les missions secrètes', const [
      Text(
        'Chaque joueur a un défi que les autres ne connaissent pas. Réussi ? '
        'Montre-le : tu gagnes une carte et tu reçois un nouveau défi.',
        style: _texte,
      ),
    ]),
    _section('Les grades', const [
      Text(
        'Après chaque partie, tes soldats gagnent des étoiles et montent en grade, '
        'de recrue à général. Retrouve-les dans la caserne.',
        style: _texte,
      ),
    ]),
    _section('Le décor', [
      _ligne(
        _icone(Icons.terrain),
        'En hauteur',
        'Sur un livre, un coussin ou une marche : +20 cm de portée de tir.',
      ),
      _ligne(
        _icone(Icons.grass),
        'Terrain difficile',
        'Tapis épais ou gravier : on avance deux fois moins loin. Les 4x4 l\'ignorent.',
      ),
      _ligne(
        _icone(Icons.fence),
        'Barrière',
        'Elle protège les soldats placés derrière, sauf du bazooka et des '
            'véhicules : ils passent et la cassent. Couche-la pendant un tour de table, '
            'puis relève-la.',
      ),
      _ligne(
        _icone(Icons.oil_barrel),
        'Bidon d\'essence',
        'Un soldat peut tirer dessus au lieu de viser un ennemi. Il explose : tous les soldats '
            'à 10 cm ou moins sont éliminés, y compris ceux de l\'équipe qui a tiré, et les '
            'véhicules perdent une vie. '
            'Retire ensuite le bidon.',
      ),
    ]),
    _section('Comment gagner', [
      for (final m in ModeVictoire.values) _ligne(_icone(iconeMode(m)), m.nom, m.detail),
      const Text(
        'Dans tous les modes, éliminer tous les adversaires fait aussi gagner.',
        style: _texte,
      ),
    ]),
  ]);

  static const _texte = TextStyle(fontSize: 16, height: 1.35);

  static Widget _icone(IconData i) =>
      SizedBox(width: 58, child: Icon(i, size: 32, color: Teintes.table));

  static Widget _section(String titre, List<Widget> contenu) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Fiche(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titre, style: styleTitre(22)),
          for (final w in contenu) ...[const SizedBox(height: 12), w],
        ],
      ),
    ),
  );

  static Widget _ligne(Widget image, String titre, String texte) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      image,
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titre, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(Plateau.dire(texte), style: const TextStyle(fontSize: 15, height: 1.35)),
          ],
        ),
      ),
    ],
  );
}

class _Etape extends StatelessWidget {
  const _Etape(this.icone, this.titre, this.texte);
  final IconData icone;
  final String titre;
  final String texte;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 26,
        backgroundColor: Teintes.table,
        child: Icon(icone, size: 28, color: Teintes.carton),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titre, style: styleTitre(18)),
            const SizedBox(height: 2),
            Text(Plateau.dire(texte), style: const TextStyle(fontSize: 16, height: 1.3)),
          ],
        ),
      ),
    ],
  );
}
