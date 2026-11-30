-- Phase 1 der Extrem-/Lasttestkampagne (context/Testfaelle.md): Constraint-Grenzfaelle, jede
-- Grenze beidseitig (ein gueltiger Grenzfall + ein direkt daneben liegender ungueltiger je
-- CHECK-/UNIQUE-/FK-Bedingung). Gleiches Zaehlmuster wie 01_orts_tests.sql/02_matching_tests.sql/
-- 03_prozedur_tests.sql (test_ergebnis-Tabelle, "ALLE ... TESTS BESTANDEN" am Ende).
--
-- Alle Testfixturen laufen in eigenen START TRANSACTION/ROLLBACK-Bloecken (ein Block je
-- Grenzfall-Gruppe) - jeder Testfall raeumt sich damit selbst wieder auf, die Datei ist beliebig
-- oft wiederholbar, die Demodaten bleiben unveraendert. IDs ab 950001 (eigener Unterbereich,
-- getrennt von Demodaten [tier<=116/interessent<=20/bewerbung<=5], den 9001er-Fixturen der drei
-- originalen Testdateien und dem 900001er-Bereich von sp_testdaten_generieren aus
-- 00_testdaten_infrastruktur.sql - keine Kollision moeglich, auch wenn mehrere Testdateien
-- irgendwann im selben Lauf aktiv waeren).
USE paws_match;
SET NAMES utf8mb4;
SET SESSION group_concat_max_len = 65535;

-- MEMORY-Tabelle, weil die Ergebnisse sonst bei jedem ROLLBACK mit verschwinden wuerden.
DROP TEMPORARY TABLE IF EXISTS test_ergebnis;
CREATE TEMPORARY TABLE test_ergebnis (
    nr INT AUTO_INCREMENT PRIMARY KEY,
    testfall VARCHAR(200) NOT NULL,
    erwartet VARCHAR(500),
    ist VARCHAR(500),
    bestanden BOOLEAN
) ENGINE = MEMORY;

DROP PROCEDURE IF EXISTS test_erwarte_fehler;
DROP PROCEDURE IF EXISTS test_erwarte_erfolg;

DELIMITER $$
CREATE PROCEDURE test_erwarte_fehler (IN p_testfall VARCHAR(200), IN p_sql TEXT, IN p_meldung VARCHAR(255))
BEGIN
    DECLARE v_sqlstate CHAR(5) DEFAULT NULL;
    DECLARE v_meldung TEXT DEFAULT NULL;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
        GET DIAGNOSTICS CONDITION 1 v_sqlstate = RETURNED_SQLSTATE, v_meldung = MESSAGE_TEXT;

    SET @test_sql = p_sql;
    PREPARE test_stmt FROM @test_sql;
    IF v_sqlstate IS NULL THEN
        EXECUTE test_stmt;
        DEALLOCATE PREPARE test_stmt;
    END IF;

    INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
    VALUES (p_testfall, CONCAT('Fehler: ', p_meldung), COALESCE(v_meldung, 'kein Fehler'),
            v_sqlstate IS NOT NULL AND v_meldung LIKE CONCAT('%', p_meldung, '%'));
END$$

CREATE PROCEDURE test_erwarte_erfolg (IN p_testfall VARCHAR(200), IN p_sql TEXT)
BEGIN
    DECLARE v_sqlstate CHAR(5) DEFAULT NULL;
    DECLARE v_meldung TEXT DEFAULT NULL;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
        GET DIAGNOSTICS CONDITION 1 v_sqlstate = RETURNED_SQLSTATE, v_meldung = MESSAGE_TEXT;

    SET @test_sql = p_sql;
    PREPARE test_stmt FROM @test_sql;
    IF v_sqlstate IS NULL THEN
        EXECUTE test_stmt;
        DEALLOCATE PREPARE test_stmt;
    END IF;

    INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
    VALUES (p_testfall, 'kein Fehler', COALESCE(v_meldung, 'kein Fehler'), v_sqlstate IS NULL);
END$$
DELIMITER ;

-- =====================================================================================
-- 1. zeit_stunden/allein_stunden (interessent): je 0/24 gueltig, 24,1 ungueltig einzeln,
--    Summe exakt 24 gueltig vs. 24,1 ungueltig.
-- =====================================================================================
START TRANSACTION;
CALL test_erwarte_erfolg('zeit_stunden = 0 (Untergrenze) gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, zeit_stunden, allein_stunden) VALUES (950001, ''P1 Zeit 1'', ''p1-zeit-1@test.paws-match.invalid'', 1, 1, 0, 0)');
CALL test_erwarte_erfolg('zeit_stunden = 24 UND Summe exakt 24 gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, zeit_stunden, allein_stunden) VALUES (950002, ''P1 Zeit 2'', ''p1-zeit-2@test.paws-match.invalid'', 1, 1, 24, 0)');
CALL test_erwarte_erfolg('allein_stunden = 24 UND Summe exakt 24 gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, zeit_stunden, allein_stunden) VALUES (950003, ''P1 Zeit 3'', ''p1-zeit-3@test.paws-match.invalid'', 1, 1, 0, 24)');
-- Hinweis: zeit_stunden = 24,1 (bei allein_stunden = 0) verletzt gleichzeitig zwei echte
-- CHECK-Bedingungen (ck_interessent_zeit UND ck_interessent_tagesstunden, da die Summe damit
-- zwangslaeufig ebenfalls > 24 ist - ein isolierter Verstoss nur gegen ck_interessent_zeit ist
-- bei diesem Schema nicht moeglich, weil beide Grenzen bei 24 liegen). MySQL meldet dabei nicht
-- garantiert immer dieselbe der beiden Bedingungen zuerst, daher hier bewusst nur generisch auf
-- "Check constraint" geprueft statt auf einen bestimmten Constraint-Namen.
CALL test_erwarte_fehler('zeit_stunden = 24,1 ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, zeit_stunden, allein_stunden) VALUES (950004, ''P1 Zeit 4'', ''p1-zeit-4@test.paws-match.invalid'', 1, 1, 24.1, 0)',
    'Check constraint');
CALL test_erwarte_fehler('allein_stunden = 24,1 ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, zeit_stunden, allein_stunden) VALUES (950005, ''P1 Zeit 5'', ''p1-zeit-5@test.paws-match.invalid'', 1, 1, 0, 24.1)',
    'ck_interessent_alleinzeit');
CALL test_erwarte_fehler('Summe 24,1 (je einzeln gueltig) ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, zeit_stunden, allein_stunden) VALUES (950006, ''P1 Zeit 6'', ''p1-zeit-6@test.paws-match.invalid'', 1, 1, 12.1, 12)',
    'ck_interessent_tagesstunden');
ROLLBACK;

-- =====================================================================================
-- 2. erfahrung (interessent, 0-5) und aktivitaet (interessent, 1-5), je beidseitig.
-- =====================================================================================
START TRANSACTION;
CALL test_erwarte_erfolg('erfahrung = 0 (Untergrenze) gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, erfahrung) VALUES (950011, ''P1 Erf 1'', ''p1-erf-1@test.paws-match.invalid'', 1, 1, 0)');
CALL test_erwarte_erfolg('erfahrung = 5 (Obergrenze) gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, erfahrung) VALUES (950012, ''P1 Erf 2'', ''p1-erf-2@test.paws-match.invalid'', 1, 1, 5)');
CALL test_erwarte_fehler('erfahrung = -1 ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, erfahrung) VALUES (950013, ''P1 Erf 3'', ''p1-erf-3@test.paws-match.invalid'', 1, 1, -1)',
    'ck_interessent_erfahrung');
CALL test_erwarte_fehler('erfahrung = 6 ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, erfahrung) VALUES (950014, ''P1 Erf 4'', ''p1-erf-4@test.paws-match.invalid'', 1, 1, 6)',
    'ck_interessent_erfahrung');
CALL test_erwarte_erfolg('aktivitaet = 1 (Untergrenze) gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, aktivitaet) VALUES (950015, ''P1 Akt 1'', ''p1-akt-1@test.paws-match.invalid'', 1, 1, 1)');
CALL test_erwarte_erfolg('aktivitaet = 5 (Obergrenze) gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, aktivitaet) VALUES (950016, ''P1 Akt 2'', ''p1-akt-2@test.paws-match.invalid'', 1, 1, 5)');
CALL test_erwarte_fehler('aktivitaet = 0 ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, aktivitaet) VALUES (950017, ''P1 Akt 3'', ''p1-akt-3@test.paws-match.invalid'', 1, 1, 0)',
    'ck_interessent_aktivitaet');
CALL test_erwarte_fehler('aktivitaet = 6 ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, aktivitaet) VALUES (950018, ''P1 Akt 4'', ''p1-akt-4@test.paws-match.invalid'', 1, 1, 6)',
    'ck_interessent_aktivitaet');
ROLLBACK;

-- =====================================================================================
-- 3. max_entfernung_km (interessent): 5/250 gueltig, 4/255 ungueltig, 7 ungueltig (MOD-5).
-- =====================================================================================
START TRANSACTION;
CALL test_erwarte_erfolg('max_entfernung_km = 5 (Untergrenze) gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, max_entfernung_km) VALUES (950021, ''P1 Ent 1'', ''p1-ent-1@test.paws-match.invalid'', 1, 1, 5)');
CALL test_erwarte_erfolg('max_entfernung_km = 250 (Obergrenze) gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, max_entfernung_km) VALUES (950022, ''P1 Ent 2'', ''p1-ent-2@test.paws-match.invalid'', 1, 1, 250)');
CALL test_erwarte_fehler('max_entfernung_km = 4 ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, max_entfernung_km) VALUES (950023, ''P1 Ent 3'', ''p1-ent-3@test.paws-match.invalid'', 1, 1, 4)',
    'ck_interessent_max_entfernung');
CALL test_erwarte_fehler('max_entfernung_km = 255 ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, max_entfernung_km) VALUES (950024, ''P1 Ent 4'', ''p1-ent-4@test.paws-match.invalid'', 1, 1, 255)',
    'ck_interessent_max_entfernung');
CALL test_erwarte_fehler('max_entfernung_km = 7 (kein 5-km-Schritt) ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, max_entfernung_km) VALUES (950025, ''P1 Ent 5'', ''p1-ent-5@test.paws-match.invalid'', 1, 1, 7)',
    'ck_interessent_max_entfernung');
ROLLBACK;

-- =====================================================================================
-- 4. Koordinaten (standort): +-90/+-180 gueltig, +-90,000001/180,000001 ungueltig,
--    Breite ohne Laenge ungueltig (ck_standort_koordinatenpaar).
-- =====================================================================================
START TRANSACTION;
CALL test_erwarte_erfolg('Standort-Koordinaten (90 / 180) gueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id, breitengrad, laengengrad) VALUES (950101, 1, ''P1 Standort 1'', ''tierheim'', 1, 90, 180)');
CALL test_erwarte_erfolg('Standort-Koordinaten (-90 / -180) gueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id, breitengrad, laengengrad) VALUES (950102, 1, ''P1 Standort 2'', ''tierheim'', 1, -90, -180)');
CALL test_erwarte_fehler('Breitengrad 90,000001 ungueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id, breitengrad, laengengrad) VALUES (950103, 1, ''P1 Standort 3'', ''tierheim'', 1, 90.000001, 0)',
    'ck_standort_breitengrad');
CALL test_erwarte_fehler('Laengengrad 180,000001 ungueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id, breitengrad, laengengrad) VALUES (950104, 1, ''P1 Standort 4'', ''tierheim'', 1, 0, 180.000001)',
    'ck_standort_laengengrad');
CALL test_erwarte_fehler('Nur Breite ohne Laenge ungueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id, breitengrad, laengengrad) VALUES (950105, 1, ''P1 Standort 5'', ''tierheim'', 1, 45, NULL)',
    'ck_standort_koordinatenpaar');
ROLLBACK;

-- =====================================================================================
-- 5. E-Mail (interessent): gueltig, ohne Punkt, mit Leerzeichen, leerer String vs. NULL
--    (NULL verletzt NOT NULL, nicht die CHECK-Bedingung - bewusst unterschiedliche
--    Fehlerquelle, beide gehoeren trotzdem zur selben Grenzfall-Gruppe).
-- =====================================================================================
START TRANSACTION;
CALL test_erwarte_erfolg('E-Mail gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (950031, ''P1 Mail 1'', ''gueltig@test.paws-match.invalid'', 1, 1)');
CALL test_erwarte_fehler('E-Mail ohne Punkt im Domainteil ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (950032, ''P1 Mail 2'', ''ohnepunkt@testinvalid'', 1, 1)',
    'ck_interessent_email');
CALL test_erwarte_fehler('E-Mail mit Leerzeichen ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (950033, ''P1 Mail 3'', ''mit leerzeichen@test.paws-match.invalid'', 1, 1)',
    'ck_interessent_email');
