import 'dart:math';

import 'modeles.dart';

/// « de Léo », mais « d'Emma ».
String deNom(String nom) =>
    RegExp('^[aeiouyàâäéèêëîïôöûüh]', caseSensitive: false).hasMatch(nom) ? 'd\'$nom' : 'de $nom';

/// État complet d'une partie et application des règles.
///
/// Les déplacements et les tirs se jouent sur la table, sans rien saisir :
/// l'appli retient seulement les morts, les bonus, les véhicules et les cartes.
class Partie {
  Partie._({
    required this.reglages,
    required this.joueurs,
    required this.soldats,
    required this.vehicules,
    required this.actif,
    required this.premier,
    required this.pioche,
  });

  /// Crée une partie ; le premier joueur est tiré au sort.
  factory Partie.nouvelle(Reglages reglages, List<ConfigJoueur> configs, {Random? hasard}) {
    final alea = hasard ?? Random();
    final joueurs = <Joueur>[];
    final soldats = <Soldat>[];
    final vehicules = <Vehicule>[];
    for (var i = 0; i < configs.length; i++) {
      final c = configs[i];
      joueurs.add(
        Joueur(
          index: i,
          nom: c.nom.trim().isEmpty ? 'Joueur ${i + 1}' : c.nom.trim(),
          couleur: c.couleur,
          equipe: reglages.enEquipes ? c.equipe : i,
        ),
      );
      var numero = 1;
      for (final classe in Classe.values) {
        for (var n = 0; n < c.soldats[classe]!; n++) {
          soldats.add(Soldat(id: soldats.length, joueur: i, classe: classe, numero: numero++));
        }
      }
      for (final type in TypeVehicule.values) {
        for (var n = 0; n < c.vehicules[type]!; n++) {
          vehicules.add(
            Vehicule(id: vehicules.length, joueur: i, type: type, resistance: type.resistance),
          );
        }
      }
    }
    final premier = alea.nextInt(joueurs.length);
    final partie = Partie._(
      reglages: reglages,
      joueurs: joueurs,
      soldats: soldats,
      vehicules: vehicules,
      actif: premier,
      premier: premier,
      pioche: [],
    );
    partie._debuterTour(alea);
    return partie;
  }

  final Reglages reglages;
  final List<Joueur> joueurs;
  final List<Soldat> soldats;
  final List<Vehicule> vehicules;
  final List<Carte> pioche;
  final List<Effet> effets = [];
  final List<String> journal = [];

  int actif;
  final int premier;
  int tour = 1;

  /// Vrai tant que le téléphone n'a pas été passé au joueur suivant.
  bool passage = true;
  Carte? cartePiochee;

  /// Dé 20 du début de tour, `null` si on joue sans cartes. Il est tiré ici et
  /// enregistré : annuler ou relancer l'appli ne permet pas de le rejouer.
  int? deCarte;

  /// Frappes qui tombent maintenant et véhicules qui viennent d'exploser : les
  /// joueurs doivent désigner les soldats touchés avant de continuer.
  int frappesATraiter = 0;
  final List<int> explosionsATraiter = [];

  bool terminee = false;

  /// Équipe gagnante ; `null` avec [terminee] à vrai = égalité.
  int? gagnant;
  String raisonFin = '';

  // --- Lectures ------------------------------------------------------------

  Joueur get joueurActif => joueurs[actif];
  int equipeDe(Soldat s) => joueurs[s.joueur].equipe;
  Set<int> get equipes => {for (final j in joueurs) j.equipe};
  int vivantsEquipe(int equipe) => soldats.where((s) => s.vivant && equipeDe(s) == equipe).length;
  List<Soldat> soldatsDe(int joueur) => soldats.where((s) => s.joueur == joueur).toList();
  List<Vehicule> vehiculesDe(int joueur) => vehicules.where((v) => v.joueur == joueur).toList();

  String nomEquipe(int equipe) =>
      joueurs.where((j) => j.equipe == equipe).map((j) => j.nom).join(' et ');
  String designer(Soldat s) => '${s.nom} n° ${s.numero} (${joueurs[s.joueur].nom})';

  int deplacement(Soldat s) => s.classe.deplacement + (s.bonus == Bonus.adrenaline ? 2 : 0);
  int portee(Soldat s) => s.classe.portee + (s.bonus == Bonus.lunette ? 2 : 0);

