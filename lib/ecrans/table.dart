import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../composants/animations.dart';
import '../composants/communs.dart';
import '../composants/ecran_allume.dart';
import '../composants/figurine.dart';
import '../composants/tirage.dart';
import '../logique/boite.dart';
import '../logique/modeles.dart';
import '../logique/plateau.dart';
import '../logique/sons.dart';
import '../logique/voix.dart';
import '../theme.dart';
import 'cartes.dart';
import 'feuilles.dart';
import 'regles.dart';

/// Le jeu se passe sur la table, avec de vrais dés : l'appli est la boîte à
/// surprises et l'aide-mémoire. Aucune saisie des déplacements ni des tirs.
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

  // --- Actions ------------------------------------------------------------------

  /// Carte événement : on la joue ou on la garde. [armee] est connue après une
  /// mission réussie, sinon on la demande.
  Future<void> _tirerCarte([int? armee]) async {
    final s = boite.tirer(Paquet.carte);
    final embuscade = s.carte == Carte.embuscade;
    final jouer = await montrerTirage(context, s, choix: !embuscade) ?? false;
    if (!mounted) return;
    final qui = armee ?? await _quelleArmee('À qui est cette carte ?');
    if (qui == null) return;
    if (!jouer || !await _jouer(s, qui)) boite.garder(s, qui);
  }

  /// Faux si le joueur a renoncé : la carte reste à lui.
  Future<bool> _jouer(Surprise s, int armee) async {
    switch (s.carte) {
      case Carte.frappe || Carte.fumigene:
        boite.poser(s, armee);
      case Carte.radio:
        final autres = boite.armees.where((a) => a != armee).toList();
        final cible = autres.length == 1
            ? autres.single
            : await _quelleArmee('Brouiller la radio de qui ?', sauf: armee);
        if (cible == null) return false;
        boite.poser(s, cible);
      case Carte.embuscade || null:
        break;
    }
    return true;
  }

  Future<void> _voirGardee(EnJeu e) async {
    if (await montrerTirage(context, e.surprise, anime: false, choix: true) != true || !mounted) {
      return;
    }
    if (await _jouer(e.surprise, e.armee!)) boite.defausser(e);
  }

  Future<int?> _quelleArmee(String question, {int? sauf}) => ouvrirFeuille<int>(
    context,
    Builder(
      builder: (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(question, style: styleTitre(22)),
          const SizedBox(height: 12),
          for (final a in boite.armees.toList()..sort())
            if (a != sauf)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GrosBouton(
                  couleursArmees[a].nom,
                  couleur: couleurArmee(a),
                  onPressed: () => Navigator.pop(c, a),
                ),
              ),
        ],
      ),
    ),
  );

  void _terminerEffet(EnJeu e) {
    if (e.surprise.carte == Carte.frappe) {
      Sons.jouer(Son.frappe);
      Voix.annoncer('La frappe tombe ! Tous les soldats dans la zone sont éliminés.');
    }
    boite.terminer(e);
  }

  Future<void> _finirTour() async {
    final r = boite.finirTour();
    final annonces = [
      for (final s in r.finis) '${s.nom} : c\'est fini.',
      for (final e in boite.enCours)
        if (e.armee != null) _rappel(e),
    ];
    if (annonces.isNotEmpty) {
      Voix.annoncer(annonces.join(' '));
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('N\'oubliez pas'),
          content: Text(annonces.join('\n\n'), style: const TextStyle(fontSize: 18, height: 1.3)),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('On continue')),
          ],
        ),
      ).whenComplete(Voix.taire);
      if (!mounted) return;
    }
    if (r.surprise != null) {
      await montrerTirage(context, r.surprise!);
    } else {
      Voix.annoncer('Dernier tour terminé ! Comptez vos soldats en vie.');
      await _gagne('Dernier tour fini ! Qui a le plus de soldats en vie ?');
    }
  }

  Future<void> _gagne([String question = 'Qui a gagné ?']) async {
    final qui = await _quelleArmee(question);
    if (qui != null && mounted) await _victoire(qui);
  }

  Future<void> _victoire(int armee) async {
    Sons.jouer(Son.victoire);
    Voix.annoncer('Victoire de l\'armée ${_adjectif(armee)} !');
    final nouvelle = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => _Victoire(armee: armee),
    );
    Voix.taire();
    if (nouvelle ?? false) await _nouvellePartie();
  }

  Future<void> _nouvellePartie() async {
    boite.ranger();
    if (mounted) await _preparer();
  }

  Future<void> _preparer() => ouvrirFeuille<void>(context, _Preparation(boite: boite));

  Future<void> _recommencer() async {
    if (await confirmer(
      context,
      'Nouvelle partie ?',
      'Les paquets sont remélangés, les véhicules réparés, et chacun reçoit une nouvelle mission.',
      'C\'est parti',
    )) {
      await _nouvellePartie();
    }
  }

  Future<void> _toucherVehicule(VehiculeTable v) async {
    final detruit = boite.toucherVehicule(v);
    Sons.jouer(detruit ? Son.explosion : Son.vehicule);
    if (!detruit) return;
    HapticFeedback.heavyImpact();
    final texte = Plateau.enCases.value
        ? 'Les passagers et tous les soldats dans la même case sont éliminés, amis ou ennemis.'
        : 'Les passagers et tous les soldats collés à lui sont éliminés, amis ou ennemis.';
    Voix.annoncer('Boum ! $texte');
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Boum !', style: styleTitre(34, Teintes.danger)),
        content: Text(texte, style: const TextStyle(fontSize: 18, height: 1.35)),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Compris !'))],
      ),
    ).whenComplete(Voix.taire);
  }

  void _ouvrir(Widget ecran) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ecran));

  // --- Affichage ------------------------------------------------------------------

  static String _adjectif(int a) =>
      const ['verte', 'sable', 'bleue', 'rouge', 'grise', 'violette'][a];

  static String _rappel(EnJeu e) {
    if (e.armee == null) return '${e.surprise.texte} Jusqu\'à la fin du tour de table.';
    final nom = couleursArmees[e.armee!].nom;
    return switch (e.surprise.carte) {
      Carte.frappe => 'La frappe tombe quand c\'est à $nom de jouer.',
      Carte.fumigene => 'Retirez le fumigène quand c\'est à $nom de jouer.',
      _ => 'Les véhicules de $nom sont bloqués à son prochain tour.',
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Sur la table'),
      actions: [
        ValueListenableBuilder<bool>(
          valueListenable: Voix.active,
          builder: (_, active, _) => IconButton(
            tooltip: active ? 'Couper la voix' : 'Lire à voix haute',
            icon: Icon(active ? Icons.record_voice_over : Icons.voice_over_off),
            onPressed: Voix.basculer,
          ),
        ),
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
          onPressed: _recommencer,
        ),
      ],
    ),
    body: FondCarte(
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([boite, Plateau.enCases]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _But(
                boite: boite,
                onPreparer: _preparer,
                onGagne: _gagne,
                onTenir: (a) {
                  if (boite.tenirZone(a)) _victoire(a);
                },
              ),
              if (boite.enCours.isNotEmpty || boite.gardees.isNotEmpty) ...[
                const SizedBox(height: 10),
                _aRetenir(),
              ],
              const SizedBox(height: 10),
              _Grand(
                'Caisse de ravitaillement',
                '$seuilDeCaisse ou plus au dé 20, ou caisse ramassée : touche ici !',
                iconePaquet(Paquet.bonus),
                couleurPaquet(Paquet.bonus),
                () => montrerTirage(context, boite.tirer(Paquet.bonus)),
              ),
              const SizedBox(height: 10),
              _rangee([
                _Tuile(
                  Paquet.carte.nom,
                  '20 pile au dé, ou mission réussie',
                  iconePaquet(Paquet.carte),
                  couleurPaquet(Paquet.carte),
                  _tirerCarte,
                ),
                _Tuile(
                  'Mission secrète',
                  'Un défi caché pour chacun',
                  Icons.lock,
                  Teintes.encre,
                  () => ouvrirFeuille<void>(
                    context,
                    _FeuilleMissions(boite: boite, onReussie: _tirerCarte),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              _Grand(
                'Tour de table fini',
                'Tour ${boite.tour}'
                    '${boite.but == ModeVictoire.tours ? ' sur ${boite.toursMax}' : ''}. '
                    'Tout le monde a joué ? Parfois, il se passe quelque chose...',
                iconePaquet(Paquet.theatre),
                couleurPaquet(Paquet.theatre),
                _finirTour,
              ),
              const SizedBox(height: 16),
              _Vehicules(boite: boite, onTouche: _toucherVehicule),
              const SizedBox(height: 16),
              _rangee([
                _Tuile(
                  'Règles en bref',
                  'Pour se remettre dedans',
                  Icons.menu_book,
                  Teintes.danger,
                  () => _ouvrir(const EcranRegles()),
                ),
                _Tuile(
                  boite.cartes.isEmpty
                      ? 'Invente tes cartes'
                      : 'Nos cartes (${boite.cartes.length})',
                  'Elles se mélangent aux autres',
                  Icons.auto_awesome,
                  Teintes.action,
                  () => _ouvrir(EcranCartes(boite: boite)),
                ),
              ]),
              const SizedBox(height: 16),
              Text('Bruitages', style: styleTitre(18, Teintes.carton)),
              const SizedBox(height: 8),
              Row(children: [for (final b in _bruits) Expanded(child: _bruitage(b))]),
              const SizedBox(height: 16),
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
                  if ((ouvrir ?? false) && context.mounted) {
                    await montrerTirage(context, boite.tirer(Paquet.bonus));
                  }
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

  Widget _aRetenir() => Fiche(
    marge: const EdgeInsets.fromLTRB(14, 12, 8, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('À ne pas oublier', style: styleTitre(18, Teintes.danger)),
        for (final e in boite.enCours)
          _ligne(
            iconeSurprise(e.surprise),
            couleurPaquet(e.surprise.paquet),
            _rappel(e),
            e.armee == null
                ? null
                : switch (e.surprise.carte) {
                    Carte.frappe => 'Elle tombe !',
                    Carte.fumigene => 'Retiré',
                    _ => 'C\'est fait',
                  },
            () => _terminerEffet(e),
          ),
        for (final e in boite.gardees)
          _ligne(
            Icons.back_hand,
            couleurArmee(e.armee!),
            '${couleursArmees[e.armee!].nom} garde une carte.',
            'Voir',
            () => _voirGardee(e),
          ),
      ],
    ),
  );

  static Widget _ligne(
    IconData icone,
    Color teinte,
    String texte,
    String? bouton,
    VoidCallback onTap,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Icon(icone, size: 28, color: teinte),
        const SizedBox(width: 10),
        Expanded(child: Text(texte, style: const TextStyle(fontSize: 16, height: 1.25))),
        if (bouton != null)
          TextButton(
            onPressed: onTap,
            child: Text(bouton, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
      ],
    ),
  );

  static Widget _bruitage((Son, IconData, String) b) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => Sons.jouer(b.$1),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: Teintes.relief,
            child: Icon(b.$2, color: Teintes.carton),
          ),
          const SizedBox(height: 4),
          FittedBox(
            child: Text(b.$3, style: const TextStyle(color: Teintes.carton, fontSize: 14)),
          ),
        ],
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

// --- But de la partie ------------------------------------------------------------

class _But extends StatelessWidget {
  const _But({
    required this.boite,
    required this.onPreparer,
    required this.onGagne,
    required this.onTenir,
  });
  final Boite boite;
  final VoidCallback onPreparer;
  final VoidCallback onGagne;
  final ValueChanged<int> onTenir;

  @override
  Widget build(BuildContext context) => Fiche(
    marge: const EdgeInsets.fromLTRB(14, 8, 8, 8),
    child: Column(
      children: [
        Row(
          children: [
            Icon(iconeMode(boite.but), size: 30, color: Teintes.action),
            const SizedBox(width: 10),
            // Réduit plutôt que coupé en plein mot quand la police est très grande.
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(boite.but.nom, style: styleTitre(18)),
              ),
            ),
            TextButton(
              onPressed: onGagne,
              child: const Text(
                'Gagné !',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Préparer la partie',
              icon: const Icon(Icons.tune),
              onPressed: onPreparer,
            ),
          ],
        ),
        if (boite.but == ModeVictoire.zone)
          for (final a in boite.armees.toList()..sort())
            Row(
              children: [
                CircleAvatar(radius: 9, backgroundColor: couleurArmee(a)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${couleursArmees[a].nom} : ${boite.zone[a] ?? 0} sur ${boite.toursZone}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
                if ((boite.zone[a] ?? 0) > 0)
                  TextButton(onPressed: () => boite.perdreZone(a), child: const Text('Perdue')),
                TextButton(
                  key: ValueKey('zone-$a'),
                  onPressed: () => onTenir(a),
                  child: const Text('Tenue +1'),
                ),
              ],
            ),
      ],
    ),
  );
}

/// Réglages de la partie : tout tient dans une feuille, rien n'est obligatoire.
class _Preparation extends StatelessWidget {
  const _Preparation({required this.boite});
  final Boite boite;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([boite, Plateau.enCases]),
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Les armées qui jouent', style: styleTitre(20)),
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
        const SizedBox(height: 18),
        Text('Pour gagner', style: styleTitre(20)),
        const SizedBox(height: 4),
        for (final m in ModeVictoire.values)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            selected: m == boite.but,
            selectedTileColor: const Color(0xFFF6C9A6),
            selectedColor: Teintes.encre,
            leading: Icon(iconeMode(m), size: 30),
            title: Text(m.nom, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            subtitle: Text(m.detail, style: const TextStyle(fontSize: 14)),
            onTap: () => boite.choisirBut(m),
          ),
        if (boite.but == ModeVictoire.zone || boite.but == ModeVictoire.tours)
          Row(
            children: [
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  boite.but == ModeVictoire.zone ? 'Tours d\'affilée' : 'Nombre de tours',
                  style: const TextStyle(fontSize: 17),
                ),
              ),
              Compteur(
                valeur: boite.but == ModeVictoire.zone ? boite.toursZone : boite.toursMax,
                min: 2,
                max: boite.but == ModeVictoire.zone ? 6 : 20,
                onChange: boite.reglerCible,
              ),
            ],
          ),
        const SizedBox(height: 18),
        Text('On mesure avec', style: styleTitre(20)),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.straighten),
              label: Text('La réglette', style: TextStyle(fontSize: 16)),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.grid_on),
              label: Text('Les cases', style: TextStyle(fontSize: 16)),
            ),
          ],
          selected: {Plateau.enCases.value},
          onSelectionChanged: (s) => Plateau.choisir(s.single),
        ),
        const SizedBox(height: 18),
        GrosBouton('C\'est prêt', icone: Icons.check, onPressed: () => Navigator.pop(context)),
      ],
    ),
  );
}

