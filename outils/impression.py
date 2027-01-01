"""Assemble les pages dessinées par impression_test.dart en cinq PDF A4."""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image

RACINE = Path(__file__).resolve().parent.parent
PDF = {
    "cartes": "1_cartes_recto_verso",
    "materiel": "2_materiel_recto",
    "surprises": "3_surprises_recto",
    "plateau": "4_plateaux_a_assembler",
    "notice": "5_notices_joueurs_recto_verso",
}


def assembler(prefixe: str) -> str:
    fichiers = sorted((RACINE / "build" / "impression").glob(f"{prefixe}_*.png"))
    pages = [Image.open(f).convert("RGB") for f in fichiers]
    cible = RACINE / "impression" / f"{PDF[prefixe]}.pdf"
    cible.parent.mkdir(exist_ok=True)
    pages[0].save(cible, save_all=True, append_images=pages[1:], resolution=300, quality=82)
    return f"{cible.name} : {len(pages)} pages, {cible.stat().st_size // 1024} Ko"


def apercu() -> str:
    """Assemble les 10 plateaux à partir des vraies pages, comme sur la table."""
    ordre = [[1, 8, 3, 4, 5], [6, 7, 2, 9, 10]]
    ppm = 300 / 25.4
    # Place du dessin sur la page : voir _pagePlateau
    cadre = tuple(round(v * ppm) for v in (15, 12, 195, 282))
    l, h = 240, 360
    image = Image.new("RGB", (5 * 2 * l, 2 * 2 * h))
    for y, rangee in enumerate(ordre):
        for x, n in enumerate(rangee):
            for q in range(4):
                page = RACINE / "build" / "impression" / f"plateau_{4 * n - 1 + q:02}.png"
                feuille = Image.open(page).convert("RGB").crop(cadre).resize((l, h))
                image.paste(feuille, ((2 * x + q % 2) * l, (2 * y + q // 2) * h))
    image.save(RACINE / "impression" / "apercu_plateau.png")
    return "apercu_plateau.png : les 10 plateaux assemblés"


if __name__ == "__main__":
    with ProcessPoolExecutor(len(PDF)) as ateliers:
        print(*ateliers.map(assembler, PDF), sep="\n")
    print(apercu())