  // --- Ce qui arrive sur la table ------------------------------------------

  void toucher(Soldat s) {
    _toucher(s);
    _verifierSurvivants();
  }

  void ranimer(Soldat s) {
    if (s.vivant) return;
    s.vivant = true;
    _noter('${designer(s)} revient en jeu.');
  }

  void donnerBonus(Soldat s, Bonus b) {
    if (!s.vivant) return;
    s.bonus = b;
    _noter('${designer(s)} ramasse : ${b.nom}.');
  }

  void retirerBonus(Soldat s) => s.bonus = null;

  void toucherVehicule(Vehicule v) {
    if (v.detruit) return;
    v.resistance--;
    _noter('${v.type.nom} ${deNom(joueurs[v.joueur].nom)} : touché.');
    if (v.detruit) explosionsATraiter.add(v.id);
  }

  void ramenerDrapeau() =>
      _terminer(joueurActif.equipe, '${joueurActif.nom} a ramené le drapeau !');

  /// Règle la première explosion en attente avec les soldats désignés.
  void resoudreExplosion(Set<int> touches) {
    if (explosionsATraiter.isEmpty) return;
    final v = vehicules[explosionsATraiter.removeAt(0)];
    _noter('${v.type.nom} ${deNom(joueurs[v.joueur].nom)} explose !');
    for (final t in touches) {
      _toucher(soldats[t]);
    }
    _verifierSurvivants();
  }

  void resoudreFrappe(Set<int> touches) {
    if (frappesATraiter == 0) return;
    frappesATraiter--;
    _noter('La frappe aérienne tombe !');
    for (final t in touches) {
      _toucher(soldats[t]);
    }
    _verifierSurvivants();
  }

  // --- Cartes --------------------------------------------------------------

  /// L'embuscade ne se joue que pendant le tour d'un adversaire.
  bool carteJouable(Joueur j, Carte c) =>
      c != Carte.embuscade || (joueurActif.equipe != j.equipe && _enVie(j.index));

  void poserEffet(Joueur j, Carte c) {
    assert(c == Carte.frappe || c == Carte.fumigene);
    if (!j.main.remove(c)) return;
    effets.add(Effet(carte: c, auteur: j.index, repere: actif));
    _noter('${j.nom} joue ${c.nom}.');
  }

  void brouillerRadio(Joueur j, Joueur cible) {
    if (!j.main.remove(Carte.radio)) return;
    cible.radioBrouillee = true;
    _noter('${j.nom} brouille la radio ${deNom(cible.nom)}.');
  }

  void defausserEmbuscade(Joueur j) {
    if (j.main.remove(Carte.embuscade)) _noter('${j.nom} joue ${Carte.embuscade.nom}.');
  }

  // --- Tours ---------------------------------------------------------------

  void prendreLaMain() => passage = false;

  /// Termine le tour du joueur actif et passe au prochain joueur en vie.
  void finirTour({bool tientZone = false, Random? hasard}) {
    if (terminee) return;
    final fini = joueurActif;
    fini.radioBrouillee = false;
    if (!reglages.adrenalinePermanente) {
      for (final s in soldatsDe(actif)) {
        if (s.bonus == Bonus.adrenaline) s.bonus = null;
      }
    }
    if (reglages.mode == ModeVictoire.zone) {
      fini.toursZone = tientZone ? fini.toursZone + 1 : 0;
      if (fini.toursZone >= reglages.toursZone) {
        _terminer(fini.equipe, '${fini.nom} a tenu la zone ${reglages.toursZone} tours !');
        return;
      }
    }
    // On visite aussi les joueurs éliminés, pour compter les tours et faire
    // expirer les effets posés pendant leur tour.
    do {
      actif = (actif + 1) % joueurs.length;
      if (actif == premier) {
        tour++;
        if (reglages.mode == ModeVictoire.tours && tour > reglages.toursMax) {
          tour = reglages.toursMax;
          _conclureAuxSurvivants();
          return;
        }
      }
      frappesATraiter += effets.where((e) => e.repere == actif && e.carte == Carte.frappe).length;
      effets.removeWhere((e) => e.repere == actif);
      if (!_enVie(actif)) joueurs[actif].radioBrouillee = false;
    } while (!_enVie(actif));
    _debuterTour(hasard ?? Random());
  }

