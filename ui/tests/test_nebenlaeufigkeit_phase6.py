"""Phase 6 aus context/Testfaelle.md: Nebenlaeufigkeit und Sperrverhalten.

Echte Python-Threads, je eine eigene, NICHT gepoolte MySQL-Verbindung (kein
mysql.connector.pooling wie in db.py - das wuerde die Anzahl echter paralleler
Verbindungen auf die Pool-Groesse begrenzen). Jedes Szenario legt seine eigenen
Testdaten mit IDs ab 900001 an (ueber sp_testdaten_generieren aus
07_tests/00_testdaten_infrastruktur.sql bzw. gezielte INSERTs mit expliziter ID) und
raeumt sie danach wieder auf (sp_testdaten_aufraeumen + gezielte DELETEs fuer Artefakte,
die diese Prozedur nicht kennt, z. B. einen zweiten Testmitarbeiter), damit sich die
Szenarien nicht gegenseitig stoeren und die Demodaten (tier 1-116, interessent 1-20,
bewerbung 1-5, mitarbeiter 1-10, ...) unveraendert bleiben.

Setzt eine bereits installierte Datenbank samt 00_testdaten_infrastruktur.sql voraus.
Wird wie die anderen ui/tests uebersprungen, wenn die Datenbank nicht erreichbar ist
(siehe conftest.py).
"""

from __future__ import annotations

import sys
import threading
import time
import uuid
from pathlib import Path

import mysql.connector
import pytest

UI = Path(__file__).resolve().parents[1]
if str(UI) not in sys.path:
    sys.path.insert(0, str(UI))

import db  # noqa: E402
import queries  # noqa: E402

TIER_ID = 900001
INTERESSENT_ID = 900001
BEWERBUNG_ID = 900001
EXTRA_MITARBEITER_ID = 900001  # zweiter Mitarbeiter am selben Standort, nur fuer Szenario 3


def _roh_verbindung(autocommit: bool = True) -> mysql.connector.MySQLConnection:
    """Eigene, nicht gepoolte Verbindung fuer genau einen Thread (echte Parallelitaet)."""
    return mysql.connector.connect(
        autocommit=autocommit,
        charset="utf8mb4",
        collation="utf8mb4_0900_ai_ci",
        **db.EINSTELLUNGEN,
    )


def _aufraeumen() -> None:
    """Generische Fixtur-Aufraeumung (sp_testdaten_aufraeumen) plus Artefakte, die diese
    Prozedur nicht kennt (zweiter Testmitarbeiter aus Szenario 3)."""
    db.prozedur("sp_testdaten_aufraeumen")
    db.schreiben("DELETE FROM termin WHERE mitarbeiter_id = %s", [EXTRA_MITARBEITER_ID])
    db.schreiben("DELETE FROM mitarbeiter WHERE id = %s", [EXTRA_MITARBEITER_ID])


@pytest.fixture(autouse=True)
def _isoliert():
    """Vor UND nach jedem Test aufraeumen, damit die sechs Szenarien (alle mit denselben
    IDs ab 900001) sich nicht gegenseitig stoeren, auch wenn ein Test fehlschlaegt."""
    _aufraeumen()
    yield
    _aufraeumen()


# --- 1. 100 gleichzeitige sp_reservieren-Aufrufe auf dieselbe Bewerbung --------------------


