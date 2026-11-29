"""Phase 7 der Extrem-/Lasttestkampagne (context/Testfaelle.md): Robustheit und Sonderfaelle -
der UI-/Session-seitige Teil.

Die SQL-seitigen Punkte (1 Leere-DB-Alternative, 2 Umlaut-Roundtrip direkt in der DB, 3
Zeitzonen/Schaltjahr-Grenzen, 4 NULL-Exzesse, 6 datenstatus in Matching/Ausgabe) stehen in
paws_and_match/07_tests/04_extrem_tests.sql (Abschnitt "Phase 7"). Diese Datei deckt die
verbleibenden, python-/streamlit-seitigen Teile ab:

- Punkt 2 (zusaetzlich zum SQL-Roundtrip): ein kurzer, echter UI-Check ueber ui/queries.py
  und einen tatsaechlichen Seitenaufbau (Galerie), nicht nur rohes SQL.
- Punkt 5: Session-Timeout nach simulierter Inaktivitaet (kein echtes 20-Minuten-Warten,
  sondern Manipulation von st.session_state["letzte_aktivitaet"]), 5x falsches Passwort
  hintereinander (Rate-Limit/Sperrverhalten dokumentieren - es existiert keins, siehe Befund
  unten), bcrypt-Hash-Verifikation anhand eines echten, in der Datenbank gespeicherten Hashes.
"""

from __future__ import annotations

import time
from pathlib import Path

import pytest
from streamlit.testing.v1 import AppTest

import auth
import db
import queries

UI = Path(__file__).resolve().parents[1]
DEMO_PASSWORT = "paws2026"
DEMO_EMAIL = "team1@example.org"

# Eigener Bereich oberhalb aller SQL-Testbereiche dieser Kampagne (900001/950001/955001/957001-
# 957201 aus 04_extrem_tests.sql) - keine Kollision moeglich.
TEST_ID = 957301


def _lauf(seite: str, zustand: dict | None = None) -> AppTest:
    """Wie test_ablauf.py::_lauf, zusaetzlich mit auth.aktivitaet_aktualisieren() VOR dem
    Seitenaufbau - exakt dieselbe Reihenfolge wie in app.py (Zeile 136-139: die Inaktivitaets-
    pruefung laeuft dort vor seitenleiste()/seiten(), damit ein Ablauf sofort den unangemeldeten
    Zustand zeigt statt erst beim naechsten Klick)."""
    skript = (
        "import sys\n"
        f"sys.path.insert(0, r'{UI}')\n"
        "import auth\n"
        "import bausteine\n"
        f"from seiten import {seite}\n"
        "auth.aktivitaet_aktualisieren()\n"
        "bausteine.stil_laden()\n"
        f"{seite}.zeige()\n"
    )
    test = AppTest.from_string(skript, default_timeout=90)
    for schluessel, wert in (zustand or {}).items():
        test.session_state[schluessel] = wert
    return test.run()


# --- Punkt 2 (zusaetzlich zum SQL-Roundtrip): UI-seitiger Umlaut-Check ------------------------


@pytest.fixture()
def umlaut_tierheim():
    """Minimaler Tierheim/Standort/Tier-Datensatz mit echten Umlauten/scharfem S, direkt per SQL
    angelegt (die Oberflaeche hat keine eigene Tierheim-Anlagefunktion, siehe ui/queries.py - nur
    tier_speichern fuer bereits vorhandene Standorte), danach wieder vollstaendig entfernt."""
    with db.transaktion() as cursor:
        cursor.execute(
            "INSERT INTO tierheim (id, name) VALUES (%s, %s)", (TEST_ID, "Köln-Tierheim süd")
        )
        cursor.execute(
            "INSERT INTO standort (id, tierheim_id, name, art, ort_id, bezirk_id, plz) "
            "VALUES (%s, %s, %s, 'tierheim', 1, 3, '10439')",
            (TEST_ID, TEST_ID, "Standort Pankow Süd"),
        )
        cursor.execute("SET @pm_ist_admin = 1")
        cursor.execute(
            "INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, beschreibung) "
            "VALUES (%s, %s, 1, 10, %s, %s)",
            (
                TEST_ID,
                TEST_ID,
                "MäxchenÖßterreicher",
                "Ängstlich am Anfang, möchte ein ruhiges Zuhause ohne Soßen-Gerüche.",
            ),
        )
        cursor.execute("SET @pm_ist_admin = NULL")
    yield TEST_ID
    with db.transaktion() as cursor:
        cursor.execute("DELETE FROM tier WHERE id = %s", (TEST_ID,))
        cursor.execute("DELETE FROM standort WHERE id = %s", (TEST_ID,))
        cursor.execute("DELETE FROM tierheim WHERE id = %s", (TEST_ID,))


