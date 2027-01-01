import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logique/boite.dart';
import '../logique/modeles.dart';
import '../logique/sons.dart';
import '../logique/voix.dart';
import '../theme.dart';
import 'animations.dart';
import 'communs.dart';

const _bleuCaisse = Color(0xFF2F6DAB);

IconData iconePaquet(Paquet p) => switch (p) {
  Paquet.bonus => Icons.inventory_2,
  Paquet.carte => Icons.style,
  Paquet.theatre => Icons.theater_comedy,
};

Color couleurPaquet(Paquet p) => switch (p) {
  Paquet.bonus => _bleuCaisse,
  Paquet.carte => Teintes.action,
  Paquet.theatre => const Color(0xFF7A4E9E),
};

/// Dessins proposés pour les cartes inventées. Les cartes enregistrées gardent
/// le numéro : ajouter seulement à la fin.
const List<IconData> iconesPerso = [
  Icons.star,
  Icons.favorite,
  Icons.bolt,
  Icons.rocket_launch,
  Icons.pets,
  Icons.bug_report,
  Icons.smart_toy,
  Icons.castle,
  Icons.anchor,
  Icons.ac_unit,
  Icons.local_fire_department,
  Icons.water_drop,
  Icons.icecream,
  Icons.cookie,
  Icons.key,
  Icons.construction,
  Icons.music_note,
  Icons.visibility,
  Icons.sports_soccer,
  Icons.auto_awesome,
];

IconData iconeSurprise(Surprise s) => s.perso != null
    ? iconesPerso[s.perso!.dessin % iconesPerso.length]
    : switch (s.paquet) {
        Paquet.bonus => iconeBonus(Bonus.values[s.numero]),
        Paquet.carte => iconeCarte(Carte.values[s.numero]),
        Paquet.theatre => switch (Theatre.values[s.numero]) {
          Theatre.pluie => Icons.water_drop,
          Theatre.soleil => Icons.wb_sunny,
          Theatre.parachute => Icons.paragliding,
          Theatre.treve => Icons.cake,
          Theatre.seisme => Icons.landslide,
          Theatre.renforts => Icons.group_add,
          Theatre.brouillard => Icons.foggy,
          Theatre.salut => Icons.military_tech,
          Theatre.calme => Icons.bedtime,
        },
      };

/// Montre le tirage de [s] : la boîte tremble, les cartes défilent de moins en
/// moins vite, puis la bonne se retourne. Un toucher saute l'animation.
///
/// Avec [choix], on répond « la jouer » (vrai) ou « la garder » (faux).
Future<bool?> montrerTirage(
  BuildContext context,
  Surprise s, {
  bool anime = true,
  bool choix = false,
}) => showDialog<bool>(
  context: context,
  barrierColor: Colors.black87,
  // Une carte à jouer ou à garder ne doit pas disparaître par mégarde
  barrierDismissible: !choix,
  builder: (_) => _Tirage(surprise: s, anime: anime, choix: choix),
).whenComplete(Voix.taire);

class _Tirage extends StatefulWidget {
  const _Tirage({required this.surprise, required this.anime, required this.choix});
  final Surprise surprise;
  final bool anime;
  final bool choix;

  @override
  State<_Tirage> createState() => _TirageState();
}

class _TirageState extends State<_Tirage> with SingleTickerProviderStateMixin {
  /// Part du temps où la boîte tremble, avant le défilement.
  static const _tremblement = 0.28;
  static const _cartesVues = 17;

  late final AnimationController _temps;
  int _derniere = -1;
  late bool _fini = !widget.anime;

