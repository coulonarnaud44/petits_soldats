import 'dart:math';

import 'modeles.dart';

/// « de Léo », mais « d'Emma ».
String deNom(String nom) =>
    RegExp('^[aeiouyàâäéèêëîïôöûüh]', caseSensitive: false).hasMatch(nom) ? 'd\'$nom' : 'de $nom';

/// État complet d'une partie et application des règles.
///
/// L'appli ne connaît pas la position des figurines : ce sont les joueurs qui
/// mesurent sur la table. Elle gère tout le reste.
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
      joueurs.add(Joueur(
        index: i,
        nom: c.nom.trim().isEmpty ? 'Joueur ${i + 1}' : c.nom.trim(),
        couleur: c.couleur,
        equipe: reglages.enEquipes ? c.equipe : i,
      ));
      var numero = 1;
      for (final classe in Classe.values) {
        for (var n = 0; n < c.soldats[classe]!; n++) {
          soldats.add(
              Soldat(id: soldats.length, joueur: i, classe: classe, numero: numero++));
        }
      }
      for (final type in TypeVehicule.values) {
        for (var n = 0; n < c.vehicules[type]!; n++) {
          vehicules.add(Vehicule(
              id: vehicules.length, joueur: i, type: type, resistance: type.resistance));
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
  int vivantsEquipe(int equipe) =>
      soldats.where((s) => s.vivant && equipeDe(s) == equipe).length;
  List<Soldat> soldatsDe(int joueur) => soldats.where((s) => s.joueur == joueur).toList();
  List<Vehicule> vehiculesDe(int joueur) => vehicules.where((v) => v.joueur == joueur).toList();
  List<Soldat> occupants(Vehicule v) =>
      soldats.where((s) => s.vivant && s.vehicule == v.id).toList();
  bool get fumigeneActif => effets.any((e) => e.carte == Carte.fumigene);

  String nomEquipe(int equipe) => joueurs.where((j) => j.equipe == equipe).map((j) => j.nom).join(' et ');
  String designer(Soldat s) => '${s.nom} n° ${s.numero} (${joueurs[s.joueur].nom})';

  int deplacement(Soldat s) => s.classe.deplacement + (s.bonus == Bonus.adrenaline ? 2 : 0);
  int portee(Soldat s) =>
      s.classe.portee + (s.bonus == Bonus.lunette ? 2 : 0) + (s.enHauteur ? 2 : 0);

  int degats(Soldat s, {bool courte = false, bool doubler = false}) {
    final base = s.classe.degats + (s.classe == Classe.assaut && courte ? 1 : 0);
    return doubler && s.bonus == Bonus.munitions ? base * 2 : base;
  }

  /// Ennemis visables : on ne tire pas sur les passagers mais sur le véhicule.
  List<Soldat> ciblesSoldats(int equipe) =>
      soldats.where((s) => s.vivant && s.vehicule == null && equipeDe(s) != equipe).toList();
  List<Vehicule> ciblesVehicules(int equipe) =>
      vehicules.where((v) => !v.detruit && joueurs[v.joueur].equipe != equipe).toList();

  /// Nombre d'impacts qu'un soldat peut encaisser : le gilet en absorbe un.
  int impactsMax(Soldat s) => s.bonus == Bonus.gilet ? 2 : 1;

  bool _bloqueSniper(Soldat s) => s.classe == Classe.sniper && s.aTire;

  bool peutBouger(Soldat s) => s.vivant && s.vehicule == null && !s.aBouge && !_bloqueSniper(s);
  bool peutTirer(Soldat s) =>
      s.vivant &&
      s.vehicule == null &&
      s.classe.degats > 0 &&
      !s.aTire &&
      !(s.classe == Classe.sniper && s.aBouge);
  bool peutSoigner(Soldat s) =>
      s.vivant && s.vehicule == null && s.classe == Classe.medecin && !s.aSoigne;
  bool peutTendreEmbuscade(Soldat s) => s.vivant && s.vehicule == null && s.classe.degats > 0;
  bool peutMonter(Soldat s) =>
      s.vivant &&
      s.vehicule == null &&
      !_bloqueSniper(s) &&
      (s.classe == Classe.eclaireur || !s.estDescendu);
  bool peutDescendre(Soldat s) =>
      s.vivant &&
      s.vehicule != null &&
      !_bloqueSniper(s) &&
      (s.classe == Classe.eclaireur || !s.estMonte);
  List<Vehicule> vehiculesPour(Soldat s) => vehicules
      .where((v) =>
          !v.detruit &&
          joueurs[v.joueur].equipe == equipeDe(s) &&
          occupants(v).length < v.type.places)
      .toList();
  List<Soldat> elimines(int equipe) =>
      soldats.where((s) => !s.vivant && equipeDe(s) == equipe).toList();

  bool vehiculeBloque(Vehicule v) => joueurs[v.joueur].radioBrouillee;
  bool vehiculePeutBouger(Vehicule v) => !v.detruit && !v.aBouge && !vehiculeBloque(v);
  bool vehiculePeutFoncer(Vehicule v) => !v.detruit && !v.aFonce && !vehiculeBloque(v);

  /// Drapeaux adverses que personne ne porte.
  List<int> drapeauxLibres(int equipe) => equipes
      .where((e) => e != equipe && !soldats.any((s) => s.vivant && s.drapeau == e))
      .toList();

  // --- Actions des soldats -------------------------------------------------

  void deplacer(Soldat s) {
    if (!peutBouger(s)) return;
    s.aBouge = true;
    s.enHauteur = false;
  }

  /// Applique un tir ; les tableaux donnent le nombre d'impacts par cible.
  void tirer(
    Soldat tireur, {
    Map<int, int> surSoldats = const {},
    Map<int, int> surVehicules = const {},
    bool courte = false,
    bool doubler = false,
    bool embuscade = false,
  }) {
    if (embuscade ? !peutTendreEmbuscade(tireur) : !peutTirer(tireur)) return;
    final total = [...surSoldats.values, ...surVehicules.values].fold(0, (a, b) => a + b);
    if (total > degats(tireur, courte: courte, doubler: doubler)) return;

    if (!embuscade) tireur.aTire = true;
    if (tireur.bonus == Bonus.munitions) tireur.bonus = null;
    if (total == 0) _noter('${designer(tireur)} tire et rate.');
    surSoldats.forEach((id, impacts) {
      for (var i = 0; i < impacts; i++) {
        _toucher(soldats[id], par: tireur);
      }
    });
    surVehicules.forEach((id, impacts) {
      final v = vehicules[id];
      if (v.detruit) return;
      v.resistance = max(0, v.resistance - impacts);
      _noter('${designer(tireur)} touche : ${v.type.nom} ${deNom(joueurs[v.joueur].nom)}.');
      if (v.detruit) explosionsATraiter.add(id);
    });
    _verifierSurvivants();
  }

  void soigner(Soldat medecin, Soldat blesse) {
    if (!peutSoigner(medecin) || blesse.vivant) return;
    medecin.aSoigne = true;
    _ranimer(blesse, '${designer(medecin)} soigne');
  }

  void utiliserTrousse(Soldat s, Soldat blesse) {
    if (!s.vivant || s.bonus != Bonus.trousse || blesse.vivant) return;
    s.bonus = null;
    _ranimer(blesse, '${designer(s)} ouvre sa trousse pour');
  }

  void _ranimer(Soldat s, String debut) {
    s.vivant = true;
    _noter('$debut ${designer(s)}.');
  }

  void donnerBonus(Soldat s, Bonus b) {
    if (!s.vivant) return;
    s.bonus = b;
    _noter('${designer(s)} ramasse : ${b.nom}.');
  }

  void monter(Soldat s, Vehicule v) {
    if (!peutMonter(s) || !vehiculesPour(s).contains(v)) return;
    s.vehicule = v.id;
    s.estMonte = true;
    s.enHauteur = false;
    // Pour le sniper, monter ou descendre compte comme bouger.
    if (s.classe == Classe.sniper) s.aBouge = true;
  }

  void descendre(Soldat s) {
    if (!peutDescendre(s)) return;
    s.vehicule = null;
    s.estDescendu = true;
    if (s.classe == Classe.sniper) s.aBouge = true;
  }

  void prendreDrapeau(Soldat s, int equipe) {
    if (!s.vivant || !drapeauxLibres(equipeDe(s)).contains(equipe)) return;
    s.drapeau = equipe;
    _noter('${designer(s)} prend le drapeau ${deNom(nomEquipe(equipe))} !');
  }

  void ramenerDrapeau(Soldat s) {
    if (!s.vivant || s.drapeau == null) return;
    _terminer(equipeDe(s), '${s.nom} n° ${s.numero} a ramené le drapeau !');
  }

  // --- Véhicules -----------------------------------------------------------

  void deplacerVehicule(Vehicule v) {
    if (vehiculePeutBouger(v)) v.aBouge = true;
  }

  void foncer(Vehicule v, Soldat cible) {
    if (!vehiculePeutFoncer(v) || !cible.vivant) return;
    v.aFonce = true;
    v.aBouge = true;
    v.chocAVenir = true;
    _noter('${v.type.nom} ${deNom(joueurs[v.joueur].nom)} fonce sur ${designer(cible)}.');
    _toucher(cible);
    _verifierSurvivants();
  }

  /// Règle la première explosion en attente : [touches] sont les soldats
  /// désignés par les joueurs, les autres passagers sautent du véhicule.
  void resoudreExplosion(Set<int> touches) {
    if (explosionsATraiter.isEmpty) return;
    final id = explosionsATraiter.removeAt(0);
    _noter('${vehicules[id].type.nom} ${deNom(joueurs[vehicules[id].joueur].nom)} explose !');
    for (final s in soldats.where((s) => s.vehicule == id)) {
      s.vehicule = null;
    }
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
      c != Carte.embuscade ||
      (joueurActif.equipe != j.equipe &&
          soldatsDe(j.index).any(peutTendreEmbuscade));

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
      frappesATraiter +=
          effets.where((e) => e.repere == actif && e.carte == Carte.frappe).length;
      effets.removeWhere((e) => e.repere == actif);
      if (!_enVie(actif)) joueurs[actif].radioBrouillee = false;
    } while (!_enVie(actif));
    _debuterTour(hasard ?? Random());
  }

  bool _enVie(int joueur) => soldats.any((s) => s.joueur == joueur && s.vivant);

  void _debuterTour(Random hasard) {
    for (final s in soldatsDe(actif)) {
      s.nouveauTour();
    }
    for (final v in vehiculesDe(actif)) {
      v.nouveauTour();
    }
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

  void _toucher(Soldat s, {Soldat? par}) {
    if (!s.vivant) return;
    if (s.bonus == Bonus.gilet) {
      s.bonus = null;
      _noter('Le gilet protège ${designer(s)} !');
      return;
    }
    s
      ..vivant = false
      ..bonus = null
      ..enHauteur = false
      ..vehicule = null
      ..drapeau = null;
    if (par != null && equipeDe(par) != equipeDe(s)) par.eliminations++;
    _noter('${designer(s)} est éliminé${par == null ? '' : ' par ${designer(par)}'}.');
  }

  void _verifierSurvivants() {
    // Une explosion ou une frappe à régler peut encore tout changer.
    if (terminee || explosionsATraiter.isNotEmpty || frappesATraiter > 0) return;
    final restantes = equipes.where((e) => vivantsEquipe(e) > 0).toList();
    if (restantes.length > 1) return;
    _terminer(restantes.isEmpty ? null : restantes.single,
        restantes.isEmpty ? 'Plus personne n\'est debout !' : 'Tous les adversaires sont éliminés !');
  }

  void _conclureAuxSurvivants() {
    final scores = {for (final e in equipes) e: vivantsEquipe(e)};
    final meilleur = scores.values.reduce(max);
    final premiers = scores.keys.where((e) => scores[e] == meilleur).toList();
    _terminer(premiers.length == 1 ? premiers.single : null,
        'Fin du dernier tour : $meilleur soldats en vie.');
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
    List<T> liste<T>(String cle, T Function(Json) lire) =>
        [for (final e in j[cle] as List) lire(e as Json)];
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
