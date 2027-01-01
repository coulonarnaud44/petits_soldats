import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modeles.dart';
import 'plateau.dart';

/// Événement qui touche toute la table, tiré entre deux tours de table. Le plus
/// souvent il ne se passe rien ([calme]), pour que les autres restent une surprise.
enum Theatre {
  pluie('Il pleut !', 'Tous les tirs perdent 10 cm de portée pendant ce tour de table.'),
  soleil('Grand soleil', 'Tous les soldats avancent de 10 cm de plus pendant ce tour de table.'),
  parachute('Parachute', 'Une caisse tombe du ciel : pose-la au milieu de la table.'),
  treve('Trêve des bonbons', 'Personne ne tire pendant ce tour de table. On peut bouger !'),
  seisme('Tremblement de terre', 'Chaque joueur déplace un décor de 10 cm.'),
  renforts('Renforts', 'Le joueur qui a le moins de soldats en remet un en jeu dans son camp.'),
  brouillard('Brouillard', 'Aucun tir à plus de 20 cm pendant ce tour de table.'),
  salut('Le général passe', 'Garde-à-vous ! Le dernier joueur à faire le salut passe son tour.'),
  calme('Rien à signaler', 'Tout est calme. La bataille continue !');

  const Theatre(this.nom, this.detail);
  final String nom;
  final String detail;
}

/// Un des paquets que l'appli mélange à la place des cartes en papier.
enum Paquet {
  bonus('Caisse de ravitaillement', 3),
  carte('Carte événement', 4),
  theatre('Coup de théâtre', 1);

  const Paquet(this.nom, this.exemplaires);
  final String nom;
  final int exemplaires;

  /// Nombre de cartes [numero] dans le paquet. Avec 18 « rien » pour 8
  /// événements, il se passe quelque chose environ un tour de table sur trois.
  int copies(int numero) => this == theatre && numero == Theatre.calme.index ? 18 : exemplaires;

  int get sortes => switch (this) {
    bonus => Bonus.values.length,
    carte => Carte.values.length,
    theatre => Theatre.values.length,
  };
}

/// Carte inventée par les joueurs. [paquet] est `null` pour une mission secrète,
/// qui n'a ni nom ni dessin.
@immutable
class CartePerso {
  const CartePerso({
    required this.id,
    required this.paquet,
    required this.nom,
    required this.texte,
    required this.dessin,
  });

  /// À partir de [premierId], pour ne jamais se confondre avec une carte du jeu.
  final int id;
  final Paquet? paquet;
  final String nom;
  final String texte;

  /// Numéro de l'image choisie dans la liste proposée.
  final int dessin;

  static const premierId = 1000;

  Json toJson() => {'id': id, 'paquet': paquet?.name, 'nom': nom, 'texte': texte, 'dessin': dessin};

  factory CartePerso.fromJson(Json j) => CartePerso(
    id: j['id'] as int,
    paquet: j['paquet'] == null ? null : Paquet.values.byName(j['paquet'] as String),
    nom: j['nom'] as String,
    texte: j['texte'] as String,
    dessin: j['dessin'] as int,
  );
}

/// Une surprise sortie de la boîte, avec son texte en centimètres.
@immutable
class Surprise {
  const Surprise(this.paquet, this.numero, [this.perso]);
  final Paquet paquet;

  /// Rang dans la liste du jeu, ou identifiant de la carte inventée [perso].
  final int numero;
  final CartePerso? perso;

  bool get rien => paquet == Paquet.theatre && numero == Theatre.calme.index;

  String get nom =>
      perso?.nom ??
      switch (paquet) {
        Paquet.bonus => Bonus.values[numero].nom,
        Paquet.carte => Carte.values[numero].nom,
        Paquet.theatre => Theatre.values[numero].nom,
      };

  Carte? get carte => paquet == Paquet.carte && perso == null ? Carte.values[numero] : null;

