/// Panneaux qui montent du bas de l'écran pendant une partie : fiche d'un
/// soldat ou d'un véhicule, tir, cartes.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../composants/communs.dart';
import '../composants/figurine.dart';
import '../composants/tuiles.dart';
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
        child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), child: contenu),
      ),
    );

/// Exécute une action et affiche ce qu'elle a ajouté au journal.
void agirEtAnnoncer(BuildContext context, Session session, void Function(Partie p) action) {
  final avant = session.partie.journal.length;
  final messager = ScaffoldMessenger.of(context);
  session.agir(action);
  final lignes = session.partie.journal.skip(avant).toList();
  if (lignes.isEmpty || session.partie.terminee) return;
  messager
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      // Au-dessus des boutons du bas, qui doivent rester accessibles
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 84),
      content: Text(lignes.join('\n')),
    ));
}

const _gras = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
const _texte = TextStyle(fontSize: 15, height: 1.35);

class _Action extends StatelessWidget {
  const _Action(this.icone, this.titre, {this.detail, required this.onTap});
  final IconData icone;
  final String titre;
  final String? detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        enabled: onTap != null,
        leading: Icon(icone, size: 28, color: onTap == null ? null : Teintes.table),
        title: Text(titre, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        subtitle: detail == null ? null : Text(detail!, style: const TextStyle(fontSize: 14)),
        onTap: onTap,
      );
}

/// Fait choisir un soldat dans une liste ; renvoie son identifiant.
Future<int?> choisirSoldat(
        BuildContext context, Partie partie, String titre, List<Soldat> soldats) =>
    ouvrirFeuille<int>(
      context,
      Builder(
        builder: (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(titre, style: styleTitre(22)),
          ChoixParArmee(
              partie: partie, soldats: soldats, onSoldat: (s) => Navigator.pop(c, s.id)),
        ]),
      ),
    );

// --- Soldat ----------------------------------------------------------------

