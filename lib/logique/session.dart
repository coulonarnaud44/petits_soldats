import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modeles.dart';
import 'partie.dart';

/// Lecture et écriture sur le téléphone.
class Stockage {
  static const _clePartie = 'partie';
  static const _cleConfig = 'config';

  static Future<Partie?> lirePartie() async => _lire(_clePartie, (j) => Partie.fromJson(j));

  static Future<void> ecrirePartie(Partie? p) async {
    final prefs = await SharedPreferences.getInstance();
    if (p == null) {
      await prefs.remove(_clePartie);
    } else {
      await prefs.setString(_clePartie, jsonEncode(p.toJson()));
    }
  }

  /// Dernière préparation, reproposée à la partie suivante.
  static Future<(Reglages, List<ConfigJoueur>)?> lireConfig() async => _lire(
    _cleConfig,
    (j) => (
      Reglages.fromJson(j['reglages'] as Json),
      [for (final c in j['joueurs'] as List) ConfigJoueur.fromJson(c as Json)],
    ),
  );

  static Future<void> ecrireConfig(Reglages r, List<ConfigJoueur> joueurs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cleConfig,
      jsonEncode({
        'reglages': r.toJson(),
        'joueurs': [for (final j in joueurs) j.toJson()],
      }),
    );
  }

  static Future<T?> _lire<T>(String cle, T Function(Json) lire) async {
    final prefs = await SharedPreferences.getInstance();
    final texte = prefs.getString(cle);
    if (texte == null) return null;
    try {
      return lire(jsonDecode(texte) as Json);
    } catch (e) {
      // Sauvegarde d'une ancienne version ou abîmée : on repart de zéro.
      debugPrint('Sauvegarde « $cle » illisible : $e');
      return null;
    }
  }
}

/// Partie en cours : enregistre après chaque action et permet d'annuler.
class Session extends ChangeNotifier {
  Session(this._partie);

  static const _annulationsMax = 40;

  Partie _partie;
  final List<String> _historique = [];
  Future<void> _ecriture = Future.value();

  Partie get partie => _partie;
  bool get peutAnnuler => _historique.isNotEmpty;

  /// Exécute [action] sur la partie, l'enregistre et rafraîchit l'écran.
  ///
  /// Après une annulation les objets sont recréés : toujours repartir de la
  /// partie reçue en paramètre, avec les identifiants.
  void agir(void Function(Partie p) action) {
    _historique.add(jsonEncode(_partie.toJson()));
    if (_historique.length > _annulationsMax) _historique.removeAt(0);
    action(_partie);
    _enregistrer();
  }

  void annuler() {
    if (_historique.isEmpty) return;
    _partie = Partie.fromJson(jsonDecode(_historique.removeLast()) as Json);
    _enregistrer();
  }

  void _enregistrer() {
    notifyListeners();
    // Une écriture après l'autre, pour que la dernière gagne toujours.
    final aEcrire = _partie;
    _ecriture = _ecriture.then((_) => Stockage.ecrirePartie(aEcrire));
  }
}
