import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lit les cartes à voix haute : le téléphone reste au milieu de la table et
/// les plus petits jouent sans savoir lire.
abstract final class Voix {
  static const _cle = 'voix';
  static final active = ValueNotifier<bool>(true);

  /// Remplacé dans les tests.
  static Future<void> Function(String) lecteur = _lire;
  static FlutterTts? _moteur;

  /// Numéro de la dernière demande : une lecture en attente est abandonnée si
  /// on ferme la carte ou si une autre arrive.
  static int _demande = 0;

  static Future<void> charger() async {
    active.value = (await SharedPreferences.getInstance()).getBool(_cle) ?? true;
  }

  static Future<void> basculer() async {
    active.value = !active.value;
    if (!active.value) taire();
    await (await SharedPreferences.getInstance()).setBool(_cle, active.value);
  }

  /// Lecture automatique, seulement si la voix est active.
  static void annoncer(String texte) {
    if (active.value) dire(texte);
  }

  /// Lecture demandée en touchant « Écouter », même si la voix est coupée.
  static void dire(String texte) {
    _demande++;
    unawaited(lecteur(texte));
  }

  static void taire() {
    _demande++;
    unawaited(_arreter());
  }

  static Future<void> _arreter() async {
    try {
      await _moteur?.stop();
    } catch (e) {
      debugPrint('Voix non arrêtée : $e');
    }
  }

  static Future<void> _lire(String texte) async {
    final moi = _demande;
    try {
      // Laisse finir le bruitage de la carte
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (moi != _demande) return;
      var moteur = _moteur;
      if (moteur == null) {
        moteur = FlutterTts();
        await moteur.setLanguage('fr-FR');
        await moteur.setSpeechRate(0.5);
        _moteur = moteur;
      }
      if (moi != _demande) return;
      await moteur.stop();
      await moteur.speak(texte);
    } catch (e) {
      // Pas de voix installée : la carte reste lisible à l'écran
      debugPrint('Voix indisponible : $e');
    }
  }
}
