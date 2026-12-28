import 'package:flutter/material.dart';

import '../composants/communs.dart';
import '../composants/figurine.dart';
import '../logique/caserne.dart';
import '../logique/modeles.dart';
import '../logique/partie.dart';
import '../logique/session.dart';
import '../theme.dart';
import 'jeu.dart';

/// Lance une partie à la place de l'écran actuel, avec les soldats de la caserne.
Future<void> demarrerPartie(
  BuildContext context,
  Reglages reglages,
  List<ConfigJoueur> joueurs,
) async {
  final navigateur = Navigator.of(context);
  final partie = Partie.nouvelle(reglages, joueurs);
  (await Caserne.lire()).equiper(partie);
  await Stockage.ecrireConfig(reglages, joueurs);
  await Stockage.ecrirePartie(partie);
  if (!navigateur.mounted) return;
  await navigateur.pushReplacement(
    MaterialPageRoute<void>(builder: (_) => EcranJeu(session: Session(partie))),
  );
}

/// Préparation en étapes : joueurs, mission, puis une escouade par joueur.
class EcranPreparation extends StatefulWidget {
  const EcranPreparation({super.key});

  @override
  State<EcranPreparation> createState() => _EcranPreparationState();
}

class _EcranPreparationState extends State<EcranPreparation> {
  static const _joueursMax = 4;

  Reglages _reglages = Reglages();
  final List<ConfigJoueur> _joueurs = [
    ConfigJoueur(couleur: 0, equipe: 0),
    ConfigJoueur(couleur: 1, equipe: 1),
  ];
  final List<TextEditingController> _noms = List.generate(
    _joueursMax,
    (_) => TextEditingController(),
  );

  /// Nom présent quand on est entré dans le champ.
  String _nomAvant = '';