def test_umlaute_kommen_unveraendert_durch_queries_tier(umlaut_tierheim) -> None:
    """ui/queries.py (nicht nur rohes SQL) muss Umlaute/scharfes S unveraendert liefern."""
    tier = queries.tier(umlaut_tierheim)
    assert tier is not None
    assert tier["tiername"] == "MäxchenÖßterreicher"
    assert tier["tierheim"] == "Köln-Tierheim süd"
    assert tier["standort"] == "Standort Pankow Süd"
    assert tier["bezirk"] == "Pankow"
    assert "Soßen-Gerüche" in tier["beschreibung"]


def test_umlaute_in_der_galerie_seite_ohne_fehler(umlaut_tierheim) -> None:
    """Echter Seitenaufbau (kein reiner Datenabruf): die Galerie-Seite muss das Tier mit
    Umlauten ohne Exception rendern, ohne sichtbare Mojibake-/Ersatzzeichen."""
    test = _lauf("galerie")
    assert not test.exception
    inhalt = " ".join(m.value for m in test.markdown)
    assert "\N{REPLACEMENT CHARACTER}" not in inhalt


# --- Punkt 5: Session-Timeout nach simulierter Inaktivitaet ----------------------------------


def test_session_nach_simulierter_inaktivitaet_wird_beendet() -> None:
    """20 Minuten Inaktivitaet simuliert ueber eine zurueckdatierte 'letzte_aktivitaet' im
    Session-State (siehe auth.INAKTIVITAET_LIMIT_SEKUNDEN) - kein echtes Warten. Die danach
    versuchte Aktion (Aufruf einer geschuetzten Mitarbeiter-Seite) muss sauber abgelehnt werden."""
    konto = auth.pruefe_anmeldung(DEMO_EMAIL, DEMO_PASSWORT)
    assert konto is not None

    abgelaufen_vor = time.time() - (auth.INAKTIVITAET_LIMIT_SEKUNDEN + 60)
    test = _lauf(
        "mitarbeiter_uebersicht",
        {"rolle": auth.MITARBEITER, "konto": konto, "letzte_aktivitaet": abgelaufen_vor},
    )

    assert not test.exception
    assert test.error, "Nach Ablauf der Inaktivitaetsfrist muss require() den Zugriff ablehnen"
    assert "rolle" not in test.session_state or test.session_state["rolle"] == auth.BESUCHER
    assert "konto" not in test.session_state


def test_session_innerhalb_der_frist_bleibt_aktiv() -> None:
    """Gegenprobe: 1 Minute Inaktivitaet (weit innerhalb der 20-Minuten-Frist) darf die Sitzung
    NICHT beenden - sonst waere jeder normale Seitenwechsel faelschlich ein Timeout."""
    konto = auth.pruefe_anmeldung(DEMO_EMAIL, DEMO_PASSWORT)
    assert konto is not None

    noch_aktiv = time.time() - 60
    test = _lauf(
        "mitarbeiter_uebersicht",
        {"rolle": auth.MITARBEITER, "konto": konto, "letzte_aktivitaet": noch_aktiv},
    )

    assert not test.exception
    assert not test.error
    assert test.session_state["rolle"] == auth.MITARBEITER


