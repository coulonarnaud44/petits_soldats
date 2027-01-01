/// Panneaux qui montent du bas de l'écran pendant une partie : soldat,
/// véhicule, cartes.
library;

import 'package:flutter/material.dart';

import '../composants/communs.dart';
import '../composants/figurine.dart';
import '../composants/insigne.dart';
import '../composants/tirage.dart';
import '../composants/tuiles.dart';
import '../logique/boite.dart';
import '../logique/caserne.dart';
import '../logique/modeles.dart';
import '../logique/partie.dart';
import '../logique/session.dart';
import '../theme.dart';

Future<T?> ouvrirFeuille<T>(BuildContext context, Widget contenu) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
    child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), child: contenu),
  ),
);

/// Exécute une action et affiche ce qu'elle a ajouté au journal.
void agirEtAnnoncer(BuildContext context, Session session, void Function(Partie p) action) {
  final avant = session.partie.journal.length;
  List<int> enVie() => [
    for (final j in session.partie.joueurs)
      session.partie.soldatsDe(j.index).where((s) => s.vivant).length,
  ];
  final vivants = enVie();
  final messager = ScaffoldMessenger.of(context);
  session.agir(action);
  final lignes = session.partie.journal.skip(avant).toList();
  final pertes = [for (final (i, n) in enVie().indexed) vivants[i] - n];
  final total = pertes.fold(0, (a, b) => a + b);
  // Plusieurs soldats d'un coup : un résumé par armée, le détail est au journal
  final texte = total < 2
      ? lignes.join('\n')
      : '$total éliminés : ${[for (final (i, n) in pertes.indexed)
          if (n > 0) '${session.partie.joueurs[i].nom} $n'].join(', ')}';
  // Une explosion s'annonce déjà en grand : le message cacherait les soldats à désigner
  final inutile = session.partie.terminee || session.partie.explosionsATraiter.isNotEmpty;
  if (inutile) messager.hideCurrentSnackBar();
  if (lignes.isEmpty || inutile) return;
  messager
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        // Au-dessus des boutons du bas, qui doivent rester accessibles
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 84),
        content: Text(texte),
      ),
    );
}

const _gras = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
const _texte = TextStyle(fontSize: 15, height: 1.35);

class _Action extends StatelessWidget {
  const _Action(this.icone, this.titre, {required this.onTap});
  final IconData icone;
  final String titre;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: Icon(icone, size: 28, color: Teintes.table),
    title: Text(titre, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
    onTap: onTap,
  );
}

// --- Soldat ----------------------------------------------------------------

/// Un soldat, le mien ou celui d'un autre : éliminé, de retour, ou bonus.
class FeuilleSoldat extends StatelessWidget {
  const FeuilleSoldat({super.key, required this.session, required this.id});
  final Session session;
  final int id;

  /// Ferme la fiche puis applique l'action : une seule action par ouverture.
  void _agir(BuildContext context, void Function(Partie p, Soldat s) f) {
    final page = Navigator.of(context).context;
    Navigator.pop(context);
    agirEtAnnoncer(page, session, (p) => f(p, p.soldats[id]));
  }

