/// Tout ce qui décrit une partie : profils, bonus, cartes, joueurs, soldats.
///
/// Les valeurs des règles (déplacements, portées, dégâts, véhicules) sont
/// uniquement ici : pour équilibrer le jeu, il suffit de changer ce fichier.
library;

enum Classe {
  eclaireur('Éclaireur', 4, 1, 1, 'Commando',
      'Monte dans une voiture et en descend dans le même tour.', 'figurine qui court, ou avec des jumelles'),
  assaut('Soldat d\'assaut', 3, 2, 1, 'Polyvalent',
      '+1 en dégâts s\'il attaque à portée courte (1).', 'pose classique au fusil'),
  mitrailleur('Mitrailleur', 2, 2, 2, 'Tir de suppression',
      'Peut diviser ses 2 dégâts sur 2 cibles côte à côte.', 'grosse arme ou bazooka'),
  sniper('Sniper', 1, 4, 2, 'Tir de précision',
      'Ne peut pas bouger et tirer dans le même tour.', 'figurine allongée'),
  medecin('Médecin', 3, 1, 0, 'Soin',
      'Au lieu de tirer, remet en jeu un soldat éliminé à côté de lui (1 fois par tour).',
      'sac à dos, ou un bout de scotch blanc');

  const Classe(this.nom, this.deplacement, this.portee, this.degats, this.capacite, this.detail,
      this.repere);
  final String nom;
  final int deplacement;
  final int portee;
  final int degats;
  final String capacite;
  final String detail;
  final String repere;
}

/// Les règles d'origine ne chiffrent pas les véhicules : ces valeurs sont une
/// proposition de départ, à ajuster après quelques parties.
enum TypeVehicule {
  voiture('Voiture', 6, 2, 3, 'Transport de troupes classique.'),
  moto('Moto', 8, 1, 1, 'Très rapide mais fragile, une seule place.'),
  quatreQuatre('4x4', 6, 2, 3, 'Ignore le malus de terrain difficile.'),
  blinde('Blindé', 4, 4, 2, 'Lent mais très résistant.');

  const TypeVehicule(this.nom, this.deplacement, this.resistance, this.places, this.detail);
  final String nom;
  final int deplacement;
  final int resistance;
  final int places;
  final String detail;
}

enum Bonus {
  adrenaline('Adrénaline', '+2 en déplacement.'),
  munitions('Munitions perforantes',
      'Au prochain tir : dégâts doublés, ou touche une cible derrière un abri.'),
  trousse('Trousse de secours', 'Fait revenir un soldat éliminé sur le plateau.'),
  gilet('Gilet pare-balles', 'Annule la prochaine mort du soldat.'),
  lunette('Lunette de visée', '+2 en portée de tir pour le reste de la partie.');

  const Bonus(this.nom, this.detail);
  final String nom;
  final String detail;
}

enum Carte {
  frappe('Frappe aérienne',
      'Choisis une zone grande comme une main. Au tour suivant, tous les soldats encore dedans sont éliminés.'),
  fumigene('Fumigène',
      'Pose un bout de coton sur le terrain. Personne ne peut tirer à travers pendant 1 tour.'),
  embuscade('Embuscade',
      'Pendant le tour d\'un adversaire : ton soldat caché derrière un décor tire en premier sur l\'ennemi qui s\'approche.'),
  radio('Radio brouillée', 'Bloque les véhicules d\'un adversaire pendant 1 tour.');

  const Carte(this.nom, this.detail);
  final String nom;
  final String detail;
}

enum ModeVictoire {
  elimination('Élimination', 'La dernière équipe qui a encore des soldats gagne.'),
  drapeau('Capture du drapeau', 'Prends le drapeau adverse et ramène-le dans ton camp.'),
  zone('Tenir la zone', 'Garde le point central pendant plusieurs de tes tours d\'affilée.'),
  tours('Tours limités', 'À la fin du dernier tour, le plus de soldats en vie gagne.');

  const ModeVictoire(this.nom, this.detail);
  final String nom;
  final String detail;
}

/// Au début du tour, on pioche une carte si le dé 20 dépasse cette valeur.
const int seuilDeCarte = 15;

typedef Json = Map<String, dynamic>;

