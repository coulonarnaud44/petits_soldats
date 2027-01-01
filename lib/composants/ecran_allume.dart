import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Garde l'écran allumé tant qu'au moins un écran de jeu est affiché.
mixin EcranAllume<T extends StatefulWidget> on State<T> {
  static const _canal = MethodChannel('petits_soldats/ecran');

  /// Écrans affichés : pendant une revanche, la nouvelle partie s'ouvre avant
  /// que l'ancienne se ferme.
  static int _ouverts = 0;

  @override
  void initState() {
    super.initState();
    _ouverts++;
    _appliquer();
  }

  @override
  void dispose() {
    _ouverts--;
    _appliquer();
    super.dispose();
  }

  static Future<void> _appliquer() async {
    try {
      await _canal.invokeMethod<void>('garderAllume', _ouverts > 0);
    } on MissingPluginException {
      // Hors Android (tests) : rien à faire
    }
  }
}
