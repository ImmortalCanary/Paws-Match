-- Bildverwaltung (docs/image-management-plan.md Abschnitt 4/9): Bild eines Tieres entfernen.
-- Analog zu sp_tier_foto_setzen (10_tier_foto_setzen.sql) kein zusaetzlicher
-- Berechtigungsschutz - die Standortpruefung passiert ausschliesslich im Trigger
-- trg_tier_bild_standort_pruefen_delete. Idempotent: ohne vorhandenes Bild ist das kein Fehler,
-- p_alter_schluessel bleibt NULL und es wird nichts geloescht.
--
-- Zweiphasen-Konsistenz (Abschnitt 4): der Aufrufer loescht die Datei unter p_alter_schluessel
-- erst NACH dem erfolgreichen Commit dieser Prozedur.
USE paws_match;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_tier_foto_loeschen;

DELIMITER $$
CREATE PROCEDURE sp_tier_foto_loeschen (
    IN p_tier_id INT,
    IN p_mitarbeiter_id INT,
    IN p_ist_admin TINYINT(1),
    OUT p_alter_schluessel VARCHAR(255)
)
MODIFIES SQL DATA
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        SET @pm_mitarbeiter_id = NULL, @pm_ist_admin = NULL;
        ROLLBACK;
        RESIGNAL;
    END;

    SET p_alter_schluessel = NULL;

    IF p_tier_id IS NULL OR p_tier_id <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Eine positive Tier-ID ist erforderlich.';
    END IF;

    START TRANSACTION;

    IF NOT EXISTS (SELECT 1 FROM tier WHERE id = p_tier_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tier nicht gefunden.';
    END IF;

    SELECT speicher_schluessel INTO p_alter_schluessel
    FROM tier_bild WHERE tier_id = p_tier_id FOR UPDATE;

    IF p_alter_schluessel IS NOT NULL THEN
        -- Nur bei tatsaechlich vorhandener Zeile schreiben: DELETE auf eine nicht vorhandene
        -- Zeile wuerde zwar ebenfalls keinen Fehler werfen, aber unnoetig den Trigger (und damit
        -- @pm_mitarbeiter_id/@pm_ist_admin) auf eine Non-Op anwenden.
        SET @pm_mitarbeiter_id = p_mitarbeiter_id, @pm_ist_admin = p_ist_admin;
        DELETE FROM tier_bild WHERE tier_id = p_tier_id;
        SET @pm_mitarbeiter_id = NULL, @pm_ist_admin = NULL;
    END IF;

    COMMIT;
END$$
DELIMITER ;