  @override
  Widget build(BuildContext context) {
    final p = session.partie;
    final s = p.soldats[id];
    final j = p.joueurs[s.joueur];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Figurine(
              classe: s.classe,
              couleur: couleurArmee(j.couleur),
              vivant: s.vivant,
              taille: 72,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${s.numero}. ${s.nom}', style: styleTitre(21)),
                  Text(j.nom, style: _texte),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${Grade.pour(s.etoiles).nom}, '
                          '${s.etoiles} étoile${s.etoiles > 1 ? 's' : ''}',
                          style: _texte,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Insigne(Grade.pour(s.etoiles), taille: 20),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Donner un surnom',
              icon: const Icon(Icons.edit),
              onPressed: () => _surnommer(context, s),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            Mesure(iconeDeplacement, 'Avance ${p.deplacement(s) * p.reglages.cmParPoint} cm'),
            Mesure(iconePortee, 'Tire à ${p.portee(s) * p.reglages.cmParPoint} cm'),
            Mesure(iconeDegats, '${s.classe.degats} dégât${s.classe.degats > 1 ? 's' : ''}'),
          ],
        ),
        const SizedBox(height: 8),
        Text('${s.classe.capacite} : ${s.classe.detail}', style: _texte),
        const SizedBox(height: 14),
        if (!s.vivant)
          GrosBouton(
            'Remettre en jeu',
            icone: Icons.medical_services,
            onPressed: () => _agir(context, (p, s) => p.ranimer(s)),
          )
        else ...[
          GrosBouton(
            s.bonus == Bonus.gilet ? 'Touché : le gilet le protège' : 'Éliminé',
            icone: Icons.gps_fixed,
            couleur: Teintes.danger,
            onPressed: () => _agir(context, (p, s) => p.toucher(s)),
          ),
          if (s.bonus != null) ...[
            const SizedBox(height: 14),
            Text('${s.bonus!.nom} : ${s.bonus!.detail}', style: _texte),
            const SizedBox(height: 8),
            GrosBouton(
              'Bonus utilisé',
              icone: iconeBonus(s.bonus!),
              couleur: Teintes.table,
              onPressed: () => _agir(context, (p, s) => p.retirerBonus(s)),
            ),
          ],
          const SizedBox(height: 10),
          GrosBouton(
            s.bonus == null ? 'Caisse ramassée' : 'Autre caisse : remplace le bonus',
            icone: Icons.inventory_2,
            couleur: Teintes.cartonSombre,
            onPressed: () => _caisse(context),
          ),
        ],
      ],
    );
  }

  Future<void> _caisse(BuildContext context) async {
    final page = Navigator.of(context).context;
    Navigator.pop(context);
    final bonus = session.partie.bonusAuHasard();
    await montrerTirage(page, Surprise(Paquet.bonus, bonus.index));
    if (!page.mounted) return;
    agirEtAnnoncer(page, session, (p) => p.donnerBonus(p.soldats[id], bonus));
  }

  Future<void> _surnommer(BuildContext context, Soldat s) async {
    final page = Navigator.of(context).context;
    Navigator.pop(context);
    final nom = await showDialog<String>(
      context: page,
      builder: (_) => _DialogueSurnom(actuel: s.surnom ?? ''),
    );
    if (nom == null) return;
    session.surnommer(id, nom.trim().isEmpty ? null : nom.trim());
  }
}

class _DialogueSurnom extends StatefulWidget {
  const _DialogueSurnom({required this.actuel});
  final String actuel;

  @override
  State<_DialogueSurnom> createState() => _DialogueSurnomState();
}

class _DialogueSurnomState extends State<_DialogueSurnom> {
  late final _champ = TextEditingController(text: widget.actuel);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) _champ.clear();
    });
  }

  @override
  void dispose() {
    _champ.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Surnom du soldat'),
    content: TextField(
      controller: _champ,
      maxLength: 14,
      textCapitalization: TextCapitalization.words,
      focusNode: _focus,
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
      FilledButton(
        onPressed: () => Navigator.pop(context, _champ.text),
        child: const Text('Valider'),
      ),
    ],
  );
}

// --- Véhicule --------------------------------------------------------------

class FeuilleVehicule extends StatelessWidget {
  const FeuilleVehicule({super.key, required this.session, required this.id});
  final Session session;
  final int id;

  @override
  Widget build(BuildContext context) {
    final p = session.partie;
    final v = p.vehicules[id];
    final j = p.joueurs[v.joueur];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            DessinVehicule(type: v.type, couleur: couleurArmee(j.couleur), taille: 100),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(v.type.nom, style: styleTitre(22)),
                  Text(j.nom, style: _texte),
                  Text(
                    'Avance ${v.type.deplacement * p.reglages.cmParPoint} cm, '
                    'résistance ${v.resistance} sur ${v.type.resistance}, places ${v.type.places}',
                    style: _texte,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(v.type.detail, style: _texte),
        const Text(
          'Bélier : l\'ennemi est éliminé, et le véhicule perd 1 en déplacement '
          'au tour suivant.',
          style: _texte,
        ),
        const SizedBox(height: 14),
        GrosBouton(
          v.resistance == 1 ? 'Touché : il explose !' : 'Touché',
          icone: Icons.local_fire_department,
          couleur: Teintes.danger,
          onPressed: () {
            final page = Navigator.of(context).context;
            Navigator.pop(context);
            agirEtAnnoncer(page, session, (p) => p.toucherVehicule(p.vehicules[id]));
          },
        ),
      ],
    );
  }
}

// --- Cartes ----------------------------------------------------------------

class FeuilleCartes extends StatefulWidget {
  const FeuilleCartes({super.key, required this.session, required this.joueur});
  final Session session;
  final int joueur;

  @override
  State<FeuilleCartes> createState() => _FeuilleCartesState();
}

