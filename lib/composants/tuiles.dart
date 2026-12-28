import 'package:flutter/material.dart';

import '../logique/caserne.dart';
import '../logique/modeles.dart';
import '../logique/partie.dart';
import '../theme.dart';
import 'communs.dart';
import 'figurine.dart';
import 'insigne.dart';

/// Une valeur avec son icône (« 40 cm » de déplacement, par exemple).
class Mesure extends StatelessWidget {
  const Mesure(this.icone, this.texte, {super.key, required this.sens});
  final IconData icone;
  final String texte;
  final String sens;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$sens $texte',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 14, color: Teintes.encreDouce),
        const SizedBox(width: 2),
        Text(texte, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

const iconeDeplacement = Icons.directions_run;
const iconePortee = Icons.straighten;
const iconeDegats = Icons.flash_on;

/// Soldat du joueur actif, avec ses valeurs à lire pendant qu'on joue.
class TuileSoldat extends StatelessWidget {
  const TuileSoldat({super.key, required this.partie, required this.soldat, required this.onTap});
  final Partie partie;
  final Soldat soldat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = soldat;
    final cm = partie.reglages.cmParPoint;
    return Opacity(
      opacity: s.vivant ? 1 : 0.6,
      child: Material(
        color: Teintes.carton,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
            child: Row(
              children: [
                Figurine(
                  classe: s.classe,
                  couleur: couleurArmee(partie.joueurs[s.joueur].couleur),
                  vivant: s.vivant,
                  taille: 42,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${s.numero}. ${s.surnom ?? s.classe.court}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Insigne(Grade.pour(s.etoiles), taille: 16),
                          if (s.bonus != null)
                            Icon(iconeBonus(s.bonus!), size: 18, color: Teintes.action),
                        ],
                      ),
                      const SizedBox(height: 2),
                      if (s.vivant)
                        Wrap(
                          spacing: 5,
                          children: [
                            Mesure(
                              iconeDeplacement,
                              '${partie.deplacement(s) * cm}',
                              sens: 'Déplacement',
                            ),
                            Mesure(iconePortee, '${partie.portee(s) * cm}', sens: 'Portée'),
                            Mesure(iconeDegats, '${s.classe.degats}', sens: 'Dégâts'),
                          ],
                        )
                      else
                        const Text(
                          'Éliminé',
                          style: TextStyle(fontSize: 14, color: Teintes.danger),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Petite figurine à toucher pour la désigner (cible, blessé, passager...).
class TuileChoix extends StatelessWidget {
  const TuileChoix({
    super.key,
    required this.image,
    required this.nom,
    required this.onTap,
    this.choisi = false,
    this.detail,
  });

  factory TuileChoix.soldat(
    Partie p,
    Soldat s, {
    Key? key,
    required VoidCallback onTap,
    bool choisi = false,
  }) => TuileChoix(
    key: key,
    image: Figurine(
      classe: s.classe,
      couleur: couleurArmee(p.joueurs[s.joueur].couleur),
      vivant: s.vivant,
      taille: 50,
    ),
    nom: '${s.numero}. ${s.surnom ?? s.classe.court}',
    detail: s.vivant ? s.bonus?.court : 'Éliminé',
    choisi: choisi,
    onTap: onTap,
  );

  final Widget image;
  final String nom;
  final String? detail;
  final bool choisi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: choisi,
    button: true,
    child: Material(
      color: choisi ? Teintes.action : Teintes.cartonSombre,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 96,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                SizedBox(height: 50, child: Center(child: image)),
                const SizedBox(height: 2),
                Text(
                  nom,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                if (choisi)
                  const Text('Touché', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800))
                else if (detail != null)
                  Text(detail!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Soldats rangés par armée, pour en désigner plusieurs.
class ChoixParArmee extends StatelessWidget {
  const ChoixParArmee({
    super.key,
    required this.partie,
    required this.soldats,
    required this.choisis,
    required this.onSoldat,
  });
  final Partie partie;
  final List<Soldat> soldats;
  final Set<int> choisis;
  final ValueChanged<Soldat> onSoldat;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final j in partie.joueurs)
        if (soldats.any((s) => s.joueur == j.index)) ...[
          const SizedBox(height: 12),
          Text(j.nom, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in soldats.where((s) => s.joueur == j.index))
                TuileChoix.soldat(
                  partie,
                  s,
                  key: ValueKey('soldat-${s.id}'),
                  choisi: choisis.contains(s.id),
                  onTap: () => onSoldat(s),
                ),
            ],
          ),
        ],
    ],
  );
}
