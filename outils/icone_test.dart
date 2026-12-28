// Fabrique l'icône de l'appli à partir de la figurine dessinée :
//   flutter test outils/icone_test.dart && dart run flutter_launcher_icons
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petits_soldats/composants/figurine.dart';
import 'package:petits_soldats/logique/modeles.dart';
import 'package:petits_soldats/theme.dart';

void main() {
  for (final (nom, fond, taille) in [
    ('icone', Teintes.table, 400.0),
    ('icone_avant', Colors.transparent, 290.0),
  ]) {
    testWidgets(nom, (t) async {
      t.view.physicalSize = const Size(512, 512);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final cle = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
        key: cle,
        child: ColoredBox(
          color: fond,
          child: Center(
              child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Figurine(
                      classe: Classe.assaut, couleur: const Color(0xFF7DBB5E), taille: taille))),
        ),
      ));
      await t.runAsync(() async {
        final b = cle.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await b.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('icone/$nom.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    });
  }
}
