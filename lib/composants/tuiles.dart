import 'package:flutter/material.dart';

import '../logique/modeles.dart';
import '../logique/partie.dart';
import '../theme.dart';
import 'communs.dart';
import 'figurine.dart';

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
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icone, size: 16, color: Teintes.encreDouce),
          const SizedBox(width: 3),
          Text(texte, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ]),
      );
}

const iconeDeplacement = Icons.directions_run;
const iconePortee = Icons.straighten;
const iconeDegats = Icons.flash_on;

/// Soldat du joueur actif : tout ce qu'il peut faire se lit d'un coup d'œil.
class TuileSoldat extends StatelessWidget {
  const TuileSoldat({super.key, required this.partie, required this.soldat, required this.onTap});
  final Partie partie;
  final Soldat soldat;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = soldat;
    final cm = partie.reglages.cmParPoint;
    final fini = s.vivant &&
        s.vehicule == null &&
        !partie.peutBouger(s) &&
        !partie.peutTirer(s) &&
        !partie.peutSoigner(s);
    return Opacity(
      opacity: s.vivant ? (fini ? 0.72 : 1) : 0.6,
      child: Material(
        color: Teintes.carton,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: s.vivant ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Figurine(
                    classe: s.classe,
                    couleur: couleurArmee(partie.joueurs[s.joueur].couleur),
                    vivant: s.vivant,
                    taille: 62),
                const Spacer(),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${s.numero}', style: styleTitre(24)),
                  const SizedBox(height: 4),
                  Row(children: [
                    if (s.drapeau != null)
                      const Icon(Icons.flag, size: 20, color: Teintes.danger),
                    if (s.enHauteur) const Icon(Icons.terrain, size: 20, color: Teintes.table),
                    if (s.bonus != null)
                      Icon(iconeBonus(s.bonus!), size: 20, color: Teintes.action),
                  ]),
                ]),
              ]),
              const SizedBox(height: 4),
              Text(s.nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              if (!s.vivant)
                const Text('Éliminé', style: TextStyle(fontSize: 14, color: Teintes.danger))
              else if (s.vehicule != null)
                Text('Dans : ${partie.vehicules[s.vehicule!].type.nom}',
                    style: const TextStyle(fontSize: 14))
              else if (fini)
                const Text('A joué', style: TextStyle(fontSize: 14))
              else
                Wrap(spacing: 8, runSpacing: 2, children: [
                  if (partie.peutBouger(s))
                    Mesure(iconeDeplacement, '${partie.deplacement(s) * cm}', sens: 'Déplacement'),
                  if (partie.peutTirer(s)) ...[
                    Mesure(iconePortee, '${partie.portee(s) * cm}', sens: 'Portée'),
                    Mesure(iconeDegats, '${partie.degats(s)}', sens: 'Dégâts'),
                  ],
                  if (partie.peutSoigner(s))
                    const Mesure(Icons.medical_services, 'Soin', sens: 'Peut faire un'),
                ]),
            ]),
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
    this.nombre = 0,
    this.detail,
  });

  factory TuileChoix.soldat(Partie p, Soldat s,
          {Key? key, required VoidCallback onTap, int nombre = 0}) =>
      TuileChoix(
        key: key,
        image: Figurine(
            classe: s.classe, couleur: couleurArmee(p.joueurs[s.joueur].couleur), taille: 50),
        nom: '${s.numero}. ${s.nom}',
        detail: s.bonus == Bonus.gilet ? 'Gilet' : null,
        nombre: nombre,
        onTap: onTap,
      );

  final Widget image;
  final String nom;
  final String? detail;
  final int nombre;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: nombre > 0,
        button: true,
        child: Material(
          color: nombre > 0 ? Teintes.action : Teintes.cartonSombre,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 96,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(children: [
                  SizedBox(height: 50, child: Center(child: image)),
                  const SizedBox(height: 2),
                  Text(nom,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  if (nombre > 0)
                    Text(nombre > 1 ? 'Touché x$nombre' : 'Touché',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800))
                  else if (detail != null)
                    Text(detail!, style: const TextStyle(fontSize: 13)),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// Soldats rangés par armée, pour les désigner facilement.
class ChoixParArmee extends StatelessWidget {
  const ChoixParArmee({
    super.key,
    required this.partie,
    required this.soldats,
    this.vehicules = const [],
    this.impactsSoldats = const {},
    this.impactsVehicules = const {},
    required this.onSoldat,
    this.onVehicule,
  });
  final Partie partie;
  final List<Soldat> soldats;
  final List<Vehicule> vehicules;
  final Map<int, int> impactsSoldats;
  final Map<int, int> impactsVehicules;
  final ValueChanged<Soldat> onSoldat;
  final ValueChanged<Vehicule>? onVehicule;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final j in partie.joueurs)
          if (soldats.any((s) => s.joueur == j.index) ||
              vehicules.any((v) => v.joueur == j.index)) ...[
            const SizedBox(height: 12),
            Text(j.nom, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in soldats.where((s) => s.joueur == j.index))
                TuileChoix.soldat(partie, s,
                    key: ValueKey('soldat-${s.id}'),
                    nombre: impactsSoldats[s.id] ?? 0,
                    onTap: () => onSoldat(s)),
              for (final v in vehicules.where((v) => v.joueur == j.index))
                TuileChoix(
                  key: ValueKey('vehicule-${v.id}'),
                  image: DessinVehicule(type: v.type, couleur: couleurArmee(j.couleur), taille: 64),
                  nom: v.type.nom,
                  detail: 'Résistance ${v.resistance}',
                  nombre: impactsVehicules[v.id] ?? 0,
                  onTap: () => onVehicule?.call(v),
                ),
            ]),
          ],
      ]);
}
