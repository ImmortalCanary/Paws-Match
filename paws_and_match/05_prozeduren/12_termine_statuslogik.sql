-- Statuslogik Bewerbung -> Termin und endgueltiges Loeschen von Tieren.
--
-- Regel: Offene Termine (Status 'vorgeschlagen' oder ein noch in der Zukunft liegender
-- 'bestaetigt'er Termin) werden automatisch 'storniert', sobald sie fachlich keinen Sinn
-- mehr haben:
--   1. Die Bewerbung wird abgelehnt oder zurueckgezogen (auch automatisch durch
--      sp_vermitteln oder sp_interessent_loeschen).
--   2. Eine Vermittlung wird beendet (Rueckgabe, verstorben, sonstiges): offene Termine
--      der zugehoerigen Bewerbung, z. B. die Nachkontrolle.
--   3. Das Tier wird verstorben, nicht vermittelbar oder archiviert: offene Termine
--      aller Bewerbungen fuer dieses Tier.
-- Vergangene bestaetigte, abgesagte und bereits stornierte Termine bleiben als Historie
-- unveraendert.
--
-- Hinweis: Dieses Skript wird in der CI automatisch ausgefuehrt, auf Azure aber nicht.
-- Dort muss es einmal von Hand eingespielt werden (siehe PR-Beschreibung).
USE paws_match;
SET NAMES utf8mb4;

DROP TRIGGER IF EXISTS trg_bewerbung_termine_stornieren;
DROP TRIGGER IF EXISTS trg_vermittlung_beendet_termine_stornieren;
DROP TRIGGER IF EXISTS trg_tier_inaktiv_termine_stornieren;
DROP PROCEDURE IF EXISTS sp_tier_endgueltig_loeschen;

DELIMITER $$

CREATE TRIGGER trg_bewerbung_termine_stornieren
AFTER UPDATE ON bewerbung
FOR EACH ROW
BEGIN
    IF NEW.status <> OLD.status AND NEW.status IN ('abgelehnt', 'zurueckgezogen') THEN
        UPDATE termin
        SET status = 'storniert'
        WHERE bewerbung_id = NEW.id
          AND (status = 'vorgeschlagen' OR (status = 'bestaetigt' AND zeitpunkt >= NOW()));
    END IF;
END$$

CREATE TRIGGER trg_vermittlung_beendet_termine_stornieren
AFTER UPDATE ON vermittlung
FOR EACH ROW
BEGIN
    IF OLD.beendet_am IS NULL AND NEW.beendet_am IS NOT NULL THEN
        UPDATE termin
        SET status = 'storniert'
        WHERE bewerbung_id = NEW.bewerbung_id
          AND (status = 'vorgeschlagen' OR (status = 'bestaetigt' AND zeitpunkt >= NOW()));
    END IF;
END$$

CREATE TRIGGER trg_tier_inaktiv_termine_stornieren
AFTER UPDATE ON tier
FOR EACH ROW
BEGIN
    IF NEW.status <> OLD.status
       AND NEW.status IN ('verstorben', 'nicht_vermittelbar', 'geloescht') THEN
        UPDATE termin t
        JOIN bewerbung b ON b.id = t.bewerbung_id
        SET t.status = 'storniert'
        WHERE b.tier_id = NEW.id
          AND (t.status = 'vorgeschlagen' OR (t.status = 'bestaetigt' AND t.zeitpunkt >= NOW()));
    END IF;
END$$

-- Tier endgueltig loeschen, auch wenn Bewerbungen, Termine oder Vermittlungen existieren.
-- Gegenstueck zu sp_tier_loeschen (das bei vorhandener Historie nur archiviert): hier
-- entscheidet der Aufrufer bewusst fuer das vollstaendige Loeschen. Geloescht werden in
-- dieser Reihenfolge Benachrichtigungen, Termine, Vermittlungen und Bewerbungen des Tieres,
-- danach das Tier selbst (tier_charakter, tier_beduerfnis, tier_gesundheit, merkliste und
-- tier_bild folgen per ON DELETE CASCADE). Die Standortpruefung entspricht sp_tier_loeschen.
CREATE PROCEDURE sp_tier_endgueltig_loeschen (
    IN p_tier_id INT,
    IN p_mitarbeiter_id INT,
    IN p_ist_admin TINYINT(1),
    OUT p_ergebnis VARCHAR(20)
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_status VARCHAR(30) DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET p_ergebnis = NULL;

    IF p_tier_id IS NULL OR p_tier_id <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Eine positive Tier-ID ist erforderlich.';
    END IF;

    START TRANSACTION;

    SELECT status INTO v_status FROM tier WHERE id = p_tier_id FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tier nicht gefunden.';
    END IF;

    IF p_ist_admin IS NULL OR p_ist_admin <> 1 THEN
        IF NOT EXISTS (
            SELECT 1 FROM mitarbeiter m JOIN tier t ON t.standort_id = m.standort_id
            WHERE m.id = p_mitarbeiter_id AND t.id = p_tier_id
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres.';
        END IF;
    END IF;

    -- Reservierung zuerst loesen, sonst zeigt tier noch auf eine Bewerbung, die gleich geloescht wird.
    IF v_status = 'reserviert' THEN
        SET @pm_ist_admin = 1;
        UPDATE tier SET status = 'verfuegbar', reserviert_fuer_bewerbung_id = NULL
        WHERE id = p_tier_id;
        SET @pm_ist_admin = NULL;
    END IF;

    DELETE FROM benachrichtigung
    WHERE bewerbung_id IN (SELECT id FROM bewerbung WHERE tier_id = p_tier_id);
    DELETE FROM termin
    WHERE bewerbung_id IN (SELECT id FROM bewerbung WHERE tier_id = p_tier_id);
    DELETE FROM vermittlung WHERE tier_id = p_tier_id;
    DELETE FROM bewerbung WHERE tier_id = p_tier_id;
    DELETE FROM tier WHERE id = p_tier_id;

    SET p_ergebnis = 'geloescht';

    COMMIT;
END$$
DELIMITER ;
