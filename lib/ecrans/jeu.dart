import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../composants/animations.dart';
import '../composants/communs.dart';
import '../composants/figurine.dart';
import '../composants/insigne.dart';
import '../composants/tuiles.dart';
import '../logique/caserne.dart';
import '../logique/modeles.dart';
import '../logique/partie.dart';
import '../logique/session.dart';
import '../logique/sons.dart';
import '../theme.dart';
import 'feuilles.dart';
import 'preparation.dart';
import 'regles.dart';

enum _Menu { regles, de, journal, son }

/// Partie en cours. Le contenu dépend de l'état : passage du téléphone, frappe
/// ou explosion à régler, tour normal, fin de partie.
class EcranJeu extends StatefulWidget {
  const EcranJeu({super.key, required this.session});
  final Session session;

  @override
  State<EcranJeu> createState() => _EcranJeuState();
}

class _EcranJeuState extends State<EcranJeu> {
  static const _ecran = MethodChannel('petits_soldats/ecran');

  /// Parties affichées : pendant une revanche, la nouvelle s'ouvre avant que
  /// l'ancienne se ferme.
  static int _ouvertes = 0;

  Session get session => widget.session;

  @override
  void initState() {
    super.initState();
    _ouvertes++;
    _garderAllume();
  }

  @override
  void dispose() {
    _ouvertes--;
    _garderAllume();
    super.dispose();
  }

  Future<void> _garderAllume() async {
    try {
      await _ecran.invokeMethod<void>('garderAllume', _ouvertes > 0);
    } on MissingPluginException {
      // Hors Android (tests) : rien à faire
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final p = session.partie;
      return Scaffold(
        appBar: AppBar(
          title: Text(
            p.terminee
                ? 'Fin de la partie'
                : p.reglages.mode == ModeVictoire.tours
                ? 'Tour ${p.tour} sur ${p.reglages.toursMax}'
                : 'Tour ${p.tour}',
          ),
          actions: [
            IconButton(
              tooltip: 'Annuler la dernière action',
              icon: const Icon(Icons.undo),
              onPressed: session.peutAnnuler
                  ? () {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      session.annuler();
                    }
                  : null,
            ),
            PopupMenuButton<_Menu>(
              tooltip: 'Menu',
              onSelected: (m) => _menu(context, m),
              itemBuilder: (_) => [
                const PopupMenuItem(value: _Menu.regles, child: Text('Règles du jeu')),
                const PopupMenuItem(value: _Menu.de, child: Text('Lancer un dé')),
                const PopupMenuItem(value: _Menu.journal, child: Text('Journal de bataille')),
                PopupMenuItem(
                  value: _Menu.son,
                  child: Text(Sons.actifs.value ? 'Couper le son' : 'Remettre le son'),
                ),
              ],
            ),
          ],
        ),
        body: FondCarte(child: SafeArea(top: false, child: _contenu(p))),
      );
    },
  );

  Widget _contenu(Partie p) {
    if (p.terminee) return _Fin(partie: p);
    if (p.passage) {
      return _Passage(key: ValueKey('passage-${p.tour}-${p.actif}'), session: session);
    }
    if (p.explosionsATraiter.isNotEmpty) {
      final v = p.vehicules[p.explosionsATraiter.first];
      return _Designation(
        key: ValueKey('explosion-${v.id}'),
        partie: p,
        titre: 'Boum !',
        texte:
            '${v.type.nom} ${deNom(p.joueurs[v.joueur].nom)} explose. '
            'Touche tous les soldats collés au véhicule ou à bord, amis ou ennemis.',
        onValider: (c, ids) => agirEtAnnoncer(c, session, (p) => p.resoudreExplosion(ids)),
      );
    }
    if (p.frappesATraiter > 0) {
      return _Designation(
        key: ValueKey('frappe-${p.tour}-${p.frappesATraiter}'),
        partie: p,
        titre: 'La frappe tombe !',
        texte: 'Touche tous les soldats encore dans la zone visée.',
        onValider: (c, ids) => agirEtAnnoncer(c, session, (p) => p.resoudreFrappe(ids)),
      );
    }
    return _Tour(session: session);
  }