  String get texte =>
      perso?.texte ??
      Plateau.dire(switch (paquet) {
        Paquet.bonus => texteBonus(Bonus.values[numero]),
        Paquet.carte when Plateau.enCases.value => switch (carte!) {
          Carte.frappe =>
            'Choisis une case. Au tour suivant, tous les soldats encore dedans sont éliminés.',
          Carte.fumigene => 'Choisis une case. Personne ne peut tirer à travers pendant 1 tour.',
          final c => c.detail,
        },
        Paquet.carte => carte!.detail,
        Paquet.theatre => Theatre.values[numero].detail,
      });

  /// Coup de théâtre qui dure jusqu'à la fin du tour de table.
  bool get dure =>
      paquet == Paquet.theatre &&
      (perso != null ||
          const {
            Theatre.pluie,
            Theatre.soleil,
            Theatre.treve,
            Theatre.brouillard,
          }.contains(Theatre.values[numero]));

  /// Ce que dit la voix.
  String get aLire => '$nom. $texte';

  /// Ce qu'on fait de ses mains juste après le tirage.
  String get consigne => switch (paquet) {
    Paquet.bonus => 'Donne-le à un de tes soldats. Un seul bonus par soldat.',
    Paquet.carte =>
      carte == Carte.embuscade
          ? 'Garde-la pour le tour d\'un adversaire.'
          : 'Joue-la maintenant ou garde-la pour plus tard.',
    Paquet.theatre => rien ? 'Au joueur suivant.' : 'C\'est pour tout le monde !',
  };
}

/// Sur la table on mesure en centimètres : 1 point = 10 cm.
String texteBonus(Bonus b) => switch (b) {
  Bonus.adrenaline => '+20 cm de déplacement pendant ce tour.',
  Bonus.lunette => '+20 cm de portée jusqu\'à la fin de la partie.',
  _ => b.detail,
};

String texteClasse(Classe c) =>
    c == Classe.assaut ? '+1 dégât si la cible est à moins de 10 cm.' : c.detail;

/// Une surprise liée à une armée : carte gardée, ou effet en cours dont il faut
/// se souvenir. [armee] est `null` pour un coup de théâtre.
typedef EnJeu = ({int? armee, Surprise surprise});

/// Véhicule posé sur la table, suivi pour ses dégâts.
class VehiculeTable {
  VehiculeTable(this.armee, this.type, [this.degats = 0]);
  final int armee;
  final TypeVehicule type;
  int degats;

  bool get detruit => degats >= type.resistance;
}

/// Boîte à surprises du jeu sur table : des paquets mélangés, les missions
/// secrètes et les derniers tirages. Tout est gardé si l'appli se ferme.
class Boite extends ChangeNotifier {
  Boite({Random? hasard}) : _hasard = hasard ?? Random();

  static const _cle = 'boite';
  static const historiqueMax = 6;

  final Random _hasard;
  final Map<Paquet, List<int>> _paquets = {};
  final List<Surprise> historique = [];

  /// Cartes inventées, gardées d'une partie à l'autre.
  final List<CartePerso> cartes = [];

  /// Cartes que les joueurs gardent pour plus tard.
  final List<EnJeu> gardees = [];

  /// Effets à ne pas oublier : frappe, fumigène, radio, coup de théâtre.
  final List<EnJeu> enCours = [];

  final List<VehiculeTable> vehicules = [];
  static const vehiculesMax = 3;

  int tour = 1;
  ModeVictoire but = ModeVictoire.elimination;
  int toursZone = 3;
  int toursMax = 10;

  /// Tours d'affilée où chaque armée a tenu la zone.
  final Map<int, int> zone = {};

  /// Couleurs des armées qui jouent.
  final Set<int> armees = {0, 3};

  /// Couleur de l'armée -> numéro de sa mission.
  final Map<int, int> missionsEnCours = {};