def test_1_concurrent_reservieren_gleiche_bewerbung() -> None:
    db.prozedur("sp_testdaten_generieren", (1, 1, 0))
    standort_id = db.ein_wert("SELECT standort_id FROM tier WHERE id = %s", [TIER_ID])
    mitarbeiter_id = db.ein_wert(
        "SELECT id FROM mitarbeiter WHERE standort_id = %s LIMIT 1", [standort_id]
    )
    assert mitarbeiter_id, "Kein Mitarbeiter am Standort des Testtiers gefunden"

    db.schreiben(
        "INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (%s, %s, %s, 'offen')",
        (BEWERBUNG_ID, INTERESSENT_ID, TIER_ID),
    )

    ergebnisse: list[tuple[bool, str | None]] = []
    lock = threading.Lock()
    anzahl = 100
    barrier = threading.Barrier(anzahl)

    def arbeiter() -> None:
        try:
            conn = _roh_verbindung()
        except mysql.connector.Error as fehler:
            with lock:
                ergebnisse.append((False, f"Verbindungsfehler: {fehler}"))
            return
        try:
            try:
                barrier.wait(timeout=30)
            except threading.BrokenBarrierError:
                pass
            cursor = conn.cursor()
            try:
                cursor.callproc("sp_reservieren", (BEWERBUNG_ID, mitarbeiter_id))
                with lock:
                    ergebnisse.append((True, None))
            except mysql.connector.Error as fehler:
                with lock:
                    ergebnisse.append((False, str(fehler)))
            finally:
                cursor.close()
        finally:
            conn.close()

    threads = [threading.Thread(target=arbeiter) for _ in range(anzahl)]
    for t in threads:
        t.start()
    for t in threads:
        t.join(timeout=60)

    erfolge = [e for e in ergebnisse if e[0]]
    fehlgeschlagen = [e for e in ergebnisse if not e[0]]
    print(
        f"\n[Phase6/1] {len(ergebnisse)} Aufrufe, {len(erfolge)} Erfolg(e), "
        f"{len(fehlgeschlagen)} Fehlschlag/-schlaege. Beispielfehler: "
        f"{[f[1] for f in fehlgeschlagen[:3]]}"
    )

    assert len(ergebnisse) == anzahl, "Nicht alle Threads sind fertig geworden (Timeout?)"
    assert len(erfolge) == 1, f"Erwartet genau 1 Erfolg, bekommen {len(erfolge)}"
    assert len(fehlgeschlagen) == anzahl - 1

    tier = db.eine_zeile(
        "SELECT status, reserviert_fuer_bewerbung_id FROM tier WHERE id = %s", [TIER_ID]
    )
    assert tier["status"] == "reserviert"
    assert tier["reserviert_fuer_bewerbung_id"] == BEWERBUNG_ID
    bewerbung = db.eine_zeile("SELECT status FROM bewerbung WHERE id = %s", [BEWERBUNG_ID])
    assert bewerbung["status"] == "in_pruefung"


# --- 2. 100 gleichzeitige Bewerbungen auf dasselbe Tier -------------------------------------


def test_2_concurrent_bewerbungen_gleiches_tier() -> None:
    anzahl = 100
    db.prozedur("sp_testdaten_generieren", (1, anzahl, 0))
    interessent_ids = list(range(900001, 900001 + anzahl))

    ergebnisse: list[tuple[bool, str | None]] = []
    lock = threading.Lock()
    barrier = threading.Barrier(anzahl)

    def arbeiter(interessent_id: int) -> None:
        try:
            conn = _roh_verbindung()
        except mysql.connector.Error as fehler:
            with lock:
                ergebnisse.append((False, f"Verbindungsfehler: {fehler}"))
            return
        try:
            try:
                barrier.wait(timeout=30)
            except threading.BrokenBarrierError:
                pass
            cursor = conn.cursor()
            try:
                cursor.execute(
                    "INSERT INTO bewerbung (interessent_id, tier_id, status) "
                    "VALUES (%s, %s, 'offen')",
                    (interessent_id, TIER_ID),
                )
                with lock:
                    ergebnisse.append((True, None))
            except mysql.connector.Error as fehler:
                with lock:
                    ergebnisse.append((False, str(fehler)))
            finally:
                cursor.close()
        finally:
            conn.close()

    threads = [threading.Thread(target=arbeiter, args=(i,)) for i in interessent_ids]
    for t in threads:
        t.start()
    for t in threads:
        t.join(timeout=60)

    erfolge = [e for e in ergebnisse if e[0]]
    fehlgeschlagen = [e for e in ergebnisse if not e[0]]
    print(
        f"\n[Phase6/2] {len(ergebnisse)} Aufrufe, {len(erfolge)} Erfolg(e), "
        f"{len(fehlgeschlagen)} Fehlschlag/-schlaege. Beispielfehler: "
        f"{[f[1] for f in fehlgeschlagen[:3]]}"
    )

    assert len(ergebnisse) == anzahl
    assert len(erfolge) == anzahl, (
        f"Erwartet, dass alle {anzahl} Bewerbungen angelegt werden koennen "
        f"(Tier bleibt verfuegbar), {len(fehlgeschlagen)} sind gescheitert: "
        f"{[f[1] for f in fehlgeschlagen[:3]]}"
    )

    tier = db.eine_zeile("SELECT status FROM tier WHERE id = %s", [TIER_ID])
    assert tier["status"] == "verfuegbar"
    anzahl_bewerbungen = db.ein_wert(
        "SELECT COUNT(*) FROM bewerbung WHERE tier_id = %s", [TIER_ID]
    )
    assert int(anzahl_bewerbungen) == anzahl