class Reglages {
  Reglages({
    this.mode = ModeVictoire.elimination,
    this.toursZone = 3,
    this.toursMax = 10,
    this.cmParPoint = 10,
    this.adrenalinePermanente = false,
    this.avecCartes = true,
    this.enEquipes = false,
  });

  ModeVictoire mode;
  int toursZone;
  int toursMax;

  /// Longueur sur la table d'un point de déplacement ou de portée.
  int cmParPoint;
  bool adrenalinePermanente;
  bool avecCartes;
  bool enEquipes;

  Json toJson() => {
        'mode': mode.name,
        'toursZone': toursZone,
        'toursMax': toursMax,
        'cm': cmParPoint,
        'adrenaline': adrenalinePermanente,
        'cartes': avecCartes,
        'equipes': enEquipes,
      };

  factory Reglages.fromJson(Json j) => Reglages(
        mode: ModeVictoire.values.byName(j['mode'] as String),
        toursZone: j['toursZone'] as int,
        toursMax: j['toursMax'] as int,
        cmParPoint: j['cm'] as int,
        adrenalinePermanente: j['adrenaline'] as bool,
        avecCartes: j['cartes'] as bool,
        enEquipes: j['equipes'] as bool,
      );
}

/// Ce qu'un joueur choisit avant la partie.
class ConfigJoueur {
  ConfigJoueur({
    this.nom = '',
    required this.couleur,
    required this.equipe,
    Map<Classe, int>? soldats,
    Map<TypeVehicule, int>? vehicules,
  })  : soldats = soldats ?? {for (final c in Classe.values) c: c == Classe.assaut ? 2 : 1},
        vehicules = vehicules ??
            {for (final t in TypeVehicule.values) t: t == TypeVehicule.voiture ? 1 : 0};

  static const int soldatsMin = 6;
  static const int soldatsMax = 8;
  static const int assautMin = 2;
  static const int vehiculesMax = 3;

  String nom;
  int couleur;
  int equipe;
  final Map<Classe, int> soldats;
  final Map<TypeVehicule, int> vehicules;

  int get totalSoldats => soldats.values.fold(0, (a, b) => a + b);
  int get totalVehicules => vehicules.values.fold(0, (a, b) => a + b);

  /// Ce qui empêche de jouer cette escouade, ou `null` si elle est valable.
  String? get erreur {
    if (totalSoldats < soldatsMin) return 'Il faut au moins $soldatsMin soldats.';
    if (totalSoldats > soldatsMax) return 'Pas plus de $soldatsMax soldats.';
    if (soldats[Classe.assaut]! < assautMin) return 'Il faut au moins $assautMin soldats d\'assaut.';
    return null;
  }

  /// Simple conseil : la règle dit « maximum recommandé ».
  String? get conseil => soldats[Classe.sniper]! > 1 || soldats[Classe.medecin]! > 1
      ? 'Conseil : 1 sniper et 1 médecin au maximum.'
      : null;

  Json toJson() => {
        'nom': nom,
        'couleur': couleur,
        'equipe': equipe,
        'soldats': {for (final e in soldats.entries) e.key.name: e.value},
        'vehicules': {for (final e in vehicules.entries) e.key.name: e.value},
      };

  factory ConfigJoueur.fromJson(Json j) => ConfigJoueur(
        nom: j['nom'] as String,
        couleur: j['couleur'] as int,
        equipe: j['equipe'] as int,
        soldats: {for (final c in Classe.values) c: (j['soldats'] as Json)[c.name] as int? ?? 0},
        vehicules: {
          for (final t in TypeVehicule.values) t: (j['vehicules'] as Json)[t.name] as int? ?? 0
        },
      );
}

class Joueur {
  Joueur({
    required this.index,
    required this.nom,
    required this.couleur,
    required this.equipe,
    List<Carte>? main,
    this.radioBrouillee = false,
    this.toursZone = 0,
  }) : main = main ?? [];

  final int index;
  final String nom;
  final int couleur;
  final int equipe;
  final List<Carte> main;
  bool radioBrouillee;
  int toursZone;

  Json toJson() => {
        'index': index,
        'nom': nom,
        'couleur': couleur,
        'equipe': equipe,
        'main': [for (final c in main) c.name],
        'radio': radioBrouillee,
        'zone': toursZone,
      };

