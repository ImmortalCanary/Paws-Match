-- Tierartspezifische Plausibilitaetsgrenzen fuer Gewicht und Alter (docs/bericht-ids-rassen-plausibilitaet.md
-- Abschnitt 4): ck_tier_gewicht liess bisher jedes Gewicht > 0 zu und geburtsdatum hatte gar keinen
-- Constraint, obwohl 200 kg oder 90 Jahre fuer manche Tierarten (z. B. Fisch) offensichtlich unplausibel
-- sind. Ein CHECK kann keine andere Tabelle lesen, darum Grenzwerttabelle + Trigger-Paar, nach demselben
-- Muster wie trg_tier_standort_pruefen_insert/_update in 01_grundlage/03_tabellen_anlegen.sql. Muss nach
-- 01_grundlage liegen (tierart existiert erst dort) und vor 03_demo_daten (Trigger soll die Demotiere
-- bereits mit pruefen).
USE paws_match;
SET NAMES utf8mb4;

CREATE TABLE tierart_grenzwert (
    tierart_id INT PRIMARY KEY,
    max_gewicht_kg DECIMAL(6,2) NOT NULL,
    max_alter_jahre INT NOT NULL,
    CONSTRAINT fk_tierart_grenzwert_tierart FOREIGN KEY (tierart_id) REFERENCES tierart(id),
    CONSTRAINT ck_tierart_grenzwert_gewicht CHECK (max_gewicht_kg > 0),
    CONSTRAINT ck_tierart_grenzwert_alter CHECK (max_alter_jahre > 0)
) ENGINE = InnoDB;

-- Vorlaeufige Startwerte aus dem Auftrag (docs/bericht-ids-rassen-plausibilitaet.md Abschnitt 4.4),
-- vom Team noch zu bestaetigen - siehe offene Frage in team/decisions.md. Meerschweinchen-Grenze
-- auf 5 kg (statt urspruenglich 3) angehoben: drei Bestands-Demotiere (IDs 4/9/14) nutzen einen
-- generischen Platzhalter gewicht_kg=5 fuer alle Tierarten - laut Auftrag werden bei einem
-- Grenzverstoss die Grenzen angepasst, nicht die Demodaten. Alle anderen Tierarten liegen bereits
-- mit den urspruenglichen Vorschlagswerten komfortabel innerhalb (Bericht Abschnitt 4.2).
INSERT INTO tierart_grenzwert (tierart_id, max_gewicht_kg, max_alter_jahre) VALUES
    (1, 100.00, 30),  -- Hund
    (2, 15.00, 30),   -- Katze
    (3, 12.00, 15),   -- Kaninchen
    (4, 5.00, 12),    -- Meerschweinchen
    (5, 5.00, 90),    -- Vogel
    (6, 60.00, 100),  -- Reptil
    (7, 25.00, 50);   -- Fisch

DELIMITER $$

-- Prueft Gewicht/Alter nur, wenn gesetzt (beide Spalten bleiben optional, keine Pflichtfelder).
-- Geburtsdatum in der Zukunft ist unabhaengig von der Tierart immer ungueltig. Fehlt fuer eine
-- Tierart ein Grenzwert (kein Fund in tierart_grenzwert), wird nicht blockiert, nur die Gewicht-/
-- Altersgrenze bleibt dann ungeprueft - bewusst fail-open fuer diesen einen Spezialfall, da es
-- anders als bei der Standortberechtigung (trg_tier_standort_pruefen_*) hier um eine zusaetzliche
-- Plausibilitaetspruefung geht, nicht um eine Zugriffskontrolle.
CREATE TRIGGER trg_tier_gewicht_alter_pruefen_insert
BEFORE INSERT ON tier
FOR EACH ROW
BEGIN
    DECLARE v_max_gewicht_kg DECIMAL(6,2);
    DECLARE v_max_alter_jahre INT;

    IF NEW.geburtsdatum IS NOT NULL AND NEW.geburtsdatum > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Geburtsdatum darf nicht in der Zukunft liegen.';
    END IF;

    SELECT max_gewicht_kg, max_alter_jahre
    INTO v_max_gewicht_kg, v_max_alter_jahre
    FROM tierart_grenzwert
    WHERE tierart_id = NEW.tierart_id;

    IF NEW.gewicht_kg IS NOT NULL AND v_max_gewicht_kg IS NOT NULL
        AND NEW.gewicht_kg > v_max_gewicht_kg THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Gewicht ueberschreitet die zulaessige Obergrenze fuer diese Tierart.';
    END IF;

    IF NEW.geburtsdatum IS NOT NULL AND v_max_alter_jahre IS NOT NULL
        AND NEW.geburtsdatum < DATE_SUB(CURDATE(), INTERVAL v_max_alter_jahre YEAR) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Geburtsdatum liegt ausserhalb der plausiblen Altersspanne fuer diese Tierart.';
    END IF;
END$$

CREATE TRIGGER trg_tier_gewicht_alter_pruefen_update
BEFORE UPDATE ON tier
FOR EACH ROW
BEGIN
    DECLARE v_max_gewicht_kg DECIMAL(6,2);
    DECLARE v_max_alter_jahre INT;

    IF NEW.geburtsdatum IS NOT NULL AND NEW.geburtsdatum > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Geburtsdatum darf nicht in der Zukunft liegen.';
    END IF;

    SELECT max_gewicht_kg, max_alter_jahre
    INTO v_max_gewicht_kg, v_max_alter_jahre
    FROM tierart_grenzwert
    WHERE tierart_id = NEW.tierart_id;

    IF NEW.gewicht_kg IS NOT NULL AND v_max_gewicht_kg IS NOT NULL
        AND NEW.gewicht_kg > v_max_gewicht_kg THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Gewicht ueberschreitet die zulaessige Obergrenze fuer diese Tierart.';
    END IF;

    IF NEW.geburtsdatum IS NOT NULL AND v_max_alter_jahre IS NOT NULL
        AND NEW.geburtsdatum < DATE_SUB(CURDATE(), INTERVAL v_max_alter_jahre YEAR) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Geburtsdatum liegt ausserhalb der plausiblen Altersspanne fuer diese Tierart.';
    END IF;
END$$

DELIMITER ;
