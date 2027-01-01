import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:petits_soldats/logique/boite.dart';
import 'package:petits_soldats/logique/caserne.dart';
import 'package:petits_soldats/logique/modeles.dart';
import 'package:petits_soldats/logique/partie.dart';
import 'package:petits_soldats/logique/plateau.dart';
import 'package:petits_soldats/logique/session.dart';
import 'package:petits_soldats/logique/sons.dart';
import 'package:petits_soldats/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Partie creer({int joueurs = 2, Reglages? reglages, List<int>? equipes, int graine = 1}) =>
    Partie.nouvelle(reglages ?? Reglages(), [
      for (var i = 0; i < joueurs; i++) ConfigJoueur(couleur: i, equipe: equipes?[i] ?? i),
    ], hasard: Random(graine));

Soldat trouver(Partie p, int joueur, Classe c) =>
    p.soldatsDe(joueur).firstWhere((s) => s.classe == c);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('composition : 6 à 8 soldats dont 2 assauts, sniper et médecin conseillés', () {
    final c = ConfigJoueur(couleur: 0, equipe: 0);
    expect(c.totalSoldats, 6);
    expect(c.erreur, isNull);
    c.soldats[Classe.assaut] = 1;
    c.soldats[Classe.eclaireur] = 2;
    expect(c.erreur, contains('assaut'));
    c.soldats[Classe.assaut] = 6;
    expect(c.erreur, contains('Pas plus'));
    c.soldats[Classe.assaut] = 2;
    c.soldats[Classe.sniper] = 2;
    expect(c.erreur, isNull);
    expect(c.conseil, isNotNull);
  });

  test('frappe et fumigène : durent un tour de table complet', () {
    final p = creer(joueurs: 3);
    final j = p.joueurActif;
    j.main
      ..clear()
      ..addAll([Carte.frappe, Carte.fumigene]);
    p.poserEffet(j, Carte.frappe);
    p.poserEffet(j, Carte.fumigene);
    p.finirTour();
    p.finirTour();
    expect(p.frappesATraiter, 0);
    expect(p.effets.any((e) => e.carte == Carte.fumigene), isTrue);
    p.finirTour();
    expect(p.actif, j.index);
    expect(p.frappesATraiter, 1);
    expect(p.effets.any((e) => e.carte == Carte.fumigene), isFalse);
    final cible = p.soldatsDe(j.index).first;
    p.resoudreFrappe({cible.id});
    expect(cible.vivant, isFalse);
    expect(p.frappesATraiter, 0);
  });

  test('20 au vrai dé : une carte ; le tour seul n\'en donne pas', () {
    final p = creer();
    for (var i = 0; i < 50; i++) {
      p.finirTour();
    }
    expect(p.joueurs.every((j) => j.main.isEmpty), isTrue);
    p.gagnerCarte(p.joueurActif);
    expect(p.joueurActif.main, hasLength(1));
  });

  test('boîte : chaque paquet sort en entier avant d\'être remélangé', () {
    final b = Boite(hasard: Random(3));
    int total(Paquet p) => [for (var i = 0; i < p.sortes; i++) p.copies(i)].reduce((a, b) => a + b);
    for (final paquet in Paquet.values) {
      for (var tour = 0; tour < 3; tour++) {
        final sortis = <int, int>{};
        for (var i = 0; i < total(paquet); i++) {
          final n = b.tirer(paquet).numero;
          sortis[n] = (sortis[n] ?? 0) + 1;
        }
        expect(sortis.length, paquet.sortes);
        sortis.forEach((n, fois) => expect(fois, paquet.copies(n)));
      }
    }
    expect(b.historique, hasLength(Boite.historiqueMax));
  });

  test('coup de théâtre : rien deux fois sur trois, et pas dans les derniers tirages', () {
    final b = Boite(hasard: Random(8));
    var rien = 0;
    for (var i = 0; i < 260; i++) {
      if (b.tirer(Paquet.theatre).rien) rien++;
      expect(b.historique.any((s) => s.rien), isFalse);
    }
    expect(rien, 180);
  });

  test('coup de théâtre : un paquet de l\'ancienne version est remplacé', () async {
    SharedPreferences.setMockInitialValues({
      'boite':
          '{"paquets":{"theatre":[1,2],"bonus":[4]},"historique":[],"armees":[0,1],"missions":{}}',
    });
    final j = (await Boite.lire()).toJson();
    expect(j['paquets'], {
      'bonus': [4],
    });
    expect(j['armees'], [0, 1]);
  });

  test('cartes inventées : mélangées tout de suite, gardées, modifiées, supprimées', () async {
    final b = Boite(hasard: Random(2))..tirer(Paquet.bonus);
    CartePerso creer(Paquet? p, String nom, {int? id}) =>
        b.enregistrerCarte(id: id, paquet: p, nom: nom, texte: 'Texte de $nom', dessin: 3);
    final bottes = creer(Paquet.bonus, 'Bottes');
    List<Surprise> vider(int n) => [for (var i = 0; i < n; i++) b.tirer(Paquet.bonus)];
    // 14 cartes restantes et 3 bottes dans le paquet en cours, puis 15 + 3
    expect(vider(17).where((s) => s.nom == 'Bottes'), hasLength(3));
    expect(vider(18).where((s) => s.nom == 'Bottes'), hasLength(3));

    creer(Paquet.bonus, 'Ressorts', id: bottes.id);
    expect(b.cartes.single.nom, 'Ressorts');
    expect(b.historique.any((s) => s.nom == 'Bottes'), isFalse);

    final defi = creer(null, '');
    while (b.changerMission(0) != defi.id) {}
    expect(b.texteMission(b.missionDe(0)), defi.texte);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final relue = await Boite.lire();
    expect(jsonEncode(relue.toJson()), jsonEncode(b.toJson()));
    expect(relue.texteMission(relue.missionDe(0)), defi.texte);

    b.ranger();
    expect(b.cartes, hasLength(2));
    vider(5);
    creer(Paquet.theatre, 'Le chat', id: bottes.id);
    expect(vider(40).any((s) => s.perso != null), isFalse);
    expect([for (var i = 0; i < 27; i++) b.tirer(Paquet.theatre).nom], contains('Le chat'));
    b.missionsEnCours[0] = defi.id;
    b
      ..supprimerCarte(bottes.id)
      ..supprimerCarte(defi.id);
    expect(b.cartes, isEmpty);
    expect(b.historique.any((s) => s.perso != null), isFalse);
    expect(b.missionsEnCours, isEmpty);
  });

  test('tour de table : effets arrêtés au bon moment, rien après le dernier tour', () {
    final b = Boite(hasard: Random(4))
      ..choisirBut(ModeVictoire.tours)
      ..reglerCible(20)
      ..poser(Surprise(Paquet.carte, Carte.frappe.index), 0);
    Surprise? avant;
    for (var t = 1; t < 20; t++) {
      expect(b.tour, t);
      final r = b.finirTour();
      expect(r.finis.map((s) => s.numero), [if (avant?.dure ?? false) avant!.numero]);
      expect(b.enCours.where((e) => e.armee == null).length, r.surprise!.dure ? 1 : 0);
      avant = r.surprise;
    }
    expect(b.finirTour().surprise, isNull);
    expect(b.tour, 20);
    // La frappe attend le tour de son joueur, pas la fin du tour de table
    expect(b.enCours.single.surprise.carte, Carte.frappe);
  });

  test('table : zone, véhicules, sauvegarde et nouvelle partie', () async {
    final b = Boite(hasard: Random(4))..choisirBut(ModeVictoire.zone);
    expect([b.tenirZone(0), b.tenirZone(0)], [false, false]);
    b.perdreZone(0);
    expect([b.tenirZone(0), b.tenirZone(0), b.tenirZone(0)], [false, false, true]);
    for (var i = 0; i < 5; i++) {
      b.ajouterVehicule(3, TypeVehicule.voiture);
    }
    expect(b.vehicules, hasLength(3));
    final v = b.vehicules.first;
    expect(
      [b.toucherVehicule(v), b.toucherVehicule(v), b.toucherVehicule(v)],
      [false, true, false],
    );
    b
      ..reparerVehicule(v)
      ..garder(const Surprise(Paquet.carte, 2), 3)
      ..poser(const Surprise(Paquet.carte, 0), 0);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(jsonEncode((await Boite.lire()).toJson()), jsonEncode(b.toJson()));
    b.ranger();
    expect([b.tour, b.zone, b.gardees, b.enCours, b.vehicules.first.degats], [1, {}, [], [], 0]);
    expect(b.vehicules, hasLength(3));
    b
      ..garder(const Surprise(Paquet.carte, 2), 3)
      ..basculerArmee(1)
      ..basculerArmee(3);
    expect([b.vehicules, b.gardees], [[], []]);
  });

  test('distances en cases', () {
    addTearDown(() => Plateau.enCases.value = false);
    expect(Plateau.dire('+20 cm'), '+20 cm');
    Plateau.enCases.value = true;
    expect(Plateau.dire('+20 cm, 10 cm'), '+2 cases, 1 case');
    for (final p in Paquet.values) {
      for (var i = 0; i < p.sortes; i++) {
        expect(Surprise(p, i).texte, isNot(contains('cm')));
      }
    }
    for (final c in Classe.values) {
      expect(Plateau.dire(texteClasse(c)), isNot(contains('cm')));
    }
  });

  test('boîte : missions toutes différentes, gardées, et deux armées au moins', () {
    final b = Boite(hasard: Random(5));
    [1, 2, 4, 5].forEach(b.basculerArmee);
    for (var i = 0; i < 200; i++) {
      final avant = b.missionDe(i % 6);
      expect(b.changerMission(i % 6), isNot(avant));
      expect(b.missionsEnCours.values.toSet().length, b.missionsEnCours.length);
    }
    [0, 1, 2, 3, 4, 5].forEach(b.basculerArmee);
    expect(b.armees, hasLength(2));
    expect(b.armees, containsAll(b.missionsEnCours.keys));
  });

  test('boîte : relue à l\'identique, et neuve si la sauvegarde est abîmée', () async {
    SharedPreferences.setMockInitialValues({});
    final b = Boite(hasard: Random(1))
      ..tirer(Paquet.bonus)
      ..tirer(Paquet.theatre)
      ..missionDe(0);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(jsonEncode((await Boite.lire()).toJson()), jsonEncode(b.toJson()));
    await (await SharedPreferences.getInstance()).setString('boite', '{"paquets":3}');
    expect((await Boite.lire()).armees, {0, 3});
  });

  test('adrénaline : un tour, ou permanente selon le réglage', () {
    for (final permanente in [true, false]) {
      final p = creer(reglages: Reglages(adrenalinePermanente: permanente));
      final s = trouver(p, p.actif, Classe.eclaireur);
      p.donnerBonus(s, Bonus.adrenaline);
      expect(p.deplacement(s), 6);
      p.finirTour();
      expect(p.deplacement(s), permanente ? 6 : 4);
    }
  });

  test('zone : tours d\'affilée', () {
    final p = creer(reglages: Reglages(mode: ModeVictoire.zone, toursZone: 2));
    final j = p.joueurActif;
    p.finirTour(tientZone: true);
    p.finirTour();
    p.finirTour();
    expect(j.toursZone, 0);
    p.finirTour();
    p.finirTour(tientZone: true);
    p.finirTour();
    p.finirTour(tientZone: true);
    expect(p.gagnant, j.equipe);
  });

  test('tours limités : égalité puis victoire au nombre', () {
    for (final perte in [false, true]) {
      final p = creer(reglages: Reglages(mode: ModeVictoire.tours, toursMax: 2));
      if (perte) p.soldatsDe(0).first.vivant = false;
      for (var i = 0; i < 4; i++) {
        expect(p.terminee, isFalse);
        p.finirTour();
      }
      expect(p.terminee, isTrue);
      expect(p.gagnant, perte ? 1 : null);
    }
  });

  test('sauvegarde : aller-retour identique en milieu de partie', () {
    final p = creer(joueurs: 4);
    p.donnerBonus(p.soldats.first, Bonus.lunette);
    p.joueurActif.main.add(Carte.frappe);
    p.poserEffet(p.joueurActif, Carte.frappe);
    p.finirTour();
    final texte = jsonEncode(p.toJson());
    expect(jsonEncode(Partie.fromJson(jsonDecode(texte) as Json).toJson()), texte);
  });

  test('le gilet absorbe une touche, la suivante élimine', () {
    final p = creer();
    final s = p.soldats.first;
    p.donnerBonus(s, Bonus.gilet);
    p.toucher(s);
    expect(s.vivant, isTrue);
    expect(s.bonus, isNull);
    p.toucher(s);
    expect(s.vivant, isFalse);
    p.ranimer(s);
    expect(s.vivant, isTrue);
  });

  test('la lunette dure, le bonus disparaît avec le soldat', () {
    final p = creer();
    final s = trouver(p, 0, Classe.sniper);
    p.donnerBonus(s, Bonus.lunette);
    p.finirTour();
    p.finirTour();
    expect(p.portee(s), 6);
    p.toucher(s);
    p.ranimer(s);
    expect(p.portee(s), 4);
  });

  test('véhicule détruit : explosion à régler avant de conclure', () {
    final p = creer();
    final ennemi = 1 - p.actif;
    for (final s in p.soldatsDe(ennemi).skip(1)) {
      p.toucher(s);
    }
    final v = p.vehiculesDe(ennemi).first;
    p.toucherVehicule(v);
    expect(p.explosionsATraiter, isEmpty);
    p.toucherVehicule(v);
    expect(p.explosionsATraiter, [v.id]);
    expect(p.terminee, isFalse);
    p.resoudreExplosion({p.soldatsDe(ennemi).first.id});
    expect(p.gagnant, 1 - ennemi);
  });

  test('anciennes couleurs grise et violette : remplacées sans rien casser', () async {
    SharedPreferences.setMockInitialValues({});
    expect(couleursArmees.length, nombreArmees);
    await Stockage.ecrireConfig(Reglages(), [
      for (final c in [5, 0, 4]) ConfigJoueur(couleur: c, equipe: 0),
    ]);
    final (_, joueurs) = (await Stockage.lireConfig())!;
    expect([for (final j in joueurs) j.couleur], [1, 0, 2]);

    final b = Boite()
      ..basculerArmee(4)
      ..basculerArmee(5)
      ..basculerArmee(0)
      ..basculerArmee(3)
      ..missionDe(5);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('boite', jsonEncode(b.toJson()));
    final relue = await Boite.lire();
    expect(relue.armees.every((a) => a < nombreArmees), isTrue);
    expect(relue.armees.length, 2);
    expect(relue.missionsEnCours, isEmpty);
  });

  test('bidon : tout le monde peut y passer, et la sauvegarde le retient', () {
    final p = creer()..exploserBidon();
    final relue = Partie.fromJson(jsonDecode(jsonEncode(p.toJson())) as Json);
    expect(relue.bidonATraiter, isTrue);
    relue.resoudreBidon({for (final s in relue.soldats) s.id});
    expect(relue.bidonATraiter, isFalse);
    expect([relue.terminee, relue.gagnant], [true, null]);

    // Un véhicule à sa dernière vie explose à cause du bidon
    final v = p.vehicules.first;
    for (var i = 1; i < v.type.resistance; i++) {
      p.toucherVehicule(v);
    }
    p.resoudreBidon({}, {v.id});
    expect(p.explosionsATraiter, [v.id]);
  });

  test('bazooka : au choix dans l\'escouade, absent des anciennes sauvegardes', () {
    final c = ConfigJoueur(couleur: 0, equipe: 0);
    expect([c.totalSoldats, c.soldats[Classe.bazooka], c.erreur], [6, 0, null]);
    final j = jsonDecode(jsonEncode(c.toJson())) as Json;
    (j['soldats'] as Json).remove('bazooka');
    expect(ConfigJoueur.fromJson(j).totalSoldats, 6);
  });

  test('radio brouillée : pendant le tour de la cible, puis terminée', () {
    final p = creer();
    final j = p.joueurActif;
    final cible = p.joueurs[1 - j.index];
    j.main.add(Carte.radio);
    p.brouillerRadio(j, cible);
    p.finirTour();
    expect(cible.radioBrouillee, isTrue);
    p.finirTour();
    expect(cible.radioBrouillee, isFalse);
  });

  test('embuscade : seulement pendant le tour adverse', () {
    final p = creer();
    final moi = p.joueurActif;
    expect(p.carteJouable(moi, Carte.embuscade), isFalse);
    p.finirTour();
    expect(p.carteJouable(moi, Carte.embuscade), isTrue);
  });

  test('équipes : on continue tant qu\'un allié est debout, joueur éliminé sauté', () {
    final p = creer(joueurs: 4, equipes: [0, 1, 0, 1], reglages: Reglages(enEquipes: true));
    final suivant = (p.actif + 1) % 4;
    for (final s in p.soldatsDe(suivant)) {
      p.toucher(s);
    }
    expect(p.terminee, isFalse);
    p.finirTour();
    expect(p.actif, (suivant + 1) % 4);
    for (final s in p.soldatsDe((suivant + 2) % 4)) {
      p.toucher(s);
    }
    expect(p.terminee, isTrue);
  });

  test('parties jouées au hasard : se terminent toujours sans incohérence', () {
    for (var graine = 0; graine < 200; graine++) {
      final alea = Random(graine);
      final p = creer(joueurs: 2 + graine % 3, graine: graine);
      Soldat auHasard() {
        final v = p.soldats.where((s) => s.vivant).toList();
        return v[alea.nextInt(v.length)];
      }

      var etapes = 0;
      while (!p.terminee && etapes++ < 3000) {
        if (p.explosionsATraiter.isNotEmpty) {
          p.resoudreExplosion({auHasard().id});
        } else if (p.frappesATraiter > 0) {
          p.resoudreFrappe({auHasard().id});
        } else {
          switch (alea.nextInt(6)) {
            case 0:
              p.donnerBonus(auHasard(), Bonus.values[alea.nextInt(5)]);
            case 1:
              p.toucherVehicule(p.vehicules[alea.nextInt(p.vehicules.length)]);
            case 2 when p.joueurActif.main.contains(Carte.frappe):
              p.poserEffet(p.joueurActif, Carte.frappe);
            case 3 || 4:
              p.toucher(auHasard());
            default:
              p.finirTour();
              expect(p.soldatsDe(p.actif).any((s) => s.vivant), isTrue);
          }
        }
      }
      expect(p.terminee, isTrue, reason: 'graine $graine');
      expect(p.soldats.any((s) => !s.vivant && s.bonus != null), isFalse);
    }
  });

  test('annuler ne permet pas de rejouer la caisse ni la carte', () {
    for (var graine = 0; graine < 30; graine++) {
      final p = creer(graine: graine);
      final avant = jsonEncode(p.toJson());
      p.finirTour();
      final q = Partie.fromJson(jsonDecode(avant) as Json)..finirTour();
      expect(q.bonusAuHasard(), p.bonusAuHasard());
      p.gagnerCarte(p.joueurActif);
      q.gagnerCarte(q.joueurActif);
      expect(q.joueurActif.main, p.joueurActif.main);
    }
  });

  test('mission : récompense, nouveau défi, un seul échange par tour', () {
    final p = creer();
    final j = p.joueurActif;
    final cartes = j.main.length;
    final premiere = j.mission;
    p.changerMission(j);
    final deuxieme = j.mission;
    expect(deuxieme, isNot(premiere));
    p.changerMission(j);
    expect(j.mission, deuxieme);
    p.reussirMission(j);
    expect(j.missionsReussies, 1);
    expect(j.main.length, cartes + 1);
    expect(j.mission, isNot(deuxieme));
    expect(p.sons, contains(Son.mission));
  });

  test('missions de véhicule : jamais pour qui n\'en a plus', () {
    for (var graine = 0; graine < 60; graine++) {
      final p = creer(graine: graine);
      final j = p.joueurActif;
      p.vehiculesDe(j.index).first.resistance = 0;
      p.reussirMission(j);
      expect(missions[j.mission!].vehicule, isFalse);
    }
  });

  test('ancienne sauvegarde sans missions ni étoiles : toujours lisible', () {
    final j = jsonDecode(jsonEncode(creer().toJson())) as Json;
    j
      ..remove('graine')
      ..remove('toursJoues');
    (j['reglages'] as Json).remove('missions');
    for (final e in j['joueurs'] as List) {
      (e as Json)
        ..remove('mission')
        ..remove('missionsReussies')
        ..remove('missionChangee');
    }
    for (final e in j['soldats'] as List) {
      (e as Json).remove('etoiles');
    }
    final p = Partie.fromJson(j)..finirTour();
    expect(p.joueurActif.mission, isNull);
  });

  group('caserne', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Partie finie(int graine) {
      final p = creer(graine: graine);
      for (final s in p.soldatsDe(1)) {
        p.toucher(s);
      }
      return p;
    }

    test('étoiles gardées, jamais comptées deux fois pour la même partie', () async {
      final p = finie(1);
      p.soldatsDe(0).first.surnom = 'Rambo';
      final c = await Caserne.lire();
      c.recompenser(p);
      c.recompenser(p);
      await c.ecrire();
      final relue = await Caserne.lire();
      final q = creer(graine: 2);
      relue.equiper(q);
      expect(q.soldatsDe(0).first.etoiles, 2);
      expect(q.soldatsDe(0).first.surnom, 'Rambo');
      expect(q.soldatsDe(1).first.etoiles, 0);
      relue.recompenser(finie(2));
      expect(relue.dossier(q, q.soldatsDe(0).first).etoiles, 4);
    });

    test('grades', () {
      expect(Grade.pour(0), Grade.recrue);
      expect(Grade.pour(6), Grade.caporal);
      expect(Grade.pour(500), Grade.general);
      expect(Grade.general.suivant, isNull);
    });
  });

  test('énumération des équipes', () {
    expect(enumerer(['Léo']), 'Léo');
    expect(enumerer(['Léo', 'Emma', 'Papa']), 'Léo, Emma et Papa');
  });
}
