-- Terminstatus aendern (P6-5a, Produkt-Owner-Entscheidung 2026-11-28): vorgeschlagen -> bestaetigt/
-- abgesagt/storniert. Erlaubt sowohl dem zustaendigen Mitarbeiter als auch dem betroffenen
-- Interessenten die Reaktion auf einen Terminvorschlag (genau einer der beiden Parameter wird
-- gesetzt, der andere bleibt NULL). Terminvorschlag selbst (Status 'vorgeschlagen', INSERT) braucht
-- keine eigene Prozedur: ui/queries.py:termin_anlegen plus trg_termin_pruefen decken Standort-
-- Pruefung und Status-Default bereits vollstaendig ab (gegengeprueft, keine Luecke gefunden).
-- P6-7b (AP15): benachrichtigt den Interessenten ueber den neuen Terminstatus.
USE paws_match;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_termin_status_setzen;

DELIMITER $$
CREATE PROCEDURE sp_termin_status_setzen (
    IN p_termin INT, IN p_neuer_status VARCHAR(20),
    IN p_mitarbeiter INT, IN p_interessent INT
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_status VARCHAR(20) DEFAULT NULL;
    DECLARE v_bewerbung INT DEFAULT NULL;
    DECLARE v_interessent INT DEFAULT NULL;
    DECLARE v_erlaubt TINYINT(1) DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_neuer_status NOT IN ('bestaetigt', 'abgesagt', 'storniert') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ungueltiger Zielstatus fuer einen Termin.';
    END IF;

    IF (p_mitarbeiter IS NULL) = (p_interessent IS NULL) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Genau einer von Mitarbeiter oder Interessent muss angegeben werden.';
    END IF;

    START TRANSACTION;

    SELECT status, bewerbung_id INTO v_status, v_bewerbung FROM termin WHERE id = p_termin FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Termin nicht gefunden.';
    END IF;

    IF p_mitarbeiter IS NOT NULL THEN
        IF NOT EXISTS (
            SELECT 1 FROM bewerbung b
            JOIN tier t ON t.id = b.tier_id
            JOIN mitarbeiter m ON m.standort_id = t.standort_id
            WHERE b.id = v_bewerbung AND m.id = p_mitarbeiter
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres.';
        END IF;
    ELSE
        IF NOT EXISTS (
            SELECT 1 FROM bewerbung WHERE id = v_bewerbung AND interessent_id = p_interessent
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Termin gehoert nicht zu diesem Interessenten.';
        END IF;
    END IF;

    -- Zustandsmaschine: 'vorgeschlagen' -> alle drei Zielstaende, 'bestaetigt' -> nur noch absagen/
    -- stornieren, 'abgesagt'/'storniert' sind Endzustaende (kein Zurueck, auch nicht aufeinander).
    IF v_status = 'vorgeschlagen' THEN
        SET v_erlaubt = 1;
    ELSEIF v_status = 'bestaetigt' AND p_neuer_status IN ('abgesagt', 'storniert') THEN
        SET v_erlaubt = 1;
    END IF;

    IF NOT v_erlaubt THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Dieser Statuswechsel ist fuer einen Termin in diesem Zustand nicht moeglich.';
    END IF;

    UPDATE termin SET status = p_neuer_status WHERE id = p_termin;

    -- P6-7b (AP15): nur erreichbar nach einer tatsaechlich erlaubten Transition (siehe oben),
    -- also kein Duplikat bei wiederholten/ungueltigen Aufrufen moeglich.
    SELECT interessent_id INTO v_interessent FROM bewerbung WHERE id = v_bewerbung;
    INSERT INTO benachrichtigung (interessent_id, bewerbung_id, nachricht)
    VALUES (
        v_interessent, v_bewerbung,
        CASE p_neuer_status
            WHEN 'bestaetigt' THEN 'Ihr Termin wurde bestaetigt.'
            WHEN 'abgesagt' THEN 'Ihr Termin wurde abgesagt.'
            ELSE 'Ihr Terminvorschlag wurde storniert.'
        END
    );

    COMMIT;
END$$
DELIMITER ;
