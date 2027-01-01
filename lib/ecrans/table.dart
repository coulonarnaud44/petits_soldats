import 'dart:math';

import 'package:flutter/material.dart';

import '../composants/animations.dart';
import '../composants/communs.dart';
import '../composants/ecran_allume.dart';
import '../composants/figurine.dart';
import '../composants/tirage.dart';
import '../logique/boite.dart';
import '../logique/modeles.dart';
import '../logique/sons.dart';
import '../theme.dart';
import 'cartes.dart';
import 'feuilles.dart';
import 'regles.dart';

/// Le jeu se passe sur la table, avec de vrais dés : l'appli est la boîte à
/// surprises. Rien à préparer, rien à saisir, aucun tour à valider.
class EcranTable extends StatefulWidget {
  const EcranTable({super.key, required this.boite});
  final Boite boite;

  @override
  State<EcranTable> createState() => _EcranTableState();
}

class _EcranTableState extends State<EcranTable> with EcranAllume {
  Boite get boite => widget.boite;

  static const _bruits = [
    (Son.touche, Icons.gps_fixed, 'Tir'),
    (Son.vehicule, Icons.directions_car, 'Choc'),
    (Son.explosion, Icons.local_fire_department, 'Boum'),
    (Son.frappe, Icons.flight, 'Avion'),
    (Son.victoire, Icons.emoji_events, 'Gagné'),
  ];

  Future<void> _tirer(Paquet p) => montrerTirage(context, boite.tirer(p));

  Future<void> _ranger() async {
    if (await confirmer(
      context,
      'Nouvelle partie ?',
      'Les paquets sont remélangés et chacun reçoit une nouvelle mission.',
      'C\'est parti',
    )) {
      boite.ranger();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Sur la table'),
      actions: [
        ValueListenableBuilder<bool>(
          valueListenable: Sons.actifs,
          builder: (_, actifs, _) => IconButton(
            tooltip: actifs ? 'Couper le son' : 'Remettre le son',
            icon: Icon(actifs ? Icons.volume_up : Icons.volume_off),
            onPressed: Sons.basculer,
          ),
        ),
        IconButton(
          tooltip: 'Nouvelle partie',
          icon: const Icon(Icons.restart_alt),
          onPressed: _ranger,
        ),
      ],
    ),
    body: FondCarte(
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: boite,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _GrandeCaisse(onTap: () => _tirer(Paquet.bonus)),
              const SizedBox(height: 10),
              _rangee([
                _Tuile(
                  Paquet.carte.nom,
                  '20 pile au dé, ou mission réussie',
                  iconePaquet(Paquet.carte),
                  couleurPaquet(Paquet.carte),
                  () => _tirer(Paquet.carte),
                ),
                _Tuile(
                  'Mission secrète',
                  'Un défi caché pour chacun',
                  Icons.lock,
                  Teintes.encre,
                  () => ouvrirFeuille<void>(context, _FeuilleMissions(boite: boite, page: context)),
                ),
              ]),
              const SizedBox(height: 10),
              _rangee([
                _Tuile(
                  Paquet.theatre.nom,
                  'Après chaque tour de table. Souvent rien...',
                  iconePaquet(Paquet.theatre),
                  couleurPaquet(Paquet.theatre),
                  () => _tirer(Paquet.theatre),
                ),
                _Tuile(
                  'Règles en bref',
                  'Pour se remettre dedans',
                  Icons.menu_book,
                  Teintes.danger,
                  () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute<void>(builder: (_) => const EcranRegles())),
                ),
              ]),
              const SizedBox(height: 10),
              GrosBouton(
                boite.cartes.isEmpty ? 'Invente tes cartes' : 'Nos cartes (${boite.cartes.length})',
                icone: Icons.auto_awesome,
                couleur: Teintes.carton,
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute<void>(builder: (_) => EcranCartes(boite: boite))),
              ),
              const SizedBox(height: 16),
              Text('Bruitages', style: styleTitre(18, Teintes.carton)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final (son, icone, nom) in _bruits)
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Sons.jouer(son),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: Teintes.relief,
                                child: Icon(icone, color: Teintes.carton),
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                child: Text(
                                  nom,
                                  style: const TextStyle(color: Teintes.carton, fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Les armées qui jouent', style: styleTitre(18, Teintes.carton)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, a) in couleursArmees.indexed)
                    _Pastille(
                      nom: a.nom,
                      teinte: a.teinte,
                      choisie: boite.armees.contains(i),
                      onTap: () => boite.basculerArmee(i),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              GrosBouton(
                'Qui commence ?',
                icone: Icons.shuffle,
                couleur: Teintes.carton,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) =>
                      _Premier(armees: boite.armees.toList(), gagnant: boite.premierJoueur()),
                ),
              ),
              const SizedBox(height: 8),
              GrosBouton(
                'Dé perdu ? Lance celui-ci',
                icone: Icons.casino,
                couleur: Teintes.carton,
                onPressed: () async {
                  final ouvrir = await showDialog<bool>(
                    context: context,
                    builder: (_) => _DeSecours(boite: boite),
                  );
                  if (ouvrir ?? false) await _tirer(Paquet.bonus);
                },
              ),
              if (boite.historique.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Derniers tirages', style: styleTitre(18, Teintes.carton)),
                const SizedBox(height: 8),
                Fiche(
                  marge: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (final s in boite.historique)
                        ListTile(
                          leading: Icon(iconeSurprise(s), color: couleurPaquet(s.paquet), size: 28),
                          title: Text(s.nom, style: const TextStyle(fontSize: 17)),
                          trailing: const Icon(Icons.visibility, color: Teintes.encreDouce),
                          onTap: () => montrerTirage(context, s, anime: false),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  static Widget _rangee(List<Widget> tuiles) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: tuiles[0]),
        const SizedBox(width: 10),
        Expanded(child: tuiles[1]),
      ],
    ),
  );
}

