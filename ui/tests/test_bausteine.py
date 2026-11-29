"""Reine Unit-Tests fuer ui/bausteine.py, ohne Datenbankzugriff noetig.

Die frueheren Tests fuer foto_url_gueltig() (P2-3) sind entfallen, weil die Funktion
seit der Umstellung auf tier_bild/bildspeicher.py (Phase 9, Bildverwaltung) nicht mehr
aufgerufen wird und entfernt wurde. Diese Datei bleibt als Ablageort fuer kuenftige
reine Unit-Tests von bausteine.py bestehen.
"""

from __future__ import annotations

import bausteine  # noqa: F401
