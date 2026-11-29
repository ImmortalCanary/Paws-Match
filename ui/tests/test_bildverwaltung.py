"""Tests fuer die Bildverwaltung (P9, team/tasks.md Phase 9 P9-2/P9-3): Tabelle tier_bild,
Prozeduren sp_tier_foto_setzen/sp_tier_foto_loeschen (ueber queries.tier_foto_setzen/
tier_foto_loeschen), queries.tier_bild_fuer/tier_bild_schluessel_in_benutzung sowie die
lokale Speicherabstraktion bildspeicher.LokalerBildspeicher.

Ein echter Multipart-Upload ueber die Streamlit-Oberflaeche (st.file_uploader) wird hier
bewusst NICHT nachgebaut - das waere ohne echten Browser nicht sinnvoll moeglich. Stattdessen
werden die Bausteine einzeln, aber jeweils gegen echten Code (keine Mocks) geprueft:
Speicherabstraktion gegen ein echtes temporaeres Verzeichnis, Datenbankteil gegen die
laufende Demodatenbank (eigens angelegtes Testtier, kein bestehendes Demo-/Testkritik-Tier).

Standortverstoss/Admin-Bypass der neuen Trigger trg_tier_bild_standort_pruefen_insert/_update/
_delete sowie die Grundfunktionen von sp_tier_foto_setzen/sp_tier_foto_loeschen selbst sind
bereits per Hand gegen die lebende Instanz verifiziert (siehe team/tasks.md Phase 9) - hier
geht es um die duenne Python-Schicht darueber (queries.py), damit das dauerhaft als
automatisierter Test bestehen bleibt.
"""

from __future__ import annotations

import uuid

import pytest

import bildspeicher
import db
import queries


def _tierdaten(name: str, standort_id: int = 1) -> dict:
    return {
        "standort_id": standort_id,
        "tierart_id": 1,
        "name": name,
        "geburt_geschaetzt": 0,
        "geschlecht": "unbekannt",
        "rasse_id": 1,
    }


@pytest.fixture()
def test_tier():
    """Eigenes, frisch angelegtes Tier (standort_id=1, Hund) ohne jedes Foto - unabhaengig von
    den 58 bereits ueber tier_bild verknuepften Demo-Tieren und den testkritischen IDs aus
    P9-2. Raeumt Tier UND eine evtl. verbliebene tier_bild-Zeile wieder auf."""
    tier_id = queries.tier_speichern(
        _tierdaten(f"QA-Bildtest {uuid.uuid4().hex[:8]}"), [], [], mitarbeiter_id=1, ist_admin=True
    )
    yield tier_id
    with db.transaktion() as cursor:
        # trg_tier_bild_standort_pruefen_delete prueft @pm_ist_admin/@pm_mitarbeiter_id auch bei
        # diesem rohen DELETE (fail-closed ohne gesetzte Session-Variable, siehe
        # test_prozess.py/test_schreiben.py fuer dasselbe Muster bei anderen Tabellen).
        cursor.execute("SET @pm_ist_admin = 1")
        cursor.execute("DELETE FROM tier_bild WHERE tier_id = %s", (tier_id,))
        cursor.execute("SET @pm_ist_admin = NULL")
        cursor.execute("DELETE FROM tier_charakter WHERE tier_id = %s", (tier_id,))
        cursor.execute("DELETE FROM tier_beduerfnis WHERE tier_id = %s", (tier_id,))
        cursor.execute("DELETE FROM tier_anlage_token WHERE tier_id = %s", (tier_id,))
        cursor.execute("DELETE FROM tier WHERE id = %s", (tier_id,))


def _fremder_mitarbeiter(standort_id: int) -> int:
    fremder = db.ein_wert(
        "SELECT id FROM mitarbeiter WHERE standort_id <> %s LIMIT 1", [standort_id]
    )
    if fremder is None:
        pytest.skip("Es gibt nur einen Standort mit Mitarbeitenden")
    return int(fremder)