class _FeuilleCartesState extends State<FeuilleCartes> {
  late bool _visible = widget.session.partie.actif == widget.joueur;

  Future<void> _jouer(Carte c) async {
    final session = widget.session;
    final p = session.partie;
    final j = p.joueurs[widget.joueur];
    final page = Navigator.of(context).context;
    Navigator.pop(context);
    switch (c) {
      case Carte.frappe || Carte.fumigene:
        agirEtAnnoncer(page, session, (p) => p.poserEffet(p.joueurs[j.index], c));
      case Carte.radio:
        final adversaires = p.joueurs
            .where((a) => a.equipe != j.equipe && p.soldatsDe(a.index).any((s) => s.vivant))
            .toList();
        final cible = adversaires.length == 1
            ? adversaires.single.index
            : await ouvrirFeuille<int>(
                page,
                Builder(
                  builder: (c) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Brouiller la radio de qui ?', style: styleTitre(22)),
                      for (final a in adversaires)
                        _Action(Icons.wifi_off, a.nom, onTap: () => Navigator.pop(c, a.index)),
                    ],
                  ),
                ),
              );
        if (cible == null || !page.mounted) return;
        agirEtAnnoncer(
          page,
          session,
          (p) => p.brouillerRadio(p.joueurs[j.index], p.joueurs[cible]),
        );
      case Carte.embuscade:
        agirEtAnnoncer(page, session, (p) => p.defausserEmbuscade(p.joueurs[j.index]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.session.partie;
    final j = p.joueurs[widget.joueur];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Cartes ${deNom(j.nom)}', style: styleTitre(22)),
        const SizedBox(height: 12),
        if (!_visible) ...[
          Text(
            'Passe le téléphone à ${j.nom} : les autres ne doivent pas regarder.',
            style: _texte,
          ),
          const SizedBox(height: 12),
          GrosBouton(
            'Voir mes cartes',
            icone: Icons.visibility,
            onPressed: () => setState(() => _visible = true),
          ),
        ] else if (j.main.isEmpty)
          const Text('Aucune carte pour le moment.', style: _texte)
        else
          for (final c in Carte.values)
            if (j.main.contains(c))
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(iconeCarte(c), size: 32, color: Teintes.table),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${c.nom}${_nombre(j, c)}', style: _gras),
                          Text(c.detail, style: _texte),
                          const SizedBox(height: 6),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Teintes.action,
                              foregroundColor: Teintes.encre,
                            ),
                            onPressed: p.carteJouable(j, c) ? () => _jouer(c) : null,
                            child: Text(p.carteJouable(j, c) ? 'Jouer' : 'Pendant le tour adverse'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ],
    );
  }

  static String _nombre(Joueur j, Carte c) {
    final n = j.main.where((x) => x == c).length;
    return n > 1 ? ' x$n' : '';
  }
}

// --- Mission secrète --------------------------------------------------------

class FeuilleMission extends StatelessWidget {
  const FeuilleMission({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) {
    final p = session.partie;
    final j = p.joueurActif;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Mission secrète', style: styleTitre(24)),
        const SizedBox(height: 4),
        Text('Pour les yeux ${deNom(j.nom)} seulement !', style: _texte),
        const SizedBox(height: 16),
        Text(
          missions[j.mission!].texte,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.3),
        ),
        const SizedBox(height: 16),
        GrosBouton(
          'Mission réussie !',
          icone: Icons.star,
          onPressed: () {
            final page = Navigator.of(context).context;
            Navigator.pop(context);
            agirEtAnnoncer(page, session, (p) => p.reussirMission(p.joueurActif));
            if (session.partie.reglages.avecCartes) {
              montrerTirage(
                page,
                Surprise(Paquet.carte, session.partie.joueurActif.main.last.index),
              );
            }
          },
        ),
        const SizedBox(height: 6),
        Text(
          p.reglages.avecCartes
              ? 'Montre-la aux autres. Tu gagnes une carte, et une étoile pour tes soldats.'
              : 'Montre-la aux autres. Tes soldats gagnent une étoile.',
          style: _texte,
        ),
        const SizedBox(height: 14),
        GrosBouton(
          j.missionChangee ? 'Déjà échangée pendant ce tour' : 'Trop dure : changer de mission',
          icone: Icons.refresh,
          couleur: Teintes.cartonSombre,
          onPressed: j.missionChangee
              ? null
              : () {
                  Navigator.pop(context);
                  session.agir((p) => p.changerMission(p.joueurActif));
                },
        ),
      ],
    );
  }
}