# --- 3. Gleichzeitiges sp_vermitteln von zwei Mitarbeitern auf dieselbe Bewerbung -----------


def test_3_concurrent_vermitteln_gleiche_bewerbung() -> None:
    db.prozedur("sp_testdaten_generieren", (1, 1, 0))
    standort_id = db.ein_wert("SELECT standort_id FROM tier WHERE id = %s", [TIER_ID])
    mitarbeiter_a = db.ein_wert(
        "SELECT id FROM mitarbeiter WHERE standort_id = %s LIMIT 1", [standort_id]
    )
    assert mitarbeiter_a, "Kein Mitarbeiter am Standort des Testtiers gefunden"

    # Demodaten haben nur je einen Mitarbeiter pro Standort (siehe mitarbeiter-Tabelle) -
    # fuer "zwei Mitarbeiter am selben Standort" wird ein zweiter Test-Mitarbeiter angelegt
    # (gleiche Vorgehensweise wie sp_testdaten_generieren: reines Testfixture, keine Aenderung
    # an Demodaten, wird in _aufraeumen() wieder entfernt).
    db.schreiben(
        "INSERT INTO mitarbeiter (id, standort_id, name, email) VALUES (%s, %s, %s, %s)",
        (
            EXTRA_MITARBEITER_ID,
            standort_id,
            "Testmitarbeiter Phase6 B",
            "qa-phase6-mitarbeiter-b@test.paws-match.invalid",
        ),
    )
    mitarbeiter_b = EXTRA_MITARBEITER_ID

    db.schreiben(
        "INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (%s, %s, %s, 'offen')",
        (BEWERBUNG_ID, INTERESSENT_ID, TIER_ID),
    )
    # Vorbedingung von sp_vermitteln: ein bestaetigter Gespraechs-/Kennenlerntermin fuer
    # genau diese Bewerbung.
    db.schreiben(
        "INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art, status) "
        "VALUES (%s, %s, NOW(), 'kennenlernen', 'bestaetigt')",
        (BEWERBUNG_ID, mitarbeiter_a),
    )

    ergebnisse: list[tuple[bool, int, str | None]] = []
    lock = threading.Lock()
    barrier = threading.Barrier(2)

    def arbeiter(mitarbeiter_id: int) -> None:
        conn = _roh_verbindung()
        try:
            barrier.wait(timeout=30)
            cursor = conn.cursor()
            try:
                cursor.callproc("sp_vermitteln", (BEWERBUNG_ID, mitarbeiter_id))
                with lock:
                    ergebnisse.append((True, mitarbeiter_id, None))
            except mysql.connector.Error as fehler:
                with lock:
                    ergebnisse.append((False, mitarbeiter_id, str(fehler)))
            finally:
                cursor.close()
        finally:
            conn.close()

    threads = [
        threading.Thread(target=arbeiter, args=(mitarbeiter_a,)),
        threading.Thread(target=arbeiter, args=(mitarbeiter_b,)),
    ]
    for t in threads:
        t.start()
    for t in threads:
        t.join(timeout=30)

    erfolge = [e for e in ergebnisse if e[0]]
    fehlgeschlagen = [e for e in ergebnisse if not e[0]]
    print(
        f"\n[Phase6/3] {len(ergebnisse)} Aufrufe, {len(erfolge)} Erfolg(e) "
        f"(Mitarbeiter {[e[1] for e in erfolge]}), Fehler: "
        f"{[(e[1], e[2]) for e in fehlgeschlagen]}"
    )

    assert len(ergebnisse) == 2
    assert len(erfolge) == 1, f"Erwartet genau 1 erfolgreiche Vermittlung, bekommen {erfolge}"

    anzahl_vermittlung = db.ein_wert(
        "SELECT COUNT(*) FROM vermittlung WHERE bewerbung_id = %s", [BEWERBUNG_ID]
    )
    assert int(anzahl_vermittlung) == 1
    tier = db.eine_zeile("SELECT status FROM tier WHERE id = %s", [TIER_ID])
    assert tier["status"] == "vermittelt"
    bewerbung = db.eine_zeile("SELECT status FROM bewerbung WHERE id = %s", [BEWERBUNG_ID])
    assert bewerbung["status"] == "angenommen"