  static Future<Boite> lire() async {
    final b = Boite();
    final texte = (await SharedPreferences.getInstance()).getString(_cle);
    if (texte == null) return b;
    try {
      b._charger(jsonDecode(texte) as Json);
      return b;
    } catch (e) {
      debugPrint('Boîte illisible : $e');
      return Boite();
    }
  }

  /// Comme un vrai paquet : une carte sortie ne revient qu'au mélange suivant.
  Surprise tirer(Paquet p) {
    final reste = _paquets.putIfAbsent(p, () => []);
    if (reste.isEmpty) {
      reste
        ..addAll([
          for (var i = 0; i < p.sortes; i++) ...List.filled(p.copies(i), i),
          for (final c in cartes)
            if (c.paquet == p) ...List.filled(p.exemplaires, c.id),
        ])
        ..shuffle(_hasard);
    }
    final s = _surprise(p, reste.removeLast());
    // « Rien » ne mérite pas d'être relu
    if (!s.rien) historique.insert(0, s);
    if (historique.length > historiqueMax) historique.removeLast();
    _enregistrer();
    return s;
  }

  Surprise _surprise(Paquet p, int numero) => Surprise(
    p,
    numero,
    numero < CartePerso.premierId ? null : cartes.firstWhere((c) => c.id == numero),
  );

  /// Ajoute une carte, ou remplace celle qui porte déjà cet [id]. Elle est
  /// glissée tout de suite au hasard dans le paquet en cours.
  CartePerso enregistrerCarte({
    int? id,
    required Paquet? paquet,
    required String nom,
    required String texte,
    required int dessin,
  }) {
    final c = CartePerso(
      id: id ?? cartes.fold(CartePerso.premierId - 1, (m, c) => max(m, c.id)) + 1,
      paquet: paquet,
      nom: nom,
      texte: texte,
      dessin: dessin,
    );
    final rang = cartes.indexWhere((a) => a.id == c.id);
    final memeFamille = rang >= 0 && cartes[rang].paquet == paquet;
    if (rang >= 0 && !memeFamille) _oublier(c.id);
    rang >= 0 ? cartes[rang] = c : cartes.add(c);
    if (memeFamille) {
      for (final (i, s) in historique.indexed) {
        if (s.numero == c.id) historique[i] = Surprise(s.paquet, c.id, c);
      }
      for (final liste in [gardees, enCours]) {
        for (final (i, e) in liste.indexed) {
          if (e.surprise.numero == c.id) {
            liste[i] = (armee: e.armee, surprise: Surprise(e.surprise.paquet, c.id, c));
          }
        }
      }
    } else {
      final reste = _paquets[paquet];
      if (reste != null && reste.isNotEmpty) {
        for (var i = 0; i < paquet!.exemplaires; i++) {
          reste.insert(_hasard.nextInt(reste.length + 1), c.id);
        }
      }
    }
    _enregistrer();
    return c;
  }

  void supprimerCarte(int id) {
    _oublier(id);
    cartes.removeWhere((c) => c.id == id);
    _enregistrer();
  }

  /// Retire une carte inventée de partout où elle attend.
  void _oublier(int id) {
    for (final reste in _paquets.values) {
      reste.removeWhere((n) => n == id);
    }
    historique.removeWhere((s) => s.numero == id);
    gardees.removeWhere((e) => e.surprise.numero == id);
    enCours.removeWhere((e) => e.surprise.numero == id);
    missionsEnCours.removeWhere((_, m) => m == id);
  }

  String texteMission(int numero) => numero < CartePerso.premierId
      ? missions[numero].texte
      : cartes.firstWhere((c) => c.id == numero).texte;

  /// Ajoute ou retire une armée ; il en reste toujours au moins deux.
  void basculerArmee(int couleur) {
    if (!armees.contains(couleur)) {
      armees.add(couleur);
    } else if (armees.length > 2) {
      armees.remove(couleur);
      missionsEnCours.remove(couleur);
      zone.remove(couleur);
      gardees.removeWhere((e) => e.armee == couleur);
      enCours.removeWhere((e) => e.armee == couleur);
      vehicules.removeWhere((v) => v.armee == couleur);
    }
    _enregistrer();
  }

