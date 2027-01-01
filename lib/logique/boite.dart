import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modeles.dart';

/// Événement qui touche toute la table, tiré entre deux tours de table.
enum Theatre {
  pluie('Il pleut !', 'Tous les tirs perdent 10 cm de portée pendant ce tour de table.'),
  soleil('Grand soleil', 'Tous les soldats avancent de 10 cm de plus pendant ce tour de table.'),
  parachute('Parachute', 'Une caisse tombe du ciel : pose-la au milieu de la table.'),
  treve('Trêve des bonbons', 'Personne ne tire pendant ce tour de table. On peut bouger !'),
  seisme('Tremblement de terre', 'Chaque joueur déplace un décor de 10 cm.'),
  renforts('Renforts', 'Le joueur qui a le moins de soldats en remet un en jeu dans son camp.'),
  brouillard('Brouillard', 'Aucun tir à plus de 20 cm pendant ce tour de table.'),
  salut('Le général passe', 'Garde-à-vous ! Le dernier joueur à faire le salut passe son tour.');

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

  int get sortes => switch (this) {
    bonus => Bonus.values.length,
    carte => Carte.values.length,
    theatre => Theatre.values.length,
  };
}

/// Une surprise sortie de la boîte, avec son texte en centimètres.
@immutable
class Surprise {
  const Surprise(this.paquet, this.numero);
  final Paquet paquet;
  final int numero;

  String get nom => switch (paquet) {
    Paquet.bonus => Bonus.values[numero].nom,
    Paquet.carte => Carte.values[numero].nom,
    Paquet.theatre => Theatre.values[numero].nom,
  };

  String get texte => switch (paquet) {
    Paquet.bonus => texteBonus(Bonus.values[numero]),
    Paquet.carte => Carte.values[numero].detail,
    Paquet.theatre => Theatre.values[numero].detail,
  };

  /// Ce qu'on fait de ses mains juste après le tirage.
  String get consigne => switch (paquet) {
    Paquet.bonus => 'Donne-le à un de tes soldats. Un seul bonus par soldat.',
    Paquet.carte => 'Joue-la maintenant ou garde-la pour plus tard.',
    Paquet.theatre => 'C\'est pour tout le monde !',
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
        ..addAll([for (var i = 0; i < p.sortes; i++) ...List.filled(p.exemplaires, i)])
        ..shuffle(_hasard);
    }
    final s = Surprise(p, reste.removeLast());
    historique.insert(0, s);
    if (historique.length > historiqueMax) historique.removeLast();
    _enregistrer();
    return s;
  }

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

  /// Nouvelle partie : paquets remélangés et missions rendues.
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
    'paquets': {for (final e in _paquets.entries) e.key.name: e.value},
    'historique': [
      for (final s in historique) [s.paquet.name, s.numero],
    ],
    'armees': armees.toList(),
    'missions': {for (final e in missionsEnCours.entries) '${e.key}': e.value},
  };

  void _charger(Json j) {
    for (final e in (j['paquets'] as Json).entries) {
      _paquets[Paquet.values.byName(e.key)] = (e.value as List).cast<int>().toList();
    }
    for (final e in j['historique'] as List) {
      final [nom as String, numero as int] = e as List;
      historique.add(Surprise(Paquet.values.byName(nom), numero));
    }
    armees
      ..clear()
      ..addAll((j['armees'] as List).cast<int>());
    for (final e in (j['missions'] as Json).entries) {
      missionsEnCours[int.parse(e.key)] = e.value as int;
    }
  }
}