  void _menu(BuildContext context, _Menu m) {
    switch (m) {
      case _Menu.son:
        Sons.basculer();
      case _Menu.regles:
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranRegles()));
      case _Menu.de:
        showDialog<void>(context: context, builder: (_) => const _DialogueDe());
      case _Menu.journal:
        ouvrirFeuille<void>(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Journal de bataille', style: styleTitre(22)),
              const SizedBox(height: 8),
              for (final l in session.partie.journal.reversed.take(80))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(l, style: const TextStyle(fontSize: 15)),
                ),
            ],
          ),
        );
    }
  }
}

class _DialogueDe extends StatefulWidget {
  const _DialogueDe();

  @override
  State<_DialogueDe> createState() => _DialogueDeState();
}

class _DialogueDeState extends State<_DialogueDe> {
  int _valeur = Random().nextInt(6) + 1;
  int _lancers = 0;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Dé', textAlign: TextAlign.center),
    content: AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (w, a) => RotationTransition(
        turns: a,
        child: ScaleTransition(scale: a, child: w),
      ),
      child: Text(
        '$_valeur',
        key: ValueKey(_lancers),
        textAlign: TextAlign.center,
        style: styleTitre(90),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
      FilledButton(
        onPressed: () => setState(() {
          Sons.jouer(Son.de);
          _valeur = Random().nextInt(6) + 1;
          _lancers++;
        }),
        child: const Text('Relancer'),
      ),
    ],
  );
}

// --- Passage du téléphone --------------------------------------------------

class _Passage extends StatefulWidget {
  const _Passage({super.key, required this.session});
  final Session session;

  @override
  State<_Passage> createState() => _PassageState();
}

class _PassageState extends State<_Passage> {
  bool _deLance = false;

