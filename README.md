# Petits Soldats & Véhicules

Compagnon Android d'un jeu de plateau familial avec des petits soldats en plastique et des voitures.
On joue sur la table avec de vrais dés. Mode « Sur la table » : l'appli est la boîte à surprises
(caisses, cartes, missions, coups de théâtre). Mode « Partie suivie » : elle retient aussi les morts,
les véhicules, les grades et la victoire.

- Valeurs des règles : `lib/logique/modeles.dart`
- Moteur du jeu : `lib/logique/partie.dart`
- Tests : `flutter test`
- APK : `flutter build apk --release`
- Version sans écran à imprimer : dossier `impression/`, refait par `flutter test outils/impression_test.dart` puis `python outils/impression.py`
