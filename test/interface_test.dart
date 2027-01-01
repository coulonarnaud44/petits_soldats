import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petits_soldats/composants/animations.dart';
import 'package:petits_soldats/composants/tirage.dart';
import 'package:petits_soldats/ecrans/jeu.dart';
import 'package:petits_soldats/ecrans/regles.dart';
import 'package:petits_soldats/ecrans/table.dart';
import 'package:petits_soldats/logique/modeles.dart';
import 'package:petits_soldats/logique/partie.dart';
import 'package:petits_soldats/logique/boite.dart';
import 'package:petits_soldats/logique/caserne.dart';
import 'package:petits_soldats/logique/session.dart';
import 'package:petits_soldats/logique/plateau.dart';
import 'package:petits_soldats/logique/sons.dart';
import 'package:petits_soldats/logique/voix.dart';
import 'package:petits_soldats/main.dart';
import 'package:petits_soldats/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'outils/police_roboto.dart';

final _capture = GlobalKey();

/// Image de l'écran dans build/captures, seulement si CAPTURES est défini.
Future<void> photo(WidgetTester t, String nom) async {
  if (!Platform.environment.containsKey('CAPTURES')) return;
  await t.runAsync(() async {
    final b = _capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await b.toImage(pixelRatio: 2);
    final octets = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/captures/$nom.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(octets!.buffer.asUint8List());
  });
}

Future<void> lancer(WidgetTester t, Widget appli) async {
  t.view.physicalSize = const Size(360, 640);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(key: _capture, child: appli));
  await t.pumpAndSettle();
}

Future<void> toucher(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

/// Retrouve [f] n'importe où dans la liste de l'écran, en repartant du haut.
Future<void> chercher(WidgetTester t, Finder f) async {
  await t.drag(find.byType(ListView).first, const Offset(0, 3000));
  await t.pumpAndSettle();
  await t.scrollUntilVisible(f, 120, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
}

/// Tout tient à l'écran : rien à faire défiler.
void sansDefiler(WidgetTester t) =>
    expect(t.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent, 0);

/// Touche une tuile repérée par sa clé, en faisant défiler si besoin.
Future<void> viser(WidgetTester t, String cle) async {
  final f = find.byKey(ValueKey(cle));
  await t.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).first);
  await toucher(t, f);
}

Future<Session> ouvrirPartie(
  WidgetTester t, {
  int joueurs = 2,
  Reglages? reglages,
  void Function(Partie)? avant,
}) async {
  final p = Partie.nouvelle(reglages ?? Reglages(), [
    for (var i = 0; i < joueurs; i++)
      ConfigJoueur(nom: ['Léo', 'Emma', 'Papa', 'Maman'][i], couleur: i, equipe: i % 2),
  ])..prendreLaMain();
  avant?.call(p);
  final session = Session(p);
  await lancer(
    t,
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: creerTheme(),
      home: EcranJeu(session: session),
    ),
  );
  return session;
}

