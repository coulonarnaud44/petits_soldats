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
      await ouvrirPartie(
        t,
        avant: (p) {
          while ((p.deCarte! > 15) != gagne) {
            p.finirTour();
          }
          p.passage = true;
        },
      );
      expect(find.text('Pas de carte cette fois.'), findsNothing);
      await toucher(t, find.text('Lancer le dé'));
      await photo(t, gagne ? '09_de_gagne' : '09_de_perdu');
      expect(find.text('Pas de carte cette fois.'), gagne ? findsNothing : findsOneWidget);
      expect(find.text('C\'est parti'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('ennemi touché en deux touchers, annulation, retour en jeu', (t) async {
    final session = await ouvrirPartie(t);
    final autre = 1 - session.partie.actif;
    final cible = session.partie.soldatsDe(autre).first.id;
    await photo(t, '10_tour');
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
    await toucher(t, find.text('Caisse ramassée'));
    await toucher(t, find.text('Munitions perforantes'));
    expect(session.partie.soldats[id].bonus, Bonus.munitions);
    await viser(t, 'mien-$id');
    await photo(t, '13_bonus');
    await toucher(t, find.text('Bonus utilisé'));
    expect(session.partie.soldats[id].bonus, isNull);
    await viser(t, 'mien-$id');
    await toucher(t, find.byTooltip('Donner un surnom'));
    await t.enterText(find.byType(TextField), 'Rambo');
    await toucher(t, find.text('Valider'));
    expect(find.text('1. Rambo'), findsOneWidget);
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
    await viser(t, 'soldat-${session.partie.soldatsDe(autre).first.id}');
    await photo(t, '15_explosion');
    await toucher(t, find.text('Valider : 1 touché'));
    expect(session.partie.vivantsEquipe(autre), 5);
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
}