  int missionDe(int couleur) {
    final deja = missionsEnCours[couleur];
    if (deja != null) return deja;
    return changerMission(couleur);
  }

  /// Nouvelle mission, différente de la précédente et de celles des autres.
  int changerMission(int couleur) {
    final libres = [
      for (var i = 0; i < missions.length; i++)
        if (!missionsEnCours.containsValue(i)) i,
      for (final c in cartes)
        if (c.paquet == null && !missionsEnCours.containsValue(c.id)) c.id,
    ];
    final m = missionsEnCours[couleur] = libres[_hasard.nextInt(libres.length)];
    _enregistrer();
    return m;
  }

  // --- Déroulement de la partie -------------------------------------------------

  void garder(Surprise s, int armee) {
    gardees.add((armee: armee, surprise: s));
    _enregistrer();
  }

  void defausser(EnJeu carte) {
    gardees.remove(carte);
    _enregistrer();
  }

  /// Retient un effet qui se termine au prochain tour de [armee].
  void poser(Surprise s, int armee) {
    enCours.add((armee: armee, surprise: s));
    _enregistrer();
  }

  void terminer(EnJeu effet) {
    enCours.remove(effet);
    _enregistrer();
  }

  /// Tout le monde a joué : les coups de théâtre en cours s'arrêtent et on en
  /// tire un autre. [surprise] est `null` quand c'était le dernier tour.
  ({List<Surprise> finis, Surprise? surprise}) finirTour() {
    final finis = [
      for (final e in enCours)
        if (e.armee == null) e.surprise,
    ];
    enCours.removeWhere((e) => e.armee == null);
    if (but == ModeVictoire.tours && tour >= toursMax) {
      _enregistrer();
      return (finis: finis, surprise: null);
    }
    tour++;
    final s = tirer(Paquet.theatre);
    if (s.dure) enCours.add((armee: null, surprise: s));
    _enregistrer();
    return (finis: finis, surprise: s);
  }

  void choisirBut(ModeVictoire m) {
    but = m;
    zone.clear();
    _enregistrer();
  }

  void reglerCible(int v) {
    but == ModeVictoire.zone ? toursZone = v : toursMax = v;
    _enregistrer();
  }

  /// Un tour de plus sur la zone ; vrai si l'armée vient de gagner.
  bool tenirZone(int armee) {
    zone[armee] = (zone[armee] ?? 0) + 1;
    _enregistrer();
    return zone[armee]! >= toursZone;
  }

  void perdreZone(int armee) {
    zone.remove(armee);
    _enregistrer();
  }

  bool peutAjouterVehicule(int armee) =>
      vehicules.where((v) => v.armee == armee).length < vehiculesMax;

  void ajouterVehicule(int armee, TypeVehicule type) {
    if (!peutAjouterVehicule(armee)) return;
    vehicules
      ..add(VehiculeTable(armee, type))
      ..sort((a, b) => a.armee.compareTo(b.armee));
    _enregistrer();
  }

  void retirerVehicule(VehiculeTable v) {
    vehicules.remove(v);
    _enregistrer();
  }

  /// Vrai si ce dégât vient de détruire le véhicule.
  bool toucherVehicule(VehiculeTable v) {
    if (v.detruit) return false;
    v.degats++;
    _enregistrer();
    return v.detruit;
  }

  void reparerVehicule(VehiculeTable v) {
    if (v.degats > 0) v.degats--;
    _enregistrer();
  }

  int premierJoueur() {
    final liste = armees.toList();
    return liste[_hasard.nextInt(liste.length)];
  }

  int lancerDe() => _hasard.nextInt(20) + 1;