class FeuilleSoldat extends StatelessWidget {
  const FeuilleSoldat({super.key, required this.session, required this.id});
  final Session session;
  final int id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: session, builder: (context, _) => _contenu(context, session.partie));

  Widget _contenu(BuildContext context, Partie p) {
    final s = p.soldats[id];
    final cm = p.reglages.cmParPoint;
    final depl = p.deplacement(s) * cm;
    final couleur = couleurArmee(p.joueurs[s.joueur].couleur);
    final vehicules = p.vehiculesPour(s);
    final blesses = p.elimines(p.equipeDe(s));
    void agir(void Function(Partie p, Soldat s) f) => session.agir((p) => f(p, p.soldats[id]));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Figurine(classe: s.classe, couleur: couleur, taille: 84),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s.numero}. ${s.nom}', style: styleTitre(21)),
            if (s.surnom != null) Text(s.classe.nom, style: _texte),
            const SizedBox(height: 4),
            Wrap(spacing: 12, runSpacing: 4, children: [
              Mesure(iconeDeplacement, '$depl cm', sens: 'Déplacement'),
              Mesure(iconePortee, '${p.portee(s) * cm} cm', sens: 'Portée'),
              Mesure(iconeDegats, '${p.degats(s)}', sens: 'Dégâts'),
            ]),
          ]),
        ),
        IconButton(
          tooltip: 'Donner un surnom',
          icon: const Icon(Icons.edit),
          onPressed: () => _surnommer(context, s),
        ),
      ]),
      const SizedBox(height: 8),
      Text('${s.classe.capacite} : ${s.classe.detail}', style: _texte),
      if (s.bonus != null) ...[
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(iconeBonus(s.bonus!), color: Teintes.action),
          const SizedBox(width: 8),
          Expanded(child: Text('${s.bonus!.nom} : ${s.bonus!.detail}', style: _texte)),
        ]),
      ],
      const Divider(height: 24),
      if (s.vehicule != null)
        _Action(Icons.logout, 'Descendre du véhicule',
            detail: p.peutDescendre(s) ? null : 'Il vient de monter : au prochain tour.',
            onTap: p.peutDescendre(s) ? () => agir((p, s) => p.descendre(s)) : null)
      else ...[
        _Action(iconeDeplacement, s.aBouge ? 'Déjà déplacé' : 'Se déplacer',
            detail: p.peutBouger(s)
                ? 'Jusqu\'à $depl cm (${depl ~/ 2} cm en terrain difficile)'
                : (s.aBouge ? null : 'Il a tiré : il ne peut plus bouger.'),
            onTap: p.peutBouger(s) ? () => agir((p, s) => p.deplacer(s)) : null),
        if (s.classe == Classe.medecin)
          _Action(Icons.medical_services, s.aSoigne ? 'Déjà soigné' : 'Soigner un soldat',
              detail: blesses.isEmpty && !s.aSoigne ? 'Personne à soigner' : null,
              onTap: p.peutSoigner(s) && blesses.isNotEmpty
                  ? () => _ranimer(context, blesses, (p, s, b) => p.soigner(s, b))
                  : null)
        else
          _Action(Icons.gps_fixed, s.aTire ? 'Déjà tiré' : 'Tirer',
              detail: p.peutTirer(s)
                  ? 'Portée ${p.portee(s) * cm} cm'
                  : (s.aTire ? null : 'Il a bougé : il ne peut plus tirer.'),
              onTap: p.peutTirer(s) ? () => _tirer(context) : null),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          secondary: const Icon(Icons.terrain, size: 28, color: Teintes.table),
          title: const Text('Placé en hauteur',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          subtitle: Text('+${2 * cm} cm de portée', style: const TextStyle(fontSize: 14)),
          value: s.enHauteur,
          onChanged: (v) => agir((p, s) => s.enHauteur = v),
        ),
        for (final v in p.peutMonter(s) ? vehicules : const <Vehicule>[])
          _Action(Icons.login, 'Monter : ${v.type.nom}'
                  '${v.joueur == s.joueur ? '' : ' ${deNom(p.joueurs[v.joueur].nom)}'}',
              detail: 'Places prises : ${p.occupants(v).length} sur ${v.type.places}',
              onTap: () => agir((p, s) => p.monter(s, p.vehicules[v.id]))),
        _Action(Icons.inventory_2, 'Ramasser une caisse',
            detail: s.bonus == null ? null : 'Remplace le bonus actuel',
            onTap: () => _caisse(context)),
      ],
      if (s.bonus == Bonus.trousse)
        _Action(Icons.healing, 'Utiliser la trousse',
            detail: blesses.isEmpty ? 'Personne à soigner' : null,
            onTap: blesses.isEmpty
                ? null
                : () => _ranimer(context, blesses, (p, s, b) => p.utiliserTrousse(s, b))),
      if (p.reglages.mode == ModeVictoire.drapeau) ...[
        if (s.drapeau != null)
          _Action(Icons.flag, 'Drapeau ramené au camp !', detail: 'Gagne la partie', onTap: () {
            Navigator.pop(context);
            agir((p, s) => p.ramenerDrapeau(s));
          })
        else
          for (final e in p.drapeauxLibres(p.equipeDe(s)))
            _Action(Icons.outlined_flag, 'Prendre le drapeau ${deNom(p.nomEquipe(e))}',
                onTap: () => agir((p, s) => p.prendreDrapeau(s, e))),
      ],
    ]);
  }

  Future<void> _tirer(BuildContext context) async {
    final page = Navigator.of(context).context;
    Navigator.pop(context);
    await ouvrirFeuille<void>(page, FeuilleTir(session: session, tireur: id));
  }

  Future<void> _ranimer(BuildContext context, List<Soldat> blesses,
      void Function(Partie, Soldat, Soldat) soin) async {
    final choix =
        await choisirSoldat(context, session.partie, 'Qui revient en jeu ?', blesses);
    if (choix == null) return;
    session.agir((p) => soin(p, p.soldats[id], p.soldats[choix]));
  }

  Future<void> _caisse(BuildContext context) async {
    final bonus = await ouvrirFeuille<Bonus>(
      context,
      Builder(
        builder: (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Caisse de ravitaillement', style: styleTitre(22)),
          const SizedBox(height: 12),
          GrosBouton('Au hasard',
              icone: Icons.casino,
              onPressed: () =>
                  Navigator.pop(c, Bonus.values[Random().nextInt(Bonus.values.length)])),
          const SizedBox(height: 8),
          for (final b in Bonus.values)
            _Action(iconeBonus(b), b.nom, detail: b.detail, onTap: () => Navigator.pop(c, b)),
        ]),
      ),
    );
    if (bonus != null) session.agir((p) => p.donnerBonus(p.soldats[id], bonus));
  }

  Future<void> _surnommer(BuildContext context, Soldat s) async {
    final nom = await showDialog<String>(
        context: context, builder: (_) => _DialogueSurnom(actuel: s.surnom ?? ''));
    if (nom == null) return;
    session.agir((p) => p.soldats[id].surnom = nom.trim().isEmpty ? null : nom.trim());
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

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Surnom du soldat'),
        content: TextField(
          controller: _champ,
          maxLength: 14,
          textCapitalization: TextCapitalization.words,
          onTap: _champ.clear,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(context, _champ.text), child: const Text('Valider')),
        ],
      );
}

// --- Tir -------------------------------------------------------------------

class FeuilleTir extends StatefulWidget {
  const FeuilleTir({super.key, required this.session, required this.tireur, this.embuscade = false});
  final Session session;
  final int tireur;
  final bool embuscade;

