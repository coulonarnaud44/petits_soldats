"""Assemble les pages dessinées par impression_test.dart en deux PDF A4."""
from pathlib import Path

from PIL import Image

RACINE = Path(__file__).resolve().parent.parent

for prefixe, nom in (("cartes", "1_cartes_recto_verso"), ("materiel", "2_materiel_recto")):
    fichiers = sorted((RACINE / "build" / "impression").glob(f"{prefixe}_*.png"))
    pages = [Image.open(f).convert("RGB") for f in fichiers]
    cible = RACINE / "impression" / f"{nom}.pdf"
    cible.parent.mkdir(exist_ok=True)
    pages[0].save(cible, save_all=True, append_images=pages[1:], resolution=300, quality=82)
    print(f"{cible.name} : {len(pages)} pages, {cible.stat().st_size // 1024} Ko")
