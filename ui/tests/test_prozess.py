"""Der Vermittlungsprozess, so wie die Oberflaeche ihn ausloest.

Die Prozeduren setzen intern COMMIT, deshalb wird mit eigenen Testdaten gearbeitet
(IDs ab 9001) und am Ende aufgeraeumt - wie in den SQL-Tests.
"""

from __future__ import annotations

import pytest

import db
import queries


@pytest.fixture()
def vorgang():
    """Legt Tier, Profil und Bewerbung an und raeumt danach alles wieder weg."""
    standort_id = int(db.ein_wert("SELECT standort_id FROM mitarbeiter WHERE id = 1"))
    with db.transaktion() as cursor:
        # Bypass fuer den fail-closed Standort-Trigger (P0.2, trg_tier_standort_pruefen_insert):
        # dieser rohe INSERT ohne queries.tier_speichern()/Prozeduraufruf braucht die
        # Session-Variable, sonst blockiert der Trigger die Testfixture selbst.
        cursor.execute("SET @pm_ist_admin = 1")
        # rasse_id ist seit dem P6-Merge NOT NULL (fk_tier_rasse); 1 = Mischling, tierart_id = 1.
        cursor.execute(
            "INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id)"
            " VALUES (9001, %s, 1, 'Testtier', 'verfuegbar', 1)",
            (standort_id,),
        )
        cursor.execute("SET @pm_ist_admin = NULL")
        cursor.execute(
            "INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv)"
            " VALUES (9001, 'Testprofil', 'prozess9001@example.org', 1, 1)"
        )
        cursor.execute(
            "INSERT INTO bewerbung (id, interessent_id, tier_id) VALUES (9001, 9001, 9001)"
        )

    daten = {"tier_id": 9001, "interessent_id": 9001, "bewerbung_id": 9001,
             "mitarbeiter_id": 1, "standort_id": standort_id}
    yield daten

    with db.transaktion() as cursor:
        cursor.execute("SET @pm_ist_admin = 1")
        cursor.execute("UPDATE tier SET reserviert_fuer_bewerbung_id = NULL, "
                       "status = 'verfuegbar' WHERE id = 9001")
        cursor.execute("SET @pm_ist_admin = NULL")
        cursor.execute("DELETE FROM vermittlung WHERE tier_id = 9001")
        cursor.execute("DELETE FROM termin WHERE bewerbung_id = 9001")
        # P6-7: benachrichtigung.bewerbung_id hat bewusst kein ON DELETE (Produktionsregel:
        # Bewerbungen werden nie geloescht) - vor dem Loeschen der Testbewerbung muessen die
        # waehrend des Tests erzeugten Benachrichtigungen (Reservieren/Vermitteln/Beenden/
        # Terminstatus) zuerst weg, sonst blockiert fk_benachrichtigung_bewerbung.
        cursor.execute("DELETE FROM benachrichtigung WHERE bewerbung_id = 9001 OR interessent_id = 9001")
        cursor.execute("DELETE FROM bewerbung WHERE id = 9001")
        cursor.execute("DELETE FROM tier WHERE id = 9001")
        cursor.execute("DELETE FROM interessent WHERE id = 9001")


def _tierstatus() -> str:
    return db.ein_wert("SELECT status FROM tier WHERE id = 9001")


def _bewerbungsstatus() -> str:
    return db.ein_wert("SELECT status FROM bewerbung WHERE id = 9001")


def test_reservieren_vermitteln_beenden(vorgang) -> None:
    queries.reservieren(vorgang["bewerbung_id"], vorgang["mitarbeiter_id"])
    assert _tierstatus() == "reserviert"
    assert _bewerbungsstatus() == "in_pruefung"
    assert int(db.ein_wert(
        "SELECT reserviert_fuer_bewerbung_id FROM tier WHERE id = 9001")) == 9001

    queries.reservierung_aufheben(vorgang["tier_id"], vorgang["mitarbeiter_id"])
    assert _tierstatus() == "verfuegbar"

    # P6-5a: sp_vermitteln verlangt jetzt einen bestaetigten Gespraechs-/Kennenlerntermin fuer
    # dieselbe Bewerbung - end-to-end ueber die echten UI-Wrapper (termin_anlegen/
    # termin_status_setzen), nicht per rohem INSERT.
    import datetime as dt

    termin_id = queries.termin_anlegen(
        vorgang["bewerbung_id"], vorgang["mitarbeiter_id"],
        dt.datetime.now() + dt.timedelta(days=1), "kennenlernen",
    )
    with pytest.raises(db.DatenbankFehler, match="bestaetigten Gespraechs- oder Kennenlerntermin"):
        queries.vermitteln(vorgang["bewerbung_id"], vorgang["mitarbeiter_id"])

    queries.termin_status_setzen(
        termin_id, "bestaetigt", mitarbeiter_id=vorgang["mitarbeiter_id"]
    )
    assert queries.termine(bewerbung_id=vorgang["bewerbung_id"])[0]["status"] == "bestaetigt"

    queries.vermitteln(vorgang["bewerbung_id"], vorgang["mitarbeiter_id"])
    assert _tierstatus() == "vermittelt"
    assert _bewerbungsstatus() == "angenommen"

    vermittlung_id = int(db.ein_wert("SELECT id FROM vermittlung WHERE tier_id = 9001"))
    queries.vermittlung_beenden(vermittlung_id, vorgang["mitarbeiter_id"], "rueckgabe",
                                "Test: Rueckgabe")
    assert _tierstatus() == "verfuegbar", "Nach einer Rückgabe muss das Tier wieder verfügbar sein"


