import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logique/modeles.dart';
import '../theme.dart';

/// Fond de l'appli : courbes de niveau d'une carte d'état-major.
class FondCarte extends StatelessWidget {
  const FondCarte({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    // Heure et batterie en clair sur le fond vert
    value: SystemUiOverlayStyle.light,
    child: CustomPaint(
      painter: const _PeintreRelief(),
      child: SizedBox.expand(child: child),
    ),
  );
}

class _PeintreRelief extends CustomPainter {
  const _PeintreRelief();

  @override
  void paint(Canvas toile, Size t) {
    toile.clipRect(Offset.zero & t);
    toile.drawRect(Offset.zero & t, Paint()..color = Teintes.table);
    final trait = Paint()
      ..color = Teintes.relief
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final sommets = [
      (Offset(t.width * 0.88, t.height * 0.14), 1.0),
      (Offset(t.width * 0.08, t.height * 0.52), 2.3),
      (Offset(t.width * 0.8, t.height * 0.9), 4.1),
    ];
    for (final (centre, phase) in sommets) {
      for (var n = 1; n <= 6; n++) {
        final chemin = Path();
        for (var i = 0; i <= 72; i++) {
          final a = i * pi / 36;
          final r = n * 27.0 * (1 + 0.16 * sin(2 * a + phase) + 0.09 * sin(3 * a + phase * 2));
          final p = centre + Offset(cos(a) * r * 1.15, sin(a) * r);
          i == 0 ? chemin.moveTo(p.dx, p.dy) : chemin.lineTo(p.dx, p.dy);
        }
        toile.drawPath(chemin, trait);
      }
    }
  }

  @override
  bool shouldRepaint(_PeintreRelief a) => false;
}

/// Fiche en carton posée sur la table.
class Fiche extends StatelessWidget {
  const Fiche({super.key, required this.child, this.marge = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets marge;

  @override
  Widget build(BuildContext context) => Material(
    color: Teintes.carton,
    borderRadius: BorderRadius.circular(14),
    child: Padding(padding: marge, child: child),
  );
}

/// Gros bouton d'action, facile à viser pour un enfant.
class GrosBouton extends StatelessWidget {
  const GrosBouton(
    this.texte, {
    super.key,
    required this.onPressed,
    this.icone,
    this.couleur = Teintes.action,
  });
  final String texte;
  final VoidCallback? onPressed;
  final IconData? icone;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final clair = couleur.computeLuminance() > 0.24;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: couleur,
          foregroundColor: clair ? Teintes.encre : Colors.white,
          disabledBackgroundColor: Teintes.cartonSombre,
          disabledForegroundColor: Teintes.encreDouce,
          minimumSize: const Size(0, 54),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: onPressed == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                onPressed!();
              },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icone != null) ...[Icon(icone, size: 22), const SizedBox(width: 10)],
            Flexible(
              child: Text(
                texte,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Réglage « moins / valeur / plus ».
class Compteur extends StatelessWidget {
  const Compteur({
    super.key,
    required this.valeur,
    required this.onChange,
    this.min = 0,
    this.max = 99,
    this.pas = 1,
    this.unite = '',
  });
  final int valeur;
  final int min;
  final int max;
  final int pas;
  final String unite;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Moins',
        iconSize: 30,
        color: Teintes.table,
        onPressed: valeur - pas >= min ? () => onChange(valeur - pas) : null,
        icon: const Icon(Icons.remove_circle_outline),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 24),
        child: Text('$valeur$unite', textAlign: TextAlign.center, style: styleTitre(20)),
      ),
      IconButton(
        tooltip: 'Plus',
        iconSize: 30,
        color: Teintes.table,
        onPressed: valeur + pas <= max ? () => onChange(valeur + pas) : null,
        icon: const Icon(Icons.add_circle_outline),
      ),
    ],
  );
}

IconData iconeBonus(Bonus b) => switch (b) {
  Bonus.adrenaline => Icons.bolt,
  Bonus.munitions => Icons.local_fire_department,
  Bonus.trousse => Icons.medical_services,
  Bonus.gilet => Icons.shield,
  Bonus.lunette => Icons.gps_fixed,
};

IconData iconeCarte(Carte c) => switch (c) {
  Carte.frappe => Icons.flight,
  Carte.fumigene => Icons.cloud,
  Carte.embuscade => Icons.visibility_off,
  Carte.radio => Icons.wifi_off,
};

IconData iconeMode(ModeVictoire m) => switch (m) {
  ModeVictoire.elimination => Icons.gps_fixed,
  ModeVictoire.drapeau => Icons.flag,
  ModeVictoire.zone => Icons.adjust,
  ModeVictoire.tours => Icons.timer_outlined,
};

/// Demande une confirmation ; renvoie vrai seulement si on accepte.
Future<bool> confirmer(BuildContext context, String titre, String texte, String oui) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titre),
        content: Text(texte, style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(oui)),
        ],
      ),
    ) ??
    false;
