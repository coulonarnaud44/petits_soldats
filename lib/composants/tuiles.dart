import 'package:flutter/material.dart';

import '../logique/modeles.dart';
import '../logique/partie.dart';
import '../theme.dart';
import 'communs.dart';
import 'figurine.dart';

/// Une valeur avec son icône (« Avance 40 cm », par exemple).
class Mesure extends StatelessWidget {
  const Mesure(this.icone, this.texte, {super.key});
  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icone, size: 20, color: Teintes.encreDouce),
      const SizedBox(width: 4),
      Text(texte, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
    ],
  );
}

const iconeDeplacement = Icons.directions_run;
const iconePortee = Icons.straighten;
const iconeDegats = Icons.flash_on;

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

/// Une armée d'un seul coup d'œil : combien sont en vie, qui, et ses véhicules.
///
/// Assez compacte pour que toutes les armées tiennent à l'écran sans défiler.
class CarteArmee extends StatelessWidget {
  const CarteArmee({
    super.key,
    required this.partie,
    required this.joueur,
    required this.onSoldat,
    this.onVehicule,
    this.designation = false,
    this.choisis = const {},
    this.vehiculesChoisis = const {},
    this.cle = 'soldat',
    this.aSonTour = false,
    this.precision = '',
    this.action,
  });
  final Partie partie;
  final Joueur joueur;
  final ValueChanged<Soldat> onSoldat;

  /// Sans cette action, les véhicules ne sont pas montrés.
  final ValueChanged<Vehicule>? onVehicule;

  /// On désigne les victimes d'une explosion : les éliminés ne sont pas montrés.
  final bool designation;
  final Set<int> choisis;
  final Set<int> vehiculesChoisis;

  /// Début de la clé de chaque soldat.
  final String cle;
  final bool aSonTour;
  final String precision;
  final Widget? action;

  static const _espace = 5.0;

  @override
  Widget build(BuildContext context) {
    final tous = partie.soldatsDe(joueur.index);
    final enVie = tous.where((s) => s.vivant).length;
    final montres = designation ? tous.where((s) => s.vivant).toList() : tous;
    final couleur = couleurArmee(joueur.couleur);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      decoration: BoxDecoration(
        color: Teintes.carton,
        borderRadius: BorderRadius.circular(14),
        border: Border(
          left: BorderSide(color: couleur, width: aSonTour ? 10 : 5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      aSonTour ? 'À toi, ${joueur.nom}' : joueur.nom,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    label: '$enVie en vie sur ${tous.length}',
                    excludeSemantics: true,
                    child: Text('$enVie/${tous.length}', style: styleTitre(19)),
                  ),
                  if (precision.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(precision, style: const TextStyle(fontSize: 14)),
                  ],
                ],
              ),
              if (onVehicule != null)
                for (final v in partie.vehiculesDe(joueur.index))
                  if (!designation || !v.detruit)
                    _JetonVehicule(
                      key: ValueKey('vehicule-${v.id}'),
                      vehicule: v,
                      couleur: couleur,
                      choisi: vehiculesChoisis.contains(v.id),
                      onTap: v.detruit ? null : () => onVehicule!(v),
                    ),
              ?action,
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, c) {
              // Une rangée jusqu'à 6, sinon deux : les jetons restent assez gros
              final colonnes = montres.length > 6 ? (montres.length + 1) ~/ 2 : 6;
              final place = (c.maxWidth - _espace * (colonnes - 1)) / colonnes;
              return Wrap(
                spacing: _espace,
                runSpacing: _espace,
                children: [
                  for (final s in montres)
                    _JetonSoldat(
                      key: ValueKey('$cle-${s.id}'),
                      soldat: s,
                      couleur: couleur,
                      largeur: place.clamp(0, 72),
                      choisi: choisis.contains(s.id),
                      onTap: () => onSoldat(s),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _JetonSoldat extends StatelessWidget {
  const _JetonSoldat({
    super.key,
    required this.soldat,
    required this.couleur,
    required this.largeur,
    required this.choisi,
    required this.onTap,
  });
  final Soldat soldat;
  final Color couleur;
  final double largeur;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = soldat;
    return Semantics(
      button: true,
      selected: choisi,
      label:
          '${s.numero}. ${s.surnom ?? s.classe.court}'
          '${s.vivant ? '' : ', éliminé'}${s.bonus == null ? '' : ', ${s.bonus!.nom}'}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: choisi ? Teintes.action : Teintes.cartonSombre.withValues(alpha: s.vivant ? 1 : .45),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: largeur,
            height: 54,
            child: Stack(
              children: [
                Positioned(
                  top: 1,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Opacity(
                      opacity: s.vivant ? 1 : .4,
                      child: Figurine(
                        classe: s.classe,
                        couleur: couleur,
                        vivant: s.vivant,
                        taille: 36,
                      ),
                    ),
                  ),
                ),
                if (choisi || !s.vivant)
                  const Positioned(
                    top: 2,
                    left: 0,
                    right: 0,
                    child: Icon(Icons.close, size: 38, color: Teintes.danger),
                  ),
                Positioned(
                  bottom: 1,
                  left: 2,
                  right: 2,
                  height: 18,
                  child: FittedBox(
                    child: Row(
                      children: [
                        Text(
                          '${s.numero}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        if (s.bonus != null)
                          Icon(iconeBonus(s.bonus!), size: 16, color: const Color(0xFF2F6DAB)),
                      ],
                    ),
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

class _JetonVehicule extends StatelessWidget {
  const _JetonVehicule({
    super.key,
    required this.vehicule,
    required this.couleur,
    required this.choisi,
    required this.onTap,
  });
  final Vehicule vehicule;
  final Color couleur;
  final bool choisi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final v = vehicule;
    return Semantics(
      button: true,
      selected: choisi,
      label: v.detruit
          ? '${v.type.nom}, détruit'
          : '${v.type.nom}, résistance ${v.resistance} sur ${v.type.resistance}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: choisi
            ? Teintes.action
            : Teintes.cartonSombre.withValues(alpha: v.detruit ? .45 : 1),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DessinVehicule(
                  type: v.type,
                  couleur: v.detruit ? const Color(0xFF8A8A80) : couleur,
                  taille: 40,
                ),
                const SizedBox(width: 4),
                if (v.detruit)
                  const Icon(Icons.close, size: 20, color: Teintes.danger)
                else
                  for (var i = 0; i < v.type.resistance; i++)
                    Icon(
                      i < v.resistance ? Icons.favorite : Icons.favorite_border,
                      size: 13,
                      color: Teintes.danger,
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