  bool _enVie(int joueur) => soldats.any((s) => s.joueur == joueur && s.vivant);

  void _debuterTour(Random hasard) {
    passage = true;
    cartePiochee = null;
    deCarte = reglages.avecCartes ? hasard.nextInt(20) + 1 : null;
    if ((deCarte ?? 0) > seuilDeCarte) {
      if (pioche.isEmpty) {
        pioche.addAll([for (final c in Carte.values) ...List.filled(4, c)]);
        pioche.shuffle(hasard);
      }
      cartePiochee = pioche.removeLast();
      joueurActif.main.add(cartePiochee!);
    }
    _noter('— Tour $tour : ${joueurActif.nom} —');
  }

  // --- Outils --------------------------------------------------------------

  void _noter(String texte) => journal.add(texte);

  void _toucher(Soldat s) {
    if (!s.vivant) return;
    if (s.bonus == Bonus.gilet) {
      s.bonus = null;
      _noter('Le gilet protège ${designer(s)} !');
      return;
    }
    s
      ..vivant = false
      ..bonus = null;
    _noter('${designer(s)} est éliminé.');
  }

  void _verifierSurvivants() {
    // Une explosion ou une frappe à régler peut encore tout changer.
    if (terminee || explosionsATraiter.isNotEmpty || frappesATraiter > 0) return;
    final restantes = equipes.where((e) => vivantsEquipe(e) > 0).toList();
    if (restantes.length > 1) return;
    _terminer(
      restantes.isEmpty ? null : restantes.single,
      restantes.isEmpty ? 'Plus personne n\'est debout !' : 'Tous les adversaires sont éliminés !',
    );
  }

  void _conclureAuxSurvivants() {
    final scores = {for (final e in equipes) e: vivantsEquipe(e)};
    final meilleur = scores.values.reduce(max);
    final premiers = scores.keys.where((e) => scores[e] == meilleur).toList();
    _terminer(
      premiers.length == 1 ? premiers.single : null,
      'Fin du dernier tour : $meilleur soldats en vie.',
    );
  }

  void _terminer(int? equipe, String raison) {
    terminee = true;
    gagnant = equipe;
    raisonFin = raison;
    _noter(raison);
  }

  // --- Sauvegarde ----------------------------------------------------------

  Json toJson() => {
    'reglages': reglages.toJson(),
    'joueurs': [for (final j in joueurs) j.toJson()],
    'soldats': [for (final s in soldats) s.toJson()],
    'vehicules': [for (final v in vehicules) v.toJson()],
    'pioche': [for (final c in pioche) c.name],
    'effets': [for (final e in effets) e.toJson()],
    'journal': journal,
    'actif': actif,
    'premier': premier,
    'tour': tour,
    'passage': passage,
    'cartePiochee': cartePiochee?.name,
    'deCarte': deCarte,
    'frappes': frappesATraiter,
    'explosions': explosionsATraiter,
    'terminee': terminee,
    'gagnant': gagnant,
    'raisonFin': raisonFin,
  };

  factory Partie.fromJson(Json j) {
    List<T> liste<T>(String cle, T Function(Json) lire) => [
      for (final e in j[cle] as List) lire(e as Json),
    ];
    final p = Partie._(
      reglages: Reglages.fromJson(j['reglages'] as Json),
      joueurs: liste('joueurs', Joueur.fromJson),
      soldats: liste('soldats', Soldat.fromJson),
      vehicules: liste('vehicules', Vehicule.fromJson),
      actif: j['actif'] as int,
      premier: j['premier'] as int,
      pioche: [for (final c in j['pioche'] as List) Carte.values.byName(c as String)],
    );
    p.effets.addAll(liste('effets', Effet.fromJson));
    p.journal.addAll((j['journal'] as List).cast<String>());
    p.explosionsATraiter.addAll((j['explosions'] as List).cast<int>());
    final carte = j['cartePiochee'] as String?;
    return p
      ..tour = j['tour'] as int
      ..passage = j['passage'] as bool
      ..cartePiochee = carte == null ? null : Carte.values.byName(carte)
      ..deCarte = j['deCarte'] as int?
      ..frappesATraiter = j['frappes'] as int
      ..terminee = j['terminee'] as bool
      ..gagnant = j['gagnant'] as int?
      ..raisonFin = j['raisonFin'] as String;
  }
}
