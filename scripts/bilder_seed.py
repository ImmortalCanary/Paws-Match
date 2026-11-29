#!/usr/bin/env python
"""Kopiert die versionierten Demobilder von assets/images/animals/ nach
ui/static/tierfotos/ (Laufzeit-Ablage, aus der Streamlit tatsaechlich ausliefert - siehe
docs/image-management-plan.md Abschnitt 7 und ui/bildspeicher.py::LokalerBildspeicher).

assets/images/animals/<tierart-ordner>/<slug>.<endung> ist die dauerhaft versionierte Quelle
(bleibt im Repo, egal welches Bildspeicher-Backend produktiv genutzt wird).
ui/static/tierfotos/<tierart-ordner>/<slug>.<endung> ist die Laufzeit-Ablage fuer den lokalen
Bildspeicher (BILDSPEICHER_BACKEND=lokal, Standard) - nur von dort liefert Streamlit Dateien
aus (enableStaticServing, siehe .streamlit/config.toml).

Dies ist das lokale Pendant zum Azure-Importmechanismus aus dem Plan (Abschnitt 6,
"Seed-/Importmechanismus"): dort wird dieselbe Quelle stattdessen in den Blob-Container
hochgeladen, hier wird sie in den lokalen Static-Ordner kopiert.

Wiederholbar ausfuehrbar (idempotent): ueberschreibt vorhandene gleichnamige Dateien im Ziel.
Loescht nichts, das im Ziel liegt, aber keine Entsprechung in der Quelle hat - ein manuell im
Ziel abgelegtes Testbild bleibt also unberuehrt.

Aufruf: python scripts/bilder_seed.py
"""

from __future__ import annotations

import shutil
import sys
from pathlib import Path

REPO_WURZEL = Path(__file__).resolve().parent.parent
QUELLE = REPO_WURZEL / "assets" / "images" / "animals"
ZIEL = REPO_WURZEL / "ui" / "static" / "tierfotos"


def seed() -> int:
    if not QUELLE.is_dir():
        print(f"Quellordner fehlt, nichts zu tun: {QUELLE}", file=sys.stderr)
        return 0
    anzahl = 0
    for datei in sorted(QUELLE.rglob("*")):
        if not datei.is_file():
            continue
        relativ = datei.relative_to(QUELLE)
        ziel_datei = ZIEL / relativ
        ziel_datei.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(datei, ziel_datei)
        anzahl += 1
    print(f"{anzahl} Bilddatei(en) von {QUELLE} nach {ZIEL} kopiert.")
    return anzahl


if __name__ == "__main__":
    seed()
