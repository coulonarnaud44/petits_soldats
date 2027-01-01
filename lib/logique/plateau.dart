import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Façon de mesurer : à la réglette, ou en comptant les cases du plateau
/// imprimé (10 cm = 1 case).
abstract final class Plateau {
  static const _cle = 'enCases';
  static final enCases = ValueNotifier<bool>(false);

  static Future<void> charger() async {
    enCases.value = (await SharedPreferences.getInstance()).getBool(_cle) ?? false;
  }

  static Future<void> choisir(bool cases) async {
    enCases.value = cases;
    await (await SharedPreferences.getInstance()).setBool(_cle, cases);
  }

  /// Traduit les distances d'un texte : « 20 cm » devient « 2 cases ».
  static String dire(String texte) => !enCases.value
      ? texte
      : texte.replaceAll('à moins de 10 cm', 'dans la même case ou à côté').replaceAllMapped(
          RegExp(r'(\d+)0 cm'),
          (m) {
            final n = int.parse(m[1]!);
            return '$n case${n > 1 ? 's' : ''}';
          },
        );
}
