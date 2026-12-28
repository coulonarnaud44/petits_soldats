import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'modeles.dart';
import 'partie.dart';

/// Grades gagnés d'une partie à l'autre. Ils sont là pour la fierté : ils ne
/// changent rien à la force des soldats.
enum Grade {
  recrue('Recrue', 0),
  premiereClasse('Première classe', 2),
  caporal('Caporal', 4),
  sergent('Sergent', 7),
  lieutenant('Lieutenant', 11),
  capitaine('Capitaine', 16),
  general('Général', 22);

  const Grade(this.nom, this.etoiles);
  final String nom;

  /// Étoiles nécessaires pour porter ce grade.
  final int etoiles;

  static Grade pour(int etoiles) => values.lastWhere((g) => etoiles >= g.etoiles);
  Grade? get suivant => index + 1 < values.length ? values[index + 1] : null;
}

/// Ce que la caserne retient d'un soldat.
class Dossier {
  Dossier({this.etoiles = 0, this.surnom});
  int etoiles;
  String? surnom;

  Json toJson() => {'etoiles': etoiles, 'surnom': surnom};
  factory Dossier.fromJson(Json j) =>
      Dossier(etoiles: j['etoiles'] as int, surnom: j['surnom'] as String?);
}

/// Armées de chaque joueur, retrouvées par son nom.
class Caserne {
  Caserne._(this.armees, this._dernierePartie, this._avant);

  static const _cle = 'caserne';

  /// Nom affiché -> « classe-rang » -> dossier du soldat.
  final Map<String, Map<String, Dossier>> armees;

  /// Dernière partie récompensée, avec les armées d'avant : si on annule la fin
  /// et qu'on termine autrement, les étoiles ne sont pas comptées deux fois.
  int? _dernierePartie;
  Json? _avant;

  static Json _enJson(Map<String, Map<String, Dossier>> a) => {
    for (final e in a.entries) e.key: {for (final d in e.value.entries) d.key: d.value.toJson()},
  };
  static Map<String, Map<String, Dossier>> _depuisJson(Json j) => {
    for (final e in j.entries)
      e.key: {for (final d in (e.value as Json).entries) d.key: Dossier.fromJson(d.value as Json)},
  };

  static Future<Caserne> lire() async {
    final prefs = await SharedPreferences.getInstance();
    final texte = prefs.getString(_cle);
    if (texte != null) {
      try {
        final j = jsonDecode(texte) as Json;
        return Caserne._(
          _depuisJson(j['armees'] as Json),
          j['partie'] as int?,
          j['avant'] as Json?,
        );
      } catch (_) {
        // Fichier abîmé : on repart d'une caserne vide
      }
    }
    return Caserne._({}, null, null);
  }

  Future<void> ecrire() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cle,
      jsonEncode({'armees': _enJson(armees), 'partie': _dernierePartie, 'avant': _avant}),
    );
  }

  static String _nom(String nom) => nom.trim().toLowerCase();

  /// Armée d'un joueur, sans tenir compte des majuscules.
  Map<String, Dossier> armeeDe(String nom) {
    for (final e in armees.entries) {
      if (_nom(e.key) == _nom(nom)) return e.value;
    }
    return armees[nom] = {};
  }

  Dossier dossier(Partie p, Soldat s) =>
      armeeDe(p.joueurs[s.joueur].nom).putIfAbsent(p.matricule(s), Dossier.new);

  /// Donne à une nouvelle partie les étoiles et surnoms déjà gagnés.
  void equiper(Partie p) {
    for (final s in p.soldats) {
      final d = armeeDe(p.joueurs[s.joueur].nom)[p.matricule(s)];
      if (d == null) continue;
      s
        ..etoiles = d.etoiles
        ..surnom = d.surnom;
    }
  }

  void recompenser(Partie p) {
    if (_dernierePartie == p.graine && _avant != null) {
      armees
        ..clear()
        ..addAll(_depuisJson(_avant!));
    }
    _avant = _enJson(armees);
    _dernierePartie = p.graine;
    for (final s in p.soldats) {
      dossier(p, s)
        ..etoiles += p.etoilesGagnees(s)
        ..surnom = s.surnom;
    }
  }
}