void main() {
  setUpAll(chargerPoliceRoboto);
  final joues = <Son>[];
  final lus = <String>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    joues.clear();
    Sons.lecteur = (s) async => joues.add(s);
    lus.clear();
    Voix.lecteur = (t) async => lus.add(t);
    Plateau.enCases.value = false;
  });

  testWidgets('de l\'accueil au premier tir, puis reprise de la partie à jour', (t) async {
    await lancer(t, const PetitsSoldats());
    await photo(t, '01_accueil');
    await toucher(t, find.text('Règles en bref'));
    await photo(t, '02_regles');
    await toucher(t, find.text('Chiffres'));
    await photo(t, '02b_chiffres');
    await toucher(t, find.text('Détails'));
    await t.drag(find.byType(ListView), const Offset(0, -2600));
    await t.pumpAndSettle();
    await photo(t, '02c_details');
    await t.pageBack();
    await t.pumpAndSettle();

    await toucher(t, find.text('Partie suivie'));
    await t.enterText(find.byType(TextField).first, 'Léo');
    await toucher(t, find.byTooltip('Plus'));
    await photo(t, '03_joueurs');
    await toucher(t, find.text('Suivant'));
    await toucher(t, find.text('Tenir la zone'));
    await photo(t, '04_mission');
    await toucher(t, find.text('Suivant'));
    expect(find.text('Escouade de Léo'), findsOneWidget);
    await photo(t, '05_escouade');
    // Retirer un soldat : 5 soldats, l'étape est bloquée
    await toucher(t, find.byTooltip('Moins'));
    expect(find.text('Il faut au moins 6 soldats.'), findsOneWidget);
    await toucher(t, find.byTooltip('Plus'));
    await toucher(t, find.text('Suivant'));
    await toucher(t, find.text('Suivant'));
    await toucher(t, find.text('Commencer la partie'));
    await photo(t, '06_passage');
    await toucher(t, find.textContaining('Moins de 15'));
    await photo(t, '08_tour');
    await toucher(t, find.text('Fin du tour'));
    await toucher(t, find.text('Oui'));
    expect(find.textContaining('Moins de 15'), findsOneWidget);

    await t.pageBack();
    await t.pumpAndSettle();
    final p = (await Stockage.lirePartie())!;
    expect(p.passage, isTrue);
    await toucher(t, find.textContaining('Reprendre'));
    expect(find.text('À toi, ${p.joueurActif.nom} !'), findsOneWidget);
  });

  testWidgets('20 au vrai dé : caisse pour un soldat, puis carte', (t) async {
    final session = await ouvrirPartie(t, avant: (p) => p.passage = true);
    final bonus = session.partie.bonusAuHasard();
    await toucher(t, find.textContaining('20 : une caisse'));
    await photo(t, '09_caisse');
    expect(find.text(bonus.nom), findsOneWidget);
    // Fermer sans choisir de soldat : rien n'est perdu, même caisse ensuite
    await toucher(t, find.text('Compris !'));
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    expect(session.partie.passage, isTrue);
    await toucher(t, find.textContaining('20 : une caisse'));
    expect(find.text(bonus.nom), findsOneWidget);
    await toucher(t, find.text('Compris !'));
    await photo(t, '09b_pour_qui');
    final id = session.partie.soldatsDe(session.partie.actif).first.id;
    await toucher(t, find.byKey(ValueKey('pour-$id')));
    expect(session.partie.soldats[id].bonus, bonus);
    expect(find.text(session.partie.joueurActif.main.single.nom), findsOneWidget);
    await toucher(t, find.text('Compris !'));
    expect(find.text('Fin du tour'), findsOneWidget);
  });

  testWidgets('sur la table : caisse animée, mission cachée, derniers tirages', (t) async {
    await lancer(t, const PetitsSoldats());
    await toucher(t, find.text('Jouer sur la table'));
    await photo(t, '30_table');
    // Pendant l'animation, le résultat reste caché
    await t.tap(find.text('Caisse de ravitaillement'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await photo(t, '31_caisse_tremble');
    await t.pump(const Duration(milliseconds: 900));
    await photo(t, '32_defilement');
    expect(find.text('Compris !'), findsNothing);
    await t.pump(const Duration(milliseconds: 1500));
    await t.pump(const Duration(milliseconds: 900));
    await photo(t, '33_bonus');
    expect(joues, [Son.de, Son.caisse]);
    await t.pumpAndSettle();
    final sortie = (await Boite.lire()).historique.single;
    expect(find.text(sortie.nom), findsWidgets);
    await toucher(t, find.text('Compris !'));

    expect(lus, [sortie.aLire]);

    // Un toucher saute l'animation
    await t.tap(find.text('Caisse de ravitaillement'));
    await t.pump(const Duration(milliseconds: 100));
    await t.tapAt(const Offset(180, 320));
    await t.pump();
    await t.pump();
    expect(find.text('Compris !'), findsOneWidget);
    await t.pumpAndSettle();
    await toucher(t, find.text('Compris !'));

    await toucher(t, find.text('Mission secrète'));
    await toucher(t, find.text('Vert foncé'));
    final texte = missions[(await Boite.lire()).missionsEnCours[0]!].texte;
    await photo(t, '35_mission_cachee');
    expect(find.text(texte), findsNothing);
    final doigt = await t.startGesture(t.getCenter(find.byKey(const ValueKey('secret'))));
    await t.pump();
    await photo(t, '36_mission_lue');
    expect(find.text(texte), findsOneWidget);
    await doigt.up();
    await t.pumpAndSettle();
    expect(find.text(texte), findsNothing);
    await toucher(t, find.text('Mission réussie !'));
    expect(find.text('Carte événement'), findsWidgets);
    await photo(t, '37_carte');
    // L'armée est déjà connue : pas de question
    final garde = find.text('Je la garde');
    await toucher(t, garde.evaluate().isEmpty ? find.text('Compris !') : garde);
    expect((await Boite.lire()).gardees.single.armee, 0);

    // Deux caisses de suite peuvent donner le même bonus
    final ancien = find.widgetWithText(ListTile, sortie.nom).first;
    await chercher(t, find.text('Derniers tirages'));
    await photo(t, '38_bas');
    lus.clear();
    await toucher(t, ancien);
    expect(lus, isEmpty);
    await toucher(t, find.text('Écouter'));
    expect(lus, [sortie.aLire]);
    await toucher(t, find.text('Compris !'));
    expect((await Boite.lire()).historique, hasLength(3));
  });

  /// Ouvre la table avec une boîte préparée.
  Future<Boite> table(WidgetTester t, [void Function(Boite)? avant]) async {
    final b = Boite(hasard: Random(2));
    avant?.call(b);
    await lancer(
      t,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: creerTheme(),
        home: EcranTable(boite: b),
      ),
    );
    return b;
  }

  testWidgets('tour de table : rappels annoncés, frappe qui tombe, carte gardée jouée', (t) async {
    final b = await table(t, (b) {
      b
        ..poser(Surprise(Paquet.carte, Carte.frappe.index), 0)
        ..garder(Surprise(Paquet.carte, Carte.radio.index), 3)
        ..enCours.add((armee: null, surprise: Surprise(Paquet.theatre, Theatre.brouillard.index)));
    });
    await photo(t, '60_rappels');
    await chercher(t, find.text('Tour de table fini'));
    await toucher(t, find.text('Tour de table fini'));
    await photo(t, '61_n_oubliez_pas');
    expect(find.textContaining('Brouillard : c\'est fini.'), findsOneWidget);
    expect(lus.single, contains('La frappe tombe quand c\'est à Vert foncé de jouer.'));
    await toucher(t, find.text('On continue'));
    await toucher(t, find.text('Compris !'));
    expect(b.tour, 2);

    await chercher(t, find.text('Elle tombe !'));
    await toucher(t, find.text('Elle tombe !'));
    expect(joues.last, Son.frappe);
    await toucher(t, find.text('Voir'));
    await toucher(t, find.text('Je la joue'));
    // Une seule autre armée : la cible est évidente
    expect(b.gardees, isEmpty);
    expect(b.enCours.firstWhere((e) => e.armee != null).armee, 0);
    expect(find.textContaining('Les véhicules de Vert foncé sont bloqués'), findsOneWidget);
    await toucher(t, find.text('C\'est fait'));
    expect(b.enCours.where((e) => e.armee != null), isEmpty);
  });

  testWidgets('carte événement : à qui, puis gardée', (t) async {
    final b = await table(t);
    await toucher(t, find.text('Carte événement'));
    final garde = find.text('Je la garde');
    await toucher(t, garde.evaluate().isEmpty ? find.text('Compris !') : garde);
    await photo(t, '62_a_qui');
    await toucher(t, find.text('Rouge foncé'));
    expect(b.gardees.single.armee, 3);
    await chercher(t, find.text('Rouge foncé garde une carte.'));
    expect(find.text('Rouge foncé garde une carte.'), findsOneWidget);
  });

  testWidgets('préparation, zone tenue jusqu\'à la victoire, nouvelle partie', (t) async {
    final b = await table(t);
    await toucher(t, find.byTooltip('Préparer la partie'));
    await toucher(t, find.text('Tenir la zone'));
    await photo(t, '63_preparation');
    await toucher(t, find.byTooltip('Moins'));
    await toucher(t, find.text('Les cases'));
    await toucher(t, find.text('C\'est prêt'));
    expect([b.toursZone, Plateau.enCases.value], [2, true]);
    await toucher(t, find.byKey(const ValueKey('zone-0')));
    expect(find.text('Vert foncé : 1 sur 2'), findsOneWidget);
    await photo(t, '64_zone');
    await t.tap(find.byKey(const ValueKey('zone-0')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    await photo(t, '65_victoire');
    await t.pumpAndSettle();
    expect(find.text('Vert foncé a gagné !'), findsOneWidget);
    expect(lus.last, contains('vert foncé'));
    await toucher(t, find.text('Nouvelle partie'));
    await toucher(t, find.text('C\'est prêt'));
    expect(b.zone, isEmpty);
  });

  testWidgets('véhicules : ajout, dégâts, explosion, erreur corrigée', (t) async {
    final b = await table(t);
    await chercher(t, find.text('Ajouter'));
    await toucher(t, find.text('Ajouter'));
    await toucher(t, find.text('Blindé'));
    await toucher(t, find.byKey(const ValueKey('armee-Rouge foncé')));
    await toucher(t, find.text('Moto'));
    await photo(t, '66_ajout_vehicule');
    await toucher(t, find.text('C\'est prêt'));
    await toucher(t, find.byKey(const ValueKey('touche-0')));
    expect(b.vehicules.first.degats, 1);
    await photo(t, '67_vehicules');
    await toucher(t, find.byKey(const ValueKey('touche-1')));
    expect(joues.last, Son.explosion);
    await photo(t, '68_boum');
    await toucher(t, find.text('Compris !'));
    expect(find.text('Moto : détruit'), findsOneWidget);
    await toucher(t, find.byTooltip('Annuler un dégât').last);
    expect(find.text('Moto : détruit'), findsNothing);
    await toucher(t, find.byTooltip('Retirer le véhicule'));
    expect(b.vehicules.single.type, TypeVehicule.blinde);
  });

  testWidgets('tours limités : le dernier tour demande le gagnant', (t) async {
    await table(t, (b) {
      b
        ..choisirBut(ModeVictoire.tours)
        ..reglerCible(2)
        ..tour = 2;
    });
    await chercher(t, find.text('Tour de table fini'));
    await toucher(t, find.text('Tour de table fini'));
    expect(find.textContaining('Dernier tour fini !'), findsOneWidget);
    await toucher(t, find.text('Rouge foncé'));
    expect(find.text('Rouge foncé a gagné !'), findsOneWidget);
    await toucher(t, find.text('Fermer'));
  });

  testWidgets('inventer une carte, la tirer, la modifier, la supprimer', (t) async {
    await lancer(t, const PetitsSoldats());
    await toucher(t, find.text('Jouer sur la table'));
    await t.scrollUntilVisible(
      find.text('Invente tes cartes'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await toucher(t, find.text('Invente tes cartes'));
    await photo(t, '50_cartes_vide');
    await toucher(t, find.text('Créer une carte'));
    expect(find.text('Il manque le nom'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('nom')), 'Bottes à ressort');
    await t.pump();
    expect(find.text('Il manque le texte'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('texte')), 'Saute par-dessus un mur.');
    await t.pumpAndSettle();
    await photo(t, '51_formulaire');
    await toucher(t, find.byKey(const ValueKey('dessin-3')));
    await photo(t, '52_dessins');
    await toucher(t, find.text('Garder cette carte'));
    await photo(t, '53_carte_finie');
    expect(find.text('Compris !'), findsOneWidget);
    await toucher(t, find.text('Compris !'));

    // Une mission ne demande que le défi
    await toucher(t, find.text('Créer une carte'));
    await toucher(t, find.text('Mission secrète'));
    expect(find.byKey(const ValueKey('nom')), findsNothing);
    expect(find.text('Son dessin'), findsNothing);
    await t.enterText(find.byKey(const ValueKey('texte')), 'Mets un soldat sous une chaise.');
    await t.pump();
    await photo(t, '54_mission');
    await toucher(t, find.text('Garder cette carte'));
    await photo(t, '55_liste');
    expect((await Boite.lire()).cartes, hasLength(2));

    // Quitter sans garder demande confirmation
    await toucher(t, find.text('Bottes à ressort'));
    await t.enterText(find.byKey(const ValueKey('nom')), 'Autre');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Quitter sans garder ?'), findsOneWidget);
    await toucher(t, find.text('Quitter'));
    expect(find.text('Bottes à ressort'), findsOneWidget);

    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Nos cartes (2)'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, 1500));
    await t.pumpAndSettle();
    for (var i = 0; i < 40 && find.text('Saute par-dessus un mur.').evaluate().isEmpty; i++) {
      if (i > 0) await toucher(t, find.text('Compris !'));
      await toucher(t, find.text('Caisse de ravitaillement'));
    }
    expect(find.text('Saute par-dessus un mur.'), findsOneWidget);
    await toucher(t, find.text('Compris !'));
    await t.scrollUntilVisible(
      find.text('Nos cartes (2)'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await toucher(t, find.text('Nos cartes (2)'));
    await toucher(t, find.text('Bottes à ressort'));
    await toucher(t, find.byTooltip('Supprimer la carte'));
    await toucher(t, find.text('Supprimer'));
    expect((await Boite.lire()).cartes, hasLength(1));
  });

  testWidgets('coup de théâtre sans effet : annoncé sobrement', (t) async {
    await lancer(
      t,
      MaterialApp(
        theme: creerTheme(),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => montrerTirage(c, Surprise(Paquet.theatre, Theatre.calme.index)),
            child: const Text('Tirer'),
          ),
        ),
      ),
    );
    await toucher(t, find.text('Tirer'));
    await photo(t, '42_rien');
    expect(find.text('Rien à signaler'), findsOneWidget);
    expect(find.byType(Confettis), findsNothing);
    expect(joues, [Son.de]);
  });

  testWidgets('sur la table : premier joueur, dé de secours, nouvelle partie', (t) async {
    await lancer(t, const PetitsSoldats());
    await toucher(t, find.text('Jouer sur la table'));
    await toucher(t, find.byTooltip('Préparer la partie'));
    await toucher(t, find.byKey(const ValueKey('armee-Vert clair')));
    await toucher(t, find.text('C\'est prêt'));
    await t.scrollUntilVisible(
      find.text('Dé perdu ? Lance celui-ci'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await toucher(t, find.text('Qui commence ?'));
    expect(find.textContaining('commence !'), findsOneWidget);
    await photo(t, '39_premier');
    await toucher(t, find.text('Fermer'));
    await toucher(t, find.text('Dé perdu ? Lance celui-ci'));
    for (var i = 0; i < 200 && find.text('Ouvrir la caisse').evaluate().isEmpty; i++) {
      expect(find.text('Pas de caisse cette fois.'), findsOneWidget);
      await toucher(t, find.text('Relancer'));
    }
    await photo(t, '40_de');
    await toucher(t, find.text('Ouvrir la caisse'));
    await toucher(t, find.text('Compris !'));
    await toucher(t, find.byTooltip('Nouvelle partie'));
    await toucher(t, find.text('C\'est parti'));
    await toucher(t, find.text('C\'est prêt'));
    final b = await Boite.lire();
    expect(b.historique, isEmpty);
    expect(b.armees, {0, 3, 2});
  });

  testWidgets('ennemi touché en deux touchers, annulation, retour en jeu', (t) async {
    final session = await ouvrirPartie(t);
    final autre = 1 - session.partie.actif;
    final cible = session.partie.soldatsDe(autre).first.id;
    await photo(t, '10_tour');
    sansDefiler(t);
    await viser(t, 'soldat-$cible');
    await photo(t, '11_fiche');
    await toucher(t, find.text('Éliminé').last);
    expect(session.partie.vivantsEquipe(autre), 5);
    await photo(t, '12_apres');
    await toucher(t, find.byTooltip('Annuler la dernière action'));
    expect(session.partie.vivantsEquipe(autre), 6);
    await viser(t, 'soldat-$cible');
    await toucher(t, find.text('Éliminé').last);
    await viser(t, 'soldat-$cible');
    await toucher(t, find.text('Remettre en jeu'));
    expect(session.partie.vivantsEquipe(autre), 6);
  });

  testWidgets('caisse, bonus utilisé, surnom', (t) async {
    final session = await ouvrirPartie(t);
    final id = session.partie.soldatsDe(session.partie.actif).first.id;
    await viser(t, 'mien-$id');
    final bonus = session.partie.bonusAuHasard();
    await toucher(t, find.text('Caisse ramassée'));
    await toucher(t, find.text('Compris !'));
    expect(session.partie.soldats[id].bonus, bonus);
    await viser(t, 'mien-$id');
    await photo(t, '13_bonus');
    await toucher(t, find.text('Bonus utilisé'));
    expect(session.partie.soldats[id].bonus, isNull);
    await viser(t, 'mien-$id');
    await toucher(t, find.byTooltip('Donner un surnom'));
    await t.enterText(find.byType(TextField), 'Rambo');
    await toucher(t, find.text('Valider'));
    expect(find.bySemanticsLabel(RegExp('^1. Rambo')), findsOneWidget);
  });

  testWidgets('véhicule touché jusqu\'à l\'explosion', (t) async {
    final session = await ouvrirPartie(t);
    final autre = 1 - session.partie.actif;
    final v = session.partie.vehiculesDe(autre).first.id;
    await viser(t, 'vehicule-$v');
    await toucher(t, find.text('Touché'));
    await viser(t, 'vehicule-$v');
    await photo(t, '14_vehicule');
    await toucher(t, find.text('Touché : il explose !'));
    expect(find.text('Boum !'), findsOneWidget);
    sansDefiler(t);
    await viser(t, 'soldat-${session.partie.soldatsDe(autre).first.id}');
    await photo(t, '15_explosion');
    await toucher(t, find.text('Valider : 1 touché'));
    expect(session.partie.vivantsEquipe(autre), 5);
  });

  testWidgets('explosion à quatre armées : tout le monde visible sans défiler', (t) async {
    final session = await ouvrirPartie(t, joueurs: 4);
    session.agir((p) {
      p
        ..toucher(p.soldats[1])
        ..toucher(p.soldats[8]);
      final v = p.vehicules.first;
      while (!v.detruit) {
        p.toucherVehicule(v);
      }
    });
    await t.pumpAndSettle();
    sansDefiler(t);
    for (final id in [0, 2, 7]) {
      await t.tap(find.byKey(ValueKey('soldat-$id')));
    }
    await t.pumpAndSettle();
    await photo(t, '18_explosion_quatre');
    await toucher(t, find.text('Valider : 3 touchés'));
    expect([0, 2, 7].any((id) => session.partie.soldats[id].vivant), isFalse);
    expect(find.text('3 éliminés : Léo 2, Emma 1'), findsOneWidget);
    await photo(t, '18b_apres_explosion');
  });

  testWidgets('bidon d\'essence : élimine aussi l\'équipe qui a tiré', (t) async {
    final session = await ouvrirPartie(t);
    final moi = session.partie.actif;
    await toucher(t, find.text('Bidon : boum !'));
    sansDefiler(t);
    expect(joues.last, Son.explosion);
    for (final j in [moi, 1 - moi]) {
      await toucher(t, find.byKey(ValueKey('soldat-${session.partie.soldatsDe(j).first.id}')));
    }
    final v = session.partie.vehiculesDe(moi).first;
    await toucher(t, find.byKey(ValueKey('vehicule-${v.id}')));
    await photo(t, '18c_bidon');
    await toucher(t, find.text('Valider : 3 touchés'));
    expect(session.partie.vehicules[v.id].resistance, v.type.resistance - 1);
    expect(
      [
        for (final e in [0, 1]) session.partie.vivantsEquipe(e),
      ],
      [5, 5],
    );
    expect(find.text('Fin du tour'), findsOneWidget);
  });

  testWidgets('cartes : frappe, puis embuscade pendant le tour adverse', (t) async {
    final session = await ouvrirPartie(
      t,
      avant: (p) {
        p.joueurActif.main
          ..clear()
          ..addAll([Carte.frappe, Carte.embuscade]);
        p.joueurs[1 - p.actif].main
          ..clear()
          ..add(Carte.embuscade);
      },
    );
    final p = session.partie;
    await toucher(t, find.text('Cartes (2)'));
    await toucher(t, find.text('Jouer'));
    expect(p.effets.single.carte, Carte.frappe);
    final bouton = find.widgetWithText(TextButton, 'Cartes (1)');
    await t.scrollUntilVisible(bouton, 150, scrollable: find.byType(Scrollable).first);
    await toucher(t, bouton);
    await toucher(t, find.text('Voir mes cartes'));
    await toucher(t, find.text('Jouer'));
    expect(p.joueurs[1 - p.actif].main, isEmpty);
    session.agir(
      (p) => p
        ..finirTour()
        ..finirTour()
        ..prendreLaMain(),
    );
    await t.pumpAndSettle();
    expect(find.text('La frappe tombe !'), findsOneWidget);
    await toucher(t, find.text('Personne n\'est touché'));
    expect(find.text('Fin du tour'), findsOneWidget);
  });

  testWidgets('drapeau ramené : écran de victoire', (t) async {
    await ouvrirPartie(
      t,
      joueurs: 4,
      reglages: Reglages(mode: ModeVictoire.drapeau, enEquipes: true),
    );
    await photo(t, '16_quatre_joueurs');
    await toucher(t, find.text('J\'ai ramené le drapeau !'));
    await toucher(t, find.text('Oui, gagné !'));
    expect(find.textContaining('Victoire d'), findsOneWidget);
    await photo(t, '17_victoire');
  });

  testWidgets('mission, bruitages, victoire, grades puis caserne', (t) async {
    final session = await ouvrirPartie(t);
    await toucher(t, find.text('Ma mission secrète'));
    await photo(t, '19_mission');
    await toucher(t, find.text('Mission réussie !'));
    expect(joues, contains(Son.mission));
    await toucher(t, find.text('Compris !'));
    final moi = session.partie.actif;
    session.agir((p) {
      for (final s in p.soldatsDe(1 - p.actif)) {
        p.toucher(s);
      }
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 1300));
    await photo(t, '20_victoire_confettis');
    expect(joues.last, Son.victoire);
    await t.pumpAndSettle();
    expect(find.text('Montée en grade'), findsOneWidget);
    await t.ensureVisible(find.text('Revanche'));
    await t.pumpAndSettle();
    await photo(t, '21_grades');
    final c = await Caserne.lire();
    expect(c.dossier(session.partie, session.partie.soldatsDe(moi).first).etoiles, 3);

    await t.pumpWidget(const SizedBox());
    await lancer(t, const PetitsSoldats());
    await toucher(t, find.text('La caserne'));
    await photo(t, '22_caserne');
    await toucher(t, find.byTooltip('Dissoudre l\'armée'));
    await toucher(t, find.text('Dissoudre'));
    expect((await Caserne.lire()).armees.length, 1);
  });

  testWidgets('nom : vidé en entrant, gardé si on ressort sans écrire, doublon refusé', (t) async {
    await lancer(t, const PetitsSoldats());
    await toucher(t, find.text('Partie suivie'));
    final champs = find.byType(TextField);
    await t.tap(champs.first);
    await t.enterText(champs.first, 'Léo');
    await t.tap(champs.first);
    await t.pumpAndSettle();
    expect(find.text('Léo'), findsOneWidget);
    await t.tap(champs.last);
    await t.pumpAndSettle();
    await t.tap(champs.first);
    await t.pumpAndSettle();
    expect(find.text('Léo'), findsNothing);
    await t.tap(champs.last);
    await t.pumpAndSettle();
    expect(find.text('Léo'), findsOneWidget);
    await t.enterText(champs.last, 'léo');
    await t.pumpAndSettle();
    expect(find.text('Deux joueurs ont le même nom.'), findsOneWidget);
  });

  testWidgets('grands caractères : rien ne déborde', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await lancer(t, const PetitsSoldats());
    await photo(t, '23_accueil_grand');
    await toucher(t, find.text('Partie suivie'));
    await toucher(t, find.text('Suivant'));
    await toucher(t, find.text('Suivant'));
    await photo(t, '24_escouade_grand');
    await toucher(t, find.text('Suivant'));
    await toucher(t, find.text('Commencer la partie'));
    await toucher(t, find.textContaining('Moins de 15'));
    await photo(t, '25_tour_grand');
    await t.drag(find.byType(ListView), const Offset(0, -900));
    await t.pumpAndSettle();

    await t.pumpWidget(const SizedBox());
    await lancer(t, const PetitsSoldats());
    await toucher(t, find.text('Jouer sur la table'));
    await photo(t, '41_table_grand');
    for (final n in ['Caisse de ravitaillement', 'Tour de table fini']) {
      await t.scrollUntilVisible(find.text(n), 100, scrollable: find.byType(Scrollable).first);
      await toucher(t, find.text(n));
      await toucher(t, find.text('Compris !'));
    }
    await t.scrollUntilVisible(
      find.text('Invente tes cartes'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await toucher(t, find.text('Invente tes cartes'));
    await toucher(t, find.text('Créer une carte'));
    await photo(t, '56_formulaire_grand');
    await t.pumpWidget(const SizedBox());
    await lancer(t, const MaterialApp(home: EcranRegles()));
    for (final n in ['Chiffres', 'Détails']) {
      await toucher(t, find.text(n));
      await t.drag(find.byType(ListView), const Offset(0, -1500));
      await t.pumpAndSettle();
    }
  });
}