  @override
  State<FeuilleTir> createState() => _FeuilleTirState();
}

class _FeuilleTirState extends State<FeuilleTir> {
  final Map<int, int> _soldats = {};
  final Map<int, int> _vehicules = {};
  bool _courte = false;
  bool _doubler = true;

  Partie get _p => widget.session.partie;
  Soldat get _tireur => _p.soldats[widget.tireur];
  int get _degats => _p.degats(_tireur, courte: _courte, doubler: _doubler);
  int get _total => [..._soldats.values, ..._vehicules.values].fold(0, (a, b) => a + b);

  /// Un toucher ajoute un impact ; au maximum, le suivant remet à zéro.
  void _viser(Map<int, int> impacts, int id, int max) {
    final actuel = impacts[id] ?? 0;
    if (actuel < max && _total < _degats) {
      setState(() => impacts[id] = actuel + 1);
    } else if (actuel > 0) {
      setState(() => impacts.remove(id));
    } else {
      setState(() => _plein = true);
      return;
    }
    if (_plein) setState(() => _plein = false);
  }

  bool _plein = false;

  void _changer(VoidCallback f) => setState(() {
        f();
        _plein = false;
        if (_total > _degats) {
          _soldats.clear();
          _vehicules.clear();
        }
      });

  void _feu() {
    final page = Navigator.of(context).context;
    Navigator.pop(context);
    agirEtAnnoncer(page, widget.session, (p) {
      final t = p.soldats[widget.tireur];
      if (widget.embuscade) p.defausserEmbuscade(p.joueurs[t.joueur]);
      p.tirer(t,
          surSoldats: _soldats,
          surVehicules: _vehicules,
          courte: _courte,
          doubler: _doubler,
          embuscade: widget.embuscade);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final t = _tireur;
    final equipe = p.equipeDe(t);
    final reste = _degats - _total;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.embuscade ? 'Embuscade !' : 'Qui est touché ?', style: styleTitre(24)),
      const SizedBox(height: 6),
      Text(
          '${t.nom} n° ${t.numero} : portée ${p.portee(t) * p.reglages.cmParPoint} cm, '
          '$_degats dégât${_degats > 1 ? 's' : ''}.',
          style: _texte),
      if (t.classe == Classe.mitrailleur)
        const Text('Pour toucher 2 cibles, elles doivent être côte à côte.', style: _texte),
      if (p.fumigeneActif)
        const Text('Fumigène posé : impossible de tirer à travers le nuage.',
            style: TextStyle(fontSize: 15, color: Teintes.danger, fontWeight: FontWeight.w600)),
      if (t.classe == Classe.assaut)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('À moins de ${p.reglages.cmParPoint} cm', style: _gras),
          subtitle: const Text('+1 dégât à portée courte', style: TextStyle(fontSize: 14)),
          value: _courte,
          onChanged: (v) => _changer(() => _courte = v),
        ),
      if (t.bonus == Bonus.munitions) ...[
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('Dégâts doublés')),
            ButtonSegment(value: false, label: Text('Traverse un abri')),
          ],
          selected: {_doubler},
          onSelectionChanged: (s) => _changer(() => _doubler = s.first),
        ),
      ],
      ChoixParArmee(
        partie: p,
        soldats: p.ciblesSoldats(equipe),
        vehicules: p.ciblesVehicules(equipe),
        impactsSoldats: _soldats,
        impactsVehicules: _vehicules,
        onSoldat: (s) => _viser(_soldats, s.id, p.impactsMax(s)),
        onVehicule: (v) => _viser(_vehicules, v.id, v.resistance),
      ),
      const SizedBox(height: 14),
      Text(
        _plein
            ? 'Plus de dégâts à donner : touche une cible choisie pour l\'enlever.'
            : 'Dégâts restants : $reste',
        style: _texte,
      ),
      const SizedBox(height: 8),
      GrosBouton(_total == 0 ? 'Tir raté' : 'Feu !',
          icone: Icons.local_fire_department,
          couleur: _total == 0 ? Teintes.table : Teintes.danger,
          onPressed: _feu),
    ]);
  }
}

// --- Véhicule --------------------------------------------------------------

