import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modeles.dart';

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

  String get texte =>
      perso?.texte ??
      switch (paquet) {
        Paquet.bonus => texteBonus(Bonus.values[numero]),
        Paquet.carte => Carte.values[numero].detail,
        Paquet.theatre => Theatre.values[numero].detail,
      };

  /// Ce qu'on fait de ses mains juste après le tirage.
  String get consigne => switch (paquet) {
    Paquet.bonus => 'Donne-le à un de tes soldats. Un seul bonus par soldat.',
    Paquet.carte => 'Joue-la maintenant ou garde-la pour plus tard.',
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

  int premierJoueur() {
    final liste = armees.toList();
    return liste[_hasard.nextInt(liste.length)];
  }

  int lancerDe() => _hasard.nextInt(20) + 1;

  /// Nouvelle partie : paquets remélangés et missions rendues. Les cartes
  /// inventées restent.
  void ranger() {
    _paquets.clear();
    historique.clear();
    missionsEnCours.clear();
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

  Json toJson() => {
    'version': 2,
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
  }
}
