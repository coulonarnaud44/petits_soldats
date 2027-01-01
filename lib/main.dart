import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ecrans/accueil.dart';
import 'logique/plateau.dart';
import 'logique/sons.dart';
import 'logique/voix.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Sons.charger();
  Voix.charger();
  Plateau.charger();

  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Black Ops One',
    ], await rootBundle.loadString('assets/polices/OFL.txt'));
  });
  runApp(const PetitsSoldats());
}

class PetitsSoldats extends StatelessWidget {
  const PetitsSoldats({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Petits Soldats',
    debugShowCheckedModeBanner: false,
    theme: creerTheme(),
    navigatorObservers: [suiviEcrans],
    home: const EcranAccueil(),
  );
}