  /// Le résultat n'apparaît que lorsque le dé s'arrête.
  bool _deArrete = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.session.partie;
    final j = p.joueurActif;
    final carte = p.cartePiochee;
    final de = p.deCarte;
    final montre = de == null || _deArrete;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Fiche(
          marge: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Garde la fiche à pleine largeur pendant que le dé roule
              const SizedBox(width: double.infinity),
              Rebond(
                sauts: 2,
                child: Figurine(
                  classe: Classe.assaut,
                  couleur: couleurArmee(j.couleur),
                  taille: _deLance ? 80 : 120,
                ),
              ),
              const SizedBox(height: 8),
              Text('À toi, ${j.nom} !', textAlign: TextAlign.center, style: styleTitre(30)),
              if (p.frappesATraiter > 0) ...[
                const SizedBox(height: 10),
                const Text(
                  'Attention, une frappe aérienne va tomber !',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: Teintes.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (j.radioBrouillee) ...[
                const SizedBox(height: 10),
                const Text(
                  'Ta radio est brouillée : tes véhicules sont bloqués.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: Teintes.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (de != null && !_deLance) ...[
                const Text(
                  'Plus de $seuilDeCarte au dé 20 : tu gagnes une carte.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 12),
                GrosBouton(
                  'Lancer le dé',
                  icone: Icons.casino,
                  onPressed: () => setState(() {
                    Sons.jouer(Son.de);
                    _deLance = true;
                  }),
                ),
              ] else ...[
                if (de != null) ...[
                  DeVingt(
                    valeur: de,
                    gagne: carte != null,
                    onFini: () {
                      if (carte != null) Sons.jouer(Son.carte);
                      setState(() => _deArrete = true);
                    },
                  ),
                  const SizedBox(height: 10),
                  if (montre && carte == null)
                    const Text('Pas de carte cette fois.', style: TextStyle(fontSize: 17)),
                  const SizedBox(height: 14),
                ],
                if (montre && carte != null) ...[
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.6, end: 1),
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutBack,
                    builder: (_, v, w) => Transform.scale(scale: v, child: w),
                    child: Column(
                      children: [
                        Icon(iconeCarte(carte), size: 56, color: Teintes.action),
                        const SizedBox(height: 6),
                        Text(carte.nom, textAlign: TextAlign.center, style: styleTitre(24)),
                        const SizedBox(height: 6),
                        Text(
                          carte.detail,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, height: 1.35),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                if (montre)
                  GrosBouton(
                    'C\'est parti',
                    icone: Icons.play_arrow,
                    onPressed: () => widget.session.agir((p) => p.prendreLaMain()),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// --- Frappe et explosion ---------------------------------------------------

class _Designation extends StatefulWidget {
  const _Designation({
    super.key,
    required this.partie,
    required this.titre,
    required this.texte,
    required this.onValider,
  });
  final Partie partie;
  final String titre;
  final String texte;
  final void Function(BuildContext, Set<int>) onValider;

  @override
  State<_Designation> createState() => _DesignationState();
}

class _DesignationState extends State<_Designation> {
  final Set<int> _choisis = {};

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Fiche(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.elasticOut,
                    builder: (_, v, w) =>
                        Transform.scale(scale: v, alignment: Alignment.centerLeft, child: w),
                    child: Text(widget.titre, style: styleTitre(34, Teintes.danger)),
                  ),
                  const SizedBox(height: 6),
                  Text(widget.texte, style: const TextStyle(fontSize: 16, height: 1.35)),
                  ChoixParArmee(
                    partie: widget.partie,
                    soldats: widget.partie.soldats.where((s) => s.vivant).toList(),
                    choisis: _choisis,
                    onSoldat: (s) => setState(() {
                      if (!_choisis.remove(s.id)) _choisis.add(s.id);
                    }),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: GrosBouton(
          _choisis.isEmpty
              ? 'Personne n\'est touché'
              : 'Valider : ${_choisis.length} touché${_choisis.length > 1 ? 's' : ''}',
          onPressed: () => widget.onValider(context, _choisis),
        ),
      ),
    ],
  );
}

// --- Tour normal -----------------------------------------------------------

class _Tour extends StatelessWidget {
  const _Tour({required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) {
    final p = session.partie;
    final j = p.joueurActif;
    final soldats = p.soldatsDe(j.index);
    final vehicules = p.vehiculesDe(j.index);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
            children: [
              Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: couleurArmee(j.couleur),
                      border: Border.all(color: Teintes.carton, width: 2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(j.nom, style: styleTitre(26, Teintes.carton))),
                  if (p.reglages.mode == ModeVictoire.zone)
                    Text(
                      'Zone ${j.toursZone}/${p.reglages.toursZone}',
                      style: styleTitre(18, Teintes.carton),
                    ),
                ],
              ),
              if (j.radioBrouillee)
                _alerte(iconeCarte(Carte.radio), 'Radio brouillée : tes véhicules sont bloqués.'),
              for (final e in p.effets)
                _alerte(
                  iconeCarte(e.carte),
                  e.carte == Carte.frappe
                      ? 'Frappe annoncée par ${p.joueurs[e.auteur].nom} : sors de la zone !'
                      : 'Fumigène : pas de tir à travers le nuage.',
                ),
              if (j.mission != null) ...[
                const SizedBox(height: 10),
                GrosBouton(
                  'Ma mission secrète'
                  '${j.missionsReussies == 0 ? '' : ' (déjà ${j.missionsReussies} !)'}',
                  icone: Icons.lock,
                  couleur: Teintes.relief,
                  onPressed: () => ouvrirFeuille<void>(context, FeuilleMission(session: session)),
                ),
              ],
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) {
                  final colonnes = max(2, c.maxWidth ~/ 190);
                  final largeur = (c.maxWidth - 8 * (colonnes - 1)) / colonnes;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in soldats)
                        SizedBox(
                          width: largeur,
                          child: TuileSoldat(
                            key: ValueKey('mien-${s.id}'),
                            partie: p,
                            soldat: s,
                            onTap: () => ouvrirFeuille<void>(
                              context,
                              FeuilleSoldat(session: session, id: s.id),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (vehicules.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final v in vehicules) _tuileVehicule(context, session, v)],
                ),
              ],
              if (p.reglages.mode == ModeVictoire.drapeau) ...[
                const SizedBox(height: 10),
                GrosBouton(
                  'J\'ai ramené le drapeau !',
                  icone: Icons.flag,
                  couleur: Teintes.carton,
                  onPressed: () => _drapeau(context),
                ),
              ],
              const SizedBox(height: 18),
              Text('Qui est touché ?', style: styleTitre(20, Teintes.carton)),
              for (final a in p.joueurs)
                if (a.index != j.index) ...[
                  const SizedBox(height: 8),
                  _Armee(session: session, joueur: a),
                ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: Row(
            children: [
              if (p.reglages.avecCartes) ...[
                Expanded(
                  child: GrosBouton(
                    'Cartes (${j.main.length})',
                    couleur: Teintes.carton,
                    onPressed: () => ouvrirFeuille<void>(
                      context,
                      FeuilleCartes(session: session, joueur: j.index),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(child: GrosBouton('Fin du tour', onPressed: () => _finir(context))),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _drapeau(BuildContext context) async {
    final sur = await confirmer(
      context,
      'Drapeau ramené ?',
      '${session.partie.joueurActif.nom} gagne la partie.',
      'Oui, gagné !',
    );
    if (sur) session.agir((p) => p.ramenerDrapeau());
  }

  Future<void> _finir(BuildContext context) async {
    var tient = false;
    if (session.partie.reglages.mode == ModeVictoire.zone) {
      final reponse = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Tiens-tu la zone ?'),
          content: const Text(
            'Un de tes soldats est dessus, et aucun ennemi n\'y est.',
            style: TextStyle(fontSize: 16),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Non')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Oui')),
          ],
        ),
      );
      if (reponse == null) return;
      tient = reponse;
    }
    if (context.mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    session.agir((p) => p.finirTour(tientZone: tient));
  }
}

Widget _alerte(IconData icone, String texte) => Padding(
  padding: const EdgeInsets.only(top: 8),
  child: Row(
    children: [
      Icon(icone, color: const Color(0xFFFFC9A3), size: 20),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          texte,
          style: const TextStyle(
            color: Color(0xFFFFC9A3),
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  ),
);

Widget _tuileVehicule(BuildContext context, Session session, Vehicule v) => TuileChoix(
  key: ValueKey('vehicule-${v.id}'),
  image: DessinVehicule(
    type: v.type,
    couleur: v.detruit
        ? const Color(0xFF8A8A80)
        : couleurArmee(session.partie.joueurs[v.joueur].couleur),
    taille: 64,
  ),
  nom: v.type.nom,
  detail: v.detruit
      ? 'Détruit'
      : 'Dépl. ${v.type.deplacement * session.partie.reglages.cmParPoint}\nRésist. ${v.resistance}',
  onTap: v.detruit
      ? null
      : () => ouvrirFeuille<void>(context, FeuilleVehicule(session: session, id: v.id)),
);

/// Une autre armée : on touche directement le soldat ou le véhicule atteint.
class _Armee extends StatelessWidget {
  const _Armee({required this.session, required this.joueur});
  final Session session;
  final Joueur joueur;

  @override
  Widget build(BuildContext context) {
    final p = session.partie;
    final soldats = p.soldatsDe(joueur.index);
    final enVie = soldats.where((s) => s.vivant).length;
    final allie = p.reglages.enEquipes && joueur.equipe == p.joueurActif.equipe;
    return Fiche(
      marge: const EdgeInsets.fromLTRB(12, 8, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${joueur.nom} : $enVie en vie${allie ? ' (allié)' : ''}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (joueur.main.isNotEmpty)
                TextButton(
                  onPressed: () => ouvrirFeuille<void>(
                    context,
                    FeuilleCartes(session: session, joueur: joueur.index),
                  ),
                  child: Text('Cartes (${joueur.main.length})'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in soldats)
                TuileChoix.soldat(
                  p,
                  s,
                  key: ValueKey('soldat-${s.id}'),
                  onTap: () =>
                      ouvrirFeuille<void>(context, FeuilleSoldat(session: session, id: s.id)),
                ),
              for (final v in p.vehiculesDe(joueur.index)) _tuileVehicule(context, session, v),
            ],
          ),
        ],
      ),
    );
  }
}

// --- Fin de partie ---------------------------------------------------------

class _Fin extends StatelessWidget {
  const _Fin({required this.partie});
  final Partie partie;

  @override
  Widget build(BuildContext context) {
    final p = partie;
    final gagnants = p.joueurs.where((j) => j.equipe == p.gagnant).toList();
    final promus = [
      for (final s in p.soldats)
        if (Grade.pour(s.etoiles + p.etoilesGagnees(s)) != Grade.pour(s.etoiles)) s,
    ];
    return Stack(
      children: [
        _bilan(context, p, gagnants, promus),
        Positioned.fill(
          child: Confettis(
            couleurs: [
              for (final j in gagnants) couleurArmee(j.couleur),
              Teintes.carton,
              Teintes.action,
            ],
          ),
        ),
      ],
    );
  }

  Widget _bilan(BuildContext context, Partie p, List<Joueur> gagnants, List<Soldat> promus) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Fiche(
              marge: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final j in gagnants.isEmpty ? p.joueurs : gagnants)
                        Flexible(
                          child: Rebond(
                            sauts: 5,
                            child: FittedBox(
                              child: Figurine(
                                classe: Classe.assaut,
                                couleur: couleurArmee(j.couleur),
                                taille: 120,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    p.gagnant == null
                        ? 'Égalité !'
                        : 'Victoire ${deNom(p.nomEquipe(p.gagnant!))} !',
                    textAlign: TextAlign.center,
                    style: styleTitre(30),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p.raisonFin,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17),
                  ),
                  const Divider(height: 32),
                  for (final j in p.joueurs)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(child: Text(j.nom, style: const TextStyle(fontSize: 16))),
                          Text(
                            '${p.soldatsDe(j.index).where((s) => s.vivant).length} sur '
                            '${p.soldatsDe(j.index).length} en vie',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  if (promus.isNotEmpty) ...[
                    const Divider(height: 32),
                    Text('Montée en grade', style: styleTitre(20)),
                    for (final s in promus.take(_promusMax)) _promotion(p, s),
                    if (promus.length > _promusMax)
                      Text(
                        'et ${promus.length - _promusMax} de plus dans la caserne',
                        style: const TextStyle(fontSize: 15),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            GrosBouton(
              'Revanche',
              icone: Icons.replay,
              // Mêmes joueurs, mêmes escouades : on rejoue tout de suite
              onPressed: () => _revanche(context),
            ),
            const SizedBox(height: 10),
            GrosBouton(
              'Accueil',
              couleur: Teintes.carton,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  static const _promusMax = 6;

  Future<void> _revanche(BuildContext context) async {
    final config = await Stockage.lireConfig();
    if (!context.mounted) return;
    if (config == null) {
      await Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute<void>(builder: (_) => const EcranPreparation()));
    } else {
      await demarrerPartie(context, config.$1, config.$2);
    }
  }

  Widget _promotion(Partie p, Soldat s) {
    final grade = Grade.pour(s.etoiles + p.etoilesGagnees(s));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Figurine(
            classe: s.classe,
            couleur: couleurArmee(p.joueurs[s.joueur].couleur),
            taille: 40,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${s.numero}. ${s.surnom ?? s.classe.court} devient ${grade.nom.toLowerCase()}',
              style: const TextStyle(fontSize: 16),
            ),
          ),
          Insigne(grade, taille: 26),
        ],
      ),
    );
  }
}
