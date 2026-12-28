import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:petits_soldats/logique/modeles.dart';
import 'package:petits_soldats/logique/partie.dart';

Partie creer({int joueurs = 2, Reglages? reglages, List<int>? equipes, int graine = 1}) =>
    Partie.nouvelle(
      reglages ?? Reglages(),
      [
        for (var i = 0; i < joueurs; i++)
          ConfigJoueur(couleur: i, equipe: equipes?[i] ?? i),
      ],
      hasard: Random(graine),
    );

Soldat trouver(Partie p, int joueur, Classe c) =>
    p.soldatsDe(joueur).firstWhere((s) => s.classe == c);

void main() {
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

  test('dégâts : assaut à courte portée, munitions doublées puis consommées', () {
    final p = creer();
    final s = trouver(p, p.actif, Classe.assaut);
    expect(p.degats(s), 1);
    expect(p.degats(s, courte: true), 2);
    p.donnerBonus(s, Bonus.munitions);
    expect(p.degats(s, courte: true, doubler: true), 4);
    p.tirer(s, doubler: true);
    expect(s.bonus, isNull);
    expect(p.peutTirer(s), isFalse);
  });

  test('un tir trop fort est refusé', () {
    final p = creer();
    final s = trouver(p, p.actif, Classe.eclaireur);
    final cibles = p.ciblesSoldats(p.joueurActif.equipe);
    p.tirer(s, surSoldats: {cibles[0].id: 1, cibles[1].id: 1});
    expect(cibles[0].vivant && cibles[1].vivant, isTrue);
    expect(s.aTire, isFalse);
  });

  test('le gilet absorbe une mort, le second impact élimine', () {
    final p = creer();
    final sniper = trouver(p, p.actif, Classe.sniper);
    final cible = p.ciblesSoldats(p.joueurActif.equipe).first;
    p.donnerBonus(cible, Bonus.gilet);
    p.tirer(sniper, surSoldats: {cible.id: 2});
    expect(cible.vivant, isFalse);
    expect(sniper.eliminations, 1);

    final q = creer();
    final c2 = q.ciblesSoldats(q.joueurActif.equipe).first;
    q.donnerBonus(c2, Bonus.gilet);
    q.tirer(trouver(q, q.actif, Classe.eclaireur), surSoldats: {c2.id: 1});
    expect(c2.vivant, isTrue);
    expect(c2.bonus, isNull);
  });

  test('sniper : bouger ou tirer, jamais les deux', () {
    final p = creer();
    final s = trouver(p, p.actif, Classe.sniper);
    p.deplacer(s);
    expect(p.peutTirer(s), isFalse);
    final q = creer();
    final t = trouver(q, q.actif, Classe.sniper);
    q.tirer(t);
    expect(q.peutBouger(t), isFalse);
    expect(q.peutMonter(t), isFalse);
  });

  test('portée : lunette et hauteur se cumulent', () {
    final p = creer();
    final s = trouver(p, p.actif, Classe.sniper);
    p.donnerBonus(s, Bonus.lunette);
    s.enHauteur = true;
    expect(p.portee(s), 8);
  });

  test('médecin : un soin par tour, pas de tir', () {
    final p = creer();
    final m = trouver(p, p.actif, Classe.medecin);
    expect(p.peutTirer(m), isFalse);
    final morts = p.soldatsDe(p.actif).where((s) => s != m).take(2).toList();
    for (final s in morts) {
      s.vivant = false;
    }
    p.soigner(m, morts[0]);
    p.soigner(m, morts[1]);
    expect(morts[0].vivant, isTrue);
    expect(morts[1].vivant, isFalse);
  });

  test('seul l\'éclaireur monte et descend dans le même tour ; passager protégé', () {
    final p = creer();
    final v = p.vehiculesDe(p.actif).first;
    final e = trouver(p, p.actif, Classe.eclaireur);
    final a = trouver(p, p.actif, Classe.assaut);
    p.monter(e, v);
    p.monter(a, v);
    expect(p.peutTirer(a), isFalse);
    expect(p.ciblesSoldats(1 - p.actif), isNot(contains(a)));
    expect(p.peutDescendre(e), isTrue);
    expect(p.peutDescendre(a), isFalse);
    p.monter(trouver(p, p.actif, Classe.mitrailleur), v);
    p.monter(trouver(p, p.actif, Classe.medecin), v);
    expect(p.occupants(v).length, v.type.places);
  });

  test('véhicule détruit : explosion à régler avant de conclure', () {
    final p = creer();
    final ennemi = 1 - p.actif;
    final v = p.vehiculesDe(ennemi).first;
    for (final s in p.soldatsDe(ennemi).skip(1)) {
      s.vivant = false;
    }
    final passager = p.soldatsDe(ennemi).first..vehicule = v.id;
    p.tirer(trouver(p, p.actif, Classe.sniper), surVehicules: {v.id: 2});
    expect(v.detruit, isTrue);
    expect(p.explosionsATraiter, [v.id]);
    expect(p.terminee, isFalse);
    p.resoudreExplosion({passager.id});
    expect(p.terminee, isTrue);
    expect(p.gagnant, 1 - ennemi);
  });

  test('bélier : choc au tour suivant seulement', () {
    final p = creer();
    final v = p.vehiculesDe(p.actif).first;
    final cible = p.ciblesSoldats(p.joueurActif.equipe).first;
    p.foncer(v, cible);
    expect(cible.vivant, isFalse);
    expect(v.deplacement, v.type.deplacement);
    p.finirTour();
    p.finirTour();
    expect(v.deplacement, v.type.deplacement - 1);
    p.finirTour();
    p.finirTour();
    expect(v.deplacement, v.type.deplacement);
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
    expect(p.fumigeneActif, isTrue);
    p.finirTour();
    expect(p.actif, j.index);
    expect(p.frappesATraiter, 1);
    expect(p.fumigeneActif, isFalse);
    final cible = p.soldatsDe(j.index).first;
    p.resoudreFrappe({cible.id});
    expect(cible.vivant, isFalse);
    expect(p.frappesATraiter, 0);
  });

  test('radio brouillée : bloque pendant le tour de la cible puis s\'arrête', () {
    final p = creer();
    final j = p.joueurActif;
    final cible = p.joueurs[1 - j.index];
    j.main.add(Carte.radio);
    p.brouillerRadio(j, cible);
    p.finirTour();
    final v = p.vehiculesDe(cible.index).first;
    expect(p.vehiculePeutBouger(v), isFalse);
    p.finirTour();
    expect(cible.radioBrouillee, isFalse);
  });

  test('embuscade : seulement pendant le tour adverse, même après avoir tiré', () {
    final p = creer();
    final moi = p.joueurActif;
    final s = trouver(p, moi.index, Classe.assaut);
    expect(p.carteJouable(moi, Carte.embuscade), isFalse);
    p.tirer(s);
    p.finirTour();
    expect(p.carteJouable(moi, Carte.embuscade), isTrue);
    final cible = p.soldatsDe(p.actif).first;
    p.tirer(s, surSoldats: {cible.id: 1}, embuscade: true);
    expect(cible.vivant, isFalse);
  });

  test('dé 20 : une carte seulement au-dessus de 15, environ 1 tour sur 4', () {
    final p = creer();
    final alea = Random(3);
    final vus = <int>{};
    var cartes = 0;
    for (var i = 0; i < 2000; i++) {
      final suivant = p.joueurs[1 - p.actif];
      final avant = suivant.main.length;
      p.finirTour(hasard: alea);
      vus.add(p.deCarte!);
      expect(p.cartePiochee != null, p.deCarte! > 15);
      expect(suivant.main.length - avant, p.deCarte! > 15 ? 1 : 0);
      if (p.cartePiochee != null) cartes++;
    }
    expect(vus.length, 20);
    expect(cartes, inInclusiveRange(400, 600));
    final sans = creer(reglages: Reglages(avecCartes: false));
    expect(sans.deCarte, isNull);
    expect(sans.cartePiochee, isNull);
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

  test('drapeau : tombe à la mort du porteur, gagne au retour', () {
    final p = creer(reglages: Reglages(mode: ModeVictoire.drapeau));
    final moi = p.actif;
    final s = trouver(p, moi, Classe.eclaireur);
    p.prendreDrapeau(s, 1 - moi);
    expect(p.drapeauxLibres(moi), isEmpty);
    p.finirTour();
    p.tirer(trouver(p, p.actif, Classe.eclaireur), surSoldats: {s.id: 1});
    expect(p.drapeauxLibres(moi), [1 - moi]);
    final a = trouver(p, moi, Classe.assaut);
    p.prendreDrapeau(a, 1 - moi);
    p.ramenerDrapeau(a);
    expect(p.gagnant, moi);
  });

  test('équipes : la partie continue tant qu\'un allié est debout, joueur éliminé sauté', () {
    final p = creer(joueurs: 4, equipes: [0, 1, 0, 1], reglages: Reglages(enEquipes: true));
    final suivant = (p.actif + 1) % 4;
    for (final s in p.soldatsDe(suivant)) {
      s.vivant = false;
    }
    p.tirer(trouver(p, p.actif, Classe.assaut));
    expect(p.terminee, isFalse);
    p.finirTour();
    expect(p.actif, (suivant + 1) % 4);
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

  test('parties jouées au hasard : se terminent toujours sans incohérence', () {
    for (var graine = 0; graine < 200; graine++) {
      final alea = Random(graine);
      final p = creer(joueurs: 2 + graine % 3, graine: graine);
      var etapes = 0;
      while (!p.terminee && etapes++ < 2000) {
        while (p.explosionsATraiter.isNotEmpty) {
          final v = p.vehicules[p.explosionsATraiter.first];
          p.resoudreExplosion({for (final s in p.occupants(v)) s.id});
        }
        while (p.frappesATraiter > 0) {
          final vivants = p.soldats.where((s) => s.vivant).toList();
          p.resoudreFrappe({if (vivants.isNotEmpty) vivants[alea.nextInt(vivants.length)].id});
        }
        if (p.terminee) break;
        for (final c in [...p.joueurActif.main]) {
          if (c == Carte.frappe || c == Carte.fumigene) p.poserEffet(p.joueurActif, c);
        }
        for (final s in p.soldatsDe(p.actif)) {
          if (p.terminee || !p.peutTirer(s)) continue;
          final cs = p.ciblesSoldats(p.joueurActif.equipe);
          final cv = p.ciblesVehicules(p.joueurActif.equipe);
          if (alea.nextBool() && cs.isNotEmpty) {
            p.tirer(s, surSoldats: {cs[alea.nextInt(cs.length)].id: 1});
          } else if (cv.isNotEmpty) {
            p.tirer(s, surVehicules: {cv[alea.nextInt(cv.length)].id: 1});
          }
        }
        if (p.explosionsATraiter.isEmpty && !p.terminee) p.finirTour(hasard: alea);
      }
      expect(p.terminee, isTrue, reason: 'graine $graine');
      for (final s in p.soldats.where((s) => !s.vivant)) {
        expect(s.vehicule == null && s.bonus == null && s.drapeau == null, isTrue);
      }
    }
  });
}
