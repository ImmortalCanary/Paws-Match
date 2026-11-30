-- Testdaten-Infrastruktur fuer die Extrem-/Lasttestkampagne (siehe context/Testfaelle.md,
-- Phase 0). Erzeugt und raeumt grosse Mengen synthetischer Tiere/Interessenten/Bewerbungen auf,
-- getrennt von den Demodaten (IDs 1..) und von den Fixturen der drei originalen Testdateien
-- (IDs ab 9001, siehe 03_prozedur_tests.sql Kommentar). Diese Datei legt NUR die zwei
-- Infrastruktur-Prozeduren an, sie veraendert keine Fachlogik (keine Views/Trigger/Prozeduren
-- ausserhalb von 07_tests) und keine Demodaten.
--
-- IDs ab 900001 in tier/interessent/bewerbung: weit oberhalb des aktuellen AUTO_INCREMENT-Stands
-- (Demodaten: tier bis 116, interessent bis 20, bewerbung bis 5; Fixturen der drei originalen
-- Testdateien: ab 9001) und weit unterhalb des INT-Maximums, auch bei den groessten in
-- Testfaelle.md Phase 5 vorgesehenen Stufen (bis 100.000 Tiere x 100.000 Interessenten).
--
-- sp_testdaten_generieren(p_tiere, p_interessenten, p_bewerbungen): erzeugt set-basiert (keine
-- Cursor-Schleife, damit auch groessere Stufen in vertretbarer Zeit laufen) realistisch verteilte
-- Tiere/Interessenten/Bewerbungen aus den bestehenden Katalogen (Tierart, Rasse, Groesse,
-- Pflegeaufwand, Wohnform, Arbeitsmodell, Charakter, Beduerfnis, Gesundheitsmerkmal, Bezirk,
-- Standort, Suchzone). ~10 % der Tiere bekommen ein bestaetigtes belastendes Gesundheitsmerkmal
-- (Testfaelle.md Phase 0), Bewerbungen verteilen sich zyklisch ueber alle fuenf Status.
--
-- sp_testdaten_aufraeumen(): entfernt alles, was die obige Prozedur erzeugt hat, zusaetzlich
-- defensiv auch Vermittlung/Termin/Benachrichtigung-Zeilen, die auf Tiere/Interessenten >= 900001
-- verweisen (falls spaetere Testphasen auf dieser Basis weitere Fixturen mit eigener ID anlegen).
-- Reihenfolge beachtet alle Fremdschluessel ohne ON DELETE CASCADE (vermittlung, termin,
-- benachrichtigung.bewerbung_id, tier.reserviert_fuer_bewerbung_id).
USE paws_match;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_testdaten_generieren;
DROP PROCEDURE IF EXISTS sp_testdaten_aufraeumen;

DELIMITER $$