# --- queries.tier_bild_fuer / tier_foto_setzen / tier_foto_loeschen ------------------------


def test_tier_bild_fuer_ohne_foto_gibt_none(test_tier) -> None:
    assert queries.tier_bild_fuer(test_tier) is None


def test_tier_foto_setzen_legt_zeile_an_und_meldet_keinen_alten_schluessel(test_tier) -> None:
    alter = queries.tier_foto_setzen(
        test_tier, "hund/qa-test-1.webp", "image/webp", 1234, True,
        mitarbeiter_id=1, ist_admin=False,
    )
    assert alter is None

    bild = queries.tier_bild_fuer(test_tier)
    assert bild is not None
    assert bild["speicher_schluessel"] == "hund/qa-test-1.webp"
    assert bild["content_type"] == "image/webp"
    assert bild["groesse_bytes"] == 1234
    assert bool(bild["ist_ki_generiert"]) is True


def test_tier_foto_setzen_ersetzen_gibt_alten_schluessel_zurueck(test_tier) -> None:
    queries.tier_foto_setzen(
        test_tier, "hund/qa-test-alt.webp", "image/webp", 100, False,
        mitarbeiter_id=1, ist_admin=False,
    )
    alter = queries.tier_foto_setzen(
        test_tier, "hund/qa-test-neu.webp", "image/jpeg", 200, False,
        mitarbeiter_id=1, ist_admin=False,
    )
    assert alter == "hund/qa-test-alt.webp"
    bild = queries.tier_bild_fuer(test_tier)
    assert bild["speicher_schluessel"] == "hund/qa-test-neu.webp"


def test_tier_foto_setzen_fremder_standort_wird_blockiert(test_tier) -> None:
    fremder = _fremder_mitarbeiter(1)
    with pytest.raises(db.DatenbankFehler) as fehler:
        queries.tier_foto_setzen(
            test_tier, "hund/qa-sollte-nicht-ankommen.webp", "image/webp", 1, False,
            mitarbeiter_id=fremder, ist_admin=False,
        )
    assert "Mitarbeiter gehoert nicht zum Standort des Tieres" in fehler.value.nachricht
    assert queries.tier_bild_fuer(test_tier) is None


def test_tier_foto_setzen_admin_bypass_funktioniert_trotz_fremdem_standort(test_tier) -> None:
    fremder = _fremder_mitarbeiter(1)
    alter = queries.tier_foto_setzen(
        test_tier, "hund/qa-admin-bypass.webp", "image/webp", 1, False,
        mitarbeiter_id=fremder, ist_admin=True,
    )
    assert alter is None
    bild = queries.tier_bild_fuer(test_tier)
    assert bild["speicher_schluessel"] == "hund/qa-admin-bypass.webp"


def test_tier_foto_loeschen_entfernt_zeile_und_gibt_schluessel_zurueck(test_tier) -> None:
    queries.tier_foto_setzen(
        test_tier, "hund/qa-zu-loeschen.webp", "image/webp", 1, False,
        mitarbeiter_id=1, ist_admin=False,
    )
    alter = queries.tier_foto_loeschen(test_tier, mitarbeiter_id=1, ist_admin=False)
    assert alter == "hund/qa-zu-loeschen.webp"
    assert queries.tier_bild_fuer(test_tier) is None


def test_tier_foto_loeschen_ohne_vorhandenes_foto_ist_idempotent(test_tier) -> None:
    alter = queries.tier_foto_loeschen(test_tier, mitarbeiter_id=1, ist_admin=False)
    assert alter is None


