import 'dart:math';

import 'package:flutter/material.dart';

import '../composants/animations.dart';
import '../composants/communs.dart';
import '../composants/ecran_allume.dart';
import '../composants/figurine.dart';
import '../composants/insigne.dart';
import '../composants/tirage.dart';
import '../composants/tuiles.dart';
import '../logique/boite.dart';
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

class _EcranJeuState extends State<EcranJeu> with EcranAllume {
  Session get session => widget.session;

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
            '${v.type.nom} ${deNom(p.joueurs[v.joueur].nom)} : '
            'touche tous ceux qui sont à bord ou collés.',
        onValider: (c, ids, _) => agirEtAnnoncer(c, session, (p) => p.resoudreExplosion(ids)),
      );
    }
    if (p.bidonATraiter) {
      return _Designation(
        key: ValueKey('bidon-${p.journal.length}'),
        partie: p,
        titre: 'Le bidon explose !',
        texte:
            'Touche soldats et véhicules à ${p.reglages.cmParPoint} cm ou moins, '
            'même dans ton équipe.',
        avecVehicules: true,
        onValider: (c, ids, vehicules) =>
            agirEtAnnoncer(c, session, (p) => p.resoudreBidon(ids, vehicules)),
      );
    }
    if (p.frappesATraiter > 0) {
      return _Designation(
        key: ValueKey('frappe-${p.tour}-${p.frappesATraiter}'),
        partie: p,
        titre: 'La frappe tombe !',
        texte: 'Touche tous ceux qui sont encore dans la zone.',
        onValider: (c, ids, _) => agirEtAnnoncer(c, session, (p) => p.resoudreFrappe(ids)),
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

class _Passage extends StatelessWidget {
  const _Passage({super.key, required this.session});
  final Session session;

  /// Le joueur dit ce qu'il a fait au vrai dé : caisse, et carte avec un 20.
  Future<void> _caisse(BuildContext context, {bool vingt = false}) async {
    final page = Navigator.of(context).context;
    final bonus = session.partie.bonusAuHasard();
    await montrerTirage(page, Surprise(Paquet.bonus, bonus.index));
    if (!page.mounted) return;
    final p = session.partie;
    final id = await ouvrirFeuille<int>(
      page,
      Builder(
        builder: (c) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${bonus.nom} : pour qui ?', style: styleTitre(22)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in p.soldatsDe(p.actif))
                  if (s.vivant)
                    TuileChoix.soldat(
                      p,
                      s,
                      key: ValueKey('pour-${s.id}'),
                      onTap: () => Navigator.pop(c, s.id),
                    ),
              ],
            ),
          ],
        ),
      ),
    );
    if (id == null) return;
    session.agir((p) {
      p.donnerBonus(p.soldats[id], bonus);
      if (vingt) p.gagnerCarte(p.joueurActif);
      p.prendreLaMain();
    });
    if (vingt && page.mounted) {
      await montrerTirage(page, Surprise(Paquet.carte, session.partie.joueurActif.main.last.index));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = session.partie;
    final j = p.joueurActif;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Fiche(
          marge: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Rebond(
                sauts: 2,
                child: Figurine(
                  classe: Classe.assaut,
                  couleur: couleurArmee(j.couleur),
                  taille: 120,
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
              const Text(
                'Lance ton dé 20. Tu as fait combien\u00A0?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17),
              ),
              const SizedBox(height: 12),
              GrosBouton(
                'Moins de $seuilDeCaisse : c\'est parti',
                icone: Icons.play_arrow,
                couleur: Teintes.cartonSombre,
                onPressed: () => session.agir((p) => p.prendreLaMain()),
              ),
              const SizedBox(height: 10),
              GrosBouton(
                p.reglages.avecCartes
                    ? '$seuilDeCaisse à 19 : une caisse !'
                    : '$seuilDeCaisse ou plus : une caisse !',
                icone: Icons.inventory_2,
                onPressed: () => _caisse(context),
              ),
              if (p.reglages.avecCartes) ...[
                const SizedBox(height: 10),
                GrosBouton(
                  '20 : une caisse et une carte !',
                  icone: Icons.star,
                  couleur: const Color(0xFFF2C14E),
                  onPressed: () => _caisse(context, vingt: true),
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
    this.avecVehicules = false,
  });
  final Partie partie;
  final String titre;
  final String texte;

  /// Reçoit les soldats puis les véhicules désignés.
  final void Function(BuildContext, Set<int>, Set<int>) onValider;
  final bool avecVehicules;

  @override
  State<_Designation> createState() => _DesignationState();
}

class _DesignationState extends State<_Designation> {
  final Set<int> _choisis = {};
  final Set<int> _vehicules = {};
  int get _total => _choisis.length + _vehicules.length;

  void _basculer(Set<int> parmi, int id) => setState(() {
    if (!parmi.remove(id)) parmi.add(id);
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.elasticOut,
              builder: (_, v, w) =>
                  Transform.scale(scale: v, alignment: Alignment.centerLeft, child: w),
              child: Text(widget.titre, style: styleTitre(26, const Color(0xFFFFC9A3))),
            ),
            Text(
              widget.texte,
              style: const TextStyle(fontSize: 16, color: Teintes.carton, height: 1.3),
            ),
            for (final j in widget.partie.joueurs)
              if (widget.partie.soldatsDe(j.index).any((s) => s.vivant))
                CarteArmee(
                  partie: widget.partie,
                  joueur: j,
                  designation: true,
                  choisis: _choisis,
                  vehiculesChoisis: _vehicules,
                  onSoldat: (s) => _basculer(_choisis, s.id),
                  onVehicule: widget.avecVehicules ? (v) => _basculer(_vehicules, v.id) : null,
                ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: GrosBouton(
          _total == 0
              ? 'Personne n\'est touché'
              : 'Valider : $_total touché${_total > 1 ? 's' : ''}',
          onPressed: () => widget.onValider(context, _choisis, _vehicules),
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
    void soldat(Soldat s) =>
        ouvrirFeuille<void>(context, FeuilleSoldat(session: session, id: s.id));
    void vehicule(Vehicule v) =>
        ouvrirFeuille<void>(context, FeuilleVehicule(session: session, id: v.id));
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
            children: [
              if (j.radioBrouillee)
                _alerte(iconeCarte(Carte.radio), 'Radio brouillée : tes véhicules sont bloqués.'),
              for (final e in p.effets)
                _alerte(
                  iconeCarte(e.carte),
                  e.carte == Carte.frappe
                      ? 'Frappe annoncée par ${p.joueurs[e.auteur].nom} : sors de la zone !'
                      : 'Fumigène : pas de tir à travers le nuage.',
                ),
              CarteArmee(
                partie: p,
                joueur: j,
                cle: 'mien',
                aSonTour: true,
                precision: _zone(p, j),
                onSoldat: soldat,
                onVehicule: vehicule,
              ),
              if (j.mission != null) ...[
                const SizedBox(height: 8),
                GrosBouton(
                  'Ma mission secrète'
                  '${j.missionsReussies == 0 ? '' : ' (déjà ${j.missionsReussies} !)'}',
                  icone: Icons.lock,
                  couleur: Teintes.relief,
                  onPressed: () => ouvrirFeuille<void>(context, FeuilleMission(session: session)),
                ),
              ],
              if (p.reglages.mode == ModeVictoire.drapeau) ...[
                const SizedBox(height: 8),
                GrosBouton(
                  'J\'ai ramené le drapeau !',
                  icone: Icons.flag,
                  couleur: Teintes.carton,
                  onPressed: () => _drapeau(context),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(child: Text('Qui est touché ?', style: styleTitre(18, Teintes.carton))),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: const Color(0xFFFFC9A3)),
                    icon: const Icon(Icons.oil_barrel),
                    label: const Text('Bidon : boum !'),
                    onPressed: () => session.agir((p) => p.exploserBidon()),
                  ),
                ],
              ),
              for (final a in p.joueurs)
                if (a.index != j.index)
                  CarteArmee(
                    partie: p,
                    joueur: a,
                    precision: [
                      if (p.reglages.enEquipes && a.equipe == j.equipe) 'allié',
                      if (_zone(p, a).isNotEmpty) _zone(p, a),
                    ].join(', '),
                    onSoldat: soldat,
                    onVehicule: vehicule,
                    action: a.main.isEmpty
                        ? null
                        : TextButton(
                            onPressed: () => ouvrirFeuille<void>(
                              context,
                              FeuilleCartes(session: session, joueur: a.index),
                            ),
                            child: Text('Cartes (${a.main.length})'),
                          ),
                  ),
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

  String _zone(Partie p, Joueur j) =>
      p.reglages.mode == ModeVictoire.zone ? 'zone ${j.toursZone}/${p.reglages.toursZone}' : '';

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