  // Le champ se vide quand on y entre, pas à chaque toucher : sinon déplacer le
  // curseur effacerait ce qu'on vient d'écrire. Ressorti vide, il garde son nom.
  late final List<FocusNode> _focus = List.generate(_joueursMax, (i) {
    final noeud = FocusNode();
    noeud.addListener(() {
      if (!mounted || i >= _joueurs.length) return;
      setState(() {
        if (noeud.hasFocus) {
          _nomAvant = _joueurs[i].nom;
          _joueurs[i].nom = '';
        } else if (_joueurs[i].nom.trim().isEmpty) {
          _joueurs[i].nom = _nomAvant;
        }
        _noms[i].text = _joueurs[i].nom;
      });
    });
    return noeud;
  });
  bool _pret = false;
  int _etape = 0;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    for (final n in _noms) {
      n.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _charger() async {
    final config = await Stockage.lireConfig();
    if (!mounted) return;
    setState(() {
      if (config != null) {
        _reglages = config.$1;
        _joueurs
          ..clear()
          ..addAll(config.$2);
        for (final (i, j) in _joueurs.indexed) {
          _noms[i].text = j.nom;
        }
      }
      _pret = true;
    });
  }

  String _nom(int i) => _joueurs[i].nom.trim().isEmpty ? 'Joueur ${i + 1}' : _joueurs[i].nom.trim();

  void _changerNombre(int n) => setState(() {
    while (_joueurs.length > n) {
      _joueurs.removeLast();
      _noms[_joueurs.length].clear();
    }
    while (_joueurs.length < n) {
      final prises = {for (final j in _joueurs) j.couleur};
      _joueurs.add(
        ConfigJoueur(
          couleur: List.generate(
            couleursArmees.length,
            (i) => i,
          ).firstWhere((c) => !prises.contains(c)),
          equipe: _joueurs.length % 2,
        ),
      );
    }
    if (n < 3) _reglages.enEquipes = false;
  });

  /// Message qui bloque l'étape en cours, ou `null`.
  String? get _blocage {
    final noms = {for (final (i, _) in _joueurs.indexed) _nom(i).toLowerCase()};
    if (_etape == 0 && noms.length < _joueurs.length) return 'Deux joueurs ont le même nom.';

    if (_etape == 0 && _reglages.enEquipes && {for (final j in _joueurs) j.equipe}.length < 2) {
      return 'Il faut au moins un joueur dans chaque équipe.';
    }
    return _etape >= 2 ? _joueurs[_etape - 2].erreur : null;
  }

  void _reculer() => setState(() => _etape--);

  Future<void> _avancer() async {
    FocusScope.of(context).unfocus();
    if (_etape < _joueurs.length + 1) {
      setState(() => _etape++);
      return;
    }
    await demarrerPartie(context, _reglages, _joueurs);
  }

  @override
  Widget build(BuildContext context) {
    final titre = switch (_etape) {
      0 => 'Les joueurs',
      1 => 'La mission',
      _ => 'Escouade ${deNom(_nom(_etape - 2))}',
    };
    final blocage = _blocage;
    return PopScope(
      canPop: _etape == 0,
      onPopInvokedWithResult: (parti, _) {
        if (!parti) _reculer();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(titre)),
        body: FondCarte(
          child: !_pret
              ? const SizedBox()
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        key: ValueKey(_etape),
                        padding: const EdgeInsets.all(12),
                        children: switch (_etape) {
                          0 => _etapeJoueurs(),
                          1 => _etapeMission(),
                          _ => _etapeEscouade(_joueurs[_etape - 2]),
                        },
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (blocage != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  blocage,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFFFFC9A3),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            GrosBouton(
                              _etape == _joueurs.length + 1 ? 'Commencer la partie' : 'Suivant',
                              onPressed: blocage == null ? _avancer : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // --- Étape 1 : joueurs ---------------------------------------------------

  List<Widget> _etapeJoueurs() => [
    Fiche(
      marge: const EdgeInsets.fromLTRB(16, 6, 6, 6),
      child: Row(
        children: [
          const Expanded(child: Text('Nombre de joueurs', style: _libelle)),
          Compteur(valeur: _joueurs.length, min: 2, max: _joueursMax, onChange: _changerNombre),
        ],
      ),
    ),
    if (_joueurs.length > 2) ...[
      const SizedBox(height: 12),
      Fiche(
        marge: EdgeInsets.zero,
        child: SwitchListTile(
          title: const Text('Jouer en équipes', style: _libelle),
          value: _reglages.enEquipes,
          onChanged: (v) => setState(() => _reglages.enEquipes = v),
        ),
      ),
    ],
    for (final (i, j) in _joueurs.indexed) ...[
      const SizedBox(height: 12),
      Fiche(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Figurine(classe: Classe.assaut, couleur: couleurArmee(j.couleur), taille: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _noms[i],
                    focusNode: _focus[i],
                    maxLength: 14,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Nom',
                      hintText: 'Joueur ${i + 1}',
                      counterText: '',
                    ),
                    onChanged: (v) => setState(() => j.nom = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (c, armee) in couleursArmees.indexed)
                  _pastille(j, c, armee.nom, armee.teinte),
              ],
            ),
            if (_reglages.enEquipes) ...[
              const SizedBox(height: 10),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Équipe A')),
                  ButtonSegment(value: 1, label: Text('Équipe B')),
                ],
                selected: {j.equipe},
                onSelectionChanged: (s) => setState(() => j.equipe = s.first),
              ),
            ],
          ],
        ),
      ),
    ],
  ];

  Widget _pastille(ConfigJoueur j, int couleur, String nom, Color teinte) {
    final choisie = j.couleur == couleur;
    final prise = !choisie && _joueurs.any((a) => a.couleur == couleur);
    return Semantics(
      label: 'Couleur $nom',
      button: true,
      selected: choisie,
      enabled: !prise,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: prise ? null : () => setState(() => j.couleur = couleur),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: prise ? teinte.withValues(alpha: 0.2) : teinte,
              border: choisie ? Border.all(color: Teintes.encre, width: 3) : null,
            ),
            child: choisie ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
          ),
        ),
      ),
    );
  }

  // --- Étape 2 : mission ---------------------------------------------------

  List<Widget> _etapeMission() => [
    Fiche(
      marge: const EdgeInsets.symmetric(vertical: 8),
      child: RadioGroup<ModeVictoire>(
        groupValue: _reglages.mode,
        onChanged: (m) => setState(() => _reglages.mode = m!),
        child: Column(
          children: [
            for (final m in ModeVictoire.values)
              RadioListTile<ModeVictoire>(
                value: m,
                title: Text(m.nom, style: _libelle),
                subtitle: Text(m.detail, style: _detail),
                secondary: Icon(iconeMode(m), color: Teintes.table),
              ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 12),
    Fiche(
      marge: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          if (_reglages.mode == ModeVictoire.zone)
            _reglage(
              'Tours à tenir',
              null,
              _reglages.toursZone,
              2,
              6,
              1,
              '',
              (v) => _reglages.toursZone = v,
            ),
          if (_reglages.mode == ModeVictoire.tours)
            _reglage(
              'Nombre de tours',
              null,
              _reglages.toursMax,
              3,
              30,
              1,
              '',
              (v) => _reglages.toursMax = v,
            ),
          _reglage(
            '1 point sur la table',
            'Pour les déplacements et les tirs',
            _reglages.cmParPoint,
            5,
            30,
            5,
            ' cm',
            (v) => _reglages.cmParPoint = v,
          ),
          SwitchListTile(
            title: const Text('Cartes événements', style: _libelle),
            subtitle: const Text(
              'Dé 20 à chaque tour : une carte si plus de $seuilDeCarte',
              style: _detail,
            ),
            value: _reglages.avecCartes,
            onChanged: (v) => setState(() => _reglages.avecCartes = v),
          ),
          SwitchListTile(
            title: const Text('Missions secrètes', style: _libelle),
            subtitle: const Text('Un défi caché pour chaque joueur', style: _detail),
            value: _reglages.avecMissions,
            onChanged: (v) => setState(() => _reglages.avecMissions = v),
          ),
          SwitchListTile(
            title: const Text('Adrénaline permanente', style: _libelle),
            subtitle: const Text('Sinon, elle ne dure que le tour', style: _detail),
            value: _reglages.adrenalinePermanente,
            onChanged: (v) => setState(() => _reglages.adrenalinePermanente = v),
          ),
        ],
      ),
    ),
  ];

  Widget _reglage(
    String titre,
    String? detail,
    int valeur,
    int min,
    int max,
    int pas,
    String unite,
    void Function(int) change,
  ) => Padding(
    padding: const EdgeInsets.only(left: 16, right: 4),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titre, style: _libelle),
              if (detail != null) Text(detail, style: _detail),
            ],
          ),
        ),
        Compteur(
          valeur: valeur,
          min: min,
          max: max,
          pas: pas,
          unite: unite,
          onChange: (v) => setState(() => change(v)),
        ),
      ],
    ),
  );

  // --- Étape 3 : escouade --------------------------------------------------

  List<Widget> _etapeEscouade(ConfigJoueur j) => [
    Fiche(
      marge: const EdgeInsets.fromLTRB(12, 14, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text('${j.totalSoldats} soldats', style: styleTitre(22)),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text('Entre 6 et 8, dont au moins 2 d\'assaut', style: _detail),
          ),
          if (j.conseil != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 4),
              child: Text(
                j.conseil!,
                style: const TextStyle(
                  fontSize: 14,
                  color: Teintes.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          for (final c in Classe.values)
            _choix(
              Figurine(classe: c, couleur: couleurArmee(j.couleur), taille: 54),
              c.nom,
              'Dépl. ${c.deplacement}, portée ${c.portee}, dégâts ${c.degats}',
              j.soldats[c]!,
              j.totalSoldats < ConfigJoueur.soldatsMax,
              (v) => j.soldats[c] = v,
            ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    Fiche(
      marge: const EdgeInsets.fromLTRB(12, 14, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              j.totalVehicules == 0
                  ? 'Aucun véhicule'
                  : '${j.totalVehicules} véhicule${j.totalVehicules > 1 ? 's' : ''}',
              style: styleTitre(22),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text('3 au maximum', style: _detail),
          ),
          for (final t in TypeVehicule.values)
            _choix(
              DessinVehicule(type: t, couleur: couleurArmee(j.couleur), taille: 54),
              t.nom,
              'Dépl. ${t.deplacement}, résist. ${t.resistance}, places ${t.places}',
              j.vehicules[t]!,
              j.totalVehicules < ConfigJoueur.vehiculesMax,
              (v) => j.vehicules[t] = v,
            ),
        ],
      ),
    ),
  ];

  Widget _choix(
    Widget image,
    String nom,
    String detail,
    int valeur,
    bool plusPossible,
    void Function(int) change,
  ) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        image,
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nom, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(detail, style: _detail),
            ],
          ),
        ),
        Compteur(
          valeur: valeur,
          max: plusPossible ? 99 : valeur,
          onChange: (v) => setState(() => change(v)),
        ),
      ],
    ),
  );

  static const _libelle = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
  static const _detail = TextStyle(fontSize: 14, color: Teintes.encreDouce);
}