CREATE PROCEDURE sp_testdaten_generieren (
    IN p_tiere INT,
    IN p_interessenten INT,
    IN p_bewerbungen INT
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_tiere INT DEFAULT 0;
    DECLARE v_interessenten INT DEFAULT 0;
    DECLARE v_bewerbungen INT DEFAULT 0;
    DECLARE v_max INT DEFAULT 0;
    DECLARE v_cnt_standort INT DEFAULT 0;
    DECLARE v_cnt_bezirk INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET v_tiere = IFNULL(p_tiere, 0);
    SET v_interessenten = IFNULL(p_interessenten, 0);
    SET v_bewerbungen = IFNULL(p_bewerbungen, 0);

    IF v_tiere < 0 OR v_tiere > 300000
       OR v_interessenten < 0 OR v_interessenten > 300000
       OR v_bewerbungen < 0 OR v_bewerbungen > 300000 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'p_tiere/p_interessenten/p_bewerbungen muessen zwischen 0 und 300000 liegen.';
    END IF;

    IF v_bewerbungen > 0 AND (v_tiere = 0 OR v_interessenten = 0) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Bewerbungen brauchen sowohl p_tiere > 0 als auch p_interessenten > 0.';
    END IF;

    IF v_bewerbungen > v_tiere * v_interessenten THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'p_bewerbungen darf p_tiere * p_interessenten nicht uebersteigen (uq_bewerbung_paar).';
    END IF;

    SET v_max = GREATEST(v_tiere, v_interessenten, v_bewerbungen);

    IF v_max > 0 THEN
        START TRANSACTION;

        SET SESSION cte_max_recursion_depth = v_max + 10;

        SELECT COUNT(*) INTO v_cnt_standort FROM standort;
        SELECT COUNT(*) INTO v_cnt_bezirk FROM bezirk_auswahl;

        -- Fortlaufende Zahlen 1..v_max, einmal erzeugt und fuer alle drei Entitaeten
        -- wiederverwendet (set-basiert statt Cursor-Schleife, damit auch 100.000+ Zeilen in
        -- vertretbarer Zeit entstehen).
        DROP TEMPORARY TABLE IF EXISTS tmp_td_n;
        CREATE TEMPORARY TABLE tmp_td_n (n INT PRIMARY KEY) ENGINE = InnoDB;
        INSERT INTO tmp_td_n (n)
        SELECT n FROM (
            WITH RECURSIVE seq AS (
                SELECT 1 AS n
                UNION ALL
                SELECT n + 1 FROM seq WHERE n < v_max
            )
            SELECT n FROM seq
        ) AS s;

        -- Standorte durchnummeriert (33 Demostandorte, nicht zusammenhaengende IDs), damit Tiere
        -- zyklisch ueber alle Standorte/Suchzonen verteilt werden koennen (Testfaelle.md Phase 0:
        -- "Standorte ueber alle Suchzonen").
        DROP TEMPORARY TABLE IF EXISTS tmp_td_standort;
        CREATE TEMPORARY TABLE tmp_td_standort (rn INT PRIMARY KEY, standort_id INT NOT NULL) ENGINE = InnoDB;
        INSERT INTO tmp_td_standort (rn, standort_id)
        SELECT ROW_NUMBER() OVER (ORDER BY id), id FROM standort;

        -- Freigeschaltete Bezirke durchnummeriert (bezirk_auswahl = aktive Orte), fuer die
        -- Interessenten-Standortverteilung.
        DROP TEMPORARY TABLE IF EXISTS tmp_td_bezirk;
        CREATE TEMPORARY TABLE tmp_td_bezirk (rn INT PRIMARY KEY, bezirk_id INT NOT NULL) ENGINE = InnoDB;
        INSERT INTO tmp_td_bezirk (rn, bezirk_id)
        SELECT ROW_NUMBER() OVER (ORDER BY bezirk_id), bezirk_id FROM bezirk_auswahl;

        -- Rassen je Tierart durchnummeriert (IDs ueberlappen zwischen Tierarten, PK ist nur id),
        -- damit jedes generierte Tier eine zu seiner Tierart passende, gueltige Rasse bekommt
        -- (fk_tier_rasse ist ein zusammengesetzter Fremdschluessel auf (rasse_id, tierart_id)).
        DROP TEMPORARY TABLE IF EXISTS tmp_td_rasse;
        CREATE TEMPORARY TABLE tmp_td_rasse (
            tierart_id INT NOT NULL,
            rn INT NOT NULL,
            cnt INT NOT NULL,
            rasse_id INT NOT NULL,
            PRIMARY KEY (tierart_id, rn)
        ) ENGINE = InnoDB;
        INSERT INTO tmp_td_rasse (tierart_id, rn, cnt, rasse_id)
        SELECT tierart_id,
               ROW_NUMBER() OVER (PARTITION BY tierart_id ORDER BY id),
               COUNT(*) OVER (PARTITION BY tierart_id),
               id
        FROM tier_rasse;

        -- ================= Tiere =================
        -- Gewichte je Tierart orientiert an echten Groessenordnungen (Katalog tierart, 7 Arten,
        -- IDs 1-7: Hund, Katze, Kaninchen, Meerschweinchen, Vogel, Reptil, Fisch).
        -- ~10 % belastende Gesundheitsmerkmale, ~15 % ohne Geburtsdatum (Phase 4: "Tier ohne
        -- Geburtsdatum"), ein Teil der optionalen Profilfelder bewusst NULL (unvollstaendige
        -- Profile sind in den Demodaten ebenfalls realistisch).
        IF v_tiere > 0 THEN
            SET @pm_ist_admin = 1;
            INSERT INTO tier (
                id, standort_id, tierart_id, name, geburtsdatum, geburt_geschaetzt, geschlecht,
                gewicht_kg, beschreibung, status, aktivitaet, min_wohnflaeche, garten_noetig,
                treppen_vermeiden, kinder_ok, hund_ok, katze_ok, min_zeit, max_allein,
                min_erfahrung, monatskosten, medizin_noetig, rasse_id, groesse_id,
                pflegeaufwand_id, kleintiere_ok
            )
            SELECT
                900000 + z.n,
                st.standort_id,
                ((z.n - 1) MOD 7) + 1 AS v_tierart_id,
                CONCAT('Testtier ', z.n),
                -- Altersspanne je Tierart auf hoechstens 15 Jahre gedeckelt, UND nie ueber die
                -- jeweilige Obergrenze aus tierart_grenzwert hinaus (02_profil_ergaenzungen/
                -- 03_tierart_grenzwerte_anlegen.sql, trg_tier_gewicht_alter_pruefen_insert) -
                -- sonst wuerden z. B. Meerschweinchen (max_alter_jahre=12) mit der alten pauschalen
                -- 15-Jahre-Spanne gelegentlich den neuen Trigger verletzen. COALESCE faengt den
                -- Fall ab, dass fuer eine Tierart (noch) keine Zeile in tierart_grenzwert steht.
                CASE WHEN MOD(z.n, 7) = 0 THEN NULL
                     ELSE DATE_SUB(CURDATE(), INTERVAL FLOOR(RAND() * LEAST(COALESCE(g.max_alter_jahre, 15), 15) * 365) DAY) END,
                IF(MOD(z.n, 13) = 0, 1, 0),
                ELT(MOD(z.n, 3) + 1, 'weiblich', 'maennlich', 'unbekannt'),
                CASE ((z.n - 1) MOD 7) + 1
                    WHEN 1 THEN ROUND(5 + RAND() * 35, 2)
                    WHEN 2 THEN ROUND(2 + RAND() * 5, 2)
                    WHEN 3 THEN ROUND(1 + RAND() * 2, 2)
                    WHEN 4 THEN ROUND(0.5 + RAND() * 1, 2)
                    WHEN 5 THEN ROUND(0.02 + RAND() * 1.98, 2)
                    WHEN 6 THEN ROUND(0.1 + RAND() * 4.9, 2)
                    ELSE ROUND(0.01 + RAND() * 0.99, 2)
                END,
                'Synthetisches Testtier (Lasttest-Fixtur aus sp_testdaten_generieren).',
                'verfuegbar',
                FLOOR(1 + RAND() * 5),
                CASE WHEN MOD(z.n, 5) = 0 THEN NULL ELSE ROUND(RAND() * 120, 2) END,
                CASE WHEN MOD(z.n, 4) = 0 THEN NULL ELSE MOD(z.n, 2) END,
                CASE WHEN MOD(z.n, 4) = 1 THEN NULL ELSE MOD(z.n + 1, 2) END,
                CASE WHEN MOD(z.n, 6) = 0 THEN NULL ELSE MOD(z.n, 2) END,
                CASE WHEN MOD(z.n, 6) = 1 THEN NULL ELSE MOD(z.n + 1, 2) END,
                CASE WHEN MOD(z.n, 6) = 2 THEN NULL ELSE MOD(z.n, 2) END,
                CASE WHEN MOD(z.n, 8) = 0 THEN NULL ELSE ELT(MOD(z.n, 4) + 1, 1, 2, 4, 8) END,
                CASE WHEN MOD(z.n, 8) = 1 THEN NULL ELSE ELT(MOD(z.n, 4) + 1, 2, 4, 6, 8) END,
                CASE WHEN MOD(z.n, 5) = 0 THEN NULL ELSE MOD(z.n, 6) END,
                CASE WHEN MOD(z.n, 5) = 1 THEN NULL ELSE ROUND(RAND() * 250, 2) END,
                CASE WHEN MOD(z.n, 4) = 0 THEN NULL ELSE MOD(z.n, 2) END,
                r.rasse_id,
                ((z.n - 1) MOD 3) + 1,
                ((z.n - 1) MOD 3) + 1,
                CASE WHEN MOD(z.n, 4) = 3 THEN NULL ELSE MOD(z.n, 2) END
            FROM tmp_td_n z
            JOIN tmp_td_standort st ON st.rn = ((z.n - 1) MOD v_cnt_standort) + 1
            JOIN tmp_td_rasse r ON r.tierart_id = ((z.n - 1) MOD 7) + 1
                               AND r.rn = ((z.n - 1) MOD r.cnt) + 1
            LEFT JOIN tierart_grenzwert g ON g.tierart_id = ((z.n - 1) MOD 7) + 1
            WHERE z.n <= v_tiere;
            SET @pm_ist_admin = NULL;

            -- ~10 % belastende Gesundheitsmerkmale (generische Merkmale 1-5, gilt fuer alle
            -- Tierarten), ein weiterer Teil bekommt ein bestaetigtes, nicht belastendes Merkmal
            -- (6 = Geimpft) fuer realistische Durchmischung.
            INSERT INTO tier_gesundheit (tier_id, gesundheitsmerkmal_id, bestaetigt, geprueft_am, hinweis)
            SELECT 900000 + z.n, ((z.n - 1) MOD 5) + 1, 1, CURDATE(),
                   'Automatisch erzeugter Testfall (Lasttest-Fixtur).'
            FROM tmp_td_n z
            WHERE z.n <= v_tiere AND MOD(z.n, 10) = 0;

            INSERT INTO tier_gesundheit (tier_id, gesundheitsmerkmal_id, bestaetigt, geprueft_am, hinweis)
            SELECT 900000 + z.n, 6, 1, CURDATE(), NULL
            FROM tmp_td_n z
            WHERE z.n <= v_tiere AND MOD(z.n, 10) <> 0 AND MOD(z.n, 3) = 0;

            -- 0-3 Charakterzuege je Tier (Katalog charakter, 7 Eintraege, IDs 1-7).
            INSERT INTO tier_charakter (tier_id, charakter_id)
            SELECT 900000 + z.n, ((z.n - 1) MOD 7) + 1
            FROM tmp_td_n z WHERE z.n <= v_tiere AND MOD(z.n, 4) <> 0;

            INSERT INTO tier_charakter (tier_id, charakter_id)
            SELECT 900000 + z.n, (z.n MOD 7) + 1
            FROM tmp_td_n z WHERE z.n <= v_tiere AND MOD(z.n, 4) = 1
                AND ((z.n - 1) MOD 7) + 1 <> (z.n MOD 7) + 1;
        END IF;

        -- ================= Interessenten =================
        -- Alle generierten Interessenten sind aktiv (ck_interessent_bezirk verlangt sonst
        -- bezirk_id NOT NULL ohnehin, hier immer gesetzt) und bekommen einen Bezirk aus allen
        -- freigeschalteten Orten/Suchzonen zyklisch zugewiesen.
        IF v_interessenten > 0 THEN
            INSERT INTO interessent (
                id, pseudonym, email, bezirk_id, aktiv, max_suchzone_id, max_entfernung_km,
                wohnflaeche, garten, etage, aufzug, kinder, hund_vorhanden, katze_vorhanden,
                zeit_stunden, allein_stunden, erfahrung, budget, medizin_bereit, aktivitaet,
                wohnform_id, balkon, balkon_gesichert, haushaltsgroesse, kleintiere_vorhanden,
                arbeitsmodell_id, wunschalter_min, wunschalter_max, training_bereit,
                tierarzt_bereit, max_pflegeaufwand_id
            )
            SELECT
                900000 + z.n,
                CONCAT('Testinteressent ', z.n),
                CONCAT('testdaten+', z.n, '@test.paws-match.invalid'),
                bz.bezirk_id,
                1,
                ((z.n - 1) MOD 3) + 1,
                CASE WHEN MOD(z.n, 6) = 0 THEN NULL ELSE 5 * (1 + MOD(z.n, 10)) END,
                CASE WHEN MOD(z.n, 7) = 0 THEN NULL ELSE ROUND(20 + RAND() * 180, 2) END,
                CASE WHEN MOD(z.n, 9) = 0 THEN NULL ELSE MOD(z.n, 2) END,
                CASE WHEN MOD(z.n, 5) = 0 THEN NULL ELSE MOD(z.n, 10) END,
                CASE WHEN MOD(z.n, 5) = 1 THEN NULL ELSE MOD(z.n, 2) END,
                CASE WHEN MOD(z.n, 4) = 0 THEN NULL ELSE MOD(z.n, 2) END,
                CASE WHEN MOD(z.n, 4) = 1 THEN NULL ELSE MOD(z.n + 1, 2) END,
                CASE WHEN MOD(z.n, 4) = 2 THEN NULL ELSE MOD(z.n, 2) END,
                CASE WHEN MOD(z.n, 6) = 0 THEN NULL ELSE ELT(MOD(z.n, 4) + 1, 2, 4, 8, 12) END,
                CASE WHEN MOD(z.n, 6) = 1 THEN NULL ELSE ELT(MOD(z.n, 4) + 1, 2, 4, 6, 8) END,
                CASE WHEN MOD(z.n, 5) = 0 THEN NULL ELSE MOD(z.n, 6) END,
                CASE WHEN MOD(z.n, 5) = 1 THEN NULL ELSE ROUND(RAND() * 300, 2) END,
                CASE WHEN MOD(z.n, 4) = 2 THEN NULL ELSE MOD(z.n, 2) END,
                FLOOR(1 + RAND() * 5),
                ((z.n - 1) MOD 5) + 1,
                CASE WHEN MOD(z.n, 3) = 0 THEN NULL ELSE MOD(z.n, 2) END,
                0,
                CASE WHEN MOD(z.n, 6) = 0 THEN NULL ELSE 1 + MOD(z.n, 5) END,
                CASE WHEN MOD(z.n, 4) = 3 THEN NULL ELSE MOD(z.n, 2) END,
                ((z.n - 1) MOD 5) + 1,
                CASE WHEN MOD(z.n, 8) = 0 THEN NULL ELSE 0 END,
                CASE WHEN MOD(z.n, 8) = 0 THEN NULL ELSE ROUND(MOD(z.n, 15), 2) END,
                CASE WHEN MOD(z.n, 4) = 0 THEN NULL ELSE MOD(z.n, 2) END,
                CASE WHEN MOD(z.n, 4) = 1 THEN NULL ELSE MOD(z.n + 1, 2) END,
                ((z.n - 1) MOD 3) + 1
            FROM tmp_td_n z
            JOIN tmp_td_bezirk bz ON bz.rn = ((z.n - 1) MOD v_cnt_bezirk) + 1
            WHERE z.n <= v_interessenten;

            -- Ein Tierartwunsch samt passender Tiererfahrung, eine Groessenpraeferenz, 1-2
            -- Charakterwuensche, ein Beduerfnis bei rund zwei Dritteln.
            INSERT INTO interessent_tierart (interessent_id, tierart_id)
            SELECT 900000 + z.n, ((z.n - 1) MOD 7) + 1
            FROM tmp_td_n z WHERE z.n <= v_interessenten;

            INSERT INTO interessent_tiererfahrung (interessent_id, tierart_id, erfahrungslevel)
            SELECT 900000 + z.n, ((z.n - 1) MOD 7) + 1, MOD(z.n, 6)
            FROM tmp_td_n z WHERE z.n <= v_interessenten AND MOD(z.n, 5) <> 0;

            INSERT INTO interessent_groesse (interessent_id, groesse_id)
            SELECT 900000 + z.n, ((z.n - 1) MOD 3) + 1
            FROM tmp_td_n z WHERE z.n <= v_interessenten;

            INSERT INTO interessent_charakter (interessent_id, charakter_id)
            SELECT 900000 + z.n, ((z.n - 1) MOD 7) + 1
            FROM tmp_td_n z WHERE z.n <= v_interessenten AND MOD(z.n, 6) <> 0;

            INSERT INTO interessent_charakter (interessent_id, charakter_id)
            SELECT 900000 + z.n, (z.n MOD 7) + 1
            FROM tmp_td_n z WHERE z.n <= v_interessenten AND MOD(z.n, 3) = 0
                AND ((z.n - 1) MOD 7) + 1 <> (z.n MOD 7) + 1;

            INSERT INTO interessent_beduerfnis (interessent_id, beduerfnis_id, bestaetigt)
            SELECT 900000 + z.n, ((z.n - 1) MOD 8) + 1, 1
            FROM tmp_td_n z WHERE z.n <= v_interessenten AND MOD(z.n, 3) <> 0;

            -- Wunschstandort bei rund 10 % (Testfaelle.md Phase 4: "Wunschstandort schlaegt
            -- Entfernungswert").
            INSERT INTO interessent_standort (interessent_id, standort_id)
            SELECT 900000 + z.n, st.standort_id
            FROM tmp_td_n z
            JOIN tmp_td_standort st ON st.rn = ((z.n - 1) MOD v_cnt_standort) + 1
            WHERE z.n <= v_interessenten AND MOD(z.n, 10) = 0;
        END IF;

        -- ================= Bewerbungen =================
        -- Eindeutige Paare per div/mod-Zerlegung (bijektiv fuer n-1 in [0, p_tiere*p_interessenten)),
        -- Status zyklisch ueber alle fuenf Werte verteilt. trg_bewerbung_pruefen verlangt ein
        -- verfuegbares Tier und einen aktiven Interessenten - beides ist fuer frisch erzeugte
        -- Testdaten immer erfuellt, unabhaengig vom gewaehlten Bewerbungsstatus (der Trigger
        -- prueft nur beim INSERT, nicht den neuen Status selbst).
        IF v_bewerbungen > 0 THEN
            INSERT INTO bewerbung (id, interessent_id, tier_id, status, notiz)
            SELECT
                900000 + z.n,
                900000 + (MOD(z.n - 1, v_interessenten) + 1),
                900000 + (MOD(FLOOR((z.n - 1) / v_interessenten), v_tiere) + 1),
                ELT(MOD(z.n, 5) + 1, 'offen', 'in_pruefung', 'abgelehnt', 'zurueckgezogen', 'angenommen'),
                'Automatisch erzeugter Testfall (Lasttest-Fixtur).'
            FROM tmp_td_n z
            WHERE z.n <= v_bewerbungen;
        END IF;

        DROP TEMPORARY TABLE IF EXISTS tmp_td_n;
        DROP TEMPORARY TABLE IF EXISTS tmp_td_standort;
        DROP TEMPORARY TABLE IF EXISTS tmp_td_bezirk;
        DROP TEMPORARY TABLE IF EXISTS tmp_td_rasse;

        COMMIT;
    END IF;

    SELECT v_tiere AS erzeugte_tiere, v_interessenten AS erzeugte_interessenten,
           v_bewerbungen AS erzeugte_bewerbungen;
END$$

-- Entfernt alles, was sp_testdaten_generieren erzeugt hat (IDs ab 900001 in tier/interessent,
-- sowie jede Bewerbung mit id >= 900001 oder die auf ein Tier/einen Interessenten >= 900001
-- verweist). Defensiv zusaetzlich vermittlung/termin/benachrichtigung, falls spaetere
-- Testphasen auf Basis dieser Fixturen eigene Zeilen mit regulaerer (niedriger) ID angelegt
-- haben. Rein deklarativ, keine Parameter - kann beliebig oft aufgerufen werden (auch wenn
-- nichts (mehr) zu loeschen ist).
CREATE PROCEDURE sp_testdaten_aufraeumen ()
MODIFIES SQL DATA
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    DROP TEMPORARY TABLE IF EXISTS tmp_td_bew_ids;
    CREATE TEMPORARY TABLE tmp_td_bew_ids (id INT PRIMARY KEY) ENGINE = InnoDB;
    INSERT INTO tmp_td_bew_ids (id)
    SELECT id FROM bewerbung
    WHERE id >= 900001 OR interessent_id >= 900001 OR tier_id >= 900001;

    DELETE FROM vermittlung
    WHERE tier_id >= 900001 OR bewerbung_id IN (SELECT id FROM tmp_td_bew_ids);

    DELETE FROM termin
    WHERE bewerbung_id IN (SELECT id FROM tmp_td_bew_ids);

    DELETE FROM benachrichtigung
    WHERE interessent_id >= 900001 OR bewerbung_id IN (SELECT id FROM tmp_td_bew_ids);

    -- Reservierung freigeben, bevor die referenzierte Bewerbung geloescht wird (sonst verletzt
    -- das spaetere DELETE FROM bewerbung den Fremdschluessel fk_tier_reservierung).
    SET @pm_ist_admin = 1;
    UPDATE tier SET status = 'verfuegbar', reserviert_fuer_bewerbung_id = NULL
    WHERE reserviert_fuer_bewerbung_id IN (SELECT id FROM tmp_td_bew_ids);
    SET @pm_ist_admin = NULL;

    DELETE FROM bewerbung WHERE id IN (SELECT id FROM tmp_td_bew_ids);

    -- interessent_*-Zuordnungstabellen und merkliste haben ON DELETE CASCADE auf interessent_id.
    DELETE FROM interessent WHERE id >= 900001;

    -- tier_charakter/tier_gesundheit/tier_beduerfnis/tier_bild/tier_anlage_token haben
    -- ON DELETE CASCADE auf tier_id; kein @pm_ist_admin-Bypass noetig, die Standort-Trigger
    -- feuern nur bei INSERT/UPDATE, nicht bei DELETE.
    DELETE FROM tier WHERE id >= 900001;

    DROP TEMPORARY TABLE IF EXISTS tmp_td_bew_ids;

    COMMIT;
END$$

DELIMITER ;