def test_aktivitaet_aktualisieren_direkt_an_der_zeitgrenze() -> None:
    """Reiner Logiktest von auth.aktivitaet_aktualisieren() selbst, ohne Seiteninhalt - prueft
    knapp ueber der Grenze INAKTIVITAET_LIMIT_SEKUNDEN."""
    skript = (
        "import sys\n"
        f"sys.path.insert(0, r'{UI}')\n"
        "import auth\n"
        "import streamlit as st\n"
        "st.session_state['abgelaufen'] = auth.aktivitaet_aktualisieren()\n"
        "st.session_state['rolle_danach'] = auth.rolle()\n"
    )
    test = AppTest.from_string(skript, default_timeout=90)
    test.session_state["rolle"] = auth.MITARBEITER
    test.session_state["konto"] = {"id": 1, "rolle": auth.MITARBEITER}
    test.session_state["letzte_aktivitaet"] = time.time() - (auth.INAKTIVITAET_LIMIT_SEKUNDEN + 1)
    test.run()

    assert not test.exception
    assert test.session_state["abgelaufen"] is True
    assert test.session_state["rolle_danach"] == auth.BESUCHER
    assert "konto" not in test.session_state


# --- Punkt 5: 5x falsches Passwort (Rate-Limit/Sperrverhalten dokumentieren) ------------------


def test_fuenf_falsche_passwoerter_hintereinander_kein_rate_limit() -> None:
    """BEFUND (nicht selbst behoben, nur empirisch dokumentiert - siehe Abschlussbericht): es
    gibt WEDER in benutzerkonto (keine Spalte fuer Fehlversuche/Sperrzeitpunkt, siehe
    paws_and_match/08_oberflaeche/01_benutzerkonten.sql) NOCH in auth.pruefe_anmeldung()/
    seiten/anmelden.py irgendeine Zaehlung, Verzoegerung oder Sperre nach wiederholten falschen
    Passwoertern. Dieser Test beweist das empirisch: 5 Fehlversuche hintereinander verhalten
    sich exakt wie 1 Fehlversuch (gleiche Ablehnung, kein Fehler, keine Sperre), und ein
    anschliessender RICHTIGER Login funktioniert sofort und ungebremst."""
    for _ in range(5):
        assert auth.pruefe_anmeldung(DEMO_EMAIL, "ganz-sicher-falsch") is None

    konto_zustand = db.eine_zeile(
        "SELECT aktiv FROM benutzerkonto WHERE email = %s", [DEMO_EMAIL]
    )
    assert konto_zustand is not None and konto_zustand["aktiv"] == 1, (
        "Konto darf durch falsche Passwoerter nicht gesperrt werden - da es ohnehin keine "
        "solche Logik gibt, bestaetigt dies nur, dass sich am Zustand nichts geaendert hat."
    )

    assert auth.pruefe_anmeldung(DEMO_EMAIL, DEMO_PASSWORT) is not None, (
        "Nach 5 Fehlversuchen muss der richtige Login weiterhin sofort funktionieren - es "
        "gibt kein Rate-Limit, das ihn (zu Recht oder faelschlich) verzoegern wuerde."
    )


# --- Punkt 5: bcrypt-Hash-Verifikation --------------------------------------------------------


def test_gespeicherter_hash_ist_echtes_bcrypt() -> None:
    """auth.passwort_hashen()/passwort_stimmt() selbst sind bereits in test_rollen.py abgedeckt
    (test_passwort_hash_ist_kein_klartext, dort mit einem frisch erzeugten Hash) - hier
    zusaetzlich am tatsaechlich in der Datenbank gespeicherten Hash: echtes bcrypt-Format
    ($2a$/$2b$/$2y$, immer genau 60 Zeichen) und Verifikation gegen das bekannte Demo-Passwort."""
    zeile = db.eine_zeile(
        "SELECT passwort_hash FROM benutzerkonto WHERE email = %s", [DEMO_EMAIL]
    )
    assert zeile is not None
    hash_wert = zeile["passwort_hash"]
    assert hash_wert.startswith(("$2a$", "$2b$", "$2y$")), (
        f"Kein bcrypt-Hash-Format erkennbar: {hash_wert[:10]}..."
    )
    assert len(hash_wert) == 60, "bcrypt-Hashes sind immer genau 60 Zeichen lang"
    assert auth.passwort_stimmt(DEMO_PASSWORT, hash_wert)
    assert not auth.passwort_stimmt("falsch", hash_wert)
