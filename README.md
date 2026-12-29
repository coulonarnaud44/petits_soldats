# Petits Soldats & Véhicules

Compagnon Android d'un jeu de plateau familial avec des petits soldats en plastique et des voitures.
On se déplace et on tire sur la table ; l'appli retient les morts, les bonus, les véhicules,
les cartes et la victoire.

- Valeurs des règles : `lib/logique/modeles.dart`
- Moteur du jeu : `lib/logique/partie.dart`
- Tests : `flutter test`
- APK : `flutter build apk --release`
- Version sans écran à imprimer : dossier `impression/`, refait par `flutter test outils/impression_test.dart` puis `python outils/impression.py`