class FeuilleVehicule extends StatelessWidget {
  const FeuilleVehicule({super.key, required this.session, required this.id});
  final Session session;
  final int id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final p = session.partie;
          final v = p.vehicules[id];
          final distance = v.deplacement * p.reglages.cmParPoint;
          final passagers = p.occupants(v);
          final bloque = p.vehiculeBloque(v);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              DessinVehicule(
                  type: v.type, couleur: couleurArmee(p.joueurs[v.joueur].couleur), taille: 110),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(v.type.nom, style: styleTitre(22)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 12, children: [
                    Mesure(iconeDeplacement, '$distance cm', sens: 'Déplacement'),
                    Mesure(Icons.shield, '${v.resistance}/${v.type.resistance}',
                        sens: 'Résistance'),
                    Mesure(Icons.groups, '${passagers.length}/${v.type.places}', sens: 'Passagers'),
                  ]),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Text(v.type.detail, style: _texte),
            if (v.choc)
              const Text('Encore sonné par le choc : 1 point de déplacement en moins.',
                  style: _texte),
            if (bloque)
              const Text('Radio brouillée : ce véhicule est bloqué pendant ce tour.',
                  style: TextStyle(
                      fontSize: 15, color: Teintes.danger, fontWeight: FontWeight.w600)),
            const Divider(height: 24),
            _Action(Icons.arrow_forward, v.aBouge ? 'Déjà déplacé' : 'Rouler',
                detail: v.aBouge
                    ? null
                    : v.type == TypeVehicule.quatreQuatre
                        ? 'Jusqu\'à $distance cm, même en terrain difficile'
                        : 'Jusqu\'à $distance cm (${distance ~/ 2} cm en terrain difficile)',
                onTap: p.vehiculePeutBouger(v)
                    ? () => session.agir((p) => p.deplacerVehicule(p.vehicules[id]))
                    : null),
            _Action(Icons.double_arrow, v.aFonce ? 'A déjà foncé' : 'Foncer sur un ennemi',
                detail: 'Élimine l\'ennemi, mais ralentit au tour suivant',
                onTap: p.vehiculePeutFoncer(v) ? () => _foncer(context) : null),
            for (final s in passagers)
              _Action(Icons.logout, 'Faire descendre ${s.nom} n° ${s.numero}',
                  detail: p.peutDescendre(s) ? null : 'Pas pendant ce tour',
                  onTap: p.peutDescendre(s)
                      ? () => session.agir((p) => p.descendre(p.soldats[s.id]))
                      : null),
          ]);
        },
      );

  Future<void> _foncer(BuildContext context) async {
    final p = session.partie;
    final page = Navigator.of(context).context;
    Navigator.pop(context);
    final cible = await choisirSoldat(
        page, p, 'Foncer sur qui ?', p.ciblesSoldats(p.joueurs[p.vehicules[id].joueur].equipe));
    if (cible == null || !page.mounted) return;
    agirEtAnnoncer(page, session, (p) => p.foncer(p.vehicules[id], p.soldats[cible]));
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
        final adversaires = p.joueurs.where((a) => a.equipe != j.equipe).toList();
        final cible = adversaires.length == 1
            ? adversaires.single.index
            : await ouvrirFeuille<int>(
                page,
                Builder(
                  builder: (c) =>
                      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('Brouiller la radio de qui ?', style: styleTitre(22)),
                    for (final a in adversaires)
                      _Action(Icons.wifi_off, a.nom, onTap: () => Navigator.pop(c, a.index)),
                  ]),
                ),
              );
        if (cible == null || !page.mounted) return;
        agirEtAnnoncer(
            page, session, (p) => p.brouillerRadio(p.joueurs[j.index], p.joueurs[cible]));
      case Carte.embuscade:
        final tireur = await choisirSoldat(page, p, 'Quel soldat est caché ?',
            p.soldatsDe(j.index).where(p.peutTendreEmbuscade).toList());
        if (tireur == null || !page.mounted) return;
        await ouvrirFeuille<void>(
            page, FeuilleTir(session: session, tireur: tireur, embuscade: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.session.partie;
    final j = p.joueurs[widget.joueur];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Cartes ${deNom(j.nom)}', style: styleTitre(22)),
      const SizedBox(height: 12),
      if (!_visible) ...[
        Text('Passe le téléphone à ${j.nom} : les autres ne doivent pas regarder.', style: _texte),
        const SizedBox(height: 12),
        GrosBouton('Voir mes cartes',
            icone: Icons.visibility, onPressed: () => setState(() => _visible = true)),
      ] else if (j.main.isEmpty)
        const Text('Aucune carte pour le moment.', style: _texte)
      else
        for (final c in Carte.values)
          if (j.main.contains(c))
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(iconeCarte(c), size: 32, color: Teintes.table),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${c.nom}${_nombre(j, c)}', style: _gras),
                    Text(c.detail, style: _texte),
                    const SizedBox(height: 6),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: Teintes.action, foregroundColor: Teintes.encre),
                      onPressed: p.carteJouable(j, c) ? () => _jouer(c) : null,
                      child: Text(p.carteJouable(j, c) ? 'Jouer' : 'Pendant le tour adverse'),
                    ),
                  ]),
                ),
              ]),
            ),
    ]);
  }

  static String _nombre(Joueur j, Carte c) {
    final n = j.main.where((x) => x == c).length;
    return n > 1 ? ' x$n' : '';
  }
}
