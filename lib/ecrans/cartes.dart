import 'package:flutter/material.dart';

import '../composants/communs.dart';
import '../composants/tirage.dart';
import '../logique/boite.dart';
import '../theme.dart';

/// Une famille de cartes, avec les mots du formulaire. `null` = mission.
typedef _Famille = ({Paquet? paquet, String nom, String question, String exemple});

const List<_Famille> _familles = [
  (
    paquet: Paquet.bonus,
    nom: 'Caisse',
    question: 'Que gagne le soldat ?',
    exemple: 'Ex. : il peut sauter par-dessus un mur.',
  ),
  (
    paquet: Paquet.carte,
    nom: 'Événement',
    question: 'Que fait le joueur avec ?',
    exemple: 'Ex. : échange deux soldats de place.',
  ),
  (
    paquet: Paquet.theatre,
    nom: 'Coup de théâtre',
    question: 'Qu\'arrive-t-il à toute la table ?',
    exemple: 'Ex. : le chat passe, tous les soldats se couchent.',
  ),
  (
    paquet: null,
    nom: 'Mission secrète',
    question: 'Quel est le défi ?',
    exemple: 'Ex. : mets un soldat sous une chaise.',
  ),
];

IconData _icone(CartePerso c) => c.paquet == null ? Icons.lock : iconesPerso[c.dessin];
Color _couleur(Paquet? p) => p == null ? Teintes.encre : couleurPaquet(p);

/// Les cartes inventées par la famille.
class EcranCartes extends StatelessWidget {
  const EcranCartes({super.key, required this.boite});
  final Boite boite;

