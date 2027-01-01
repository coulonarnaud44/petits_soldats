import 'package:flutter/material.dart';

import '../composants/animations.dart';
import '../composants/communs.dart';
import '../composants/figurine.dart';
import '../logique/boite.dart';
import '../logique/modeles.dart';
import '../logique/partie.dart';
import '../logique/session.dart';
import '../logique/sons.dart';
import '../theme.dart';
import 'caserne.dart';
import 'jeu.dart';
import 'preparation.dart';
import 'regles.dart';
import 'table.dart';

/// Prévient l'accueil quand on y revient, quel que soit le chemin suivi.
final suiviEcrans = RouteObserver<ModalRoute<void>>();

class EcranAccueil extends StatefulWidget {
  const EcranAccueil({super.key});

  @override
  State<EcranAccueil> createState() => _EcranAccueilState();
}

class _EcranAccueilState extends State<EcranAccueil> with RouteAware {
  static const _bruits = [
    Son.carte,
    Son.touche,
    Son.vehicule,
    Son.explosion,
    Son.frappe,
    Son.retour,
  ];

  Partie? _enCours;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    suiviEcrans.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void dispose() {
    suiviEcrans.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() => _charger();

  Future<void> _charger() async {
    final p = await Stockage.lirePartie();
    if (mounted) setState(() => _enCours = p == null || p.terminee ? null : p);
  }

  Future<void> _ouvrir(Widget ecran) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ecran));

  Future<void> _table() async {
    final boite = await Boite.lire();
    if (mounted) await _ouvrir(EcranTable(boite: boite));
  }

  Future<void> _nouvelle() async {
    if (_enCours != null &&
        !await confirmer(
          context,
          'Nouvelle partie ?',
          'La partie en cours sera remplacée quand la nouvelle commencera.',
          'Continuer',
        )) {
      return;
    }
    if (mounted) await _ouvrir(const EcranPreparation());
  }

  @override
  Widget build(BuildContext context) {
    final p = _enCours;
    return Scaffold(
      body: FondCarte(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: ValueListenableBuilder<bool>(
                              valueListenable: Sons.actifs,
                              builder: (_, actifs, _) => IconButton(
                                tooltip: actifs ? 'Couper le son' : 'Remettre le son',
                                color: Teintes.carton,
                                iconSize: 28,
                                icon: Icon(actifs ? Icons.volume_up : Icons.volume_off),
                                onPressed: Sons.basculer,
                              ),
                            ),
                          ),
                          FittedBox(
                            child: Text(
                              'Petits\nSoldats',
                              textAlign: TextAlign.center,
                              style: styleTitre(54, Teintes.carton),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '& véhicules',
                            style: TextStyle(color: Teintes.cartonSombre, fontSize: 20),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: FittedBox(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final (i, classe) in Classe.values.indexed)
                                Rebond(
                                  auDepart: false,
                                  // Chaque figurine a son bruit quand on la touche
                                  onTap: () => Sons.jouer(_bruits[i]),
                                  child: Figurine(
                                    classe: classe,
                                    couleur: couleurArmee(i),
                                    taille: 88,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Column(
                        children: [
                          GrosBouton(
                            'Jouer sur la table',
                            icone: Icons.inventory_2,
                            onPressed: _table,
                          ),
                          const SizedBox(height: 12),
                          GrosBouton(
                            'Règles en bref',
                            icone: Icons.menu_book,
                            couleur: Teintes.carton,
                            onPressed: () => _ouvrir(const EcranRegles()),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Avec l\'appli qui compte tout',
                            style: TextStyle(color: Teintes.cartonSombre, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          if (p != null) ...[
                            GrosBouton(
                              'Reprendre : tour ${p.tour}, à ${p.joueurActif.nom}',
                              icone: Icons.play_arrow,
                              couleur: Teintes.carton,
                              onPressed: () => _ouvrir(EcranJeu(session: Session(p))),
                            ),
                            const SizedBox(height: 12),
                          ],
                          GrosBouton(
                            'Partie suivie',
                            icone: Icons.add,
                            couleur: Teintes.carton,
                            onPressed: _nouvelle,
                          ),
                          const SizedBox(height: 12),
                          GrosBouton(
                            'La caserne',
                            icone: Icons.military_tech,
                            couleur: Teintes.carton,
                            onPressed: () => _ouvrir(const EcranCaserne()),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