# --- 4. Gleichzeitiges Anlegen von Interessenten mit derselben E-Mail -----------------------


def test_4_concurrent_interessent_gleiche_email() -> None:
    # Reale Interessenten-Registrierung vergibt keine eigene ID (AUTO_INCREMENT) - anders als
    # bei den vier anderen Szenarien gibt es hier daher keine 900001er-ID vorab. Die Zeilen
    # landen zwangslaeufig im normalen AUTO_INCREMENT-Bereich (oberhalb des Demodaten-Maximums
    # 20), werden aber unten per E-Mail-Adresse garantiert wieder vollstaendig entfernt.
    email = f"phase6-wettlauf-{uuid.uuid4().hex}@test.paws-match.invalid"
    bezirk_id = db.ein_wert("SELECT bezirk_id FROM bezirk_auswahl LIMIT 1")
    anzahl = 100

    ergebnisse: list[tuple[bool, int | None, int | None, str | None]] = []
    lock = threading.Lock()
    barrier = threading.Barrier(anzahl)

    def arbeiter(i: int) -> None:
        try:
            conn = _roh_verbindung()
        except mysql.connector.Error as fehler:
            with lock:
                ergebnisse.append((False, None, getattr(fehler, "errno", None), str(fehler)))
            return
        try:
            try:
                barrier.wait(timeout=30)
            except threading.BrokenBarrierError:
                pass
            cursor = conn.cursor()
            try:
                cursor.execute(
                    "INSERT INTO interessent (pseudonym, email, bezirk_id, aktiv) "
                    "VALUES (%s, %s, %s, 1)",
                    (f"Testinteressent Wettlauf {i}", email, bezirk_id),
                )
                with lock:
                    ergebnisse.append((True, cursor.lastrowid, None, None))
            except mysql.connector.Error as fehler:
                with lock:
                    ergebnisse.append((False, None, fehler.errno, str(fehler)))
            finally:
                cursor.close()
        finally:
            conn.close()

    try:
        threads = [threading.Thread(target=arbeiter, args=(i,)) for i in range(anzahl)]
        for t in threads:
            t.start()
        for t in threads:
            t.join(timeout=60)

        erfolge = [e for e in ergebnisse if e[0]]
        fehlgeschlagen = [e for e in ergebnisse if not e[0]]
        print(
            f"\n[Phase6/4] {len(ergebnisse)} Aufrufe, {len(erfolge)} Erfolg(e), "
            f"{len(fehlgeschlagen)} Fehlschlag/-schlaege. Beispielfehler: "
            f"{[f[3] for f in fehlgeschlagen[:3]]}"
        )

        assert len(ergebnisse) == anzahl
        assert len(erfolge) == 1, f"Erwartet genau 1 Erfolg, bekommen {len(erfolge)}"
        assert all(f[2] == 1062 for f in fehlgeschlagen), (
            "Alle Fehlschlaege muessen am UNIQUE-Verstoss (1062) liegen, nicht an etwas anderem: "
            f"{[(f[2], f[3]) for f in fehlgeschlagen if f[2] != 1062]}"
        )
    finally:
        anzahl_zeilen = db.ein_wert(
            "SELECT COUNT(*) FROM interessent WHERE email = %s", [email]
        )
        db.schreiben("DELETE FROM interessent WHERE email = %s", [email])

    assert int(anzahl_zeilen) == 1, "Nach dem Wettlauf darf genau eine Zeile mit dieser E-Mail existieren"