def test_vermitteln_durch_fremden_standort_wird_abgelehnt(vorgang) -> None:
    """Die Prozedur prueft den Standort - die Meldung muss in der Oberflaeche ankommen."""
    fremder = db.ein_wert(
        "SELECT id FROM mitarbeiter WHERE standort_id <> %s LIMIT 1", [vorgang["standort_id"]]
    )
    if fremder is None:
        pytest.skip("Es gibt nur einen Standort mit Mitarbeitenden")

    with pytest.raises(db.DatenbankFehler) as fehler:
        queries.vermitteln(vorgang["bewerbung_id"], int(fremder))

    assert fehler.value.nachricht, "Die Prozedur muss eine verständliche Meldung liefern"
    assert _tierstatus() == "verfuegbar", "Nach dem Fehler darf nichts geändert sein"
    assert int(db.ein_wert("SELECT COUNT(*) FROM vermittlung WHERE tier_id = 9001")) == 0


def test_vermittlung_von_hand_wird_blockiert(vorgang) -> None:
    """Trigger trg_vermittlung_pruefen: eine Vermittlung geht nur ueber sp_vermitteln."""
    with pytest.raises(db.DatenbankFehler):
        with db.transaktion() as cursor:
            cursor.execute(
                "INSERT INTO vermittlung (bewerbung_id, tier_id, mitarbeiter_id)"
                " VALUES (9001, 9001, 1)"
            )
    assert int(db.ein_wert("SELECT COUNT(*) FROM vermittlung WHERE tier_id = 9001")) == 0


def test_termin_anlegen(vorgang) -> None:
    import datetime as dt

    termin_id = queries.termin_anlegen(
        vorgang["bewerbung_id"], vorgang["mitarbeiter_id"],
        dt.datetime.now() + dt.timedelta(days=1), "gespraech",
    )
    assert termin_id
    termine = queries.termine(bewerbung_id=vorgang["bewerbung_id"])
    assert len(termine) == 1
    assert termine[0]["art"] == "gespraech"


# --- P6-5a: queries.termin_status_setzen() end-to-end, fuer beide Rollen -------------------


def test_termin_status_setzen_mitarbeiter_bestaetigt(vorgang) -> None:
    """Mitarbeiterseitige Bestaetigung (mitarbeiter_prozess.py)."""
    import datetime as dt

    termin_id = queries.termin_anlegen(
        vorgang["bewerbung_id"], vorgang["mitarbeiter_id"],
        dt.datetime.now() + dt.timedelta(days=1), "kennenlernen",
    )
    queries.termin_status_setzen(
        termin_id, "bestaetigt", mitarbeiter_id=vorgang["mitarbeiter_id"]
    )
    assert queries.termine(bewerbung_id=vorgang["bewerbung_id"])[0]["status"] == "bestaetigt"

    with pytest.raises(db.DatenbankFehler, match="in diesem Zustand nicht moeglich"):
        queries.termin_status_setzen(
            termin_id, "bestaetigt", mitarbeiter_id=vorgang["mitarbeiter_id"]
        )


def test_termin_status_setzen_interessent_sagt_ab(vorgang) -> None:
    """Interessentenseitige Reaktion (meine_bewerbungen.py): ein vorgeschlagener Termin kann
    direkt abgesagt werden, ohne vorher bestaetigt gewesen zu sein."""
    import datetime as dt

    termin_id = queries.termin_anlegen(
        vorgang["bewerbung_id"], vorgang["mitarbeiter_id"],
        dt.datetime.now() + dt.timedelta(days=1), "gespraech",
    )
    queries.termin_status_setzen(
        termin_id, "abgesagt", interessent_id=vorgang["interessent_id"]
    )
    assert queries.termine(bewerbung_id=vorgang["bewerbung_id"])[0]["status"] == "abgesagt"


def test_termin_status_setzen_fremder_mitarbeiter_wird_abgelehnt(vorgang) -> None:
    import datetime as dt

    fremder = db.ein_wert(
        "SELECT id FROM mitarbeiter WHERE standort_id <> %s LIMIT 1", [vorgang["standort_id"]]
    )
    if fremder is None:
        pytest.skip("Es gibt nur einen Standort mit Mitarbeitenden")

    termin_id = queries.termin_anlegen(
        vorgang["bewerbung_id"], vorgang["mitarbeiter_id"],
        dt.datetime.now() + dt.timedelta(days=1), "kennenlernen",
    )
    with pytest.raises(db.DatenbankFehler, match="Mitarbeiter gehoert nicht zum Standort"):
        queries.termin_status_setzen(termin_id, "bestaetigt", mitarbeiter_id=int(fremder))
    assert queries.termine(bewerbung_id=vorgang["bewerbung_id"])[0]["status"] == "vorgeschlagen"


