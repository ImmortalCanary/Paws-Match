-- Reservierung zuruecknehmen: Tier steht wieder fuer alle zur Verfuegung.
-- P6-7b (AP15): benachrichtigt den Interessenten, dessen Reservierung aufgehoben wird.
USE paws_match;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_reservierung_aufheben;

DELIMITER $$
CREATE PROCEDURE sp_reservierung_aufheben (IN p_tier INT, IN p_mitarbeiter INT)
MODIFIES SQL DATA
BEGIN
    DECLARE v_tierstatus VARCHAR(30) DEFAULT NULL;
    DECLARE v_tiername VARCHAR(80);
    DECLARE v_bewerbung INT DEFAULT NULL;
    DECLARE v_interessent INT DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT status, name, reserviert_fuer_bewerbung_id INTO v_tierstatus, v_tiername, v_bewerbung
    FROM tier WHERE id = p_tier FOR UPDATE;

    IF v_tierstatus IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tier nicht gefunden.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM mitarbeiter m JOIN tier t ON t.standort_id = m.standort_id
        WHERE m.id = p_mitarbeiter AND t.id = p_tier
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres.';
    END IF;

    IF v_tierstatus <> 'reserviert' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tier ist nicht reserviert.';
    END IF;

    -- Bypass fuer den neuen standortpruefenden tier-Trigger (BEFORE INSERT/UPDATE) des DB
    -- Specialists: der Standortcheck oben ist bereits strenger/ausreichend. Direkt danach
    -- zurueckgesetzt, damit die Session nicht dauerhaft im Admin-Bypass bleibt.
    SET @pm_ist_admin = 1;
    UPDATE tier SET status = 'verfuegbar', reserviert_fuer_bewerbung_id = NULL WHERE id = p_tier;
    SET @pm_ist_admin = NULL;

    -- P6-7b (AP15): v_bewerbung wurde oben vor dem Loeschen des Zeigers ausgelesen.
    SELECT interessent_id INTO v_interessent FROM bewerbung WHERE id = v_bewerbung;
    INSERT INTO benachrichtigung (interessent_id, bewerbung_id, nachricht)
    VALUES (v_interessent, v_bewerbung,
            CONCAT('Die Reservierung fuer ', v_tiername, ' wurde aufgehoben, das Tier ist wieder verfuegbar.'));

    COMMIT;
END$$
DELIMITER ;