# --- 5. Deadlock-Verhalten: Tier + Bewerbung in umgekehrter Reihenfolge ---------------------


def test_5_deadlock_tier_und_bewerbung_umgekehrte_reihenfolge() -> None:
    db.prozedur("sp_testdaten_generieren", (1, 1, 0))
    db.schreiben(
        "INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (%s, %s, %s, 'offen')",
        (BEWERBUNG_ID, INTERESSENT_ID, TIER_ID),
    )

    ergebnisse: dict[str, tuple[bool, str | None]] = {}
    start_barrier = threading.Barrier(2)
    mid_barrier = threading.Barrier(2)

    def transaktion_a() -> None:
        conn = _roh_verbindung(autocommit=False)
        cursor = conn.cursor()
        try:
            start_barrier.wait(timeout=30)
            cursor.execute("SELECT status FROM tier WHERE id = %s FOR UPDATE", [TIER_ID])
            cursor.fetchall()
            mid_barrier.wait(timeout=30)
            time.sleep(0.3)
            cursor.execute("SELECT status FROM bewerbung WHERE id = %s FOR UPDATE", [BEWERBUNG_ID])
            cursor.fetchall()
            conn.commit()
            ergebnisse["A (Tier -> Bewerbung)"] = (True, None)
        except mysql.connector.Error as fehler:
            conn.rollback()
            ergebnisse["A (Tier -> Bewerbung)"] = (False, f"{fehler.errno}: {fehler}")
        finally:
            cursor.close()
            conn.close()

    def transaktion_b() -> None:
        conn = _roh_verbindung(autocommit=False)
        cursor = conn.cursor()
        try:
            start_barrier.wait(timeout=30)
            cursor.execute("SELECT status FROM bewerbung WHERE id = %s FOR UPDATE", [BEWERBUNG_ID])
            cursor.fetchall()
            mid_barrier.wait(timeout=30)
            time.sleep(0.3)
            cursor.execute("SELECT status FROM tier WHERE id = %s FOR UPDATE", [TIER_ID])
            cursor.fetchall()
            conn.commit()
            ergebnisse["B (Bewerbung -> Tier)"] = (True, None)
        except mysql.connector.Error as fehler:
            conn.rollback()
            ergebnisse["B (Bewerbung -> Tier)"] = (False, f"{fehler.errno}: {fehler}")
        finally:
            cursor.close()
            conn.close()

    tA = threading.Thread(target=transaktion_a)
    tB = threading.Thread(target=transaktion_b)
    tA.start()
    tB.start()
    tA.join(timeout=30)
    tB.join(timeout=30)

    print(f"\n[Phase6/5] Ergebnisse: {ergebnisse}")

    assert len(ergebnisse) == 2, "Beide Transaktionen muessen sich gemeldet haben (kein Haenger)"
    erfolge = [v for v in ergebnisse.values() if v[0]]
    fehlgeschlagen = [v for v in ergebnisse.values() if not v[0]]
    assert len(erfolge) == 1, f"Erwartet, dass genau eine Transaktion gewinnt: {ergebnisse}"
    assert len(fehlgeschlagen) == 1
    # InnoDB muss den Deadlock erkennen (Fehlercode 1213) statt beide Threads haengen zu lassen.
    assert fehlgeschlagen[0][1].startswith("1213:"), (
        f"Erwartet InnoDB-Deadlock-Fehler 1213, bekommen: {fehlgeschlagen[0][1]}"
    )

    # Die DB muss sauber aufgeloest sein: keine haengenden Sperren, Tabelle unveraendert lesbar.
    tier = db.eine_zeile("SELECT status FROM tier WHERE id = %s", [TIER_ID])
    assert tier["status"] == "verfuegbar"