def test_termin_status_setzen_fremder_interessent_wird_abgelehnt(vorgang) -> None:
    import datetime as dt

    fremder = db.ein_wert(
        "SELECT id FROM interessent WHERE id <> %s AND aktiv = 1 LIMIT 1",
        [vorgang["interessent_id"]],
    )
    if fremder is None:
        pytest.skip("Es gibt keinen weiteren aktiven Interessenten")

    termin_id = queries.termin_anlegen(
        vorgang["bewerbung_id"], vorgang["mitarbeiter_id"],
        dt.datetime.now() + dt.timedelta(days=1), "kennenlernen",
    )
    with pytest.raises(db.DatenbankFehler, match="gehoert nicht zu diesem Interessenten"):
        queries.termin_status_setzen(termin_id, "bestaetigt", interessent_id=int(fremder))
    assert queries.termine(bewerbung_id=vorgang["bewerbung_id"])[0]["status"] == "vorgeschlagen"


# --- P6-7: queries.benachrichtigungen()/benachrichtigungen_als_gelesen_markieren() ---------


def test_benachrichtigungen_end_to_end(vorgang) -> None:
    """sp_reservieren erzeugt echte Benachrichtigungen fuer den richtigen Interessenten; die
    Seite ui/seiten/benachrichtigungen.py liest sie ueber genau diese beiden Funktionen."""
    queries.reservieren(vorgang["bewerbung_id"], vorgang["mitarbeiter_id"])

    eintraege = queries.benachrichtigungen(vorgang["interessent_id"])
    assert eintraege, "sp_reservieren sollte mindestens eine Benachrichtigung erzeugt haben"
    assert all(e["gelesen"] == 0 for e in eintraege), "Neue Benachrichtigungen sind ungelesen"
    assert any("reserviert" in e["nachricht"] for e in eintraege)

    # Kein fremder Interessent bekommt diese Benachrichtigungen zu sehen.
    fremder = db.ein_wert(
        "SELECT id FROM interessent WHERE id <> %s AND aktiv = 1 LIMIT 1",
        [vorgang["interessent_id"]],
    )
    if fremder is not None:
        fremde_nachrichten = {e["nachricht"] for e in queries.benachrichtigungen(int(fremder))}
        eigene_nachrichten = {e["nachricht"] for e in eintraege}
        assert not (fremde_nachrichten & eigene_nachrichten), \
            "Benachrichtigungen duerfen nicht bei einem anderen Interessenten auftauchen"

    queries.benachrichtigungen_als_gelesen_markieren(vorgang["interessent_id"])
    assert all(e["gelesen"] == 1 for e in queries.benachrichtigungen(vorgang["interessent_id"]))

    # Wiederholter Aufruf ist idempotent (keine Fehler, keine Zustandsaenderung mehr noetig).
    queries.benachrichtigungen_als_gelesen_markieren(vorgang["interessent_id"])
    assert all(e["gelesen"] == 1 for e in queries.benachrichtigungen(vorgang["interessent_id"]))


def test_benachrichtigungen_als_gelesen_markieren_betrifft_nur_eigene_zeilen(vorgang) -> None:
    """Ein zweiter Interessent mit eigenen, ungelesenen Benachrichtigungen darf durch das
    Markieren des ersten Interessenten nicht beeinflusst werden."""
    anderer = db.ein_wert(
        "SELECT id FROM interessent WHERE id <> %s AND aktiv = 1 LIMIT 1",
        [vorgang["interessent_id"]],
    )
    if anderer is None:
        pytest.skip("Es gibt keinen weiteren aktiven Interessenten")
    anderer = int(anderer)

    with db.transaktion() as cursor:
        cursor.execute(
            "INSERT INTO benachrichtigung (interessent_id, nachricht) VALUES (%s, 'Testnachricht fremd.')",
            (anderer,),
        )

    try:
        queries.reservieren(vorgang["bewerbung_id"], vorgang["mitarbeiter_id"])
        queries.benachrichtigungen_als_gelesen_markieren(vorgang["interessent_id"])

        eigene = queries.benachrichtigungen(vorgang["interessent_id"])
        assert eigene and all(e["gelesen"] == 1 for e in eigene)

        fremde = queries.benachrichtigungen(anderer)
        fremde_test_zeile = [e for e in fremde if e["nachricht"] == "Testnachricht fremd."]
        assert fremde_test_zeile and fremde_test_zeile[0]["gelesen"] == 0, \
            "Das Markieren eines Interessenten darf keine fremden Zeilen veraendern"
    finally:
        with db.transaktion() as cursor:
            cursor.execute(
                "DELETE FROM benachrichtigung WHERE interessent_id = %s AND nachricht = 'Testnachricht fremd.'",
                (anderer,),
            )