/// Les titres des boutons grandissent peu, pour ne pas couper les mots.
TextScaler _sansCouper(BuildContext context) =>
    MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);

/// Le bouton le plus utilisé, impossible à rater.
class _GrandeCaisse extends StatelessWidget {
  const _GrandeCaisse({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: couleurPaquet(Paquet.bonus),
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.inventory_2, size: 76, color: Colors.white),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Caisse de ravitaillement',
                    textScaler: _sansCouper(context),
                    style: styleTitre(21, Colors.white),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '$seuilDeCaisse ou plus au dé 20, ou caisse ramassée : touche ici !',
                    style: TextStyle(color: Colors.white, fontSize: 16, height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Tuile extends StatelessWidget {
  const _Tuile(this.titre, this.detail, this.icone, this.teinte, this.onTap);
  final String titre;
  final String detail;
  final IconData icone;
  final Color teinte;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Teintes.carton,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Icon(icone, size: 46, color: teinte),
            const SizedBox(height: 6),
            Text(
              titre,
              textAlign: TextAlign.center,
              textScaler: _sansCouper(context),
              style: styleTitre(17),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.25, color: Teintes.encreDouce),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Pastille extends StatelessWidget {
  const _Pastille({
    required this.nom,
    required this.teinte,
    required this.choisie,
    required this.onTap,
  });
  final String nom;
  final Color teinte;
  final bool choisie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: choisie,
    label: nom,
    child: GestureDetector(
      key: ValueKey('armee-$nom'),
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: teinte.withValues(alpha: choisie ? 1 : 0.35),
          border: Border.all(color: choisie ? Teintes.carton : Teintes.relief, width: 3),
        ),
        child: choisie ? const Icon(Icons.check, color: Colors.white) : null,
      ),
    ),
  );
}

// --- Qui commence ? -----------------------------------------------------------

/// Le projecteur saute d'une armée à l'autre et s'arrête sur [gagnant].
class _Premier extends StatefulWidget {
  const _Premier({required this.armees, required this.gagnant});
  final List<int> armees;
  final int gagnant;

  @override
  State<_Premier> createState() => _PremierState();
}

class _PremierState extends State<_Premier> {
  bool _fini = false;

  @override
  void initState() {
    super.initState();
    Sons.jouer(Son.de);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.armees.length;
    final sauts = n * 4 + widget.armees.indexOf(widget.gagnant);
    return AlertDialog(
      title: Text(
        _fini ? '${couleursArmees[widget.gagnant].nom} commence !' : 'Qui commence ?',
        textAlign: TextAlign.center,
      ),
      content: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 2200),
        curve: Curves.easeOutCubic,
        onEnd: () {
          Sons.jouer(Son.retour);
          setState(() => _fini = true);
        },
        builder: (_, v, _) {
          final eclaire = widget.armees[min((v * (sauts + 1)).floor(), sauts) % n];
          return Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final a in widget.armees)
                AnimatedScale(
                  scale: a == eclaire ? 1.1 : 0.7,
                  duration: const Duration(milliseconds: 90),
                  child: Opacity(
                    opacity: a == eclaire ? 1 : 0.4,
                    child: Figurine(classe: Classe.assaut, couleur: couleurArmee(a), taille: 84),
                  ),
                ),
            ],
          );
        },
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
    );
  }
}

// --- Dé de secours --------------------------------------------------------------

