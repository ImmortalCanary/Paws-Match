-- Bildverwaltung (docs/image-management-plan.md Abschnitt 4/9): Bild fuer ein Tier setzen oder
-- ersetzen. Race-Safety-/Komfort-Wrapper um tier_bild, KEIN zusaetzlicher Berechtigungsschutz -
-- die Standortpruefung passiert ausschliesslich im Trigger
-- trg_tier_bild_standort_pruefen_insert/_update (01_grundlage/03_tabellen_anlegen.sql), analog zum
-- bestehenden trg_tier_standort_pruefen_insert/_update auf tier. Anders als z. B. sp_tier_loeschen
-- (die selbst prueft und den Trigger danach nur mit @pm_ist_admin = 1 umgeht) setzt diese Prozedur
-- @pm_mitarbeiter_id/@pm_ist_admin bewusst auf die tatsaechlich uebergebene Identitaet, damit der
-- Trigger seine eigene, echte Pruefung durchfuehrt - keine Dopplung der Standortlogik.
--
-- Zweiphasen-Konsistenz (Abschnitt 4): der Aufrufer laedt die neue Datei VOR diesem Aufruf unter
-- einem neuen Schluessel hoch und loescht die alte Datei (p_alter_schluessel) erst NACH dem
-- erfolgreichen Commit dieser Prozedur. p_alter_schluessel bleibt NULL, wenn das Tier zuvor noch
-- kein Bild hatte.
USE paws_match;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_tier_foto_setzen;

DELIMITER $$
CREATE PROCEDURE sp_tier_foto_setzen (
    IN p_tier_id INT,
    IN p_speicher_schluessel VARCHAR(255),
    IN p_content_type VARCHAR(100),
    IN p_groesse_bytes INT,
    IN p_ist_ki_generiert BOOLEAN,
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

    IF p_speicher_schluessel IS NULL OR TRIM(p_speicher_schluessel) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Speicherschluessel darf nicht leer sein.';
    END IF;

    START TRANSACTION;

    IF NOT EXISTS (SELECT 1 FROM tier WHERE id = p_tier_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tier nicht gefunden.';
    END IF;

    -- Bestehende Zeile fuer dieses Tier (falls vorhanden) sperren und den bisherigen Schluessel
    -- lesen, bevor er ueberschrieben wird. Ohne Treffer bleibt p_alter_schluessel NULL (kein
    -- Handler fuer "Not Found" noetig, siehe SET oben) - das ist der erwartete Normalfall beim
    -- erstmaligen Setzen.
    SELECT speicher_schluessel INTO p_alter_schluessel
    FROM tier_bild WHERE tier_id = p_tier_id FOR UPDATE;

    -- Trigger-Bypass im eigentlichen Sinn (echte Identitaet, keine blanko Admin-Freigabe): der
    -- Trigger prueft @pm_mitarbeiter_id/@pm_ist_admin genau wie bei einem Direktschreibzugriff aus
    -- der Oberflaeche. Sofort nach dem Schreibzugriff zurueckgesetzt, damit die (gepoolte)
    -- Verbindung nicht dauerhaft in einem Mitarbeiterkontext haengen bleibt.
    SET @pm_mitarbeiter_id = p_mitarbeiter_id, @pm_ist_admin = p_ist_admin;

    INSERT INTO tier_bild (
        tier_id, speicher_schluessel, content_type, groesse_bytes,
        ist_ki_generiert, hochgeladen_von, hochgeladen_am
    ) VALUES (
        p_tier_id, p_speicher_schluessel, p_content_type, p_groesse_bytes,
        IFNULL(p_ist_ki_generiert, 0), p_mitarbeiter_id, NOW()
    )
    ON DUPLICATE KEY UPDATE
        speicher_schluessel = VALUES(speicher_schluessel),
        content_type = VALUES(content_type),
        groesse_bytes = VALUES(groesse_bytes),
        ist_ki_generiert = VALUES(ist_ki_generiert),
        hochgeladen_von = VALUES(hochgeladen_von),
        hochgeladen_am = VALUES(hochgeladen_am);

    SET @pm_mitarbeiter_id = NULL, @pm_ist_admin = NULL;

    COMMIT;
END$$
DELIMITER ;
