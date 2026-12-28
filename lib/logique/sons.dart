import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bruitages, du plus discret au plus important : si une action en déclenche
/// plusieurs, seul le dernier de cette liste est joué.
enum Son {
  de,
  carte,
  caisse,
  retour,
  gilet,
  touche,
  vehicule,
  mission,
  frappe,
  explosion,
  victoire,
}

abstract final class Sons {
  static const _cle = 'sons';

  /// Suivi par les boutons « son » de l'accueil et du menu de partie.
  static final actifs = ValueNotifier<bool>(true);

  /// Remplacé dans les tests, qui n'ont pas de haut-parleur.
  static Future<void> Function(Son) lecteur = _lire;
  static final Map<Son, AudioPlayer> _lecteurs = {};

  static Future<void> charger() async {
    final prefs = await SharedPreferences.getInstance();
    actifs.value = prefs.getBool(_cle) ?? true;
  }

  static Future<void> basculer() async {
    actifs.value = !actifs.value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_cle, actifs.value);
  }

  static void jouer(Son son) {
    if (actifs.value) unawaited(lecteur(son));
  }

  static Future<void> _lire(Son son) async {
    try {
      var lecteur = _lecteurs[son];
      if (lecteur == null) {
        lecteur = _lecteurs[son] = AudioPlayer();
        // Ne coupe pas la musique qui tourne déjà sur le téléphone
        await lecteur.setAudioContext(
          AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
        );
        await lecteur.setReleaseMode(ReleaseMode.stop);
      }
      await lecteur.stop();
      await lecteur.play(AssetSource('sons/${son.name}.wav'));
    } catch (e) {
      // Un bruitage raté ne doit jamais gêner la partie
      debugPrint('Son ${son.name} non joué : $e');
    }
  }
}
