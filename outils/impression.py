"""Assemble les pages dessinées par impression_test.dart en quatre PDF A4."""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image

RACINE = Path(__file__).resolve().parent.parent
PDF = {
    "cartes": "1_cartes_recto_verso",
    "materiel": "2_materiel_recto",
    "surprises": "3_surprises_recto",
    "plateau": "4_plateau_recto",
}


def assembler(prefixe: str) -> str:
    fichiers = sorted((RACINE / "build" / "impression").glob(f"{prefixe}_*.png"))
    pages = [Image.open(f).convert("RGB") for f in fichiers]
    cible = RACINE / "impression" / f"{PDF[prefixe]}.pdf"
    cible.parent.mkdir(exist_ok=True)
    pages[0].save(cible, save_all=True, append_images=pages[1:], resolution=300, quality=82)
    return f"{cible.name} : {len(pages)} pages, {cible.stat().st_size // 1024} Ko"


if __name__ == "__main__":
    with ProcessPoolExecutor(len(PDF)) as ateliers:
        print(*ateliers.map(assembler, PDF), sep="\n")