  /// Nouvelle partie : paquets remélangés, missions rendues, véhicules réparés.
  /// Les cartes inventées, les armées et le but restent.
  void ranger() {
    _paquets.clear();
    historique.clear();
    missionsEnCours.clear();
    gardees.clear();
    enCours.clear();
    zone.clear();
    tour = 1;
    for (final v in vehicules) {
      v.degats = 0;
    }
    _enregistrer();
  }

  Future<void> _ecriture = Future.value();

  void _enregistrer() {
    notifyListeners();
    final texte = jsonEncode(toJson());
    _ecriture = _ecriture.then((_) async {
      await (await SharedPreferences.getInstance()).setString(_cle, texte);
    });
  }

  static List<Object?> _ecrireEnJeu(List<EnJeu> liste) => [
    for (final e in liste) [e.armee, e.surprise.paquet.name, e.surprise.numero],
  ];

  void _lireEnJeu(List<EnJeu> liste, Object? j) {
    for (final e in j as List? ?? const []) {
      final [armee as int?, nom as String, numero as int] = e as List;
      liste.add((armee: armee, surprise: _surprise(Paquet.values.byName(nom), numero)));
    }
  }

  Json toJson() => {
    'version': 2,
    'tour': tour,
    'but': but.name,
    'toursZone': toursZone,
    'toursMax': toursMax,
    'zone': {for (final e in zone.entries) '${e.key}': e.value},
    'gardees': _ecrireEnJeu(gardees),
    'enCours': _ecrireEnJeu(enCours),
    'vehicules': [
      for (final v in vehicules) [v.armee, v.type.name, v.degats],
    ],
    'cartes': [for (final c in cartes) c.toJson()],
    'paquets': {for (final e in _paquets.entries) e.key.name: e.value},
    'historique': [
      for (final s in historique) [s.paquet.name, s.numero],
    ],
    'armees': armees.toList(),
    'missions': {for (final e in missionsEnCours.entries) '${e.key}': e.value},
  };

  void _charger(Json j) {
    for (final c in j['cartes'] as List? ?? const []) {
      cartes.add(CartePerso.fromJson(c as Json));
    }
    // Absents des sauvegardes d'avant la version 1.5
    tour = j['tour'] as int? ?? 1;
    but = ModeVictoire.values.byName(j['but'] as String? ?? but.name);
    toursZone = j['toursZone'] as int? ?? toursZone;
    toursMax = j['toursMax'] as int? ?? toursMax;
    for (final e in (j['zone'] as Json? ?? const {}).entries) {
      zone[int.parse(e.key)] = e.value as int;
    }
    _lireEnJeu(gardees, j['gardees']);
    _lireEnJeu(enCours, j['enCours']);
    for (final v in j['vehicules'] as List? ?? const []) {
      final [armee as int, type as String, degats as int] = v as List;
      vehicules.add(VehiculeTable(armee, TypeVehicule.values.byName(type), degats));
    }
    for (final e in (j['paquets'] as Json).entries) {
      final paquet = Paquet.values.byName(e.key);
      // Avant la version 2, les coups de théâtre n'avaient pas de carte « rien »
      if (paquet == Paquet.theatre && j['version'] == null) continue;
      _paquets[paquet] = (e.value as List).cast<int>().toList();
    }
    for (final e in j['historique'] as List) {
      final [nom as String, numero as int] = e as List;
      historique.add(_surprise(Paquet.values.byName(nom), numero));
    }
    armees
      ..clear()
      ..addAll((j['armees'] as List).cast<int>());
    for (final e in (j['missions'] as Json).entries) {
      missionsEnCours[int.parse(e.key)] = e.value as int;
    }
    // Armées dont la couleur n'existe plus : elles quittent la table
    for (final a in armees.where((a) => a >= nombreArmees).toList()) {
      for (var c = 0; armees.length <= 2; c++) {
        armees.add(c);
      }
      basculerArmee(a);
    }
  }
}