  @override
  void initState() {
    super.initState();
    _temps = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
      value: widget.anime ? 0 : 1,
    );
    if (_fini) return;
    Sons.jouer(Son.de);
    _temps
      ..addListener(_cliquer)
      ..addStatusListener((e) {
        if (e.isCompleted) _reveler();
      })
      ..forward();
  }

  @override
  void dispose() {
    _temps.dispose();
    super.dispose();
  }

  void _reveler() {
    if (_fini) return;
    if (!widget.surprise.rien) {
      HapticFeedback.heavyImpact();
      Sons.jouer(widget.surprise.paquet == Paquet.bonus ? Son.caisse : Son.carte);
    }
    Voix.annoncer(widget.surprise.aLire);
    setState(() => _fini = true);
  }

  /// Rang de la carte visible pendant le défilement ; la dernière est la bonne.
  int get _rang {
    final v = (_temps.value - _tremblement) / (1 - _tremblement);
    return v <= 0 ? -1 : (Curves.easeOutCubic.transform(min(v, 1)) * _cartesVues).floor();
  }

  void _cliquer() {
    if (_rang == _derniere) return;
    _derniere = _rang;
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.surprise;
    final teinte = couleurPaquet(s.paquet);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _fini ? null : () => _temps.value = 1,
      child: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: _fini
                  ? TweenAnimationBuilder<double>(
                      tween: Tween(begin: widget.anime ? 0.5 : 1, end: 1),
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutBack,
                      builder: (_, v, w) => Transform.scale(scale: v, child: w),
                      child: _carte(context, s, teinte),
                    )
                  : AnimatedBuilder(animation: _temps, builder: (_, _) => _defilement(s, teinte)),
            ),
          ),
          if (_fini && widget.anime && !s.rien)
            Positioned.fill(
              child: Confettis(couleurs: [teinte, Teintes.carton, const Color(0xFFF2C14E)]),
            ),
        ],
      ),
    );
  }

  Widget _defilement(Surprise s, Color teinte) {
    final rang = _rang;
    final IconData icone;
    if (rang < 0) {
      icone = iconePaquet(s.paquet);
    } else if (rang == _cartesVues) {
      icone = iconeSurprise(s);
    } else {
      // Le compte à rebours tombe pile sur la carte tirée
      final n = (s.numero - (_cartesVues - rang)) % s.paquet.sortes;
      icone = iconeSurprise(Surprise(s.paquet, n));
    }
    final angle = rang < 0
        ? sin(_temps.value * 150) * 0.12 * (_temps.value / _tremblement)
        : (rang.isEven ? 0.03 : -0.03);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.rotate(
          angle: angle,
          child: Container(
            width: 210,
            height: 260,
            decoration: BoxDecoration(
              color: rang < 0 ? teinte : Teintes.carton,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: rang < 0 ? Teintes.carton : teinte, width: 8),
            ),
            child: Icon(icone, size: 120, color: rang < 0 ? Teintes.carton : teinte),
          ),
        ),
        const SizedBox(height: 20),
        Text(s.paquet.nom, textAlign: TextAlign.center, style: _titre),
      ],
    );
  }

  static final _titre = styleTitre(22, Teintes.carton).copyWith(decoration: TextDecoration.none);

  Widget _carte(BuildContext context, Surprise s, Color teinte) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Material(
      color: Teintes.carton,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: teinte, width: 6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            color: teinte,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            child: Text(
              s.paquet.nom,
              textAlign: TextAlign.center,
              style: styleTitre(
                17,
                teinte.computeLuminance() > 0.24 ? Teintes.encre : Colors.white,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(iconeSurprise(s), size: 100, color: teinte),
                const SizedBox(height: 10),
                Text(s.nom, textAlign: TextAlign.center, style: styleTitre(28)),
                const SizedBox(height: 10),
                Text(
                  s.texte,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 19, height: 1.35),
                ),
                const SizedBox(height: 12),
                Text(
                  s.consigne,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, height: 1.3, color: Teintes.encreDouce),
                ),
                const SizedBox(height: 18),
                if (widget.choix) ...[
                  GrosBouton(
                    'Je la joue',
                    icone: Icons.play_arrow,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                  const SizedBox(height: 10),
                  GrosBouton(
                    'Je la garde',
                    icone: Icons.back_hand,
                    couleur: Teintes.cartonSombre,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ] else
                  GrosBouton('Compris !', onPressed: () => Navigator.pop(context)),
                TextButton.icon(
                  onPressed: () => Voix.dire(s.aLire),
                  icon: const Icon(Icons.volume_up),
                  label: const Text('Écouter', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