  Future<void> _ouvrir(BuildContext context, [CartePerso? c]) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _Formulaire(boite: boite, carte: c),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nos cartes')),
    body: FondCarte(
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: boite,
          builder: (context, _) => Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (boite.cartes.isEmpty)
                      Fiche(
                        child: Column(
                          children: [
                            const Icon(Icons.auto_awesome, size: 60, color: Teintes.action),
                            const SizedBox(height: 8),
                            Text('À toi d\'inventer !', style: styleTitre(22)),
                            const SizedBox(height: 8),
                            const Text(
                              'Crée une carte : elle sera mélangée avec les autres et sortira '
                              'au hasard pendant vos parties sur la table.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 16, height: 1.35),
                            ),
                          ],
                        ),
                      ),
                    for (final f in _familles)
                      if (boite.cartes.any((c) => c.paquet == f.paquet)) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                          child: Text(f.nom, style: styleTitre(18, Teintes.carton)),
                        ),
                        Fiche(
                          marge: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            children: [
                              for (final c in boite.cartes.where((c) => c.paquet == f.paquet))
                                ListTile(
                                  leading: Icon(_icone(c), size: 32, color: _couleur(c.paquet)),
                                  title: Text(
                                    c.paquet == null ? c.texte : c.nom,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: c.paquet == null
                                      ? null
                                      : Text(c.texte, style: const TextStyle(fontSize: 15)),
                                  trailing: const Icon(Icons.edit, color: Teintes.encreDouce),
                                  onTap: () => _ouvrir(context, c),
                                ),
                            ],
                          ),
                        ),
                      ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: GrosBouton(
                  'Créer une carte',
                  icone: Icons.add,
                  onPressed: () => _ouvrir(context),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Création ou modification d'une carte. Seuls les champs utiles à la famille
/// choisie sont affichés.
class _Formulaire extends StatefulWidget {
  const _Formulaire({required this.boite, this.carte});
  final Boite boite;
  final CartePerso? carte;

  @override
  State<_Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends State<_Formulaire> {
  late final _nom = TextEditingController(text: widget.carte?.nom);
  late final _texte = TextEditingController(text: widget.carte?.texte);
  late _Famille _famille = widget.carte == null
      ? _familles.first
      : _familles.firstWhere((f) => f.paquet == widget.carte!.paquet);
  late int _dessin = widget.carte?.dessin ?? 0;

  bool get _mission => _famille.paquet == null;

  /// Ce qu'il reste à remplir, ou `null` si la carte est prête.
  String? get _manque => !_mission && _nom.text.trim().isEmpty
      ? 'Il manque le nom'
      : _texte.text.trim().isEmpty
      ? 'Il manque le texte'
      : null;

  bool get _modifie {
    final c = widget.carte;
    return _nom.text.trim() != (c?.nom ?? '') ||
        _texte.text.trim() != (c?.texte ?? '') ||
        (c != null && (_dessin != c.dessin || _famille.paquet != c.paquet));
  }

  @override
  void dispose() {
    _nom.dispose();
    _texte.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    final page = Navigator.of(context);
    final c = widget.boite.enregistrerCarte(
      id: widget.carte?.id,
      paquet: _famille.paquet,
      nom: _mission ? '' : _nom.text.trim(),
      texte: _texte.text.trim(),
      dessin: _dessin,
    );
    page.pop();
    if (c.paquet != null) {
      // La carte terminée, comme elle sortira pendant la partie
      await montrerTirage(page.context, Surprise(c.paquet!, c.id, c), anime: false);
    }
  }

  Future<void> _supprimer() async {
    if (!await confirmer(
      context,
      'Supprimer la carte ?',
      'Elle ne sortira plus pendant les parties.',
      'Supprimer',
    )) {
      return;
    }
    widget.boite.supprimerCarte(widget.carte!.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _quitter() async {
    if (!_modifie ||
        await confirmer(
          context,
          'Quitter sans garder ?',
          'Ce que tu as écrit sera perdu.',
          'Quitter',
        )) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (parti, _) {
      if (!parti) _quitter();
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.carte == null ? 'Nouvelle carte' : 'Modifier'),
        actions: [
          if (widget.carte != null)
            IconButton(
              tooltip: 'Supprimer la carte',
              icon: const Icon(Icons.delete_outline),
              onPressed: _supprimer,
            ),
        ],
      ),
      body: FondCarte(
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Fiche(child: _champs()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: GrosBouton(
                  _manque ?? 'Garder cette carte',
                  icone: _manque == null ? Icons.check : null,
                  onPressed: _manque == null ? _enregistrer : null,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _champs() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Quelle sorte de carte ?', style: styleTitre(18)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final f in _familles)
            ChoiceChip(
              avatar: Icon(
                f.paquet == null ? Icons.lock : iconePaquet(f.paquet!),
                color: _couleur(f.paquet),
              ),
              showCheckmark: false,
              label: Text(f.nom, style: const TextStyle(fontSize: 16, color: Teintes.encre)),
              backgroundColor: Teintes.carton,
              selectedColor: const Color(0xFFF6C9A6),
              selected: f == _famille,
              onSelected: (_) => setState(() => _famille = f),
            ),
        ],
      ),
      if (!_mission) ...[
        const SizedBox(height: 16),
        Text('Son nom', style: styleTitre(18)),
        TextField(
          key: const ValueKey('nom'),
          controller: _nom,
          maxLength: 24,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          style: const TextStyle(fontSize: 19),
          decoration: const InputDecoration(hintText: 'Ex. : Bottes à ressort'),
          onChanged: (_) => setState(() {}),
        ),
      ],
      const SizedBox(height: 12),
      Text(_famille.question, style: styleTitre(18)),
      TextField(
        key: const ValueKey('texte'),
        controller: _texte,
        maxLength: 140,
        minLines: 2,
        maxLines: 4,
        textCapitalization: TextCapitalization.sentences,
        style: const TextStyle(fontSize: 18),
        decoration: InputDecoration(hintText: _famille.exemple, hintMaxLines: 2),
        onChanged: (_) => setState(() {}),
      ),
      if (!_mission) ...[
        const SizedBox(height: 12),
        Text('Son dessin', style: styleTitre(18)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, icone) in iconesPerso.indexed)
              Semantics(
                button: true,
                selected: i == _dessin,
                label: 'Dessin ${i + 1}',
                child: InkWell(
                  key: ValueKey('dessin-$i'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _dessin = i),
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: i == _dessin ? _couleur(_famille.paquet) : Teintes.cartonSombre,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icone,
                      size: 30,
                      color: i == _dessin ? Colors.white : Teintes.encre,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ],
  );
}