# --- 6. Mehrfachklick-Schutz: zweifaches Tier-Anlegen mit demselben Token -------------------


def test_6_mehrfachklick_schutz_tier_anlage_token() -> None:
    token = uuid.uuid4().hex
    name = f"QA Phase6 Mehrfachklick {token[:8]}"
    # Minimal gueltige Tierdaten, analog zum Muster in test_p0_meeting.py (_tierdaten):
    # rasse_id=1 ist "Mischling" fuer tierart_id=1 (Hund), standort_id=1/mitarbeiter_id=1 sind
    # Demodaten, ist_admin=True umgeht die Standort-Trigger (nicht Gegenstand dieses Tests).
    daten = {
        "standort_id": 1,
        "tierart_id": 1,
        "name": name,
        "geburt_geschaetzt": 0,
        "geschlecht": "unbekannt",
        "rasse_id": 1,
    }

    ergebnisse: list[tuple[bool, int | None, str | None]] = []
    lock = threading.Lock()
    barrier = threading.Barrier(2)
    angelegte_tier_ids: list[int] = []

    def arbeiter() -> None:
        try:
            barrier.wait(timeout=30)
            tier_id = queries.tier_speichern(
                daten, [], [], mitarbeiter_id=1, ist_admin=True, anlage_token=token
            )
            with lock:
                ergebnisse.append((True, tier_id, None))
        except Exception as fehler:  # noqa: BLE001 - Testergebnis, nicht Fachcode
            with lock:
                ergebnisse.append((False, None, str(fehler)))

    threads = [threading.Thread(target=arbeiter) for _ in range(2)]
    try:
        for t in threads:
            t.start()
        for t in threads:
            t.join(timeout=30)

        print(f"\n[Phase6/6] Ergebnisse: {ergebnisse}")

        assert len(ergebnisse) == 2
        erfolge = [e for e in ergebnisse if e[0]]
        assert len(erfolge) == 2, f"Beide Aufrufe sollten erfolgreich zurueckkehren: {ergebnisse}"
        ids = {e[1] for e in erfolge}
        angelegte_tier_ids.extend(i for i in ids if i is not None)
        assert len(ids) == 1, f"Erwartet dieselbe tier_id fuer beide Aufrufe, bekommen {ids}"

        anzahl_tiere = db.ein_wert("SELECT COUNT(*) FROM tier WHERE name = %s", [name])
        assert int(anzahl_tiere) == 1, "Es darf nur genau ein Tier mit diesem Token entstehen"
        anzahl_token = db.ein_wert(
            "SELECT COUNT(*) FROM tier_anlage_token WHERE token = %s", [token]
        )
        assert int(anzahl_token) == 1
    finally:
        if angelegte_tier_ids:
            platzhalter = ", ".join(["%s"] * len(angelegte_tier_ids))
            # tier_anlage_token/tier_charakter/tier_beduerfnis haben ON DELETE CASCADE auf tier_id.
            db.schreiben(f"DELETE FROM tier WHERE id IN ({platzhalter})", angelegte_tier_ids)
        else:
            db.schreiben("DELETE FROM tier_anlage_token WHERE token = %s", [token])
