import 'package:flutter/material.dart';

import '../composants/communs.dart';
import '../composants/figurine.dart';
import '../logique/modeles.dart';
import '../theme.dart';

/// Toutes les règles, consultables aussi pendant une partie.
class EcranRegles extends StatelessWidget {
  const EcranRegles({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Règles du jeu')),
    body: FondCarte(
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _section('Ton tour', const [
            _Point(
              '1',
              'Lance le dé 20 : si tu fais plus de $seuilDeCarte, pioche une carte. Joue-la quand tu veux, même plus tard.',
            ),
            _Point('2', 'Chaque soldat peut se déplacer une fois et tirer une fois.'),
            _Point('3', 'Chaque véhicule peut rouler une fois.'),
            _Point('4', 'Mesure sur la table : l\'appli affiche les distances en centimètres.'),
            _Point('5', 'Quelqu\'un est touché ? Touche-le aussi dans l\'appli. C\'est tout !'),
          ]),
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
                'Déplacement ${c.deplacement}, portée ${c.portee}, dégâts ${c.degats}\n'
                '${c.capacite} : ${c.detail}\nRepère : ${c.repere}.',
              ),
          ]),
          _section('Les caisses de ravitaillement', [
            const Text(
              'Pose 3 ou 4 marqueurs à découvert. Un soldat qui passe dessus gagne un bonus. '
              'Un seul bonus à la fois par soldat.',
              style: _texte,
            ),
            for (final b in Bonus.values) _ligne(_icone(iconeBonus(b)), b.nom, b.detail),
          ]),
          _section('Les véhicules', [
            for (final t in TypeVehicule.values)
              _ligne(
                DessinVehicule(type: t, couleur: couleurArmee(2), taille: 58),
                t.nom,
                'Déplacement ${t.deplacement}, résistance ${t.resistance}, '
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
              'Foncer sur un ennemi l\'élimine, mais le véhicule perd 1 en déplacement au tour suivant.',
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
          _section('Les cartes', [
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
              'Sur un livre, un coussin ou une marche : +2 en portée de tir.',
            ),
            _ligne(
              _icone(Icons.grass),
              'Terrain difficile',
              'Tapis épais ou gravier : chaque point de déplacement compte double. Les 4x4 l\'ignorent.',
            ),
          ]),
          _section('Comment gagner', [
            for (final m in ModeVictoire.values) _ligne(_icone(iconeMode(m)), m.nom, m.detail),
            const Text(
              'Dans tous les modes, éliminer tous les adversaires fait aussi gagner.',
              style: _texte,
            ),
          ]),
        ],
      ),
    ),
  );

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
            Text(texte, style: const TextStyle(fontSize: 15, height: 1.35)),
          ],
        ),
      ),
    ],
  );
}

class _Point extends StatelessWidget {
  const _Point(this.numero, this.texte);
  final String numero;
  final String texte;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(width: 28, child: Text(numero, style: styleTitre(20, Teintes.action))),
      Expanded(child: Text(texte, style: EcranRegles._texte)),
    ],
  );
}