CALL test_erwarte_fehler('E-Mail leerer String ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (950034, ''P1 Mail 4'', '''', 1, 1)',
    'ck_interessent_email');
CALL test_erwarte_fehler('E-Mail NULL ungueltig (NOT NULL, nicht CHECK)',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (950035, ''P1 Mail 5'', NULL, 1, 1)',
    'cannot be null');
ROLLBACK;

-- =====================================================================================
-- 6. PLZ (standort): 00000/99999 gueltig, 1234/abcde ungueltig.
-- =====================================================================================
START TRANSACTION;
CALL test_erwarte_erfolg('PLZ 00000 (Untergrenze) gueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id, plz) VALUES (950111, 1, ''P1 PLZ 1'', ''tierheim'', 1, ''00000'')');
CALL test_erwarte_erfolg('PLZ 99999 (Obergrenze) gueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id, plz) VALUES (950112, 1, ''P1 PLZ 2'', ''tierheim'', 1, ''99999'')');
CALL test_erwarte_fehler('PLZ 1234 (nur 4 Stellen) ungueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id, plz) VALUES (950113, 1, ''P1 PLZ 3'', ''tierheim'', 1, ''1234'')',
    'ck_standort_plz');
CALL test_erwarte_fehler('PLZ abcde (nicht numerisch) ungueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id, plz) VALUES (950114, 1, ''P1 PLZ 4'', ''tierheim'', 1, ''abcde'')',
    'ck_standort_plz');
ROLLBACK;

-- =====================================================================================
-- 7. UNIQUE-Verletzungen: doppelte Interessenten-E-Mail, doppelte Bewerbung desselben
--    Paares, doppelte Vermittlung derselben Bewerbung. Erster (erfolgreicher) Aufbau je
--    Fall ist reine Fixtur (nicht einzeln gezaehlt), nur der jeweilige Duplikatversuch
--    ist der eigentliche Testfall.
-- =====================================================================================
START TRANSACTION;

-- 7a. Doppelte Interessenten-E-Mail.
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv)
VALUES (950201, 'P1 Dup Mail A', 'dup-mail@test.paws-match.invalid', 1, 1);
CALL test_erwarte_fehler('Doppelte Interessenten-E-Mail ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (950202, ''P1 Dup Mail B'', ''dup-mail@test.paws-match.invalid'', 1, 1)',
    'Duplicate entry');

-- 7b. Doppelte Bewerbung desselben Paares (interessent_id, tier_id).
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv)
VALUES (950203, 'P1 Dup Bewerbung', 'dup-bewerbung@test.paws-match.invalid', 1, 1);
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id)
VALUES (950203, 1, 1, 'P1 Dup Bewerbung Tier', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (950203, 950203, 950203, 'offen');
CALL test_erwarte_fehler('Doppelte Bewerbung desselben Paares ungueltig',
    'INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (950204, 950203, 950203, ''offen'')',
    'Duplicate entry');

-- 7c. Doppelte Vermittlung derselben Bewerbung (vermittlung.bewerbung_id ist UNIQUE).
-- Standort 1 / Mitarbeiter 1 sind bestehende Demodaten (nur gelesen, nicht veraendert).
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv)
VALUES (950205, 'P1 Dup Vermittlung', 'dup-vermittlung@test.paws-match.invalid', 1, 1);
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id)
VALUES (950205, 1, 1, 'P1 Dup Vermittlung Tier', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (950205, 950205, 950205, 'offen');
SET @pm_ist_admin = 1;
UPDATE tier SET status = 'reserviert', reserviert_fuer_bewerbung_id = 950205 WHERE id = 950205;
SET @pm_ist_admin = NULL;
UPDATE bewerbung SET status = 'angenommen' WHERE id = 950205;
INSERT INTO vermittlung (bewerbung_id, tier_id, mitarbeiter_id) VALUES (950205, 950205, 1);
CALL test_erwarte_fehler('Doppelte Vermittlung derselben Bewerbung ungueltig',
    'INSERT INTO vermittlung (bewerbung_id, tier_id, mitarbeiter_id) VALUES (950205, 950205, 1)',
    'Duplicate entry');

ROLLBACK;

-- =====================================================================================
-- 8. FK-/Loeschschutz: Bewerbung auf nicht existierendes Tier, Loeschversuch Tierheim mit
--    Standorten, Tier mit Historie, Interessent mit Historie.
-- =====================================================================================
START TRANSACTION;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv)
VALUES (950211, 'P1 FK Historie', 'fk-historie@test.paws-match.invalid', 1, 1);
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id)
VALUES (950211, 1, 1, 'P1 FK Historie Tier', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (950211, 950211, 950211, 'offen');

CALL test_erwarte_fehler('Bewerbung auf nicht existierendes Tier ungueltig',
    'INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (950212, 950211, 999999999, ''offen'')',
    'foreign key constraint fails');
CALL test_erwarte_fehler('Loeschversuch Tierheim mit Standorten ungueltig',
    'DELETE FROM tierheim WHERE id = 1',
    'foreign key constraint fails');
CALL test_erwarte_fehler('Loeschversuch Tier mit Bewerbungshistorie ungueltig',
    'DELETE FROM tier WHERE id = 950211',
    'foreign key constraint fails');
CALL test_erwarte_fehler('Loeschversuch Interessent mit Bewerbungshistorie ungueltig',
    'DELETE FROM interessent WHERE id = 950211',
    'foreign key constraint fails');
ROLLBACK;

-- =====================================================================================
-- 9. Feldlaengen: nachricht (benachrichtigung, 500) mit 501 Zeichen, name (standort, 120)
--    mit 121 Zeichen, pseudonym (interessent, 80) mit 81 Zeichen - je Grenze gueltig vs.
--    direkt darueber ungueltig ("Data too long", da keine eigene CHECK-Bedingung, sondern
--    die Spaltenlaenge selbst unter STRICT_TRANS_TABLES).
-- =====================================================================================
START TRANSACTION;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv)
VALUES (950221, 'P1 Feldlaenge Fixtur', 'feldlaenge@test.paws-match.invalid', 1, 1);

CALL test_erwarte_erfolg('nachricht mit 500 Zeichen gueltig',
    'INSERT INTO benachrichtigung (interessent_id, nachricht) VALUES (950221, REPEAT(''x'', 500))');
CALL test_erwarte_fehler('nachricht mit 501 Zeichen ungueltig',
    'INSERT INTO benachrichtigung (interessent_id, nachricht) VALUES (950221, REPEAT(''x'', 501))',
    'Data too long');
CALL test_erwarte_erfolg('standort.name mit 120 Zeichen gueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id) VALUES (950222, 1, REPEAT(''A'', 120), ''tierheim'', 1)');
CALL test_erwarte_fehler('standort.name mit 121 Zeichen ungueltig',
    'INSERT INTO standort (id, tierheim_id, name, art, ort_id) VALUES (950223, 1, REPEAT(''A'', 121), ''tierheim'', 1)',
    'Data too long');
CALL test_erwarte_erfolg('interessent.pseudonym mit 80 Zeichen gueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (950224, REPEAT(''A'', 80), ''pseudo80@test.paws-match.invalid'', 1, 1)');
CALL test_erwarte_fehler('interessent.pseudonym mit 81 Zeichen ungueltig',
    'INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (950225, REPEAT(''A'', 81), ''pseudo81@test.paws-match.invalid'', 1, 1)',
    'Data too long');
ROLLBACK;

-- #######################################################################################
-- Phase 2 der Extrem-/Lasttestkampagne (context/Testfaelle.md): Trigger-Tests, Positiv- UND
-- Negativfall je Trigger. IDs ab 955001 (eigener Unterbereich, getrennt von Phase 0/Phase 1/
-- Demodaten/9001er-Fixturen). Setzt sp_testdaten_generieren/sp_testdaten_aufraeumen aus
-- 00_testdaten_infrastruktur.sql voraus (muss vorher installiert sein, nur fuer die
-- Massen-UPDATE-Gruppe 7 benoetigt).
-- #######################################################################################

-- =====================================================================================
-- Gruppe 1: trg_bewerbung_pruefen (BEFORE INSERT ON bewerbung) - Bewerbung auf Tier in
-- jedem Einzelstatus ausser verfuegbar, auf inaktiven Interessenten, Erfolgsfall.
-- =====================================================================================
START TRANSACTION;

-- Fixturen: 6 Tiere (eines je Zielstatus), ein aktiver und ein inaktiver Interessent.
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES
    (955001, 1, 1, 'P2 Bewerbung Tier reserviert', 'verfuegbar', 1),
    (955002, 1, 1, 'P2 Bewerbung Tier vermittelt', 'vermittelt', 1),
    (955003, 1, 1, 'P2 Bewerbung Tier verstorben', 'verstorben', 1),
    (955004, 1, 1, 'P2 Bewerbung Tier geloescht', 'geloescht', 1),
    (955005, 1, 1, 'P2 Bewerbung Tier nicht_vermittelbar', 'nicht_vermittelbar', 1),
    (955006, 1, 1, 'P2 Bewerbung Tier verfuegbar', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES
    (955001, 'P2 Bewerber aktiv', 'p2-bewerber-aktiv@test.paws-match.invalid', 1, 1),
    (955002, 'P2 Bewerber inaktiv', 'p2-bewerber-inaktiv@test.paws-match.invalid', 1, 0),
    (955010, 'P2 Bewerber Platzhalter', 'p2-bewerber-platzhalter@test.paws-match.invalid', 1, 1);
-- Platzhalter-Bewerbung, damit Tier 955001 ueberhaupt in den Status 'reserviert' wechseln kann
-- (ck_tier_reservierung/trg_tier_reservierung verlangen eine laufende Bewerbung fuer das Tier).
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955001, 955010, 955001, 'offen');
SET @pm_ist_admin = 1;
UPDATE tier SET status = 'reserviert', reserviert_fuer_bewerbung_id = 955001 WHERE id = 955001;
SET @pm_ist_admin = NULL;

CALL test_erwarte_fehler('Bewerbung auf Tier im Status reserviert ungueltig',
    'INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955002, 955001, 955001, ''offen'')',
    'Tier ist nicht verfuegbar');
CALL test_erwarte_fehler('Bewerbung auf Tier im Status vermittelt ungueltig',
    'INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955003, 955001, 955002, ''offen'')',
    'Tier ist nicht verfuegbar');
CALL test_erwarte_fehler('Bewerbung auf Tier im Status verstorben ungueltig',
    'INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955004, 955001, 955003, ''offen'')',
    'Tier ist nicht verfuegbar');
CALL test_erwarte_fehler('Bewerbung auf Tier im Status geloescht ungueltig',
    'INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955005, 955001, 955004, ''offen'')',
    'Tier ist nicht verfuegbar');
CALL test_erwarte_fehler('Bewerbung auf Tier im Status nicht_vermittelbar ungueltig',
    'INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955006, 955001, 955005, ''offen'')',
    'Tier ist nicht verfuegbar');
CALL test_erwarte_fehler('Bewerbung von inaktivem Interessenten ungueltig',
    'INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955007, 955002, 955006, ''offen'')',
    'Interessentenprofil ist nicht aktiv');
CALL test_erwarte_erfolg('Bewerbung mit verfuegbarem Tier und aktivem Profil gueltig',
    'INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955008, 955001, 955006, ''offen'')');

ROLLBACK;

-- =====================================================================================
-- Gruppe 2: trg_tier_reservierung (BEFORE UPDATE ON tier) + ck_tier_reservierung (beide
-- Richtungen). Reservierung auf Bewerbung eines anderen Tiers, auf abgelehnte/
-- zurueckgezogene Bewerbung, legitime Reservierung, CHECK in beiden Richtungen, legitimes
-- Zuruecksetzen auf verfuegbar.
-- =====================================================================================
START TRANSACTION;

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES
    (955101, 1, 1, 'P2 Reservierung Tier A', 'verfuegbar', 1),
    (955102, 1, 1, 'P2 Reservierung Tier B', 'verfuegbar', 1),
    (955105, 1, 1, 'P2 Reservierung Tier C', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES
    (955101, 'P2 Res Interessent 1', 'p2-res-1@test.paws-match.invalid', 1, 1),
    (955102, 'P2 Res Interessent 2', 'p2-res-2@test.paws-match.invalid', 1, 1),
    (955103, 'P2 Res Interessent 3', 'p2-res-3@test.paws-match.invalid', 1, 1),
    (955104, 'P2 Res Interessent 4', 'p2-res-4@test.paws-match.invalid', 1, 1),
    (955105, 'P2 Res Interessent 5', 'p2-res-5@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES
    (955101, 955101, 955101, 'offen'),
    (955102, 955102, 955101, 'abgelehnt'),
    (955103, 955103, 955101, 'zurueckgezogen'),
    (955104, 955104, 955102, 'offen'),
    (955105, 955105, 955105, 'offen');

-- Diese Gruppe testet ausschliesslich trg_tier_reservierung/ck_tier_reservierung, nicht den
-- separaten Standort-Trigger (trg_tier_standort_pruefen_update, BEFORE UPDATE ON tier, feuert
-- bei JEDER Spaltenaenderung) - darum hier durchgehend per @pm_ist_admin=1 umgangen, exakt wie
-- in 03_prozedur_tests.sql/08_tier_loeschen.sql bei reinen Reservierungs-Updates ueblich.
SET @pm_ist_admin = 1;
CALL test_erwarte_fehler('Reservierung auf Bewerbung eines anderen Tiers ungueltig',
    'UPDATE tier SET status = ''reserviert'', reserviert_fuer_bewerbung_id = 955104 WHERE id = 955101',
    'Reservierung braucht eine laufende Bewerbung');
CALL test_erwarte_fehler('Reservierung auf abgelehnte Bewerbung ungueltig',
    'UPDATE tier SET status = ''reserviert'', reserviert_fuer_bewerbung_id = 955102 WHERE id = 955101',
    'Reservierung braucht eine laufende Bewerbung');
CALL test_erwarte_fehler('Reservierung auf zurueckgezogene Bewerbung ungueltig',
    'UPDATE tier SET status = ''reserviert'', reserviert_fuer_bewerbung_id = 955103 WHERE id = 955101',
    'Reservierung braucht eine laufende Bewerbung');
CALL test_erwarte_erfolg('Reservierung auf eigene offene Bewerbung gueltig',
    'UPDATE tier SET status = ''reserviert'', reserviert_fuer_bewerbung_id = 955101 WHERE id = 955101');

CALL test_erwarte_fehler('CHECK Richtung 1: status=reserviert ohne reserviert_fuer_bewerbung_id ungueltig',
    'UPDATE tier SET status = ''reserviert'', reserviert_fuer_bewerbung_id = NULL WHERE id = 955105',
    'ck_tier_reservierung');
-- Gueltige Zwischenreservierung, damit Richtung 2 isoliert geprueft werden kann (der Trigger
-- selbst ist hier zufrieden, nur die CHECK-Bedingung soll als naechstes verletzt werden).
-- @pm_ist_admin bleibt fuer die ganze Gruppe auf 1 (s. o.), kein Zuruecksetzen hier noetig.
UPDATE tier SET status = 'reserviert', reserviert_fuer_bewerbung_id = 955105 WHERE id = 955105;
CALL test_erwarte_fehler('CHECK Richtung 2: status=verfuegbar mit stehen gebliebener reserviert_fuer_bewerbung_id ungueltig',
    'UPDATE tier SET status = ''verfuegbar'' WHERE id = 955105',
    'ck_tier_reservierung');
CALL test_erwarte_erfolg('Legitimer Statuswechsel reserviert nach verfuegbar inkl. Zuruecksetzen gueltig',
    'UPDATE tier SET status = ''verfuegbar'', reserviert_fuer_bewerbung_id = NULL WHERE id = 955105');
SET @pm_ist_admin = NULL;

ROLLBACK;

-- =====================================================================================
-- Gruppe 3: trg_tier_standort_pruefen_insert/_update (Fail-closed). Ohne Session-Variablen,
-- mit Mitarbeiter vom falschen Standort, mit @pm_ist_admin=1 (Bypass), legitimer Erfolgsfall -
-- je einmal fuer INSERT und einmal fuer UPDATE. Vorher im Code geprueft (03_tabellen_anlegen.sql,
-- trg_tier_standort_pruefen_insert/_update): die Trigger lesen @pm_mitarbeiter_id/@pm_ist_admin
-- (NULL <=> 1 ist fail-closed), exakt dieselben zwei Variablen wie in allen 05_prozeduren-Dateien
-- und ui/queries.py (per grep gegengeprueft). Mitarbeiter 1/Standort 1 und Mitarbeiter 2/
-- Standort 2 sind bestehende Demodaten (nur gelesen).
-- =====================================================================================
START TRANSACTION;

-- INSERT-Variante.
SET @pm_mitarbeiter_id = NULL, @pm_ist_admin = NULL;
CALL test_erwarte_fehler('INSERT tier ohne Session-Variablen blockiert (fail-closed)',
    'INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955201, 1, 1, ''P2 Standort I1'', ''verfuegbar'', 1)',
    'Mitarbeiter gehoert nicht zum Standort des Tieres');
SET @pm_mitarbeiter_id = 2, @pm_ist_admin = NULL;
CALL test_erwarte_fehler('INSERT tier mit Mitarbeiter vom falschen Standort blockiert',
    'INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955202, 1, 1, ''P2 Standort I2'', ''verfuegbar'', 1)',
    'Mitarbeiter gehoert nicht zum Standort des Tieres');
SET @pm_mitarbeiter_id = NULL, @pm_ist_admin = 1;
CALL test_erwarte_erfolg('INSERT tier mit @pm_ist_admin=1 (Bypass) gueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955203, 1, 1, ''P2 Standort I3'', ''verfuegbar'', 1)');
SET @pm_mitarbeiter_id = 1, @pm_ist_admin = NULL;
CALL test_erwarte_erfolg('INSERT tier mit Mitarbeiter vom richtigen Standort gueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955204, 1, 1, ''P2 Standort I4'', ''verfuegbar'', 1)');
SET @pm_mitarbeiter_id = NULL, @pm_ist_admin = NULL;

-- UPDATE-Variante (eigenes Fixturtier, Bypass nur fuer die Fixtur-Erzeugung selbst).
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955205, 1, 1, 'P2 Standort Update Fixtur', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;

SET @pm_mitarbeiter_id = NULL, @pm_ist_admin = NULL;
CALL test_erwarte_fehler('UPDATE tier ohne Session-Variablen blockiert (fail-closed)',
    'UPDATE tier SET aktivitaet = 2 WHERE id = 955205',
    'Mitarbeiter gehoert nicht zum Standort des Tieres');
SET @pm_mitarbeiter_id = 2, @pm_ist_admin = NULL;
CALL test_erwarte_fehler('UPDATE tier mit Mitarbeiter vom falschen Standort blockiert',
    'UPDATE tier SET aktivitaet = 2 WHERE id = 955205',
    'Mitarbeiter gehoert nicht zum Standort des Tieres');
SET @pm_mitarbeiter_id = NULL, @pm_ist_admin = 1;
CALL test_erwarte_erfolg('UPDATE tier mit @pm_ist_admin=1 (Bypass) gueltig',
    'UPDATE tier SET aktivitaet = 3 WHERE id = 955205');
SET @pm_mitarbeiter_id = 1, @pm_ist_admin = NULL;
CALL test_erwarte_erfolg('UPDATE tier mit Mitarbeiter vom richtigen Standort gueltig',
    'UPDATE tier SET aktivitaet = 4 WHERE id = 955205');
SET @pm_mitarbeiter_id = NULL, @pm_ist_admin = NULL;

ROLLBACK;

-- =====================================================================================
-- Gruppe 4: trg_vermittlung_pruefen / trg_vermittlung_beenden_pruefen. Direktes INSERT in
-- vermittlung (negativ ohne Vorbedingungen, positiv mit erfuellten Vorbedingungen),
-- Wiedereroeffnen einer beendeten Vermittlung, UPDATE (Beenden) ohne vorherige Reservierung,
-- legitimes Beenden.
-- =====================================================================================
START TRANSACTION;

-- V1: direktes INSERT ohne jede Vorbedingung (Tier verfuegbar, Bewerbung offen).
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955301, 1, 1, 'P2 Vermittlung V1', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955301, 'P2 Verm Interessent 1', 'p2-verm-1@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955301, 955301, 955301, 'offen');
CALL test_erwarte_fehler('Direktes INSERT in vermittlung ohne erfuellte Vorbedingungen ungueltig',
    'INSERT INTO vermittlung (bewerbung_id, tier_id, mitarbeiter_id) VALUES (955301, 955301, 1)',
    'Vermittlung nur ueber sp_vermitteln abschliessen');

-- V2: direktes INSERT mit erfuellten Vorbedingungen (Tier reserviert, Bewerbung angenommen).
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955302, 1, 1, 'P2 Vermittlung V2', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955302, 'P2 Verm Interessent 2', 'p2-verm-2@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955302, 955302, 955302, 'offen');
SET @pm_ist_admin = 1;
UPDATE tier SET status = 'reserviert', reserviert_fuer_bewerbung_id = 955302 WHERE id = 955302;
SET @pm_ist_admin = NULL;
UPDATE bewerbung SET status = 'angenommen' WHERE id = 955302;
CALL test_erwarte_erfolg('Direktes INSERT in vermittlung mit erfuellten Vorbedingungen gueltig',
    'INSERT INTO vermittlung (bewerbung_id, tier_id, mitarbeiter_id) VALUES (955302, 955302, 1)');

-- V3/V4/V5: eigene Vermittlung fuer Beenden/Wiedereroeffnen-Kette.
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955303, 1, 1, 'P2 Vermittlung V345', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955303, 'P2 Verm Interessent 3', 'p2-verm-3@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955303, 955303, 955303, 'offen');
SET @pm_ist_admin = 1;
UPDATE tier SET status = 'reserviert', reserviert_fuer_bewerbung_id = 955303 WHERE id = 955303;
SET @pm_ist_admin = NULL;
UPDATE bewerbung SET status = 'angenommen' WHERE id = 955303;
INSERT INTO vermittlung (bewerbung_id, tier_id, mitarbeiter_id) VALUES (955303, 955303, 1);
-- Normaler Zustand nach einer abgeschlossenen Vermittlung: Tier 'vermittelt', keine Reservierung mehr.
SET @pm_ist_admin = 1;
UPDATE tier SET status = 'vermittelt', reserviert_fuer_bewerbung_id = NULL WHERE id = 955303;
SET @pm_ist_admin = NULL;
CALL test_erwarte_fehler('UPDATE (Beenden) ohne vorherige Reservierung ungueltig',
    'UPDATE vermittlung SET beendet_am = NOW(), beendigungsgrund = ''rueckgabe'' WHERE bewerbung_id = 955303',
    'Vermittlung nur ueber sp_vermittlung_beenden beenden');
-- Legitimer Weg: Tier wie in sp_vermittlung_beenden zuerst wieder reservieren, dann beenden.
SET @pm_ist_admin = 1;
UPDATE tier SET status = 'reserviert', reserviert_fuer_bewerbung_id = 955303 WHERE id = 955303;
SET @pm_ist_admin = NULL;
CALL test_erwarte_erfolg('Legitimes Beenden einer Vermittlung nach vorheriger Reservierung gueltig',
    'UPDATE vermittlung SET beendet_am = NOW(), beendigungsgrund = ''rueckgabe'' WHERE bewerbung_id = 955303');
CALL test_erwarte_fehler('Wiedereroeffnen einer beendeten Vermittlung ungueltig',
    'UPDATE vermittlung SET beendet_am = NULL WHERE bewerbung_id = 955303',
    'Eine beendete Vermittlung kann nicht wieder geoeffnet werden');

ROLLBACK;

-- =====================================================================================
-- Gruppe 5: trg_termin_pruefen (Mitarbeiter eines fremden Standorts) sowie der
-- Benachrichtigungs-Trigger trg_termin_benachrichtigen (jeder neue Termin, inkl.
-- automatischer Nachkontrolle, erzeugt genau eine Benachrichtigung).
-- =====================================================================================
START TRANSACTION;

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955401, 1, 1, 'P2 Termin Tier', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955401, 'P2 Termin Interessent', 'p2-termin-1@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955401, 955401, 955401, 'offen');

CALL test_erwarte_fehler('Termin durch Mitarbeiter eines fremden Standorts ungueltig',
    'INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art) VALUES (955401, 2, NOW(), ''kennenlernen'')',
    'Mitarbeiter gehoert nicht zum Standort des Tieres dieser Bewerbung');

CALL test_erwarte_erfolg('Termin durch Mitarbeiter des richtigen Standorts gueltig',
    'INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art) VALUES (955401, 1, NOW(), ''kennenlernen'')');
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Neuer Termin (kennenlernen) erzeugt genau eine Benachrichtigung', '1 / Kennenlernen',
       CONCAT(COUNT(*), ' / ', MAX(nachricht LIKE '%Kennenlernen%')),
       COUNT(*) = 1 AND MAX(nachricht LIKE '%Kennenlernen%') = 1
FROM benachrichtigung WHERE bewerbung_id = 955401;

CALL test_erwarte_erfolg('Automatischer Nachkontrolltermin gueltig',
    'INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art) VALUES (955401, 1, NOW(), ''nachkontrolle'')');
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Nachkontrolltermin erzeugt genau eine weitere Benachrichtigung (insgesamt 2)', '2 / Nachkontrolle',
       CONCAT(COUNT(*), ' / ', MAX(nachricht LIKE '%Nachkontrolle%')),
       COUNT(*) = 2 AND MAX(nachricht LIKE '%Nachkontrolle%') = 1
FROM benachrichtigung WHERE bewerbung_id = 955401;

ROLLBACK;

-- =====================================================================================
-- Gruppe 6: Benachrichtigungs-Trigger trg_bewerbung_benachrichtigen - Status-UPDATE auf
-- denselben Wert erzeugt keine Zeile, 'zurueckgezogen' erzeugt ebenfalls keine Zeile (nicht
-- in der Ereignisliste des Triggers).
-- =====================================================================================
START TRANSACTION;

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955501, 1, 1, 'P2 Benachrichtigung Tier', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955501, 'P2 Benachrichtigung Interessent', 'p2-benachrichtigung-1@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955501, 955501, 955501, 'offen');

UPDATE bewerbung SET status = 'offen' WHERE id = 955501;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Status-UPDATE auf denselben Wert erzeugt keine Benachrichtigung', '0', CONCAT(COUNT(*)), COUNT(*) = 0
FROM benachrichtigung WHERE bewerbung_id = 955501;

UPDATE bewerbung SET status = 'zurueckgezogen' WHERE id = 955501;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Status-UPDATE auf zurueckgezogen erzeugt keine Benachrichtigung', '0', CONCAT(COUNT(*)), COUNT(*) = 0
FROM benachrichtigung WHERE bewerbung_id = 955501;

ROLLBACK;

-- =====================================================================================
-- Gruppe 7: Massen-UPDATE ueber 1.000 Bewerbungen erzeugt exakt die erwartete Anzahl
-- Benachrichtigungen. Nutzt sp_testdaten_generieren/sp_testdaten_aufraeumen aus Phase 0
-- (00_testdaten_infrastruktur.sql) - laeuft bewusst NICHT in einem eigenen
-- START TRANSACTION/ROLLBACK-Block, weil beide Prozeduren selbst committen (ein
-- START TRANSACTION in einer Prozedur wuerde eine umschliessende Transaktion vorher implizit
-- committen) - Aufraeumen erfolgt stattdessen explizit ueber sp_testdaten_aufraeumen().
-- =====================================================================================
SELECT (SELECT COUNT(*) FROM tier) AS tier_vorher, (SELECT COUNT(*) FROM interessent) AS interessent_vorher,
       (SELECT COUNT(*) FROM bewerbung) AS bewerbung_vorher INTO @v_tier_vorher, @v_interessent_vorher, @v_bewerbung_vorher;

CALL sp_testdaten_generieren(100, 100, 1000);

-- Erwartete Anzahl wird aus der Datenbank selbst ermittelt (nicht geschaetzt/hartkodiert): jede
-- Bewerbung, deren Status sich durch das folgende Massen-UPDATE tatsaechlich aendert, erzeugt per
-- trg_bewerbung_benachrichtigen genau eine Benachrichtigung ('in_pruefung' ist eine der drei
-- Zielstatus der Ereignisliste).
SELECT COUNT(*) FROM bewerbung WHERE id >= 900001 AND status <> 'in_pruefung' INTO @v_erwartete_benachrichtigungen;

UPDATE bewerbung SET status = 'in_pruefung' WHERE id >= 900001;

SELECT COUNT(*) FROM benachrichtigung WHERE bewerbung_id >= 900001 INTO @v_tatsaechliche_benachrichtigungen;

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
VALUES ('Massen-UPDATE ueber 1.000 Bewerbungen erzeugt exakt die erwartete Anzahl Benachrichtigungen',
        CONCAT(@v_erwartete_benachrichtigungen), CONCAT(@v_tatsaechliche_benachrichtigungen),
        @v_erwartete_benachrichtigungen = @v_tatsaechliche_benachrichtigungen);

CALL sp_testdaten_aufraeumen();

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Demodaten nach Massen-UPDATE/Aufraeumen unveraendert (tier/interessent/bewerbung)',
       CONCAT(@v_tier_vorher, '/', @v_interessent_vorher, '/', @v_bewerbung_vorher),
       CONCAT((SELECT COUNT(*) FROM tier), '/', (SELECT COUNT(*) FROM interessent), '/', (SELECT COUNT(*) FROM bewerbung)),
       @v_tier_vorher = (SELECT COUNT(*) FROM tier)
       AND @v_interessent_vorher = (SELECT COUNT(*) FROM interessent)
       AND @v_bewerbung_vorher = (SELECT COUNT(*) FROM bewerbung);

-- #######################################################################################
-- Phase 3 der Extrem-/Lasttestkampagne (context/Testfaelle.md): Prozeduren (Vorbedingungen,
-- Idempotenz, Transaktionen) + fn_bezirk_id/fn_bezirk_id_pflicht. IDs ab 955801 (Fortsetzung
-- des 955xxx-Unterbereichs aus Phase 2) bzw. 955701/955701-955702 fuer die synthetische
-- Ort/Bezirk-Fixtur der Mehrdeutigkeits-Pruefung.
--
-- WICHTIG (Effizienzregel "keine redundante Arbeit"): `03_prozedur_tests.sql` deckt den
-- allergroessten Teil der Testfaelle.md-Phase-3-Liste bereits ab (gegengeprueft per Durchsicht
-- aller `test_erwarte_*`-Aufrufe dort, nicht nur angenommen):
--   - sp_vermitteln: "Tier fuer andere Bewerbung reserviert", "konkurrierende offene
--     Bewerbungen automatisch abgelehnt" (inkl. Notiz- und Benachrichtigungs-Pruefung je
--     Interessent), Nachkontrolltermin exakt vermittelt_am+nachkontrolle_tage (per DATE_ADD-
--     Vergleich), "Vermittlung abgeschlossen"-Benachrichtigung, sowohl 'gespraech' als auch
--     'kennenlernen' als gueltige Terminart, ein Fall mit bereits 'abgesagtem' Termin.
--   - sp_reservieren/sp_reservierung_aufheben: Aufheben ohne Reservierung, Reservieren einer
--     bereits fuer eine ANDERE Bewerbung reservierten Situation, Statuskette offen->in_pruefung
--     (direkt per Assertion geprueft).
--   - sp_vermittlung_beenden: Gruende 'rueckgabe' (-> verfuegbar) und 'verstorben'
--     (-> verstorben, inkl. Sondermeldung + Matching-Ausschluss) mit korrektem
--     Folgetierstatus, erneuter Aufruf auf bereits beendeter Vermittlung.
--   - sp_interessent_loeschen: ohne Bewerbungen (Cascade), mit Bewerbungen (Anonymisierung
--     aller Profilfelder), mit laufender Reservierung (stale-Reservierung freigegeben) - alle
--     drei Faelle aus Testfaelle.md vollstaendig abgedeckt, hier keine neuen Tests noetig.
--   - sp_tier_loeschen: ohne Historie (Hard-Delete) vs. mit Bewerbung (Status 'geloescht',
--     Historie bleibt) - vollstaendig abgedeckt, hier keine neuen Tests noetig.
--   - sp_termin_status_setzen: alle in Testfaelle.md genannten illegalen Uebergaenge sind
--     woertlich vorhanden ("ungueltiger Zielstatus" nutzt genau 'vorgeschlagen' als Zielwert =
--     "vorgeschlagen -> vorgeschlagen", "abgesagt ist ein Endzustand" = "abgesagt ->
--     bestaetigt", "storniert ist ein Endzustand" = "storniert -> irgendwas"), beide Parameter
--     NULL, beide gesetzt, fremder Mitarbeiter, fremder Interessent, alle Erfolgsfaelle je
--     Richtung - vollstaendig abgedeckt, hier keine neuen Tests noetig.
-- Nur echte Luecken werden unten neu getestet: sp_vermitteln (Termin im Status 'vorgeschlagen'
-- ohne vorherige Bestaetigung, doppelter Aufruf derselben Bewerbung), sp_reservieren
-- (Mehrfachaufruf derselben Bewerbung, als eigener Fall getrennt von "andere Bewerbung schon
-- reserviert"), sp_vermittlung_beenden (Grund 'sonstiges', CHECK beendet_am < vermittelt_am),
-- fn_bezirk_id (3 Tippfehler bei einem langen Wort, mehrdeutiger Treffer).
-- #######################################################################################

-- =====================================================================================
-- sp_vermitteln: Termin im Status 'vorgeschlagen' (nie bestaetigt) blockiert ebenfalls;
-- doppelter Aufruf derselben Bewerbung. Vorab im Code geprueft (05_vermitteln.sql): ein
-- zweiter Aufruf kann nicht mehr bis zum INSERT INTO vermittlung kommen, weil das Tier nach
-- dem ersten erfolgreichen Aufruf 'vermittelt' ist (Status-Vorbedingung schlaegt fehl, siehe
-- Kommentar dort "sp_vermitteln kann wegen trg_vermittlung_pruefen je Bewerbung nur einmal
-- erfolgreich laufen") - "idempotent" bedeutet hier also: der zweite Aufruf schlaegt sauber
-- fehl (kein stiller No-Op-Erfolg) und hinterlaesst garantiert keine doppelten Zeilen, nicht
-- dass der zweite Aufruf unbemerkt durchlaeuft. Das ist eine Beobachtung/Klarstellung zur
-- Spec-Formulierung, kein Fehlverhalten der Prozedur - an den Team Lead gemeldet.
--
-- WICHTIG, echter Fund beim ersten Lauf (selbst korrigiert): sp_vermitteln/sp_reservieren/
-- sp_vermittlung_beenden fuehren selbst jeweils ein eigenes START TRANSACTION/COMMIT aus
-- (siehe 05_vermitteln.sql Zeile 33/125 usw.). Ein CALL einer dieser Prozeduren innerhalb
-- einer bereits offenen eigenen Transaktion committet daher NICHT nur die Prozedur selbst,
-- sondern die GESAMTE Session-Transaktion bis dahin (MySQL kennt keine echten verschachtelten
-- Transaktionen) - ein nachfolgendes ROLLBACK waere dann wirkungslos fuer alles, was vor dem
-- CALL in derselben Transaktion stand. Diese drei Bloecke verzichten deshalb bewusst auf
-- START TRANSACTION/ROLLBACK (anders als alle anderen Bloecke dieser Datei) und raeumen
-- stattdessen am Ende explizit per DELETE auf (IDs 955801-955805), genau wie
-- 03_prozedur_tests.sql es aus demselben Grund fuer seine eigenen Prozeduraufrufe tut.
-- =====================================================================================

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955801, 1, 1, 'P3 Vermitteln V1', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955801, 'P3 Vermitteln Interessent 1', 'p3-vermitteln-1@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955801, 955801, 955801, 'offen');
-- Termin bleibt bewusst im Default-Status 'vorgeschlagen' (nie bestaetigt).
INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art) VALUES (955801, 1, NOW(), 'kennenlernen');
CALL test_erwarte_fehler('Vermitteln mit nur vorgeschlagenem (nie bestaetigtem) Termin blockiert',
    'CALL sp_vermitteln(955801, 1)',
    'bestaetigten Gespraechs- oder Kennenlerntermin');

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955802, 1, 1, 'P3 Vermitteln V2', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955802, 'P3 Vermitteln Interessent 2', 'p3-vermitteln-2@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955802, 955802, 955802, 'offen');
INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art, status) VALUES (955802, 1, NOW(), 'kennenlernen', 'bestaetigt');
CALL test_erwarte_erfolg('Vermitteln (Vorbereitung Doppelaufruf-Test) gueltig', 'CALL sp_vermitteln(955802, 1)');
SELECT COUNT(*) FROM vermittlung WHERE bewerbung_id = 955802 INTO @v_verm_vorher;
SELECT COUNT(*) FROM termin WHERE bewerbung_id = 955802 AND art = 'nachkontrolle' INTO @v_nk_vorher;
SELECT COUNT(*) FROM benachrichtigung WHERE bewerbung_id = 955802 INTO @v_bn_vorher;

CALL test_erwarte_fehler('Doppelter Aufruf von sp_vermitteln auf dieselbe Bewerbung schlaegt sauber fehl',
    'CALL sp_vermitteln(955802, 1)',
    'Vermittlung in diesem Status nicht moeglich');
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Doppelter Aufruf hinterlaesst keine doppelten Zeilen (vermittlung/nachkontrolle/benachrichtigung)',
       CONCAT(@v_verm_vorher, '/', @v_nk_vorher, '/', @v_bn_vorher),
       CONCAT((SELECT COUNT(*) FROM vermittlung WHERE bewerbung_id = 955802), '/',
              (SELECT COUNT(*) FROM termin WHERE bewerbung_id = 955802 AND art = 'nachkontrolle'), '/',
              (SELECT COUNT(*) FROM benachrichtigung WHERE bewerbung_id = 955802)),
       @v_verm_vorher = (SELECT COUNT(*) FROM vermittlung WHERE bewerbung_id = 955802)
       AND @v_nk_vorher = (SELECT COUNT(*) FROM termin WHERE bewerbung_id = 955802 AND art = 'nachkontrolle')
       AND @v_bn_vorher = (SELECT COUNT(*) FROM benachrichtigung WHERE bewerbung_id = 955802);

-- =====================================================================================
-- sp_reservieren: Mehrfachaufruf derselben Bewerbung (eigener Fall, getrennt von
-- "Reservieren einer bereits fuer eine ANDERE Bewerbung reservierten Situation", die bereits
-- in 03_prozedur_tests.sql abgedeckt ist). Kein ROLLBACK (s. Hinweis oben).
-- =====================================================================================

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955803, 1, 1, 'P3 Reservieren Mehrfach', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955803, 'P3 Reservieren Interessent', 'p3-reservieren-1@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955803, 955803, 955803, 'offen');
CALL test_erwarte_erfolg('Reservieren (erster Aufruf) gueltig', 'CALL sp_reservieren(955803, 1)');
CALL test_erwarte_fehler('Mehrfachaufruf von sp_reservieren auf dieselbe (nun schon reservierte) Bewerbung ungueltig',
    'CALL sp_reservieren(955803, 1)',
    'Reservierung in diesem Status nicht moeglich');

-- =====================================================================================
-- sp_vermittlung_beenden: Grund 'sonstiges' -> Folgetierstatus 'nicht_vermittelbar' (die
-- beiden anderen Gruende sind in 03_prozedur_tests.sql bereits abgedeckt); CHECK
-- ck_vermittlung_zeitraum (beendet_am < vermittelt_am) direkt per raw UPDATE geprueft, mit
-- derselben Zwischenreservierung, die auch sp_vermittlung_beenden selbst setzt (isoliert die
-- CHECK-Bedingung vom Trigger trg_vermittlung_beenden_pruefen, der sonst zuerst blockieren
-- wuerde, siehe Gruppe 4 in Phase 2). Kein ROLLBACK (s. Hinweis oben).
-- =====================================================================================

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955804, 1, 1, 'P3 Beenden Sonstiges', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955804, 'P3 Beenden Interessent 1', 'p3-beenden-1@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955804, 955804, 955804, 'offen');
INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art, status) VALUES (955804, 1, NOW(), 'kennenlernen', 'bestaetigt');
CALL test_erwarte_erfolg('Vermitteln (Vorbereitung Grund sonstiges) gueltig', 'CALL sp_vermitteln(955804, 1)');
SELECT id FROM vermittlung WHERE bewerbung_id = 955804 INTO @v_vermittlung_804;
CALL test_erwarte_erfolg('Beenden mit Grund sonstiges gueltig',
    CONCAT('CALL sp_vermittlung_beenden(', @v_vermittlung_804, ', 1, ''sonstiges'', ''Testgrund sonstiges'')'));
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Grund sonstiges setzt Folgetierstatus nicht_vermittelbar', 'nicht_vermittelbar', status,
       status = 'nicht_vermittelbar'
FROM tier WHERE id = 955804;

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (955805, 1, 1, 'P3 Beenden CHECK', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (955805, 'P3 Beenden Interessent 2', 'p3-beenden-2@test.paws-match.invalid', 1, 1);
INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (955805, 955805, 955805, 'offen');
INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art, status) VALUES (955805, 1, NOW(), 'kennenlernen', 'bestaetigt');
CALL test_erwarte_erfolg('Vermitteln (Vorbereitung CHECK-Test) gueltig', 'CALL sp_vermitteln(955805, 1)');
SELECT id, vermittelt_am FROM vermittlung WHERE bewerbung_id = 955805 INTO @v_vermittlung_805, @v_vermittelt_am_805;
SET @pm_ist_admin = 1;
UPDATE tier SET status = 'reserviert', reserviert_fuer_bewerbung_id = 955805 WHERE id = 955805;
SET @pm_ist_admin = NULL;
CALL test_erwarte_fehler('CHECK ck_vermittlung_zeitraum: beendet_am vor vermittelt_am ungueltig',
    CONCAT('UPDATE vermittlung SET beendet_am = DATE_SUB(''', @v_vermittelt_am_805, ''', INTERVAL 1 DAY), beendigungsgrund = ''rueckgabe'' WHERE id = ', @v_vermittlung_805),
    'ck_vermittlung_zeitraum');

-- Explizites Aufraeumen der drei vorherigen Bloecke (955801-955805), da deren
-- Prozeduraufrufe selbst committen (s. Hinweis oben) - ein ROLLBACK waere hier wirkungslos.
-- Reihenfolge wie in 03_prozedur_tests.sql::test_aufraeumen: erst vermittlung/termin/
-- benachrichtigung, dann Reservierung loesen, dann bewerbung, dann interessent/tier.
DELETE FROM vermittlung WHERE tier_id BETWEEN 955801 AND 955805;
DELETE FROM termin WHERE bewerbung_id BETWEEN 955801 AND 955805;
DELETE FROM benachrichtigung WHERE interessent_id BETWEEN 955801 AND 955805;
SET @pm_ist_admin = 1;
UPDATE tier SET status = 'verfuegbar', reserviert_fuer_bewerbung_id = NULL
WHERE id BETWEEN 955801 AND 955805 AND reserviert_fuer_bewerbung_id IS NOT NULL;
SET @pm_ist_admin = NULL;
DELETE FROM bewerbung WHERE id BETWEEN 955801 AND 955805;
DELETE FROM interessent WHERE id BETWEEN 955801 AND 955805;
DELETE FROM tier WHERE id BETWEEN 955801 AND 955805;

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Explizites Aufraeumen nach den Prozeduraufrufen vollstaendig (955801-955805)', '0 Zeilen',
       CONCAT((SELECT COUNT(*) FROM tier WHERE id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM interessent WHERE id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM bewerbung WHERE id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM vermittlung WHERE tier_id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM termin WHERE bewerbung_id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM benachrichtigung WHERE interessent_id BETWEEN 955801 AND 955805), ' Zeilen'),
       (SELECT COUNT(*) FROM tier WHERE id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM interessent WHERE id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM bewerbung WHERE id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM vermittlung WHERE tier_id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM termin WHERE bewerbung_id BETWEEN 955801 AND 955805)
            + (SELECT COUNT(*) FROM benachrichtigung WHERE interessent_id BETWEEN 955801 AND 955805) = 0;

-- =====================================================================================
-- fn_bezirk_id: 3 Tippfehler bei einem langen Wort (>5 Buchstaben normalisiert, Grenze laut
-- Implementierung 2) muss NULL ergeben; ein mehrdeutiger Treffer (zwei Bezirke mit identischer
-- minimaler Distanz) muss ebenfalls NULL ergeben. Implementierung vorab gelesen
-- (01_grundlage/02_orte_anlegen.sql, fn_bezirk_id/fn_levenshtein): Grenze = 0 bei <=3 Buchstaben
-- normalisiert, 1 bei 4-5, 2 bei >5 - Testfaelle.md "1 Fehler bei 4-5 Buchstaben, 2 Fehlern bei
-- laengeren" ist bereits in 01_orts_tests.sql abgedeckt ("Mite"->"Mitte", "Spandua"->"Spandau"),
-- "3 Fehlern (muss NULL)" und "mehrdeutige Treffer" fehlten dort noch.
-- =====================================================================================
START TRANSACTION;

-- 3 Tippfehler: "Reinickendorf" (13 Buchstaben normalisiert) mit 3 Substitutionen an
-- unabhaengigen Positionen (R->X, n->x [7. Buchstabe], f->x) - Distanz vorab mit fn_levenshtein
-- bestaetigt (= 3, > Grenze 2 fuer 13 Buchstaben).
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT '3 Tippfehler bei langem Wort: Distanz tatsaechlich 3 und fn_bezirk_id liefert NULL',
       '3 / NULL',
       CONCAT(fn_levenshtein('reinickendorf', 'xeinickexdorx'), ' / ', COALESCE(fn_bezirk_id('Xeinickexdorx', NULL), 'NULL')),
       fn_levenshtein('reinickendorf', 'xeinickexdorx') = 3 AND fn_bezirk_id('Xeinickexdorx', NULL) IS NULL;

-- Mehrdeutiger Treffer: synthetischer Ort mit zwei Bezirken, deren Suchbegriffe
-- ('alphador'/'alphadoq') beide exakt Distanz 1 zur Eingabe 'alphadop' haben (vorab bestaetigt),
-- per p_ort_id gezielt auf diesen Testort eingeschraenkt, damit die echten Berliner/Hamburger
-- Bezirke das Ergebnis nicht verfaelschen.
INSERT INTO ort (id, bundesland_id, name, aktiv) VALUES (955701, 11, 'P3 Testort Mehrdeutig', 1);
INSERT INTO bezirk (id, ort_id, name, suchname) VALUES
    (955701, 955701, 'P3 Testbezirk Eins', 'alphador'),
    (955702, 955701, 'P3 Testbezirk Zwei', 'alphadoq');
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Mehrdeutiger mehrfacher Treffer bei gleicher minimaler Distanz liefert NULL',
       '1 / 1 / NULL',
       CONCAT(fn_levenshtein('alphadop', 'alphador'), ' / ', fn_levenshtein('alphadop', 'alphadoq'), ' / ',
              COALESCE(fn_bezirk_id('alphadop', 955701), 'NULL')),
       fn_levenshtein('alphadop', 'alphador') = 1 AND fn_levenshtein('alphadop', 'alphadoq') = 1
       AND fn_bezirk_id('alphadop', 955701) IS NULL;

ROLLBACK;

-- #######################################################################################
-- Phase 4 der Extrem-/Lasttestkampagne (context/Testfaelle.md): Matching-Score-Extremfaelle.
-- IDs ab 956001. Reine Lesefunktionen/Views + synthetische Fixturen (keine
-- Prozeduraufrufe mit eigenem COMMIT ausser dem rein lesenden, SQL SECURITY INVOKER
-- `sp_vorschlaege_fuer_interessent` ganz am Ende) - alle Bloecke duerfen daher wieder
-- START TRANSACTION/ROLLBACK nutzen (anders als Phase 3). Die beiden globalen
-- Stellschrauben-Bloecke (Gewichtungssumme, Mindestscore) sind die Ausnahme: dort wird
-- bewusst NICHT per ROLLBACK gearbeitet, sondern wie vom Team Lead verlangt per explizitem
-- Sichern/Wiederherstellen ausserhalb einer Transaktion (betrifft `matching_gewichtung`/
-- `matching_einstellung`, globale Tabellen, die sonst jedes andere Matching-Ergebnis
-- systemweit verfaelschen wuerden, wenn eine Transaktion laenger offen bliebe als geplant).
-- #######################################################################################

-- =====================================================================================
-- Komplett leere Profildaten (kein Crash, kein falscher Score) + Tier ohne Geburtsdatum.
-- =====================================================================================
START TRANSACTION;

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (956001, 1, 1, 'P4 Leeres Profil Tier', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
-- Kein geburtsdatum, keine weiteren optionalen Felder - bewusst minimal.
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (956001, 'P4 Leeres Profil Interessent', 'p4-leer-1@test.paws-match.invalid', 1, 1);

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Leeres Interessentenprofil + Tier ohne Geburtsdatum: kein Crash, match_prozent NULL',
       'NULL (kein Crash)', COALESCE(CONCAT(match_prozent), 'NULL'),
       match_prozent IS NULL
FROM matching_score WHERE tier_id = 956001 AND interessent_id = 956001;

-- Fast alle elf Kategorien muessen NULL sein (fehlende Daten); Tierart und Gesundheit sind
-- strukturell NIE NULL (siehe Befund unten), daher hier bewusst nur die neun anderen geprueft.
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Leeres Profil: die uebrigen 8 Kategorien sind NULL (keine Daten)', '8', CONCAT(COUNT(*)), COUNT(*) = 8
FROM matching_kriterien
WHERE tier_id = 956001 AND interessent_id = 956001
  AND kriterium NOT IN ('Tierart', 'Gesundheit', 'Naehe') AND passung IS NULL;

-- WICHTIGER BEFUND (kein Bug, aber Abweichung von der woertlichen Testfaelle.md-Erwartung
-- "datenabdeckung_prozent = 0"): 'Tierart' ist strukturell NIE NULL (EXISTS(...) liefert immer
-- 0 oder 1, nie NULL) und zaehlt daher IMMER als "erfasst" zu datenabdeckung_prozent, selbst bei
-- restlos leerem Profil - der tatsaechliche Bodenwert ist mindestens das Gewicht von 'Tierart'
-- (20), nie 0. Oben (Tier 956001/Interessent 956001) traegt zusaetzlich 'Gesundheit' (Tier ohne
-- bestaetigtes belastendes Merkmal = automatisch volle Punktzahl) und 'Naehe' (echte Koordinaten
-- vorhanden) bei, darum hier konkret per Konstruktion (kein bestaetigtes Gesundheitsmerkmal,
-- Bezirk OHNE Koordinaten) auf den tatsaechlichen Bodenwert 20,0 reduziert, um den Befund klar
-- zu zeigen statt ihn durch Zufallswerte zu verschleiern.
INSERT INTO ort (id, bundesland_id, name, aktiv) VALUES (956002, 11, 'P4 Ort ohne Koordinaten', 1);
INSERT INTO bezirk (id, ort_id, name, suchname) VALUES (956002, 956002, 'P4 Bezirk ohne Koordinaten', 'p4bezirkohnekoordinaten');
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (956002, 1, 1, 'P4 Leeres Profil Tier 2', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO tier_gesundheit (tier_id, gesundheitsmerkmal_id, bestaetigt, geprueft_am) VALUES (956002, 1, 1, CURDATE());
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (956002, 'P4 Leeres Profil Interessent 2', 'p4-leer-2@test.paws-match.invalid', 956002, 1);
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'BEFUND: datenabdeckung_prozent hat einen Bodenwert von 20,0 (Gewicht von Tierart), erreicht nie 0 - selbst bei vollstaendig fehlenden Daten in allen anderen Kategorien',
       '20.0 (nicht 0 - Abweichung von Testfaelle.md-Wortlaut, siehe Kommentar)',
       CONCAT(datenabdeckung_prozent),
       datenabdeckung_prozent = 20.0
FROM matching_score WHERE tier_id = 956002 AND interessent_id = 956002;

ROLLBACK;

-- =====================================================================================
-- Divisions-Sonderfaelle: min_zeit=0, max_allein=0, min_wohnflaeche=0, monatskosten=0.
-- Code vorab gelesen (04_matching/02_matching_score.sql): bei min_zeit/min_wohnflaeche/
-- monatskosten steht die "=0"-Abfrage VOR der NULL-Pruefung in der CASE-Kette, ueberschreibt
-- also sogar eine NULL-Gegenseite (betreuung_passung/wohn_passung/budget_passung = 1 selbst
-- ohne jede Angabe des Interessenten). Bei max_allein/allein_stunden steht die NULL-Pruefung
-- ZUERST - ein echter, dokumentierter Unterschied zwischen den vier Feldern, hier bewusst
-- fuer beide Varianten (allein_stunden=0 vs. NULL) gezeigt statt nur angenommen.
-- =====================================================================================
START TRANSACTION;

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id, min_zeit, max_allein, min_wohnflaeche, monatskosten) VALUES
    (956011, 1, 1, 'P4 Div Zeit', 'verfuegbar', 1, 0, NULL, NULL, NULL),
    (956012, 1, 1, 'P4 Div Allein0', 'verfuegbar', 1, NULL, 0, NULL, NULL),
    (956013, 1, 1, 'P4 Div AlleinNull', 'verfuegbar', 1, NULL, 0, NULL, NULL),
    (956014, 1, 1, 'P4 Div Wohn', 'verfuegbar', 1, NULL, NULL, 0, NULL),
    (956015, 1, 1, 'P4 Div Budget', 'verfuegbar', 1, NULL, NULL, NULL, 0);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, zeit_stunden, allein_stunden, wohnflaeche, budget) VALUES
    (956011, 'P4 Div I1', 'p4-div-1@test.paws-match.invalid', 1, 1, NULL, NULL, NULL, NULL),
    (956012, 'P4 Div I2', 'p4-div-2@test.paws-match.invalid', 1, 1, NULL, 0, NULL, NULL),
    (956013, 'P4 Div I3', 'p4-div-3@test.paws-match.invalid', 1, 1, NULL, NULL, NULL, NULL),
    (956014, 'P4 Div I4', 'p4-div-4@test.paws-match.invalid', 1, 1, NULL, NULL, NULL, NULL),
    (956015, 'P4 Div I5', 'p4-div-5@test.paws-match.invalid', 1, 1, NULL, NULL, NULL, NULL);

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'min_zeit=0 ueberschreibt NULL zeit_stunden (Zeit-Kategorie = 1)', '1', CONCAT(passung), passung = 1
FROM matching_kriterien WHERE tier_id = 956011 AND interessent_id = 956011 AND kriterium = 'Zeit';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'max_allein=0 mit allein_stunden=0 (Zeit-Kategorie = 1)', '1', CONCAT(passung), passung = 1
FROM matching_kriterien WHERE tier_id = 956012 AND interessent_id = 956012 AND kriterium = 'Zeit';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'max_allein=0 mit allein_stunden NULL bleibt NULL (anders als min_zeit/min_wohnflaeche/monatskosten)',
       'NULL', COALESCE(CONCAT(passung), 'NULL'), passung IS NULL
FROM matching_kriterien WHERE tier_id = 956013 AND interessent_id = 956013 AND kriterium = 'Zeit';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'min_wohnflaeche=0 ueberschreibt NULL wohnflaeche (Wohnsituation = 1)', '1', CONCAT(passung), passung = 1
FROM matching_kriterien WHERE tier_id = 956014 AND interessent_id = 956014 AND kriterium = 'Wohnsituation';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'monatskosten=0 ueberschreibt NULL budget (Budget = 1)', '1', CONCAT(passung), passung = 1
FROM matching_kriterien WHERE tier_id = 956015 AND interessent_id = 956015 AND kriterium = 'Budget';

ROLLBACK;

-- =====================================================================================
-- Budget-Verhaeltnisse (0,5 / knapp 1,0 / 1,0 / 0) und Aktivitaetsabstand (0 bis 4).
-- =====================================================================================
START TRANSACTION;

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id, monatskosten) VALUES
    (956021, 1, 1, 'P4 Budget Gleich', 'verfuegbar', 1, 100),
    (956022, 1, 1, 'P4 Budget 199', 'verfuegbar', 1, 100),
    (956023, 1, 1, 'P4 Budget 200', 'verfuegbar', 1, 100),
    (956024, 1, 1, 'P4 Budget Darunter', 'verfuegbar', 1, 100),
    (956025, 1, 1, 'P4 Aktivitaet Gleich', 'verfuegbar', 1, NULL),
    (956026, 1, 1, 'P4 Aktivitaet Extrem', 'verfuegbar', 1, NULL);
UPDATE tier SET aktivitaet = 3 WHERE id = 956025;
UPDATE tier SET aktivitaet = 1 WHERE id = 956026;
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, budget) VALUES
    (956021, 'P4 Budget I1', 'p4-budget-1@test.paws-match.invalid', 1, 1, 100),
    (956022, 'P4 Budget I2', 'p4-budget-2@test.paws-match.invalid', 1, 1, 199),
    (956023, 'P4 Budget I3', 'p4-budget-3@test.paws-match.invalid', 1, 1, 200),
    (956024, 'P4 Budget I4', 'p4-budget-4@test.paws-match.invalid', 1, 1, 99.99),
    (956025, 'P4 Aktivitaet I1', 'p4-akt-1@test.paws-match.invalid', 1, 1, NULL),
    (956026, 'P4 Aktivitaet I2', 'p4-akt-2@test.paws-match.invalid', 1, 1, NULL);
UPDATE interessent SET aktivitaet = 3 WHERE id = 956025;
UPDATE interessent SET aktivitaet = 5 WHERE id = 956026;

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Budget exakt gleich monatskosten = 0,5', '0.5', CONCAT(passung), passung = 0.5
FROM matching_kriterien WHERE tier_id = 956021 AND interessent_id = 956021 AND kriterium = 'Budget';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Budget 1,99x monatskosten = knapp 1,0 (0,995)', '0.995', CONCAT(passung), passung = 0.995
FROM matching_kriterien WHERE tier_id = 956022 AND interessent_id = 956022 AND kriterium = 'Budget';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Budget 2,0x monatskosten = 1,0 (gedeckelt)', '1', CONCAT(passung), passung = 1
FROM matching_kriterien WHERE tier_id = 956023 AND interessent_id = 956023 AND kriterium = 'Budget';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Budget minimal unter monatskosten = 0', '0', CONCAT(passung), passung = 0
FROM matching_kriterien WHERE tier_id = 956024 AND interessent_id = 956024 AND kriterium = 'Budget';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Aktivitaetsabstand 0 = 1,0', '1', CONCAT(passung), passung = 1
FROM matching_kriterien WHERE tier_id = 956025 AND interessent_id = 956025 AND kriterium = 'Aktivitaet';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Aktivitaetsabstand 4 (Maximum) = 0,0', '0', CONCAT(passung), passung = 0
FROM matching_kriterien WHERE tier_id = 956026 AND interessent_id = 956026 AND kriterium = 'Aktivitaet';

ROLLBACK;

-- =====================================================================================
-- Gewichtungssumme 99/101 (match_prozent -> NULL) und fehlende Kategorie
-- (gewichtung_vollstaendig = 0). Globale Tabelle matching_gewichtung - bewusst OHNE
-- Transaktion, mit explizitem Sichern/Wiederherstellen des Originalwerts nach jedem
-- Einzeltest (Team-Lead-Vorgabe), damit kein anderes Matching-Ergebnis systemweit
-- verfaelscht bleibt, selbst wenn dieser Block vorzeitig abbrechen wuerde.
-- =====================================================================================
SELECT gewicht FROM matching_gewichtung WHERE kriterium = 'Naehe' INTO @v_naehe_original;

UPDATE matching_gewichtung SET gewicht = 2 WHERE kriterium = 'Naehe';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Gewichtungssumme 99 setzt match_prozent auf NULL', 'NULL / 99.00',
       CONCAT(COALESCE(CONCAT(match_prozent), 'NULL'), ' / ', (SELECT SUM(gewicht) FROM matching_gewichtung)),
       match_prozent IS NULL AND (SELECT SUM(gewicht) FROM matching_gewichtung) = 99
FROM matching_score WHERE tier_id = 1 AND interessent_id = 1;
UPDATE matching_gewichtung SET gewicht = @v_naehe_original WHERE kriterium = 'Naehe';

UPDATE matching_gewichtung SET gewicht = 4 WHERE kriterium = 'Naehe';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Gewichtungssumme 101 setzt match_prozent auf NULL', 'NULL / 101.00',
       CONCAT(COALESCE(CONCAT(match_prozent), 'NULL'), ' / ', (SELECT SUM(gewicht) FROM matching_gewichtung)),
       match_prozent IS NULL AND (SELECT SUM(gewicht) FROM matching_gewichtung) = 101
FROM matching_score WHERE tier_id = 1 AND interessent_id = 1;
UPDATE matching_gewichtung SET gewicht = @v_naehe_original WHERE kriterium = 'Naehe';

DELETE FROM matching_gewichtung WHERE kriterium = 'Naehe';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Fehlende Kategorie in matching_gewichtung setzt gewichtung_vollstaendig auf 0', '0',
       CONCAT(gewichtung_vollstaendig), gewichtung_vollstaendig = 0
FROM matching_score WHERE tier_id = 1 AND interessent_id = 1;
INSERT INTO matching_gewichtung (kriterium, gewicht) VALUES ('Naehe', @v_naehe_original);

-- Wiederherstellung sofort verifiziert (nicht nur angenommen): exakt 11 Kategorien, Summe 100,
-- derselbe Gewichtswert wie vor diesem Block.
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'matching_gewichtung nach allen drei Tests vollstaendig wiederhergestellt', '11 / 100.00 / 3.00',
       CONCAT(COUNT(*), ' / ', SUM(gewicht), ' / ', (SELECT gewicht FROM matching_gewichtung WHERE kriterium = 'Naehe')),
       COUNT(*) = 11 AND SUM(gewicht) = 100 AND (SELECT gewicht FROM matching_gewichtung WHERE kriterium = 'Naehe') = @v_naehe_original
FROM matching_gewichtung;

-- =====================================================================================
-- Mindestscore-Stellschraube in matching_einstellung auf 0 und 100. Ebenfalls global,
-- ebenfalls ohne Transaktion mit explizitem Sichern/Wiederherstellen.
-- =====================================================================================
SELECT wert FROM matching_einstellung WHERE schluessel = 'mindestscore' INTO @v_mindestscore_original;

UPDATE matching_einstellung SET wert = 100 WHERE schluessel = 'mindestscore';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Mindestscore 100: nur Paare mit exakt 100% erscheinen (kann 0 sein)',
       CONCAT('<= ', (SELECT COUNT(*) FROM matching_vorschlaege_alle WHERE match_prozent = 100)),
       CONCAT(COUNT(*)),
       COUNT(*) = (SELECT COUNT(*) FROM matching_vorschlaege_alle WHERE match_prozent = 100)
FROM matching_vorschlaege;

UPDATE matching_einstellung SET wert = 0 WHERE schluessel = 'mindestscore';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Mindestscore 0: alle geeigneten Paare mit vollstaendiger Gewichtung erscheinen',
       CONCAT((SELECT COUNT(*) FROM matching_vorschlaege_alle)), CONCAT(COUNT(*)),
       COUNT(*) = (SELECT COUNT(*) FROM matching_vorschlaege_alle)
FROM matching_vorschlaege;

UPDATE matching_einstellung SET wert = @v_mindestscore_original WHERE schluessel = 'mindestscore';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'matching_einstellung.mindestscore wiederhergestellt', '50.00', CONCAT(wert), wert = @v_mindestscore_original
FROM matching_einstellung WHERE schluessel = 'mindestscore';

-- =====================================================================================
-- Entfernung exakt an der Umkreisgrenze (+-0,1 km), Interessent ohne Koordinate
-- (pruefung_offen), Wunschstandort schlaegt Entfernungswert. Koordinaten-Deltas vorab per
-- fn_entfernung_km empirisch auf exakt 100,00 km bzw. 100,10 km ab Standort 1 (echte
-- Demo-Koordinaten 52.575587/13.545059) kalibriert.
-- =====================================================================================
START TRANSACTION;

INSERT INTO ort (id, bundesland_id, name, aktiv) VALUES (956071, 11, 'P4 Ort Entfernungsgrenze', 1);
INSERT INTO bezirk (id, ort_id, name, suchname, breitengrad, laengengrad) VALUES
    (956071, 956071, 'P4 Bezirk Grenze OK', 'p4bezirkgrenzeok', 53.474927, 13.545059),
    (956072, 956071, 'P4 Bezirk Grenze Over', 'p4bezirkgrenzeover', 53.475837, 13.545059);
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (956071, 1, 1, 'P4 Entfernung Tier', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, max_entfernung_km) VALUES
    (956071, 'P4 Entfernung I OK', 'p4-entf-ok@test.paws-match.invalid', 956071, 1, 100),
    (956072, 'P4 Entfernung I Over', 'p4-entf-over@test.paws-match.invalid', 956072, 1, 100);

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Entfernung exakt an der Umkreisgrenze (100,00 = 100) nicht ausgeschlossen', '100.00 / kein Entfernungsausschluss',
       CONCAT(entfernung_km, ' / ', IF(COALESCE(ausschlussgruende, '') LIKE '%Entfernung%', 'ausgeschlossen', 'kein Entfernungsausschluss')),
       entfernung_km = 100.00 AND COALESCE(ausschlussgruende, '') NOT LIKE '%Entfernung%'
FROM matching_entscheidung WHERE tier_id = 956071 AND interessent_id = 956071;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Entfernung 0,1 km ueber der Grenze (100,10 > 100) ausgeschlossen', '100.10 / ausgeschlossen',
       CONCAT(entfernung_km, ' / ', eignung),
       entfernung_km = 100.10 AND eignung = 'ausgeschlossen' AND ausschlussgruende LIKE '%Entfernung%'
FROM matching_entscheidung WHERE tier_id = 956071 AND interessent_id = 956072;

INSERT INTO ort (id, bundesland_id, name, aktiv) VALUES (956081, 11, 'P4 Ort ohne Koordinate', 1);
INSERT INTO bezirk (id, ort_id, name, suchname) VALUES (956081, 956081, 'P4 Bezirk ohne Koordinate', 'p4bezirkohnekoordinate2');
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, max_entfernung_km) VALUES
    (956081, 'P4 Ohne Koordinate', 'p4-ohne-koord@test.paws-match.invalid', 956081, 1, 50);
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Interessent ohne Koordinate: Entfernung NULL, Kriterium pruefung_offen', 'NULL / pruefung_offen / Entfernung offen',
       CONCAT(COALESCE(CONCAT(entfernung_km), 'NULL'), ' / ', eignung, ' / ',
              IF(offene_pruefungen LIKE '%Entfernung%', 'Entfernung offen', 'Entfernung NICHT offen')),
       entfernung_km IS NULL AND eignung = 'pruefung_offen' AND offene_pruefungen LIKE '%Entfernung%'
FROM matching_entscheidung WHERE tier_id = 956071 AND interessent_id = 956081;

INSERT INTO ort (id, bundesland_id, name, aktiv) VALUES (956091, 11, 'P4 Ort weit weg', 1);
INSERT INTO bezirk (id, ort_id, name, suchname, breitengrad, laengengrad) VALUES (956091, 956091, 'P4 Bezirk weit weg', 'p4bezirkweitweg', 48.0, 13.545059);
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES (956091, 1, 1, 'P4 Wunschstandort Tier', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES (956091, 'P4 Wunschstandort I', 'p4-wunsch@test.paws-match.invalid', 956091, 1);
INSERT INTO interessent_standort (interessent_id, standort_id) VALUES (956091, 1);
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Wunschstandort schlaegt Entfernungswert: Naehe = 1,0 trotz 508,78 km Entfernung',
       CONCAT((SELECT entfernung_km FROM matching_entscheidung WHERE tier_id = 956091 AND interessent_id = 956091), ' km / Naehe 1'),
       CONCAT((SELECT entfernung_km FROM matching_entscheidung WHERE tier_id = 956091 AND interessent_id = 956091), ' km / Naehe ', passung),
       (SELECT entfernung_km FROM matching_entscheidung WHERE tier_id = 956091 AND interessent_id = 956091) > 100 AND passung = 1
FROM matching_kriterien WHERE tier_id = 956091 AND interessent_id = 956091 AND kriterium = 'Naehe';

ROLLBACK;

-- =====================================================================================
-- Charakter: keine Wuensche, keine Tier-Charaktere, 100 % Treffer, 0 Treffer.
-- =====================================================================================
START TRANSACTION;

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id) VALUES
    (956101, 1, 1, 'P4 Charakter KeineWuensche', 'verfuegbar', 1),
    (956102, 1, 1, 'P4 Charakter KeineTierchar', 'verfuegbar', 1),
    (956103, 1, 1, 'P4 Charakter Voll', 'verfuegbar', 1),
    (956104, 1, 1, 'P4 Charakter Null', 'verfuegbar', 1);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv) VALUES
    (956101, 'P4 Char I1', 'p4-char-1@test.paws-match.invalid', 1, 1),
    (956102, 'P4 Char I2', 'p4-char-2@test.paws-match.invalid', 1, 1),
    (956103, 'P4 Char I3', 'p4-char-3@test.paws-match.invalid', 1, 1),
    (956104, 'P4 Char I4', 'p4-char-4@test.paws-match.invalid', 1, 1);
-- 956101: Interessent ohne Wuensche, Tier MIT Charakteren.
INSERT INTO tier_charakter (tier_id, charakter_id) VALUES (956101, 1);
-- 956102: Interessent MIT Wuenschen, Tier OHNE Charaktere (kein INSERT fuer tier_charakter).
INSERT INTO interessent_charakter (interessent_id, charakter_id) VALUES (956102, 1);
-- 956103: 100 % Treffer (beide Charaktere identisch).
INSERT INTO interessent_charakter (interessent_id, charakter_id) VALUES (956103, 1), (956103, 2);
INSERT INTO tier_charakter (tier_id, charakter_id) VALUES (956103, 1), (956103, 2);
-- 956104: 0 Treffer (komplett disjunkte Charaktere).
INSERT INTO interessent_charakter (interessent_id, charakter_id) VALUES (956104, 1), (956104, 2);
INSERT INTO tier_charakter (tier_id, charakter_id) VALUES (956104, 3), (956104, 4);

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Charakter: keine Wuensche des Interessenten -> NULL', 'NULL', COALESCE(CONCAT(passung), 'NULL'), passung IS NULL
FROM matching_kriterien WHERE tier_id = 956101 AND interessent_id = 956101 AND kriterium = 'Charakter';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Charakter: keine Tier-Charaktere -> NULL', 'NULL', COALESCE(CONCAT(passung), 'NULL'), passung IS NULL
FROM matching_kriterien WHERE tier_id = 956102 AND interessent_id = 956102 AND kriterium = 'Charakter';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Charakter: 100 % Treffer -> 1,0', '1', CONCAT(passung), passung = 1
FROM matching_kriterien WHERE tier_id = 956103 AND interessent_id = 956103 AND kriterium = 'Charakter';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Charakter: 0 Treffer -> 0,0', '0', CONCAT(passung), passung = 0
FROM matching_kriterien WHERE tier_id = 956104 AND interessent_id = 956104 AND kriterium = 'Charakter';

ROLLBACK;

-- =====================================================================================
-- Vertraeglichkeit, alle vier Kombinationen (Beispiel Kinder - dieselbe CASE-Struktur gilt
-- identisch fuer Hund/Katze/Kleintier): ok=1, unvertraeglich-aber-nicht-im-Haushalt=0,5,
-- unvertraeglich-und-im-Haushalt=0, keine Angabe=NULL.
-- =====================================================================================
START TRANSACTION;

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, name, status, rasse_id, kinder_ok) VALUES
    (956111, 1, 1, 'P4 Vertr OK', 'verfuegbar', 1, 1),
    (956112, 1, 1, 'P4 Vertr NichtImHaushalt', 'verfuegbar', 1, 0),
    (956113, 1, 1, 'P4 Vertr ImHaushalt', 'verfuegbar', 1, 0),
    (956114, 1, 1, 'P4 Vertr KeineAngabe', 'verfuegbar', 1, NULL);
SET @pm_ist_admin = NULL;
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv, kinder) VALUES
    (956111, 'P4 Vertr I1', 'p4-vertr-1@test.paws-match.invalid', 1, 1, 1),
    (956112, 'P4 Vertr I2', 'p4-vertr-2@test.paws-match.invalid', 1, 1, 0),
    (956113, 'P4 Vertr I3', 'p4-vertr-3@test.paws-match.invalid', 1, 1, 1),
    (956114, 'P4 Vertr I4', 'p4-vertr-4@test.paws-match.invalid', 1, 1, NULL);

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Vertraeglichkeit Kinder: ok -> 1,0', '1', CONCAT(passung), passung = 1
FROM matching_kriterien WHERE tier_id = 956111 AND interessent_id = 956111 AND kriterium = 'Vertraeglichkeit';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Vertraeglichkeit Kinder: unvertraeglich, aber nicht im Haushalt -> 0,5', '0.5', CONCAT(passung), passung = 0.5
FROM matching_kriterien WHERE tier_id = 956112 AND interessent_id = 956112 AND kriterium = 'Vertraeglichkeit';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Vertraeglichkeit Kinder: unvertraeglich und im Haushalt -> 0,0', '0', CONCAT(passung), passung = 0
FROM matching_kriterien WHERE tier_id = 956113 AND interessent_id = 956113 AND kriterium = 'Vertraeglichkeit';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Vertraeglichkeit Kinder: keine Angabe -> NULL', 'NULL', COALESCE(CONCAT(passung), 'NULL'), passung IS NULL
FROM matching_kriterien WHERE tier_id = 956114 AND interessent_id = 956114 AND kriterium = 'Vertraeglichkeit';

ROLLBACK;

-- =====================================================================================
-- Konsistenzpruefung: sp_vorschlaege_fuer_interessent muss exakt matching_vorschlaege_alle
-- mit Mindestscore entsprechen, fuer 20 zufaellige Interessenten. Methodischer Hinweis: die
-- Prozedur ist SQL SECURITY INVOKER/READS SQL DATA und besteht nur aus genau einem SELECT
-- aus der View `matching_vorschlaege` (woertlich uebernommen, siehe
-- 05_prozeduren/01_vorschlaege_fuer_interessent.sql Zeile 34-39) - MySQL kann das Ergebnis
-- eines CALL nicht per reinem SQL in eine Tabelle umleiten (keine "INSERT ... CALL"-Syntax),
-- daher wird hier dieselbe, woertlich identische SELECT-Bedingung direkt gegen
-- `matching_vorschlaege_alle WHERE match_prozent >= mindestscore` verglichen statt ueber
-- einen tatsaechlichen CALL - bei jeder kuenftigen Abweichung zwischen der Prozedur und der
-- View faellt das hier auf.
-- =====================================================================================
DROP TEMPORARY TABLE IF EXISTS tmp_p4_ids;
CREATE TEMPORARY TABLE tmp_p4_ids AS SELECT id FROM interessent ORDER BY RAND() LIMIT 20;

DROP TEMPORARY TABLE IF EXISTS tmp_p4_proc;
CREATE TEMPORARY TABLE tmp_p4_proc AS
SELECT tier_id, interessent_id, match_prozent, datenabdeckung_prozent
FROM matching_vorschlaege
WHERE interessent_id IN (SELECT id FROM tmp_p4_ids);

DROP TEMPORARY TABLE IF EXISTS tmp_p4_view;
CREATE TEMPORARY TABLE tmp_p4_view AS
SELECT tier_id, interessent_id, match_prozent, datenabdeckung_prozent
FROM matching_vorschlaege_alle
WHERE interessent_id IN (SELECT id FROM tmp_p4_ids)
  AND match_prozent >= (SELECT wert FROM matching_einstellung WHERE schluessel = 'mindestscore');

SELECT COUNT(*) FROM tmp_p4_proc INTO @v_proc_count;
SELECT COUNT(*) FROM tmp_p4_view INTO @v_view_count;
SELECT COUNT(*) FROM tmp_p4_proc p LEFT JOIN tmp_p4_view v
    ON v.tier_id = p.tier_id AND v.interessent_id = p.interessent_id
WHERE v.tier_id IS NULL INTO @v_nur_in_proc;
SELECT COUNT(*) FROM tmp_p4_view v LEFT JOIN tmp_p4_proc p
    ON p.tier_id = v.tier_id AND p.interessent_id = v.interessent_id
WHERE p.tier_id IS NULL INTO @v_nur_in_view;

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
VALUES ('Konsistenzpruefung Prozedur vs. View fuer 20 zufaellige Interessenten: keine Abweichungen',
        CONCAT(@v_proc_count, ' Zeilen / 0 Abweichungen'),
        CONCAT(@v_view_count, ' Zeilen / ', @v_nur_in_proc + @v_nur_in_view, ' Abweichungen'),
        @v_proc_count = @v_view_count AND @v_nur_in_proc = 0 AND @v_nur_in_view = 0);

DROP TEMPORARY TABLE IF EXISTS tmp_p4_ids;
DROP TEMPORARY TABLE IF EXISTS tmp_p4_proc;
DROP TEMPORARY TABLE IF EXISTS tmp_p4_view;

-- =====================================================================================
-- Phase 7 (context/Testfaelle.md): Robustheit und Sonderfaelle. IDs ab 957001 - eigener
-- Unterbereich, getrennt von allen vorherigen Bereichen dieser Datei (950001/955001/956xxx)
-- und von sp_testdaten_generieren (900001+). sp_tier_loeschen/sp_interessent_loeschen fuehren
-- je ein eigenes START TRANSACTION/COMMIT aus (siehe Fund in Phase 3) - deshalb KEIN
-- START TRANSACTION/ROLLBACK um diese Bloecke, stattdessen explizites DELETE-Aufraeumen mit
-- einer Null-Rest-Pruefung am Ende, analog zum Muster aus Phase 3.
-- =====================================================================================

-- -------------------------------------------------------------------------------------
-- Punkt 1 (Leere Datenbank - risikoarme Alternative statt die laufende Instanz zu leeren)
-- + Punkt 4 (NULL-Exzesse): ein Tier UND ein Interessent, bei denen WIRKLICH jedes optionale
-- Feld NULL ist (keine Charakterzuege/Beduerfnisse/Gesundheitsmerkmale/Tierartwuensche, keine
-- einzige optionale Spalte gesetzt) - alle Matching-Views, beide Vorschlagsprozeduren und beide
-- Loeschprozeduren muessen damit fehlerfrei umgehen. Deckt den eigentlichen Zweck von "leere
-- Datenbank" ab (Views/Prozeduren duerfen nicht voraussetzen, dass irgendwo Daten stehen),
-- ohne die laufende Demo-Datenbank zu leeren.
-- -------------------------------------------------------------------------------------
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv)
VALUES (957001, 'Phase7 Leerprofil', 'phase7.leerprofil@test.invalid', 4, 1);

-- rasse_id ist (anders als alle anderen hier getesteten Spalten) KEIN optionales Feld
-- (NOT NULL ohne Default, spaeter per ALTER TABLE ergaenzt, siehe 02_profil_ergaenzungen) -
-- bleibt deshalb bewusst gesetzt, alle echten optionalen Spalten bleiben NULL.
SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name)
VALUES (957001, 1, 1, 10, 'Phase7 Leertier');
SET @pm_ist_admin = NULL;

CALL test_erwarte_erfolg('P7.1/4: matching_entscheidung mit komplett leerem Tier/Interessent',
    'SELECT COUNT(*) FROM matching_entscheidung WHERE tier_id = 957001 AND interessent_id = 957001 INTO @v_p7_me');
CALL test_erwarte_erfolg('P7.1/4: matching_kriterien mit komplett leerem Tier/Interessent',
    'SELECT COUNT(*) FROM matching_kriterien WHERE tier_id = 957001 AND interessent_id = 957001 INTO @v_p7_mk');
CALL test_erwarte_erfolg('P7.1/4: matching_score mit komplett leerem Tier/Interessent',
    'SELECT COUNT(*) FROM matching_score WHERE tier_id = 957001 AND interessent_id = 957001 INTO @v_p7_ms');
CALL test_erwarte_erfolg('P7.1/4: matching_vorschlaege_alle mit komplett leerem Tier/Interessent',
    'SELECT COUNT(*) FROM matching_vorschlaege_alle WHERE tier_id = 957001 AND interessent_id = 957001 INTO @v_p7_mva');
CALL test_erwarte_erfolg('P7.1/4: matching_vorschlaege (gefiltert) mit komplett leerem Tier/Interessent',
    'SELECT COUNT(*) FROM matching_vorschlaege WHERE tier_id = 957001 AND interessent_id = 957001 INTO @v_p7_mv');
CALL test_erwarte_erfolg('P7.1/4: sp_vorschlaege_fuer_interessent auf komplett leeres Profil',
    'CALL sp_vorschlaege_fuer_interessent(957001)');
CALL test_erwarte_erfolg('P7.1/4: sp_vorschlaege_fuer_tier auf komplett leeres Tier',
    'CALL sp_vorschlaege_fuer_tier(957001)');

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'match_prozent bei komplett leerem Profil ist NULL statt falscher Zahl (kein Crash)',
       'NULL', COALESCE(CONCAT(match_prozent), 'NULL'), match_prozent IS NULL
FROM matching_score WHERE tier_id = 957001 AND interessent_id = 957001;

CALL test_erwarte_erfolg('P7.1/4: sp_tier_loeschen auf Tier ohne jedes optionale Feld',
    'CALL sp_tier_loeschen(957001, 1, 0, @erg_p7_tier)');
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Tier mit allen optionalen Feldern NULL: hart geloescht (keine Historie)', 'geloescht / 0',
       CONCAT(@erg_p7_tier, ' / ', (SELECT COUNT(*) FROM tier WHERE id = 957001)),
       @erg_p7_tier = 'geloescht' AND (SELECT COUNT(*) FROM tier WHERE id = 957001) = 0;

CALL test_erwarte_erfolg('P7.1/4: sp_interessent_loeschen auf Profil ohne jedes optionale Feld',
    'CALL sp_interessent_loeschen(957001, @erg_p7_int)');
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Interessent mit allen optionalen Feldern NULL: geloescht (keine Bewerbungshistorie)', 'geloescht / 0',
       CONCAT(@erg_p7_int, ' / ', (SELECT COUNT(*) FROM interessent WHERE id = 957001)),
       @erg_p7_int = 'geloescht' AND (SELECT COUNT(*) FROM interessent WHERE id = 957001) = 0;

-- -------------------------------------------------------------------------------------
-- Punkt 2 (Umlaute/Sonderzeichen-Roundtrip) + Punkt 6 (Datenstatus 'zu_pruefen' in
-- Matching/Ausgabe): ein Tierheim "Koeln-Tierheim sued" mit echtem Umlaut, Standort im Bezirk
-- "Pankow", Tier/Interessent/Benachrichtigungstext mit sz/ue/e-Akut - alles unveraendert ueber
-- INSERT/SELECT und direkt ueber dieselbe View-Schicht, die ui/queries.py verwendet, gegenlesen.
-- Tierheim/Standort bleiben bewusst beim Default datenstatus = 'zu_pruefen' (nicht explizit
-- gesetzt), um das dokumentierte Verhalten zu pruefen.
-- -------------------------------------------------------------------------------------
INSERT INTO tierheim (id, name) VALUES (957101, 'Köln-Tierheim süd');
INSERT INTO standort (id, tierheim_id, name, art, ort_id, bezirk_id, plz)
VALUES (957101, 957101, 'Standort Pankow Süd', 'tierheim', 1, 3, '10439');

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, beschreibung)
VALUES (957101, 957101, 1, 10, 'MäxchenÖßterreicher',
    'Ängstlich am Anfang, möchte ein ruhiges Zuhause ohne Soßen-Gerüche. Größe mittel, ein Café in der Nähe ist kein Problem.');
SET @pm_ist_admin = NULL;

INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv)
VALUES (957101, 'Bärbel Müller-Weiß', 'baerbel.mueller.957101@test.invalid', 3, 1);

INSERT INTO benachrichtigung (interessent_id, bewerbung_id, nachricht)
VALUES (957101, NULL,
    'Grüße! Ihre Anfrage für Mäxchen wurde geprüft – bitte denken Sie an die Schlüsselübergabe. Café-Besuch möglich.');

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Tierheimname mit Umlaut/sz exakter Roundtrip', 'Köln-Tierheim süd', name, name = 'Köln-Tierheim süd'
FROM tierheim WHERE id = 957101;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Tierheimname mehrbytig gespeichert (kein Mojibake/Trunkierung)', 'LENGTH > CHAR_LENGTH',
       CONCAT(LENGTH(name), ' / ', CHAR_LENGTH(name)), LENGTH(name) > CHAR_LENGTH(name)
FROM tierheim WHERE id = 957101;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Bestehender Bezirk "Pankow" unveraendert (Referenz fuer Standort-Insert)', 'Pankow', name, name = 'Pankow'
FROM bezirk WHERE id = 3;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Standortname mit Umlaut exakter Roundtrip', 'Standort Pankow Süd', name, name = 'Standort Pankow Süd'
FROM standort WHERE id = 957101;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Tiername mit Umlaut/sz exakter Roundtrip', 'MäxchenÖßterreicher', name, name = 'MäxchenÖßterreicher'
FROM tier WHERE id = 957101;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Tierbeschreibung mit ae/oe/ss exakter Roundtrip',
    'Ängstlich am Anfang, möchte ein ruhiges Zuhause ohne Soßen-Gerüche. Größe mittel, ein Café in der Nähe ist kein Problem.',
    beschreibung,
    beschreibung = 'Ängstlich am Anfang, möchte ein ruhiges Zuhause ohne Soßen-Gerüche. Größe mittel, ein Café in der Nähe ist kein Problem.'
FROM tier WHERE id = 957101;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Interessenten-Pseudonym mit ae/ue/sz exakter Roundtrip', 'Bärbel Müller-Weiß', pseudonym,
    pseudonym = 'Bärbel Müller-Weiß'
FROM interessent WHERE id = 957101;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Benachrichtigungstext mit ue/e-Akut/sz exakter Roundtrip',
    'Grüße! Ihre Anfrage für Mäxchen wurde geprüft – bitte denken Sie an die Schlüsselübergabe. Café-Besuch möglich.',
    nachricht,
    nachricht = 'Grüße! Ihre Anfrage für Mäxchen wurde geprüft – bitte denken Sie an die Schlüsselübergabe. Café-Besuch möglich.'
FROM benachrichtigung WHERE interessent_id = 957101 ORDER BY id DESC LIMIT 1;

-- Punkt 6: dokumentiertes Verhalten verifizieren, nicht nur einen Einzelfall. README.md
-- (Abschnitt "Datenmodell kurz") beschreibt datenstatus/quelle_url/geprueft_am ausdruecklich nur
-- als Herkunfts-/Pruef-Transparenz ("Primaerquellen-Pruefung sichtbar machen"), nicht als
-- Sichtbarkeits-Flag fuer Matching/Ausgabe - weder in den Matching-Views noch in ui/queries.py
-- (per grep gegengeprueft) wird jemals nach datenstatus gefiltert. Die folgenden Tests
-- bestaetigen das tatsaechliche, dokumentationskonforme Verhalten empirisch.
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Neues Tierheim hat Default datenstatus = zu_pruefen', 'zu_pruefen', datenstatus, datenstatus = 'zu_pruefen'
FROM tierheim WHERE id = 957101;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Neuer Standort hat Default datenstatus = zu_pruefen', 'zu_pruefen', datenstatus, datenstatus = 'zu_pruefen'
FROM standort WHERE id = 957101;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Tier an datenstatus=zu_pruefen-Standort taucht in matching_entscheidung auf (keine Filterung)',
    '> 0 Zeilen', CONCAT(COUNT(*), ' Zeilen'), COUNT(*) > 0
FROM matching_entscheidung WHERE tier_id = 957101;
-- Das frisch angelegte Tier 957101 selbst erscheint nicht zwingend in matching_vorschlaege_alle
-- (die View verlangt zusaetzlich eignung='geeignet' - bei einem Interessenten fast ohne
-- Profildaten oft 'offen', das ist fachlich korrekt und hat mit datenstatus nichts zu tun).
-- Staerkerer, direkterer Beleg mit echten Demodaten: laut 01_orts_tests.sql haben ALLE 33
-- Demo-Standorte datenstatus = 'zu_pruefen' (0 sind 'verifiziert') - trotzdem liefert
-- matching_vorschlaege_alle bei Mindestscore 0 bereits 286 Zeilen (Test oben, Zeile ~286) ueber
-- genau diese Standorte. Waere datenstatus='zu_pruefen' irgendwo ein Ausschlussgrund, muessten
-- es 0 Zeilen sein.
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Alle Vorschlaege aus matching_vorschlaege_alle stammen von Standorten mit datenstatus=zu_pruefen (keine Filterung in der Praxis)',
    CONCAT((SELECT COUNT(*) FROM matching_vorschlaege_alle), ' / 0 mit anderem datenstatus'),
    CONCAT((SELECT COUNT(*) FROM matching_vorschlaege_alle), ' / ',
        (SELECT COUNT(*) FROM matching_vorschlaege_alle v JOIN standort st ON st.id = v.standort_id
         WHERE st.datenstatus <> 'zu_pruefen'), ' mit anderem datenstatus'),
    (SELECT COUNT(*) FROM matching_vorschlaege_alle) > 0
    AND (SELECT COUNT(*) FROM matching_vorschlaege_alle v JOIN standort st ON st.id = v.standort_id
         WHERE st.datenstatus <> 'zu_pruefen') = 0;
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Keine einzige Matching-View filtert ueberhaupt nach datenstatus (Strukturpruefung)',
    '0 Views mit datenstatus-Bezug', CONCAT(COUNT(*), ' Views mit datenstatus-Bezug'), COUNT(*) = 0
FROM information_schema.views
WHERE table_schema = DATABASE() AND table_name IN
    ('matching_entscheidung', 'matching_kriterien', 'matching_score', 'matching_vorschlaege_alle', 'matching_vorschlaege')
  AND view_definition LIKE '%datenstatus%';

DELETE FROM benachrichtigung WHERE interessent_id = 957101;
DELETE FROM tier WHERE id = 957101;
DELETE FROM interessent WHERE id = 957101;
DELETE FROM standort WHERE id = 957101;
DELETE FROM tierheim WHERE id = 957101;

-- -------------------------------------------------------------------------------------
-- Punkt 3 (Zeitzonen/Grenzen): zeitpunkt/vermittelt_am am Monats-/Jahresende und die
-- Nachkontrolltermin-Formel aus 05_prozeduren/05_vermitteln.sql Zeile 116
-- (DATE_ADD(v_jetzt, INTERVAL einstellung.nachkontrolle_tage DAY)) bei Schaltjahr-Ueberlauf.
-- termin.zeitpunkt/vermittlung.vermittelt_am sind DATETIME (keine TIMESTAMP-Spalten, siehe
-- 01_grundlage/03_tabellen_anlegen.sql) - es gibt also keine serverseitige Zeitzonen-
-- Konvertierung beim Speichern/Lesen zu pruefen, wohl aber exakte Wert-Erhaltung an den
-- Kalendergrenzen selbst.
-- -------------------------------------------------------------------------------------
INSERT INTO interessent (id, pseudonym, email, bezirk_id, aktiv)
VALUES (957201, 'Phase7 Zeitgrenzen', 'phase7.zeitgrenzen@test.invalid', 4, 1);

SET @pm_ist_admin = 1;
INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name) VALUES (957201, 1, 1, 10, 'Phase7 Zeitgrenzentier');
SET @pm_ist_admin = NULL;

INSERT INTO bewerbung (id, interessent_id, tier_id, status) VALUES (957201, 957201, 957201, 'offen');

INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art) VALUES (957201, 1, '2025-12-31 23:59:00', 'gespraech');
INSERT INTO termin (bewerbung_id, mitarbeiter_id, zeitpunkt, art) VALUES (957201, 1, '2028-02-29 12:00:00', 'kennenlernen');

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Termin am Jahresende 31.12. 23:59 exakter Roundtrip (kein Zeitzonen-/Rundungsfehler)',
    '2025-12-31 23:59:00', zeitpunkt, zeitpunkt = '2025-12-31 23:59:00'
FROM termin WHERE bewerbung_id = 957201 AND art = 'gespraech';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Termin am Schalttag 29.02.2028 exakter Roundtrip', '2028-02-29 12:00:00', zeitpunkt,
    zeitpunkt = '2028-02-29 12:00:00'
FROM termin WHERE bewerbung_id = 957201 AND art = 'kennenlernen';

SELECT wert INTO @v_p7_nk_tage FROM einstellung WHERE schluessel = 'nachkontrolle_tage';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
VALUES ('einstellung.nachkontrolle_tage unveraendert (Voraussetzung fuer die folgenden Erwartungswerte)',
    '365', CONCAT(@v_p7_nk_tage), @v_p7_nk_tage = 365);

-- Exakt dieselbe Formel wie 05_vermitteln.sql Zeile 116, mit unabhaengig (per Python
-- datetime-Arithmetik, nicht per MySQL) vorab berechneten Erwartungswerten:
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Nachkontrolltermin-Formel: Schaltjahr-Vermittlung (29.02.2024) + 365 Tage ueberlaeuft auf 28.02.2025',
    '2025-02-28 10:15:00', DATE_ADD('2024-02-29 10:15:00', INTERVAL @v_p7_nk_tage DAY),
    DATE_ADD('2024-02-29 10:15:00', INTERVAL @v_p7_nk_tage DAY) = '2025-02-28 10:15:00';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Nachkontrolltermin-Formel: Schaltjahr-Vermittlung (29.02.2028) + 365 Tage ueberlaeuft auf 28.02.2029',
    '2029-02-28 09:00:00', DATE_ADD('2028-02-29 09:00:00', INTERVAL @v_p7_nk_tage DAY),
    DATE_ADD('2028-02-29 09:00:00', INTERVAL @v_p7_nk_tage DAY) = '2029-02-28 09:00:00';
INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Nachkontrolltermin-Formel: Jahreswechsel, Vermittlung 31.12. 23:59:59 + 1 Tag (Uhrzeit bleibt erhalten, nur das Datum laeuft ueber)',
    '2026-01-01 23:59:59', DATE_ADD('2025-12-31 23:59:59', INTERVAL 1 DAY),
    DATE_ADD('2025-12-31 23:59:59', INTERVAL 1 DAY) = '2026-01-01 23:59:59';

DELETE FROM benachrichtigung WHERE bewerbung_id = 957201;
DELETE FROM termin WHERE bewerbung_id = 957201;
DELETE FROM bewerbung WHERE id = 957201;
DELETE FROM tier WHERE id = 957201;
DELETE FROM interessent WHERE id = 957201;

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'Phase 7 Aufraeumen vollstaendig: keine Reste >= 957000 in allen betroffenen Tabellen', '0',
    CONCAT((SELECT COUNT(*) FROM tier WHERE id >= 957000)
         + (SELECT COUNT(*) FROM interessent WHERE id >= 957000)
         + (SELECT COUNT(*) FROM bewerbung WHERE id >= 957000)
         + (SELECT COUNT(*) FROM termin WHERE bewerbung_id >= 957000)
         + (SELECT COUNT(*) FROM benachrichtigung WHERE interessent_id >= 957000)
         + (SELECT COUNT(*) FROM standort WHERE id >= 957000)
         + (SELECT COUNT(*) FROM tierheim WHERE id >= 957000)),
    (SELECT COUNT(*) FROM tier WHERE id >= 957000)
  + (SELECT COUNT(*) FROM interessent WHERE id >= 957000)
  + (SELECT COUNT(*) FROM bewerbung WHERE id >= 957000)
  + (SELECT COUNT(*) FROM termin WHERE bewerbung_id >= 957000)
  + (SELECT COUNT(*) FROM benachrichtigung WHERE interessent_id >= 957000)
  + (SELECT COUNT(*) FROM standort WHERE id >= 957000)
  + (SELECT COUNT(*) FROM tierheim WHERE id >= 957000) = 0;

-- =====================================================================================
-- Phase 11 (AP7, docs/bericht-ids-rassen-plausibilitaet.md Abschnitt 3.2/4): tierartspezifische
-- Plausibilitaetsgrenzen (trg_tier_gewicht_alter_pruefen_insert, 02_profil_ergaenzungen/
-- 03_tierart_grenzwerte_anlegen.sql) und Rasse/Tierart-Mismatch (bestehender fk_tier_rasse).
-- IDs ab 958001 - eigener Unterbereich, getrennt von allen vorherigen Bereichen dieser Datei
-- (950xxx/955xxx/956xxx/957xxx) und von sp_testdaten_generieren (900001+). Alle Tiere nutzen
-- vorhandene Demo-Standorte/-Rassen (kein eigener Standort/Tierheim noetig), daher reicht ein
-- einfaches DELETE je Block statt des Pruefsummen-Musters aus Phase 7.
-- =====================================================================================
SET @pm_ist_admin = 1;

-- -------------------------------------------------------------------------------------
-- Fisch (tierart_id=7, max_gewicht_kg=25.00/max_alter_jahre=50): Gewicht exakt an der Grenze
-- gueltig, knapp darueber ungueltig; Alter exakt an der Grenze gueltig, 1 Tag darueber ungueltig
-- (tagesgenau seit dem P11-4-Fix, siehe unten).
-- -------------------------------------------------------------------------------------
CALL test_erwarte_erfolg('P11 Fisch: Gewicht exakt an der Obergrenze (25.00 kg) gueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, gewicht_kg) VALUES (958001, 1, 7, 55, ''P11 Fisch Gewicht 25'', 25.00)');
CALL test_erwarte_fehler('P11 Fisch: Gewicht 0,01 kg ueber der Obergrenze (25,01 kg) ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, gewicht_kg) VALUES (958002, 1, 7, 55, ''P11 Fisch Gewicht 25.01'', 25.01)',
    'Gewicht ueberschreitet die zulaessige Obergrenze');
CALL test_erwarte_erfolg('P11 Fisch: Geburtsdatum exakt 50 Jahre alt gueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958003, 1, 7, 55, ''P11 Fisch Alter 50'', DATE_SUB(CURDATE(), INTERVAL 50 YEAR))');
CALL test_erwarte_fehler('P11 Fisch: Geburtsdatum 51 Jahre alt ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958004, 1, 7, 55, ''P11 Fisch Alter 51'', DATE_SUB(CURDATE(), INTERVAL 51 YEAR))',
    'Geburtsdatum liegt ausserhalb der plausiblen Altersspanne');
-- Urspruenglich dokumentierte diese Stelle eine Jahres-Granularitaet-Luecke (TIMESTAMPDIFF(YEAR)
-- liess ein Geburtsdatum 1 Tag vor der exakten Grenze faelschlich durch) - QA-Fund vom
-- 2026-11-30, siehe team/tasks.md P11-4. Auf Anweisung des Team Lead von db-grenzwerte behoben:
-- der Altersvergleich nutzt jetzt `geburtsdatum < DATE_SUB(CURDATE(), INTERVAL max_alter_jahre
-- YEAR)` statt TIMESTAMPDIFF, das ist echt tagesgenau. Dieser Test ist deshalb jetzt der
-- erwartete Ablehnungsfall (vorher war das genau umgekehrt test_erwarte_erfolg).
CALL test_erwarte_fehler('P11 Fisch: Geburtsdatum 1 Tag vor der exakten 50-Jahre-Marke ungueltig (Tagesgenauigkeit seit dem P11-4-Fix)',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958005, 1, 7, 55, ''P11 Fisch Alter 50 plus 1 Tag'', DATE_SUB(DATE_SUB(CURDATE(), INTERVAL 50 YEAR), INTERVAL 1 DAY))',
    'Geburtsdatum liegt ausserhalb der plausiblen Altersspanne');

DELETE FROM tier WHERE id BETWEEN 958001 AND 958005;

-- -------------------------------------------------------------------------------------
-- Zweite Tierart: Hund (tierart_id=1, max_gewicht_kg=100.00/max_alter_jahre=30), gleiches Muster.
-- -------------------------------------------------------------------------------------
CALL test_erwarte_erfolg('P11 Hund: Gewicht exakt an der Obergrenze (100.00 kg) gueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, gewicht_kg) VALUES (958011, 1, 1, 1, ''P11 Hund Gewicht 100'', 100.00)');
CALL test_erwarte_fehler('P11 Hund: Gewicht 0,01 kg ueber der Obergrenze (100,01 kg) ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, gewicht_kg) VALUES (958012, 1, 1, 1, ''P11 Hund Gewicht 100.01'', 100.01)',
    'Gewicht ueberschreitet die zulaessige Obergrenze');
CALL test_erwarte_erfolg('P11 Hund: Geburtsdatum exakt 30 Jahre alt gueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958013, 1, 1, 1, ''P11 Hund Alter 30'', DATE_SUB(CURDATE(), INTERVAL 30 YEAR))');
CALL test_erwarte_fehler('P11 Hund: Geburtsdatum 1 Tag vor der exakten 30-Jahre-Marke ungueltig (Tagesgenauigkeit seit dem P11-4-Fix)',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958014, 1, 1, 1, ''P11 Hund Alter 30 plus 1 Tag'', DATE_SUB(DATE_SUB(CURDATE(), INTERVAL 30 YEAR), INTERVAL 1 DAY))',
    'Geburtsdatum liegt ausserhalb der plausiblen Altersspanne');

DELETE FROM tier WHERE id BETWEEN 958011 AND 958014;

-- -------------------------------------------------------------------------------------
-- Geburtsdatum = morgen wird fuer jede der 7 Tierarten abgelehnt (tierartunabhaengige Zukunfts-
-- pruefung, greift bereits bevor die tierartspezifische Grenze ueberhaupt nachgeschlagen wird).
-- -------------------------------------------------------------------------------------
CALL test_erwarte_fehler('P11 Morgen/Hund: Geburtsdatum = morgen ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958021, 1, 1, 1, ''P11 Morgen Hund'', DATE_ADD(CURDATE(), INTERVAL 1 DAY))',
    'Geburtsdatum darf nicht in der Zukunft liegen');
CALL test_erwarte_fehler('P11 Morgen/Katze: Geburtsdatum = morgen ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958022, 1, 2, 14, ''P11 Morgen Katze'', DATE_ADD(CURDATE(), INTERVAL 1 DAY))',
    'Geburtsdatum darf nicht in der Zukunft liegen');
CALL test_erwarte_fehler('P11 Morgen/Kaninchen: Geburtsdatum = morgen ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958023, 1, 3, 25, ''P11 Morgen Kaninchen'', DATE_ADD(CURDATE(), INTERVAL 1 DAY))',
    'Geburtsdatum darf nicht in der Zukunft liegen');
CALL test_erwarte_fehler('P11 Morgen/Meerschweinchen: Geburtsdatum = morgen ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958024, 1, 4, 34, ''P11 Morgen Meerschweinchen'', DATE_ADD(CURDATE(), INTERVAL 1 DAY))',
    'Geburtsdatum darf nicht in der Zukunft liegen');
CALL test_erwarte_fehler('P11 Morgen/Vogel: Geburtsdatum = morgen ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958025, 1, 5, 42, ''P11 Morgen Vogel'', DATE_ADD(CURDATE(), INTERVAL 1 DAY))',
    'Geburtsdatum darf nicht in der Zukunft liegen');
CALL test_erwarte_fehler('P11 Morgen/Reptil: Geburtsdatum = morgen ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958026, 1, 6, 51, ''P11 Morgen Reptil'', DATE_ADD(CURDATE(), INTERVAL 1 DAY))',
    'Geburtsdatum darf nicht in der Zukunft liegen');
CALL test_erwarte_fehler('P11 Morgen/Fisch: Geburtsdatum = morgen ungueltig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, geburtsdatum) VALUES (958027, 1, 7, 55, ''P11 Morgen Fisch'', DATE_ADD(CURDATE(), INTERVAL 1 DAY))',
    'Geburtsdatum darf nicht in der Zukunft liegen');

-- -------------------------------------------------------------------------------------
-- gewicht_kg/geburtsdatum = NULL bleiben weiterhin zulaessig (optionale Felder, Trigger prueft
-- nur wenn gesetzt).
-- -------------------------------------------------------------------------------------
CALL test_erwarte_erfolg('P11: gewicht_kg und geburtsdatum NULL bleiben zulaessig',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name, gewicht_kg, geburtsdatum) VALUES (958031, 1, 1, 1, ''P11 Hund NULL'', NULL, NULL)');

DELETE FROM tier WHERE id IN (958021,958022,958023,958024,958025,958026,958027,958031);

-- -------------------------------------------------------------------------------------
-- Rasse/Tierart-Mismatch: direkter INSERT mit nicht zusammenpassendem rasse_id/tierart_id wird
-- vom bestehenden zusammengesetzten Fremdschluessel fk_tier_rasse abgelehnt (kein neuer Code,
-- Regressionstest fuer den in docs/bericht-ids-rassen-plausibilitaet.md Abschnitt 3.1 bestaetigt
-- weiterhin intakten DB-Schutz).
-- -------------------------------------------------------------------------------------
CALL test_erwarte_fehler('P11 Rasse/Tierart-Mismatch: Hund mit Katzenrasse wird von fk_tier_rasse abgelehnt',
    'INSERT INTO tier (id, standort_id, tierart_id, rasse_id, name) VALUES (958041, 1, 1, 14, ''P11 Mismatch Hund Katzenrasse'')',
    'fk_tier_rasse');

INSERT INTO test_ergebnis (testfall, erwartet, ist, bestanden)
SELECT 'P11 Aufraeumen vollstaendig: keine Reste >= 958000 in tier', '0', CONCAT(COUNT(*)), COUNT(*) = 0
FROM tier WHERE id >= 958000;

SET @pm_ist_admin = NULL;

-- =====================================================================================
-- Zusammenfassung (gleiches Muster wie in den drei originalen Testdateien).
-- =====================================================================================
SELECT * FROM test_ergebnis ORDER BY nr;

SELECT COUNT(*) AS tests, SUM(bestanden) AS bestanden, SUM(NOT bestanden) AS fehlgeschlagen,
       IF(SUM(NOT bestanden) = 0, 'ALLE EXTREM-TESTS BESTANDEN', 'EXTREM-TESTS FEHLGESCHLAGEN') AS gesamtergebnis
FROM test_ergebnis;

DROP PROCEDURE IF EXISTS test_erwarte_fehler;
DROP PROCEDURE IF EXISTS test_erwarte_erfolg;