class _DeSecours extends StatefulWidget {
  const _DeSecours({required this.boite});
  final Boite boite;

  @override
  State<_DeSecours> createState() => _DeSecoursState();
}

class _DeSecoursState extends State<_DeSecours> {
  late int _valeur = widget.boite.lancerDe();
  int _lancers = 0;
  bool _arrete = false;

  @override
  void initState() {
    super.initState();
    Sons.jouer(Son.de);
  }

  @override
  Widget build(BuildContext context) {
    final gagne = _valeur >= seuilDeCaisse;
    return AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DeVingt(
            key: ValueKey(_lancers),
            valeur: _valeur,
            gagne: gagne,
            onFini: () => setState(() => _arrete = true),
          ),
          const SizedBox(height: 14),
          Text(
            !_arrete
                ? 'Ça roule...'
                : _valeur == 20
                ? 'Le 20 ! Une caisse ET une carte événement.'
                : gagne
                ? 'Gagné : tu ouvres une caisse !'
                : 'Pas de caisse cette fois.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          if (_arrete && gagne) ...[
            const SizedBox(height: 14),
            GrosBouton(
              'Ouvrir la caisse',
              icone: Icons.inventory_2,
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
        TextButton(
          onPressed: _arrete
              ? () => setState(() {
                  Sons.jouer(Son.de);
                  _valeur = widget.boite.lancerDe();
                  _lancers++;
                  _arrete = false;
                })
              : null,
          child: const Text('Relancer'),
        ),
      ],
    );
  }
}

// --- Missions secrètes -------------------------------------------------------------

/// On choisit son armée, puis on garde le doigt appuyé pour lire sa mission :
/// dès qu'on lâche, elle est cachée.
class _FeuilleMissions extends StatefulWidget {
  const _FeuilleMissions({required this.boite, required this.page});
  final Boite boite;

  /// Écran d'où vient la feuille, pour y montrer la carte gagnée.
  final BuildContext page;

  @override
  State<_FeuilleMissions> createState() => _FeuilleMissionsState();
}

class _FeuilleMissionsState extends State<_FeuilleMissions> {
  int? _armee;
  bool _visible = false;

  static const _texte = TextStyle(fontSize: 16, height: 1.35);

  @override
  Widget build(BuildContext context) {
    final a = _armee;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Mission secrète', style: styleTitre(24)),
        const SizedBox(height: 10),
        if (a == null) ...[
          const Text('Quelle est ton armée ?', style: _texte),
          const SizedBox(height: 10),
          for (final i in widget.boite.armees.toList()..sort())
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GrosBouton(
                couleursArmees[i].nom,
                couleur: couleurArmee(i),
                onPressed: () {
                  widget.boite.missionDe(i);
                  setState(() => _armee = i);
                },
              ),
            ),
        ] else ...[
          Listener(
            key: const ValueKey('secret'),
            onPointerDown: (_) => setState(() => _visible = true),
            onPointerUp: (_) => setState(() => _visible = false),
            onPointerCancel: (_) => setState(() => _visible = false),
            // Garde le doigt pour lui : la feuille ne glisse pas pendant la lecture
            child: GestureDetector(
              onVerticalDragUpdate: (_) {},
              child: Container(
                constraints: const BoxConstraints(minHeight: 170),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _visible ? Colors.white : Teintes.table,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: couleurArmee(a), width: 6),
                ),
                child: _visible
                    ? Text(
                        widget.boite.texteMission(widget.boite.missionDe(a)),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.fingerprint, size: 60, color: Teintes.carton),
                          const SizedBox(height: 8),
                          Text(
                            'Garde le doigt ici pour lire',
                            textAlign: TextAlign.center,
                            style: styleTitre(17, Teintes.carton),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          GrosBouton(
            'Mission réussie !',
            icone: Icons.star,
            onPressed: () {
              widget.boite.changerMission(a);
              Navigator.pop(context);
              Sons.jouer(Son.mission);
              montrerTirage(widget.page, widget.boite.tirer(Paquet.carte));
            },
          ),
          const SizedBox(height: 6),
          const Text(
            'Montre-la d\'abord aux autres. Tu gagnes une carte événement et une nouvelle mission.',
            style: _texte,
          ),
          const SizedBox(height: 12),
          GrosBouton(
            'Trop dure : changer',
            icone: Icons.refresh,
            couleur: Teintes.cartonSombre,
            onPressed: () {
              widget.boite.changerMission(a);
              ScaffoldMessenger.of(
                widget.page,
              ).showSnackBar(const SnackBar(content: Text('Nouvelle mission prête.')));
              Navigator.pop(context);
            },
          ),
        ],
      ],
    );
  }
}