def test_tier_foto_loeschen_fremder_standort_wird_blockiert(test_tier) -> None:
    queries.tier_foto_setzen(
        test_tier, "hund/qa-bleibt-bestehen.webp", "image/webp", 1, False,
        mitarbeiter_id=1, ist_admin=False,
    )
    fremder = _fremder_mitarbeiter(1)
    with pytest.raises(db.DatenbankFehler) as fehler:
        queries.tier_foto_loeschen(test_tier, mitarbeiter_id=fremder, ist_admin=False)
    assert "Mitarbeiter gehoert nicht zum Standort des Tieres" in fehler.value.nachricht
    bild = queries.tier_bild_fuer(test_tier)
    assert bild is not None and bild["speicher_schluessel"] == "hund/qa-bleibt-bestehen.webp"


# --- queries.tier_bild_schluessel_in_benutzung ---------------------------------------------


def test_tier_bild_schluessel_in_benutzung_erkennt_tatsaechlich_genutzten_schluessel() -> None:
    # Demo-Tier 16 (Bello/Golden-Retriever-Foto) ist seit P9-3 dauerhaft ueber tier_bild verknuepft
    # (siehe team/tasks.md P8-4/P9-2) - ein stabiler, bereits bekannter Schluessel fuer diesen Test.
    schluessel = db.ein_wert("SELECT speicher_schluessel FROM tier_bild WHERE tier_id = 16")
    if not schluessel:
        pytest.skip("Demo-Tier 16 hat aktuell kein hinterlegtes Foto")
    assert queries.tier_bild_schluessel_in_benutzung(schluessel) is True


def test_tier_bild_schluessel_in_benutzung_erkennt_unbenutzten_schluessel() -> None:
    assert queries.tier_bild_schluessel_in_benutzung(f"hund/nie-vergeben-{uuid.uuid4().hex}.webp") is False


# --- bildspeicher.LokalerBildspeicher -------------------------------------------------------


def test_lokaler_bildspeicher_hochladen_url_fuer_und_loeschen_roundtrip(tmp_path) -> None:
    speicher = bildspeicher.LokalerBildspeicher(basis_ordner=tmp_path)

    schluessel = speicher.hochladen("hund", 999999, b"fake-bilddaten", "image/webp")
    assert schluessel.startswith("hund/tier-999999-")
    assert schluessel.endswith(".webp")
    assert (tmp_path / schluessel).read_bytes() == b"fake-bilddaten"

    url = speicher.url_fuer(schluessel)
    assert url == f"/app/static/tierfotos/{schluessel}"
    assert speicher.url_fuer(None) is None
    assert speicher.url_fuer("") is None

    speicher.loeschen(schluessel)
    assert not (tmp_path / schluessel).exists()

    # Idempotent: ein zweites Loeschen derselben (schon fehlenden) Datei ist kein Fehler.
    speicher.loeschen(schluessel)


def test_lokaler_bildspeicher_zwei_uploads_desselben_tiers_bekommen_verschiedene_schluessel(
    tmp_path,
) -> None:
    speicher = bildspeicher.LokalerBildspeicher(basis_ordner=tmp_path)
    erster = speicher.hochladen("hund", 1, b"a", "image/jpeg")
    zweiter = speicher.hochladen("hund", 1, b"b", "image/jpeg")
    assert erster != zweiter
    # Beide Dateien bleiben nebeneinander bestehen (Zwei-Phasen-Konsistenz: der Aufrufer
    # loescht die alte Datei separat, NICHT das Hochladen selbst).
    assert (tmp_path / erster).exists()
    assert (tmp_path / zweiter).exists()


def test_lokaler_bildspeicher_lehnt_unbekannten_content_type_ab(tmp_path) -> None:
    speicher = bildspeicher.LokalerBildspeicher(basis_ordner=tmp_path)
    with pytest.raises(ValueError):
        speicher.hochladen("hund", 1, b"x", "image/gif")


def test_tierart_ordner_bekannte_und_unbekannte_tierart() -> None:
    assert bildspeicher.tierart_ordner("Hund") == "hund"
    assert bildspeicher.tierart_ordner("Meerschweinchen") == "meerschwein"
    assert bildspeicher.tierart_ordner("  Katze ") == "katze"
    with pytest.raises(ValueError):
        bildspeicher.tierart_ordner("Dinosaurier")