// --- Véhicules ----------------------------------------------------------------------

class _Vehicules extends StatelessWidget {
  const _Vehicules({required this.boite, required this.onTouche});
  final Boite boite;
  final ValueChanged<VehiculeTable> onTouche;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: Text('Véhicules', style: styleTitre(18, Teintes.carton))),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Teintes.carton),
            onPressed: () => ouvrirFeuille<void>(context, _AjoutVehicule(boite: boite)),
            icon: const Icon(Icons.add_circle_outline),
            label: const Text('Ajouter', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
      for (final (i, v) in boite.vehicules.indexed)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Fiche(marge: const EdgeInsets.fromLTRB(10, 4, 8, 4), child: _ligne(i, v)),
        ),
    ],
  );

  Widget _ligne(int i, VehiculeTable v) => Row(
    children: [
      DessinVehicule(
        type: v.type,
        couleur: v.detruit ? const Color(0xFF8A8A80) : couleurArmee(v.armee),
        taille: 58,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              v.detruit ? '${v.type.nom} : détruit' : v.type.nom,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Semantics(
              label: 'Résistance ${v.type.resistance - v.degats} sur ${v.type.resistance}',
              child: Wrap(
                children: [
                  for (var k = 0; k < v.type.resistance; k++)
                    Icon(
                      k < v.type.resistance - v.degats ? Icons.favorite : Icons.favorite_border,
                      size: 20,
                      color: Teintes.danger,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      v.degats == 0
          ? IconButton(
              tooltip: 'Retirer le véhicule',
              icon: const Icon(Icons.close, color: Teintes.encreDouce),
              onPressed: () => boite.retirerVehicule(v),
            )
          : IconButton(
              tooltip: 'Annuler un dégât',
              icon: const Icon(Icons.undo, color: Teintes.encreDouce),
              onPressed: () => boite.reparerVehicule(v),
            ),
      if (!v.detruit)
        FilledButton(
          key: ValueKey('touche-$i'),
          style: FilledButton.styleFrom(
            backgroundColor: Teintes.danger,
            padding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          onPressed: () => onTouche(v),
          child: const Text('Touché', style: TextStyle(fontSize: 16)),
        ),
    ],
  );
}

class _AjoutVehicule extends StatefulWidget {
  const _AjoutVehicule({required this.boite});
  final Boite boite;

  @override
  State<_AjoutVehicule> createState() => _AjoutVehiculeState();
}

class _AjoutVehiculeState extends State<_AjoutVehicule> {
  late int _armee = (widget.boite.armees.toList()..sort()).first;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.boite,
    builder: (context, _) {
      final boite = widget.boite;
      final possible = boite.peutAjouterVehicule(_armee);
      final nombre = boite.vehicules.where((v) => v.armee == _armee).length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ajouter un véhicule', style: styleTitre(22)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in boite.armees.toList()..sort())
                _Pastille(
                  nom: couleursArmees[a].nom,
                  teinte: couleurArmee(a),
                  choisie: a == _armee,
                  onTap: () => setState(() => _armee = a),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            possible
                ? '${couleursArmees[_armee].nom} : $nombre sur ${Boite.vehiculesMax}'
                : '${couleursArmees[_armee].nom} a déjà ${Boite.vehiculesMax} véhicules.',
            style: const TextStyle(fontSize: 16),
          ),
          for (final t in TypeVehicule.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: possible,
              leading: DessinVehicule(type: t, couleur: couleurArmee(_armee), taille: 54),
              title: Text(t.nom, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              subtitle: Text('Résistance ${t.resistance}, places ${t.places}'),
              trailing: const Icon(Icons.add_circle_outline),
              onTap: () {
                Sons.jouer(Son.vehicule);
                boite.ajouterVehicule(_armee, t);
              },
            ),
          const SizedBox(height: 8),
          GrosBouton('C\'est prêt', icone: Icons.check, onPressed: () => Navigator.pop(context)),
        ],
      );
    },
  );
}

// --- Victoire ------------------------------------------------------------------------

class _Victoire extends StatelessWidget {
  const _Victoire({required this.armee});
  final int armee;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Rebond(
              sauts: 5,
              child: Figurine(classe: Classe.assaut, couleur: couleurArmee(armee), taille: 140),
            ),
            const SizedBox(height: 8),
            Text(
              '${couleursArmees[armee].nom} a gagné !',
              textAlign: TextAlign.center,
              style: styleTitre(28),
            ),
            const SizedBox(height: 18),
            GrosBouton(
              'Nouvelle partie',
              icone: Icons.replay,
              onPressed: () => Navigator.pop(context, true),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
      Positioned.fill(
        child: Confettis(couleurs: [couleurArmee(armee), Teintes.carton, Teintes.action]),
      ),
    ],
  );
}

/// Les titres des boutons grandissent peu, pour ne pas couper les mots.
TextScaler _sansCouper(BuildContext context) =>
    MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);

/// Les deux boutons les plus utilisés, impossibles à rater.
class _Grand extends StatelessWidget {
  const _Grand(this.titre, this.detail, this.icone, this.teinte, this.onTap);
  final String titre;
  final String detail;
  final IconData icone;
  final Color teinte;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: teinte,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icone, size: 64, color: Colors.white),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titre,
                    textScaler: _sansCouper(context),
                    style: styleTitre(20, Colors.white),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    detail,
                    style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.3),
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
  const _FeuilleMissions({required this.boite, required this.onReussie});
  final Boite boite;

  /// Appelé avec l'armée qui gagne une carte.
  final ValueChanged<int> onReussie;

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
              widget.onReussie(a);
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
              Navigator.pop(context);
            },
          ),
        ],
      ],
    );
  }
}
