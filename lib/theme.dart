import 'package:flutter/material.dart';

/// Couleurs de l'appli : une table de jeu verte et des fiches en carton.
abstract final class Teintes {
  static const table = Color(0xFF34402A);
  static const relief = Color(0xFF45543A);
  static const tableSombre = Color(0xFF232C1C);
  static const carton = Color(0xFFF3EDDC);
  static const cartonSombre = Color(0xFFE0D7BE);
  static const encre = Color(0xFF232A1B);
  static const encreDouce = Color(0xFF5C6250);
  static const action = Color(0xFFE8772E);
  static const danger = Color(0xFFB3362A);
}

/// Couleurs de plastique des armées.
const List<({String nom, Color teinte})> couleursArmees = [
  (nom: 'Vert', teinte: Color(0xFF4F8A3C)),
  (nom: 'Sable', teinte: Color(0xFFCFA255)),
  (nom: 'Bleu', teinte: Color(0xFF3F7FC1)),
  (nom: 'Rouge', teinte: Color(0xFFC9483B)),
  (nom: 'Gris', teinte: Color(0xFF84909A)),
  (nom: 'Violet', teinte: Color(0xFF8A62B0)),
];

Color couleurArmee(int i) => couleursArmees[i % couleursArmees.length].teinte;

const policeTitre = 'BlackOpsOne';

TextStyle styleTitre(double taille, [Color couleur = Teintes.encre]) =>
    TextStyle(fontFamily: policeTitre, fontSize: taille, color: couleur, height: 1.1);

ThemeData creerTheme() {
  final schema = ColorScheme.fromSeed(seedColor: Teintes.table).copyWith(
    primary: Teintes.table,
    onPrimary: Teintes.carton,
    secondary: Teintes.action,
    surface: Teintes.carton,
    onSurface: Teintes.encre,
    error: Teintes.danger,
  );
  return ThemeData(
    colorScheme: schema,
    scaffoldBackgroundColor: Teintes.table,
    appBarTheme: AppBarTheme(
      backgroundColor: Teintes.tableSombre,
      foregroundColor: Teintes.carton,
      titleTextStyle: styleTitre(20, Teintes.carton),
      scrolledUnderElevation: 0,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Teintes.carton,
      showDragHandle: true,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Teintes.carton,
      titleTextStyle: styleTitre(20),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Teintes.tableSombre,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(fontFamily: 'Roboto', color: Teintes.carton, fontSize: 15),
    ),
  );
}
