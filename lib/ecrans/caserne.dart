import 'package:flutter/material.dart';

import '../composants/communs.dart';
import '../composants/figurine.dart';
import '../composants/insigne.dart';
import '../logique/caserne.dart';
import '../logique/modeles.dart';
import '../theme.dart';

/// Les soldats de chaque joueur, avec leur grade et leurs étoiles.
class EcranCaserne extends StatefulWidget {
  const EcranCaserne({super.key});

  @override
  State<EcranCaserne> createState() => _EcranCaserneState();
}

class _EcranCaserneState extends State<EcranCaserne> {
  Caserne? _caserne;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final c = await Caserne.lire();
    if (mounted) setState(() => _caserne = c);
  }

  Future<void> _effacer(String nom) async {
    if (!await confirmer(
      context,
      'Dissoudre cette armée ?',
      'Les grades et les surnoms des soldats de $nom seront perdus pour toujours.',
      'Dissoudre',
    )) {
      return;
    }
    _caserne!.armees.remove(nom);
    await _caserne!.ecrire();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final armees = [
      for (final e in (_caserne?.armees ?? const <String, Map<String, Dossier>>{}).entries)
        if (e.value.isNotEmpty) e,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('La caserne')),
      body: FondCarte(
        child: _caserne == null
            ? const SizedBox()
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (armees.isEmpty)
                    const Fiche(
                      child: Text(
                        'Personne pour le moment. Termine une partie : tes soldats gagneront '
                        'des étoiles et monteront en grade.',
                        style: TextStyle(fontSize: 16, height: 1.35),
                      ),
                    ),
                  for (final (i, a) in armees.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Fiche(
                        marge: const EdgeInsets.fromLTRB(14, 8, 6, 14),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(a.key, style: styleTitre(22))),
                                IconButton(
                                  tooltip: 'Dissoudre l\'armée',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _effacer(a.key),
                                ),
                              ],
                            ),
                            for (final d
                                in a.value.entries.toList()
                                  ..sort((x, y) => y.value.etoiles.compareTo(x.value.etoiles)))
                              _ligne(d.key, d.value, couleurArmee(i)),
                          ],
                        ),
                      ),
                    ),
                  Fiche(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Les grades', style: styleTitre(20)),
                        const SizedBox(height: 6),
                        const Text(
                          'À la fin d\'une partie, chaque soldat gagne une étoile s\'il est en vie, '
                          'une si son équipe a gagné et une si une mission secrète est réussie. '
                          'Un grade ne rend pas plus fort : c\'est pour la fierté !',
                          style: TextStyle(fontSize: 15, height: 1.35),
                        ),
                        const SizedBox(height: 8),
                        for (final g in Grade.values.skip(1))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Insigne(g, taille: 24),
                                const SizedBox(width: 10),
                                Expanded(child: Text(g.nom, style: const TextStyle(fontSize: 16))),
                                Text('${g.etoiles} étoiles', style: const TextStyle(fontSize: 15)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _ligne(String matricule, Dossier d, Color couleur) {
    final classe = Classe.values.asNameMap()[matricule.split('-').first] ?? Classe.assaut;
    final grade = Grade.pour(d.etoiles);
    final suivant = grade.suivant;
    final manque = suivant == null ? 0 : suivant.etoiles - d.etoiles;
    return Padding(
      padding: const EdgeInsets.only(top: 6, right: 8),
      child: Row(
        children: [
          Figurine(classe: classe, couleur: couleur, taille: 46),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.surnom ?? classe.nom,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Text(
                  '${grade.nom}, ${d.etoiles} étoile${d.etoiles > 1 ? 's' : ''}'
                  '${suivant == null ? '' : '\nEncore $manque pour : ${suivant.nom}'}',
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
          ),
          Insigne(grade, taille: 30),
        ],
      ),
    );
  }
}