  factory Joueur.fromJson(Json j) => Joueur(
        index: j['index'] as int,
        nom: j['nom'] as String,
        couleur: j['couleur'] as int,
        equipe: j['equipe'] as int,
        main: [for (final c in j['main'] as List) Carte.values.byName(c as String)],
        radioBrouillee: j['radio'] as bool,
        toursZone: j['zone'] as int,
      );
}

class Soldat {
  Soldat({required this.id, required this.joueur, required this.classe, required this.numero});

  final int id;
  final int joueur;
  final Classe classe;

  /// Numéro dans l'escouade, à écrire sous la figurine pour la reconnaître.
  final int numero;
  String? surnom;
  bool vivant = true;
  Bonus? bonus;
  bool enHauteur = false;
  int? vehicule;

  /// Équipe dont ce soldat porte le drapeau.
  int? drapeau;
  bool aBouge = false;
  bool aTire = false;
  bool aSoigne = false;
  bool estMonte = false;
  bool estDescendu = false;
  int eliminations = 0;

  String get nom => surnom ?? classe.nom;

  void nouveauTour() {
    aBouge = aTire = aSoigne = estMonte = estDescendu = false;
  }

  Json toJson() => {
        'id': id,
        'joueur': joueur,
        'classe': classe.name,
        'numero': numero,
        'surnom': surnom,
        'vivant': vivant,
        'bonus': bonus?.name,
        'hauteur': enHauteur,
        'vehicule': vehicule,
        'drapeau': drapeau,
        'bouge': aBouge,
        'tire': aTire,
        'soigne': aSoigne,
        'monte': estMonte,
        'descendu': estDescendu,
        'eliminations': eliminations,
      };

  factory Soldat.fromJson(Json j) => Soldat(
        id: j['id'] as int,
        joueur: j['joueur'] as int,
        classe: Classe.values.byName(j['classe'] as String),
        numero: j['numero'] as int,
      )
        ..surnom = j['surnom'] as String?
        ..vivant = j['vivant'] as bool
        ..bonus = j['bonus'] == null ? null : Bonus.values.byName(j['bonus'] as String)
        ..enHauteur = j['hauteur'] as bool
        ..vehicule = j['vehicule'] as int?
        ..drapeau = j['drapeau'] as int?
        ..aBouge = j['bouge'] as bool
        ..aTire = j['tire'] as bool
        ..aSoigne = j['soigne'] as bool
        ..estMonte = j['monte'] as bool
        ..estDescendu = j['descendu'] as bool
        ..eliminations = j['eliminations'] as int;
}

class Vehicule {
  Vehicule({required this.id, required this.joueur, required this.type, required this.resistance});

  final int id;
  final int joueur;
  final TypeVehicule type;
  int resistance;
  bool aBouge = false;
  bool aFonce = false;

  /// Malus de choc valable pendant ce tour, et celui préparé pour le suivant.
  bool choc = false;
  bool chocAVenir = false;

  bool get detruit => resistance <= 0;
  int get deplacement => type.deplacement - (choc ? 1 : 0);

  void nouveauTour() {
    aBouge = aFonce = false;
    choc = chocAVenir;
    chocAVenir = false;
  }

  Json toJson() => {
        'id': id,
        'joueur': joueur,
        'type': type.name,
        'resistance': resistance,
        'bouge': aBouge,
        'fonce': aFonce,
        'choc': choc,
        'chocAVenir': chocAVenir,
      };

  factory Vehicule.fromJson(Json j) => Vehicule(
        id: j['id'] as int,
        joueur: j['joueur'] as int,
        type: TypeVehicule.values.byName(j['type'] as String),
        resistance: j['resistance'] as int,
      )
        ..aBouge = j['bouge'] as bool
        ..aFonce = j['fonce'] as bool
        ..choc = j['choc'] as bool
        ..chocAVenir = j['chocAVenir'] as bool;
}

/// Frappe ou fumigène posé sur la table.
///
/// Il se termine quand la main revient au joueur [repere] (celui qui jouait au
/// moment où la carte a été posée) : chacun a donc eu un tour pour réagir.
class Effet {
  Effet({required this.carte, required this.auteur, required this.repere});
  final Carte carte;
  final int auteur;
  final int repere;

  Json toJson() => {'carte': carte.name, 'auteur': auteur, 'repere': repere};
  factory Effet.fromJson(Json j) => Effet(
        carte: Carte.values.byName(j['carte'] as String),
        auteur: j['auteur'] as int,
        repere: j['repere'] as int,
      );
}
