"""Reiner Python-Unit-Test fuer db.verstaendlicher_fehler() bei fk_tier_rasse-Verletzungen (AP6/AP7,
siehe docs/bericht-ids-rassen-plausibilitaet.md Abschnitt 3.2): die generische Fremdschluessel-
Meldung soll fuer genau diesen Fall durch einen spezifischen deutschen Text ersetzt werden.

Braucht bewusst keine Datenbank - verstaendlicher_fehler() ist reine String-Logik auf Basis von
errno/msg (siehe ui/db.py), ein echter mysql.connector.Error muss dafuer nicht reproduziert werden.
Ein minimaler Fake mit genau den beiden von verstaendlicher_fehler() gelesenen Attributen reicht.
"""

from __future__ import annotations

import db


class _FakeMysqlFehler(Exception):
    """Ahmt die von mysql.connector.Error verwendeten Attribute errno/msg nach (Duck-Typing,
    siehe db.verstaendlicher_fehler: nutzt nur getattr(fehler, 'errno'/'msg'/'sqlstate'))."""

    def __init__(self, errno: int, msg: str) -> None:
        super().__init__(msg)
        self.errno = errno
        self.msg = msg


def test_fk_tier_rasse_hat_spezifische_meldung() -> None:
    fehler = _FakeMysqlFehler(
        1452,
        "Cannot add or update a child row: a foreign key constraint fails "
        "(`paws_match`.`tier`, CONSTRAINT `fk_tier_rasse` FOREIGN KEY (`rasse_id`, `tierart_id`) "
        "REFERENCES `tier_rasse` (`id`, `tierart_id`))",
    )
    assert db.verstaendlicher_fehler(fehler) == "Die gewählte Rasse passt nicht zur Tierart."


def test_fk_tier_rasse_meldung_auch_bei_errno_1451() -> None:
    """Dieselbe Textzuordnung gilt fuer beide FK-errno-Werte (1451 Elternzeile, 1452 Kindzeile) -
    verstaendlicher_fehler() behandelt sie identisch (siehe `if nummer in (1451, 1452)`)."""
    fehler = _FakeMysqlFehler(
        1451,
        "Cannot delete or update a parent row: a foreign key constraint fails "
        "(`paws_match`.`tier`, CONSTRAINT `fk_tier_rasse` FOREIGN KEY (`rasse_id`, `tierart_id`) "
        "REFERENCES `tier_rasse` (`id`, `tierart_id`))",
    )
    assert db.verstaendlicher_fehler(fehler) == "Die gewählte Rasse passt nicht zur Tierart."


def test_andere_fremdschluessel_bleiben_beim_generischen_text() -> None:
    """Keine Regression: ein anderer FK-Fehler (hier fk_tier_standort) bekommt weiterhin den
    generischen Fallbacktext, nicht faelschlich den fk_tier_rasse-spezifischen Text."""
    fehler = _FakeMysqlFehler(
        1452,
        "Cannot add or update a child row: a foreign key constraint fails "
        "(`paws_match`.`tier`, CONSTRAINT `fk_tier_standort` FOREIGN KEY (`standort_id`) "
        "REFERENCES `standort` (`id`))",
    )
    text = db.verstaendlicher_fehler(fehler)
    assert text == (
        "Dieser Eintrag hängt mit anderen Daten zusammen und kann so nicht gespeichert "
        "oder gelöscht werden."
    )


def test_fk_tier_rasse_tierart_bekommt_nicht_die_rasse_meldung() -> None:
    """Regressionstest fuer eine Substring-Kollision, die beim Review gefunden wurde:
    fk_tier_rasse_tierart (echter FK auf tier_rasse, siehe 02_profil_ergaenzungen/
    01_tierprofile_ergaenzen.sql Zeile 11) teilt den Namenspraefix mit fk_tier_rasse, darf aber
    nicht denselben spezifischen Text bekommen. verstaendlicher_fehler() sucht deshalb nach dem
    rueckwaerts-escapeten Namen `fk_tier_rasse` (mit Backticks, so wie MySQL den Constraint-Namen
    in der Fehlermeldung liefert), nicht nur nach dem nackten Substring."""
    fehler = _FakeMysqlFehler(
        1452,
        "Cannot add or update a child row: a foreign key constraint fails "
        "(`paws_match`.`tier_rasse`, CONSTRAINT `fk_tier_rasse_tierart` FOREIGN KEY (`tierart_id`) "
        "REFERENCES `tierart` (`id`))",
    )
    text = db.verstaendlicher_fehler(fehler)
    assert text == (
        "Dieser Eintrag hängt mit anderen Daten zusammen und kann so nicht gespeichert "
        "oder gelöscht werden."
    )
