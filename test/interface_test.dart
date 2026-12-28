import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petits_soldats/ecrans/jeu.dart';
import 'package:petits_soldats/logique/modeles.dart';
import 'package:petits_soldats/logique/partie.dart';
import 'package:petits_soldats/logique/session.dart';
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

Future<Session> ouvrirPartie(WidgetTester t,
    {int joueurs = 2, Reglages? reglages, void Function(Partie)? avant}) async {
  final p = Partie.nouvelle(reglages ?? Reglages(), [
    for (var i = 0; i < joueurs; i++)
      ConfigJoueur(nom: ['Léo', 'Emma', 'Papa', 'Maman'][i], couleur: i, equipe: i % 2),
  ])
    ..prendreLaMain();
  avant?.call(p);
  final session = Session(p);
  await lancer(t, MaterialApp(debugShowCheckedModeBanner: false, theme: creerTheme(), home: EcranJeu(session: session)));
  return session;
}

void main() {
  setUpAll(chargerPoliceRoboto);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('de l\'accueil au premier tir, puis reprise de la partie à jour', (t) async {
    await lancer(t, const PetitsSoldats());
    await photo(t, '01_accueil');
    await toucher(t, find.text('Règles du jeu'));
    await photo(t, '02_regles');
    await t.drag(find.byType(ListView), const Offset(0, -2600));
    await t.pumpAndSettle();
    await photo(t, '02b_regles');
    await t.pageBack();
    await t.pumpAndSettle();

    await toucher(t, find.text('Nouvelle partie'));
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
    await toucher(t, find.text('Lancer le dé'));
    await photo(t, '07_carte');
    await toucher(t, find.text('C\'est parti'));
    await photo(t, '08_tour');
    await toucher(t, find.text('Fin du tour'));
    await toucher(t, find.text('Oui'));
    expect(find.text('Lancer le dé'), findsOneWidget);

    await t.pageBack();
    await t.pumpAndSettle();
    final p = (await Stockage.lirePartie())!;
    expect(p.passage, isTrue);
    await toucher(t, find.textContaining('Reprendre'));
    expect(find.text('À toi, ${p.joueurActif.nom} !'), findsOneWidget);
  });

  testWidgets('dé du début de tour : carte au-dessus de 15, sinon rien', (t) async {
    for (final gagne in [true, false]) {
      await ouvrirPartie(t, avant: (p) {
        while ((p.deCarte! > 15) != gagne) {
          p.finirTour();
        }
        p.passage = true;
      });
      expect(find.text('Pas de carte cette fois.'), findsNothing);
      await toucher(t, find.text('Lancer le dé'));
      await photo(t, gagne ? '09_de_gagne' : '09_de_perdu');
      expect(find.text('Pas de carte cette fois.'), gagne ? findsNothing : findsOneWidget);
      expect(find.text('C\'est parti'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('soldat : tir, annonce, annulation', (t) async {
    final session = await ouvrirPartie(t);
    final p = session.partie;
    final sniper = p.soldatsDe(p.actif).firstWhere((s) => s.classe == Classe.sniper);
    await toucher(t, find.byKey(ValueKey('mien-${sniper.id}')));
    await photo(t, '10_fiche_soldat');
    await toucher(t, find.text('Tirer'));
    final cibles = p.ciblesSoldats(p.joueurActif.equipe);
    await toucher(t, find.byKey(ValueKey('soldat-${cibles[0].id}')));
    await toucher(t, find.byKey(ValueKey('soldat-${cibles[1].id}')));
    // Troisième cible refusée : 2 dégâts seulement
    await toucher(t, find.byKey(ValueKey('soldat-${cibles[2].id}')));
    await photo(t, '11_tir');
    await toucher(t, find.text('Feu !'));
    expect(session.partie.vivantsEquipe(1 - p.actif), 4);
    await photo(t, '12_apres_tir');
    await toucher(t, find.byTooltip('Annuler la dernière action'));
    expect(session.partie.vivantsEquipe(1 - p.actif), 6);
  });

  testWidgets('véhicule détruit : passagers désignés d\'office', (t) async {
    late int vehicule;
    final session = await ouvrirPartie(t, avant: (p) {
      final v = p.vehiculesDe(1 - p.actif).first;
      vehicule = v.id;
      p.soldatsDe(1 - p.actif).first.vehicule = v.id;
    });
    final p = session.partie;
    final sniper = p.soldatsDe(p.actif).firstWhere((s) => s.classe == Classe.sniper);
    await toucher(t, find.byKey(ValueKey('mien-${sniper.id}')));
    await toucher(t, find.text('Tirer'));
    await toucher(t, find.byKey(ValueKey('vehicule-$vehicule')));
    await toucher(t, find.byKey(ValueKey('vehicule-$vehicule')));
    await toucher(t, find.text('Feu !'));
    await photo(t, '13_explosion');
    await toucher(t, find.text('Valider : 1 touché'));
    expect(session.partie.vivantsEquipe(1 - p.actif), 5);
  });

  testWidgets('monter, rouler, foncer, caisse', (t) async {
    final session = await ouvrirPartie(t);
    final p = session.partie;
    final e = p.soldatsDe(p.actif).first;
    await toucher(t, find.byKey(ValueKey('mien-${e.id}')));
    await toucher(t, find.text('Ramasser une caisse'));
    await photo(t, '14_caisse');
    await toucher(t, find.text('Lunette de visée'));
    expect(p.portee(e), 3);
    await toucher(t, find.text('Monter : Voiture'));
    expect(e.vehicule, isNotNull);
    await t.tapAt(const Offset(180, 20));
    await t.pumpAndSettle();
    await toucher(t, find.text('Voiture'));
    await photo(t, '15_vehicule');
    await toucher(t, find.text('Foncer sur un ennemi'));
    final cible = p.ciblesSoldats(p.joueurActif.equipe).first;
    await toucher(t, find.byKey(ValueKey('soldat-${cible.id}')));
    expect(cible.vivant, isFalse);
  });

  testWidgets('cartes : frappe, puis embuscade pendant le tour adverse', (t) async {
    final session = await ouvrirPartie(t, avant: (p) {
      p.joueurActif.main
        ..clear()
        ..addAll([Carte.frappe, Carte.embuscade]);
      p.joueurs[1 - p.actif].main
        ..clear()
        ..add(Carte.embuscade);
    });
    final p = session.partie;
    await toucher(t, find.text('Cartes (2)'));
    await photo(t, '16_cartes');
    await toucher(t, find.text('Jouer'));
    expect(p.effets.single.carte, Carte.frappe);
    ScaffoldMessenger.of(t.element(find.byType(EcranJeu))).clearSnackBars();
    await t.pumpAndSettle();
    await photo(t, '17_frappe_annoncee');

    // L'adversaire sort son embuscade pendant mon tour
    final autre = 1 - p.actif;
    await t.scrollUntilVisible(find.widgetWithText(TextButton, 'Cartes (1)'), 200,
        scrollable: find.byType(Scrollable).first);
    await toucher(t, find.widgetWithText(TextButton, 'Cartes (1)'));
    await toucher(t, find.text('Voir mes cartes'));
    await toucher(t, find.text('Jouer'));
    await toucher(t, find.byKey(ValueKey('soldat-${p.soldatsDe(autre).first.id}')));
    expect(find.text('Embuscade !'), findsOneWidget);
    final cible = p.soldatsDe(p.actif).first;
    await toucher(t, find.byKey(ValueKey('soldat-${cible.id}')));
    await toucher(t, find.text('Feu !'));
    expect(cible.vivant, isFalse);
    expect(p.joueurs[autre].main, isEmpty);

    session.agir((p) => p
      ..finirTour()
      ..finirTour()
      ..prendreLaMain());
    await t.pumpAndSettle();
    expect(find.text('La frappe tombe !'), findsOneWidget);
    await toucher(t, find.text('Personne n\'est touché'));
    expect(find.text('Fin du tour'), findsOneWidget);
  });

  testWidgets('drapeau ramené : écran de victoire', (t) async {
    final session = await ouvrirPartie(t,
        joueurs: 4, reglages: Reglages(mode: ModeVictoire.drapeau, enEquipes: true), avant: (p) {
      final s = p.soldatsDe(p.actif).first;
      p.tirer(s, surSoldats: {p.ciblesSoldats(p.joueurActif.equipe).first.id: 1});
    });
    await photo(t, '18_quatre_joueurs');
    final p = session.partie;
    await toucher(t, find.byKey(ValueKey('mien-${p.soldatsDe(p.actif).first.id}')));
    await toucher(t, find.textContaining('Prendre le drapeau'));
    await photo(t, '19_drapeau');
    await toucher(t, find.text('Drapeau ramené au camp !'));
    expect(find.textContaining('Victoire d'), findsOneWidget);
    await photo(t, '20_victoire');
  });
}
