"""Fabrique les bruitages de l'appli (assets/sons) : python outils/sons.py"""
import wave
from pathlib import Path
from typing import List, Tuple

import numpy as np

FE = 22050
ALEA = np.random.default_rng(7)
SORTIE = Path(__file__).resolve().parent.parent / "assets" / "sons"


def temps(duree: float) -> np.ndarray:
    return np.arange(int(FE * duree)) / FE


def souffle(duree: float, lissage: int) -> np.ndarray:
    """Bruit adouci : plus le lissage est grand, plus il est grave."""
    b = np.convolve(ALEA.standard_normal(int(FE * duree)), np.ones(lissage) / lissage, "same")
    return b / np.max(np.abs(b))


def glisse(f0: float, f1: float, duree: float) -> np.ndarray:
    """Note qui glisse d'une fréquence à l'autre."""
    f = np.geomspace(f0, f1, len(temps(duree)))
    return np.sin(2 * np.pi * np.cumsum(f) / FE)


def note(f: float, duree: float, chute: float = 5) -> np.ndarray:
    t = temps(duree)
    onde = np.sin(2 * np.pi * f * t) + 0.4 * np.sin(4 * np.pi * f * t) + 0.2 * np.sin(6 * np.pi * f * t)
    return onde * np.exp(-chute * t) * np.minimum(1, t / 0.006)


def melange(parties: List[Tuple[float, np.ndarray]]) -> np.ndarray:
    fin = max(int(d * FE) + len(s) for d, s in parties)
    total = np.zeros(fin)
    for d, s in parties:
        i = int(d * FE)
        total[i:i + len(s)] += s
    return total


def ecrire(nom: str, son: np.ndarray, volume: float = 0.8) -> None:
    fondu = min(len(son), int(FE * 0.02))
    son = son.copy()
    son[-fondu:] *= np.linspace(1, 0, fondu)
    pcm = (son / np.max(np.abs(son)) * volume * 32767).astype("<i2")
    with wave.open(str(SORTIE / f"{nom}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(FE)
        f.writeframes(pcm.tobytes())


def clac(duree: float = 0.05) -> np.ndarray:
    return souffle(duree, 5) * np.exp(-90 * temps(duree))


ecrire("de", melange([(t, clac() * (1 - t * 0.7)) for t in (0, .07, .15, .24, .35, .48, .63, .8)]), 0.6)
ecrire("carte", melange([(0, souffle(.16, 4) * np.sin(np.pi * temps(.16) / .16) ** 2 * .5),
                         (.12, note(880, .3, 9)), (.22, note(1320, .5, 7))]), 0.6)
ecrire("touche", glisse(1500, 160, .32) * np.exp(-6 * temps(.32)) + .3 * souffle(.32, 3) * np.exp(-30 * temps(.32)))
ecrire("gilet", melange([(0, note(1240, .5, 8)), (0, note(1873, .5, 10)), (0, clac())]), 0.7)
ecrire("vehicule", melange([(0, note(210, .4, 12)), (0, note(337, .4, 14)), (0, clac(.1))]), 0.8)
t = temps(1.5)
ecrire("explosion", souffle(1.5, 45) * np.exp(-2.6 * t) + .9 * glisse(110, 32, 1.5) * np.exp(-3 * t)
       + .5 * souffle(1.5, 6) * np.exp(-12 * t), 0.95)
ecrire("frappe", melange([(0, glisse(1900, 420, 1.1) * np.linspace(.15, .5, len(temps(1.1)))),
                          (1.1, souffle(1.2, 45) * np.exp(-3 * temps(1.2)) * 1.4)]), 0.9)
ecrire("retour", melange([(0, note(523, .3)), (.12, note(659, .3)), (.24, note(784, .5))]), 0.6)
ecrire("caisse", melange([(0, clac(.08)), (.08, note(988, .2, 8)), (.2, note(1319, .5, 6))]), 0.6)
ecrire("mission", melange([(0, note(659, .25)), (.13, note(784, .25)), (.26, note(1047, .25)),
                           (.39, note(1319, .7, 4))]), 0.7)
ecrire("victoire", melange([(0, note(523, .25)), (.16, note(523, .2)), (.3, note(523, .2)), (.44, note(698, .5, 3)),
                            (.44, note(880, .5, 3)), (.86, note(784, .3)), (1.04, note(1047, 1.2, 2.5)),
                            (1.04, note(784, 1.2, 2.5)), (1.04, note(1319, 1.2, 2.5))]), 0.75)
