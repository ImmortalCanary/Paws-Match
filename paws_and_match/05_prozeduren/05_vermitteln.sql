-- Vermittlung abschliessen: Bewerbung annehmen, Tier als vermittelt markieren, andere Bewerbungen ablehnen.
-- Funktioniert unabhaengig davon, ob das Tier vorher ueber sp_reservieren reserviert wurde
-- (tier.status 'verfuegbar' oder 'reserviert' sind beide zulaessig); reserviert_fuer_bewerbung_id
-- wird am Ende aufgeraeumt (siehe 05_reservieren.sql, ck_tier_reservierung).
-- P6-5a: setzt zusaetzlich einen bestaetigten Gespraechs-/Kennenlerntermin fuer dieselbe Bewerbung
-- voraus (siehe 09_termin_status_setzen.sql fuer den Statuswechsel auf 'bestaetigt').
-- P6-7b (AP12/AP15): erzeugt idempotent genau einen Nachkontrolltermin (Datum = Vermittlungsdatum
-- + einstellung.nachkontrolle_tage) und benachrichtigt den Interessenten.
USE paws_match;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_vermitteln;

DELIMITER $$
CREATE PROCEDURE sp_vermitteln (IN p_bewerbung INT, IN p_mitarbeiter INT)
MODIFIES SQL DATA
BEGIN
    DECLARE v_tier INT DEFAULT NULL;
    DECLARE v_interessent INT DEFAULT NULL;
    DECLARE v_tierstatus VARCHAR(30);
    DECLARE v_tiername VARCHAR(80);
    DECLARE v_reserviert INT DEFAULT NULL;
    DECLARE v_bewerbungsstatus VARCHAR(30);
    DECLARE v_jetzt DATETIME DEFAULT NOW();
    DECLARE v_nachkontrolle_tage INT DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT tier_id INTO v_tier FROM bewerbung WHERE id = p_bewerbung;

    IF v_tier IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Bewerbung nicht gefunden.';
    END IF;

    -- Erst das Tier sperren, dann die Bewerbung (wie im Bewerbungs-Trigger), sonst drohen Deadlocks.
    SELECT status, reserviert_fuer_bewerbung_id, name INTO v_tierstatus, v_reserviert, v_tiername
    FROM tier WHERE id = v_tier FOR UPDATE;
    SELECT status, interessent_id INTO v_bewerbungsstatus, v_interessent
    FROM bewerbung WHERE id = p_bewerbung FOR UPDATE;

    IF NOT EXISTS (
        SELECT 1 FROM mitarbeiter m JOIN tier t ON t.standort_id = m.standort_id
        WHERE m.id = p_mitarbeiter AND t.id = v_tier
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM interessent WHERE id = v_interessent AND aktiv = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Interessentenprofil ist nicht aktiv.';
    END IF;

    IF v_tierstatus = 'reserviert' AND v_reserviert <> p_bewerbung THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tier ist fuer eine andere Bewerbung reserviert.';
    END IF;

    IF v_tierstatus NOT IN ('verfuegbar', 'reserviert')
       OR v_bewerbungsstatus NOT IN ('offen', 'in_pruefung') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Vermittlung in diesem Status nicht moeglich.';
    END IF;

    -- P6-5a (Produkt-Owner-Entscheidung 2026-11-28): Vermittlung erst nach einem bestaetigten
    -- Gespraechs- oder Kennenlerntermin fuer dieselbe Bewerbung (Zielflow Bewerbung -> Pruefung ->
    -- Terminvorschlag -> Gespraech/Kennenlernen -> Entscheidung -> Vermittlung).
    IF NOT EXISTS (
        SELECT 1 FROM termin
        WHERE bewerbung_id = p_bewerbung
          AND art IN ('gespraech', 'kennenlernen')
          AND status = 'bestaetigt'
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Vermittlung braucht vorher einen bestaetigten Gespraechs- oder Kennenlerntermin.';
    END IF;

    -- Bypass fuer den neuen standortpruefenden tier-Trigger (BEFORE INSERT/UPDATE) des DB
    -- Specialists: der Standortcheck oben ist bereits strenger/ausreichend. Direkt danach
    -- zurueckgesetzt, damit die Session nicht dauerhaft im Admin-Bypass bleibt.
    -- reserviert_fuer_bewerbung_id muss gesetzt sein, solange status='reserviert' ist
    -- (ck_tier_reservierung) - deshalb hier immer mitsetzen, auch wenn das Tier schon fuer
    -- eine andere Bewerbung reserviert war (Vermitteln darf eine fremde Reservierung ueberschreiben).
    SET @pm_ist_admin = 1;
    UPDATE tier SET status = 'reserviert', reserviert_fuer_bewerbung_id = p_bewerbung WHERE id = v_tier;
    SET @pm_ist_admin = NULL;
    UPDATE bewerbung SET status = 'angenommen' WHERE id = p_bewerbung;

    INSERT INTO vermittlung (bewerbung_id, tier_id, mitarbeiter_id, vermittelt_am)
    VALUES (p_bewerbung, v_tier, p_mitarbeiter, v_jetzt);

    SET @pm_ist_admin = 1;
    UPDATE tier SET status = 'vermittelt', reserviert_fuer_bewerbung_id = NULL WHERE id = v_tier;
    SET @pm_ist_admin = NULL;

    UPDATE bewerbung
    SET status = 'abgelehnt',
        notiz = CONCAT_WS(' | ', notiz, 'Automatisch abgelehnt: Tier wurde anderweitig vermittelt.')
    WHERE tier_id = v_tier
      AND id <> p_bewerbung
      AND status IN ('offen', 'in_pruefung');

    -- P6-7b (AP12): idempotent genau einen Nachkontrolltermin anlegen (Vermittlungsdatum +
    -- einstellung.nachkontrolle_tage). Status bewusst 'vorgeschlagen' (Spalten-Default) statt
    -- 'bestaetigt': der genaue Zeitpunkt in einem Jahr ist noch nicht mit dem Interessenten
    -- abgestimmt, das soll naeher am Termin ueber sp_termin_status_setzen passieren wie bei jedem
    -- anderen Terminvorschlag auch. Die WHERE NOT EXISTS ist eigentlich redundant (sp_vermitteln
    -- kann wegen trg_vermittlung_pruefen je Bewerbung nur einmal erfolgreich laufen), aber vom
    -- Auftrag ausdruecklich als explizite Absicherung verlangt.
    SELECT wert INTO v_nachkontrolle_tage FROM einstellung WHERE schluessel = 'nachkontrolle_tage';

    IF NOT EXISTS (SELECT 1 FROM termin WHERE bewerbung_id = p_bewerbung AND art = 'nachkontrolle') THEN
        INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art)
        VALUES (p_bewerbung, p_mitarbeiter, DATE_ADD(v_jetzt, INTERVAL v_nachkontrolle_tage DAY), 'nachkontrolle');
    END IF;

    -- P6-7b (AP15): eigene Benachrichtigung zur erfolgreichen Vermittlung (zusaetzlich zur
    -- generischen "Bewerbung angenommen" aus trg_bewerbung_benachrichtigen und zur "neuer
    -- Terminvorschlag"-Meldung aus trg_termin_benachrichtigen fuer die Nachkontrolle oben).
    INSERT INTO benachrichtigung (interessent_id, bewerbung_id, nachricht)
    VALUES (v_interessent, p_bewerbung, CONCAT('Die Vermittlung fuer ', v_tiername, ' ist abgeschlossen.'));

    COMMIT;
END$$
DELIMITER ;