-- Organisationsdaten sind recherchiert; Tiere, Interessenten und Mitarbeitende sind Demodaten.
USE paws_match;
SET NAMES utf8mb4;

-- Die Adress- und Organisationsdaten stammen aus den unten im README aufgefuehrten Verzeichnissen.
INSERT INTO tierheim (id, name, email, website) VALUES
    (1, 'Tierheim Berlin gGmbH', 'tierheim@tierschutz-berlin.de', 'https://tierschutz-berlin.de/'),
    (2, 'Tierschutzverein Tierheim Falkensee u.U. e.V.', 'info@tierheim-falkensee.de', 'https://www.tierheim-falkensee.de/'),
    (3, 'Tierheim Ladeburg', 'info@tierheim-ladeburg.de', 'https://www.tierheim-ladeburg.de/'),
    (4, 'Tierschutzverein Strausberg, Rüdersdorf u.U. e.V.', NULL, 'https://meintierschutzverein.de/'),
    (5, 'Tierheim Märkisch Buchholz des TSV Königs Wusterhausen e.V.', NULL, 'https://www.tierheim-kw.de/'),
    (6, 'Samtpfoten Neukölln e.V.', NULL, 'https://www.samtpfoten-neukoelln.com/'),
    (7, 'Ein Freund fürs Leben e.V.', 'info@ein-freund-fuers-leben.org', 'https://www.ein-freund-fuers-leben.org/'),
    (8, 'Katzenhilfe Berlin e.V.', 'katzenhilfeberlin@gmail.com', 'https://www.katzen-hilfe-berlin.de/'),
    (9, 'Auxilium Animalis e.V.', 'kontakt@auxilium-animalis.de', 'https://auxilium-animalis.de/'),
    (11, 'Tiere suchen Freunde e.V.', NULL, NULL),
    (12, 'Deutscher Katzenschutzbund gem. e.V.', NULL, NULL),
    (13, 'Aktion Tier – Menschen für Tiere e.V.', NULL, NULL),
    (14, 'Hundehoffnung Berlin e.V.', NULL, NULL),
    (15, 'Tierschutzverein-Phelan e.V.', NULL, NULL),
    (16, 'Notmeerschweinchen.de e.V.', NULL, NULL),
    (17, 'Aktionsgemeinschaft Tierhilfe e.V.', NULL, NULL),
    (18, 'Hund und Katzen Hilfe Spandau und Umgebung e.V.', NULL, NULL),
    (19, 'Katzen in Not Berlin e.V.', NULL, NULL),
    (20, 'SOS Hunde-Hilfe e.V.', NULL, NULL),
    (21, 'SOS-Strassentiere e.V.', NULL, NULL),
    (22, 'Tierfairliebt e.V.', NULL, NULL),
    (23, 'New Life 4 Spanish Animals e.V.', NULL, NULL),
    (24, 'Cats at Andros e.V.', NULL, NULL),
    (25, 'Hunderettung e.V.', NULL, NULL),
    (26, 'Fellchenhilfe', NULL, NULL),
    (27, 'Katzenhaus des TSV Frankfurt (Oder) e.V.', 'info@tierschutz-ff.de', 'http://www.tierschutz-ff.de/'),
    (31, 'Tierheim Am Bürgerhof Luckenwalde', NULL, 'https://www.tierheim-luckenwalde.de/'),
    (32, 'Tierheim Cottbus', 'info@tierheim-cottbus.de', 'https://www.tierheim-cottbus.de/'),
    (33, 'Tierheim Fürstenwalde', NULL, 'https://www.tsv-fuewa.de/'),
    (34, 'Tierheim Rathenow', NULL, 'https://www.tierheim-rathenow.jimdo.com/'),
    (35, 'Tierheim Tornow', NULL, 'https://www.tierschutzverein-ohv.de/'),
    (36, 'Tierschutzverein Bad Belzig u.U. e.V.', NULL, 'https://www.tierschutzverein-belzig.de/'),
    (39, 'Tierschutzverein Finsterwalde e.V.', NULL, 'https://www.tierschutzverein-finsterwalde.de/'),
    (41, 'Tierschutzverein Nordische in Not e.V.', NULL, 'https://www.nordische-in-not.de/'),
    (44, 'Tierschutzverein Potsdam u.U. e.V.', NULL, 'https://www.tierschutzverein-potsdam.de/'),
    (45, 'Tierschutzverein Prignitz e.V.', NULL, 'https://www.tierschutzverein-prignitz.de/'),
    (48, 'Tierschutzverein Seelow u.U. e.V.', NULL, 'https://tierschutzsee.hpage.com/'),
    (51, 'Tierschutzverein Wittstock u.U. e.V.', NULL, 'https://www.tierschutzverein-wittstock.de/');

UPDATE tierheim
SET quelle_url = CASE WHEN id = 1 THEN 'https://www.tierschutzbund.de/tierheime-deutschland/berlin/'
                      WHEN id BETWEEN 6 AND 26 THEN 'https://tierheimstern.de/tierheim/berlin/berlin'
                  WHEN id IN (27, 31, 32, 33, 34, 35, 36, 39, 41, 42, 44, 45, 48, 51)
                      THEN 'https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/seite-2/'
                  ELSE 'https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/' END,
    geprueft_am = '2026-11-25',
    datenstatus = 'zu_pruefen';

INSERT INTO standort (id, tierheim_id, name, art, ort_id, bezirk_id, strasse, plz,
                      breitengrad, laengengrad, kapazitaet) VALUES
    (1, 1, 'Tierheim Berlin', 'tierheim', 1, 11, 'Hausvaterweg 39', '13057', 52.575587, 13.545059, NULL),
    (2, 2, 'Tierheim Falkensee', 'tierheim', 2, 13, 'Dallgower Straße 104', '14624', NULL, NULL, NULL),
    (3, 3, 'Tierheim Ladeburg', 'tierheim', 3, 14, 'Biesenthaler Weg 23', '16321', 52.714756, 13.588590, NULL),
    (4, 4, 'Tierauffangstation Rüdersdorf', 'auffangstation', 5, 16, 'Woltersdorfer Straße 50', '15562', NULL, NULL, NULL),
    (5, 5, 'Tierheim Märkisch Buchholz', 'tierheim', 4, 15, 'Am Tierheim 1', '15757', NULL, NULL, NULL),
    (6, 6, 'Samtpfoten Neukölln', 'pflegestellen', 1, 8, NULL, NULL, NULL, NULL, NULL),
    (7, 7, 'Ein Freund fürs Leben', 'pflegestellen', 1, 6, NULL, NULL, NULL, NULL, NULL),
    (8, 8, 'Katzenhilfe Berlin', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (9, 9, 'Auxilium Animalis', 'pflegestellen', 1, 1, NULL, NULL, NULL, NULL, NULL),
    (11, 11, 'Tiere suchen Freunde', 'pflegestellen', 1, 3, NULL, NULL, NULL, NULL, NULL),
    (12, 12, 'Deutscher Katzenschutzbund', 'pflegestellen', 1, 2, NULL, NULL, NULL, NULL, NULL),
    (13, 13, 'Aktion Tier', 'pflegestellen', 1, 7, NULL, NULL, NULL, NULL, NULL),
    (14, 14, 'Hundehoffnung Berlin', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (15, 15, 'Tierschutzverein Phelan', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (16, 16, 'Notmeerschweinchen.de', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (17, 17, 'Aktionsgemeinschaft Tierhilfe', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (18, 18, 'Hund und Katzen Hilfe Spandau', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (19, 19, 'Katzen in Not Berlin', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (20, 20, 'SOS Hunde-Hilfe', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (21, 21, 'SOS-Strassentiere Köpenick', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (22, 22, 'Tierfairliebt', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (23, 23, 'New Life 4 Spanish Animals', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (24, 24, 'Cats at Andros', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (25, 25, 'Hunderettung', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (26, 26, 'Fellchenhilfe', 'pflegeverein', 1, NULL, NULL, NULL, NULL, NULL, NULL),
    (27, 27, 'Katzenhaus Frankfurt (Oder)', 'katzenhaus', 12, 23, 'Georg-Simon-Ohm-Straße 8a', '15236', NULL, NULL, NULL),
    (30, 32, 'Tierheim Cottbus', 'tierheim', 11, 22, 'Am Großen Spreewehr 1A', '03044', NULL, NULL, NULL),
    (31, 33, 'Tierheim Fürstenwalde', 'tierheim', 6, 17, 'Buchholzer Chaussee 1a', '15517', NULL, NULL, NULL),
    (32, 34, 'Tierheim Rathenow', 'tierheim', 10, 21, 'Bammer Landstraße 33c', '14712', NULL, NULL, NULL),
    (33, 35, 'Tierheim Tornow', 'tierheim', 8, 19, 'Blumenower Straße 3', '16798', NULL, NULL, NULL),
    (34, 36, 'Tierheim Verlorenwasser', 'auffangstation', 17, 28, 'Verlorenwasser 1', '14806', NULL, NULL, NULL),
    (35, 39, 'Tierheim Finsterwalde', 'auffangstation', 22, 33, 'Wahrenbrücker Straße 10', '03253', NULL, NULL, NULL);

UPDATE standort s
JOIN tierheim h ON h.id = s.tierheim_id
SET s.quelle_url = h.quelle_url, s.geprueft_am = '2026-11-25', s.datenstatus = 'zu_pruefen';

INSERT INTO tierheim (id, name, email, website, quelle_url, geprueft_am, datenstatus) VALUES
    (37, 'Tierheim Brandenburg an der Havel', NULL, 'https://www.tierheim-brandenburg.de/',
     'https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/seite-2/', '2026-11-25', 'zu_pruefen');
INSERT INTO standort (id, tierheim_id, name, art, ort_id, bezirk_id, strasse, plz, kapazitaet)
VALUES (37, 37, 'Tierheim Brandenburg', 'tierheim', 9, 20, 'Caasmannstraße 16', '14770', NULL);
UPDATE standort SET quelle_url = 'https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/seite-2/',
    geprueft_am = '2026-11-25', datenstatus = 'zu_pruefen' WHERE id = 37;

INSERT INTO mitarbeiter (id, standort_id, name, email) VALUES
    (1, 1, 'Demo-Team 1', 'team1@example.org'),
    (2, 2, 'Demo-Team 2', 'team2@example.org'),
    (3, 3, 'Demo-Team 3', 'team3@example.org'),
    (4, 4, 'Demo-Team 4', 'team4@example.org'),
    (5, 5, 'Demo-Team 5', 'team5@example.org');

INSERT INTO interessent
(id, pseudonym, email, bezirk_id, wohnflaeche, garten, etage, aufzug, kinder,
 hund_vorhanden, katze_vorhanden, zeit_stunden, allein_stunden, erfahrung,
 budget, medizin_bereit, aktivitaet)
VALUES
(1, 'Profil 1', 'profil1@example.org', fn_bezirk_id_pflicht('Mitte'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 1),
(2, 'Profil 2', 'profil2@example.org', fn_bezirk_id_pflicht('Pankow'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 2),
(3, 'Profil 3', 'profil3@example.org', fn_bezirk_id_pflicht('Spandau'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 3),
(4, 'Profil 4', 'profil4@example.org', fn_bezirk_id_pflicht('Neukoelln'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 4),
(5, 'Profil 5', 'profil5@example.org', fn_bezirk_id_pflicht('Lichtenberg'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 5),
(6, 'Profil 6', 'profil6@example.org', fn_bezirk_id_pflicht('Berlin-Mitte'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 1),
(7, 'Profil 7', 'profil7@example.org', fn_bezirk_id_pflicht('Prenzlauer Berg'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 2),
(8, 'Profil 8', 'profil8@example.org', fn_bezirk_id_pflicht('SPANDAU'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 3),
(9, 'Profil 9', 'profil9@example.org', fn_bezirk_id_pflicht('neukolln'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 4),
(10, 'Profil 10', 'profil10@example.org', fn_bezirk_id_pflicht('Lichtenberg (Berlin)'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 5),
(11, 'Profil 11', 'profil11@example.org', fn_bezirk_id_pflicht('Wedding'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 1),
(12, 'Profil 12', 'profil12@example.org', fn_bezirk_id_pflicht('Weissensee'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 2),
(13, 'Profil 13', 'profil13@example.org', fn_bezirk_id_pflicht('Spandua'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 3),
(14, 'Profil 14', 'profil14@example.org', fn_bezirk_id_pflicht('Bezirk Neukoelln'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 4),
(15, 'Profil 15', 'profil15@example.org', fn_bezirk_id_pflicht('Karlshorst'), 80, 1, 0, 0, 0, 0, 0, 6, 2, 4, 400, 1, 5),
(16, 'Profil 16', 'profil16@example.org', fn_bezirk_id_pflicht('Moabit'), 60, 0, 3, 1, 0, 0, 1, 4, 6, 2, 250, 0, 2),
(17, 'Profil 17', 'profil17@example.org', fn_bezirk_id_pflicht('Pankow'), 100, 1, 0, 0, 1, 1, 0, 8, 3, 4, 500, 1, 4),
(18, 'Profil 18', 'profil18@example.org', fn_bezirk_id_pflicht('Spandau'), 75, 0, 2, 1, 0, 0, 0, 5, 8, 1, 300, 1, 3),
(19, 'Profil 19', 'profil19@example.org', fn_bezirk_id_pflicht('Neukoeln'), 90, 1, 0, 0, 0, 0, 1, 7, 4, 3, 400, 1, 5),
(20, 'Profil 20', 'profil20@example.org', fn_bezirk_id_pflicht('Lichtenberg'), 55, 0, 4, 0, 0, 1, 1, 3, 10, 0, 200, 0, 1);

INSERT INTO interessent_tierart (interessent_id, tierart_id) VALUES
    (1, 1), (2, 2), (3, 3), (4, 4), (5, 5),
    (6, 1), (7, 2), (8, 3), (9, 4), (10, 5),
    (11, 1), (12, 2), (13, 3), (14, 4), (15, 5),
    (16, 2), (16, 3), (17, 1), (17, 3), (18, 4),
    (18, 5), (19, 1), (19, 2), (20, 3), (20, 4);

INSERT INTO interessent_charakter (interessent_id, charakter_id) VALUES
    (1, 1), (2, 2), (3, 3), (4, 4), (5, 5),
    (6, 1), (7, 2), (8, 3), (9, 4), (10, 5),
    (11, 1), (12, 2), (13, 3), (14, 4), (15, 5),
    (16, 1), (16, 3), (17, 2), (17, 4), (18, 1),
    (18, 5), (19, 2), (19, 6), (20, 1);

-- Trusted Setup-Kontext: trg_tier_standort_pruefen_insert/_update (01_grundlage/03_tabellen_anlegen.sql)
-- blockieren per Default (fail-closed), wenn @pm_mitarbeiter_id/@pm_ist_admin nicht gesetzt sind.
-- Demodaten-Skripte sind kein UI-Schreibpfad, daher hier wie in den Prozeduren per Bypass erlaubt.
SET @pm_ist_admin = 1;

INSERT INTO tier
(id, standort_id, tierart_id, name, geburtsdatum, geburt_geschaetzt, geschlecht,
 gewicht_kg, beschreibung, aktivitaet, min_wohnflaeche, garten_noetig,
 treppen_vermeiden, kinder_ok, hund_ok, katze_ok, min_zeit, max_allein,
 min_erfahrung, monatskosten, medizin_noetig, rasse_id)
VALUES
(1, 1, 1, 'Bruno', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 1, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 1),
(2, 2, 2, 'Mila', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 2, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 14),
(3, 3, 3, 'Flocke', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 3, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 25),
(4, 4, 4, 'Pino', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 4, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 34),
(5, 5, 5, 'Pia', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 5, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 42),
(6, 1, 1, 'Balu', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 1, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 1),
(7, 2, 2, 'Luna', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 2, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 14),
(8, 3, 3, 'Momo', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 3, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 25),
(9, 4, 4, 'Fips', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 4, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 34),
(10, 5, 5, 'Kiki', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 5, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 42),
(11, 1, 1, 'Oskar', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 1, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 1),
(12, 2, 2, 'Nala', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 2, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 14),
(13, 3, 3, 'Wolke', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 3, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 25),
(14, 4, 4, 'Pepe', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 4, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 34),
(15, 5, 5, 'Coco', '2021-05-01', 1, 'unbekannt', 5, 'Fiktives Tierprofil.', 5, 30, 0, 0, 1, 1, 1, 2, 5, 1, 100, 0, 42),
(16, 1, 1, 'Bello', '2020-03-15', 1, 'maennlich', 18, 'Fiktiver, aktiver Hund.', 5, 70, 1, 0, 1, 1, 0, 3, 4, 3, 350, 0, 3),
(17, 2, 2, 'Minka', '2022-07-01', 1, 'weiblich', 4, 'Fiktive, ruhige Katze.', 1, 40, 0, 0, 1, 1, 1, 1, 8, 1, 120, 0, 16),
(18, 3, 3, 'Hopsi', '2023-01-10', 1, 'unbekannt', 2, 'Fiktives Kaninchen.', 2, 35, 0, 0, 1, 1, 1, 2, 6, 1, 90, 0, 26),
(19, 4, 4, 'Nussi', '2022-11-20', 1, 'unbekannt', 1, 'Fiktives Meerschweinchen.', 2, 30, 0, 0, 1, 1, 1, 1, 5, 1, 70, 0, 36),
(20, 5, 5, 'Pip', '2023-05-05', 1, 'unbekannt', 1, 'Fiktiver Vogel.', 3, 30, 0, 0, 1, 1, 1, 1, 4, 1, 60, 0, 43);

INSERT INTO tier_charakter (tier_id, charakter_id) VALUES
    (1, 1), (2, 2), (3, 3), (4, 4), (5, 5),
    (6, 1), (7, 2), (8, 3), (9, 4), (10, 5),
    (11, 1), (12, 2), (13, 3), (14, 4), (15, 5),
    (16, 2), (16, 6), (17, 1), (18, 3), (18, 7),
    (19, 2), (19, 7), (20, 4), (20, 6);

INSERT INTO tier_beduerfnis (tier_id, beduerfnis_id, hinweis) VALUES
    (1, 1, 'Individuelle Bedingung vor Vermittlung pruefen.'),
    (2, 2, 'Individuelle Bedingung vor Vermittlung pruefen.'),
    (3, 3, 'Individuelle Bedingung vor Vermittlung pruefen.'),
    (4, 4, 'Individuelle Bedingung vor Vermittlung pruefen.'),
    (5, 5, 'Individuelle Bedingung vor Vermittlung pruefen.'),
    (16, 6, 'Taeglicher Auslauf ist fuer dieses fiktive Tierprofil vorgesehen.'),
    (17, 7, 'Ruhiger Haushalt ist fuer dieses fiktive Tierprofil vorgesehen.'),
    (18, 8, 'Regelmaessige Pflege ist fuer dieses fiktive Tierprofil vorgesehen.'),
    (19, 6, 'Taeglicher Auslauf ist fuer dieses fiktive Tierprofil vorgesehen.'),
    (20, 7, 'Ruhiger Haushalt ist fuer dieses fiktive Tierprofil vorgesehen.');

-- Interessent 7 lehnt den gesicherten Balkon ab (balkon_gesichert = 0, siehe oben), Interessent 9
-- lehnt Training ab (training_bereit = 0) - seit der Abloesung der direkten Spalten-Kriterien
-- 'Erforderlicher gesicherter Balkon'/'Notwendiges Training' (siehe team/decisions.md P2-7) ist
-- diese Bestaetigung die einzige Quelle fuer den Ausschluss; die Spalten balkon_gesichert/
-- training_bereit selbst fliessen in keine Score-Kategorie ein (anders als medizin_bereit/
-- tierarzt_bereit, die weiterhin in "Gesundheit" zaehlen).
INSERT INTO interessent_beduerfnis (interessent_id, beduerfnis_id, bestaetigt) VALUES
    (1, 1, 1), (2, 2, 1), (3, 3, 1), (4, 4, 1), (5, 5, 1),
    (7, 2, 0), (9, 4, 0),
    (17, 6, 1), (16, 7, 1), (18, 8, 1), (19, 6, 1), (20, 7, 1);

INSERT INTO merkliste (interessent_id, tier_id) VALUES
    (1, 1), (2, 2), (3, 3), (4, 4), (5, 5);

INSERT INTO bewerbung (id, interessent_id, tier_id) VALUES
    (1, 1, 1), (2, 2, 2), (3, 3, 3), (4, 4, 4), (5, 5, 5);

INSERT INTO termin (id, bewerbung_id, mitarbeiter_id, zeitpunkt, art) VALUES
    (1, 1, 1, '2026-12-01 14:00:00', 'kennenlernen'),
    (2, 2, 2, '2026-12-01 14:00:00', 'kennenlernen'),
    (3, 3, 3, '2026-12-01 14:00:00', 'kennenlernen'),
    (4, 4, 4, '2026-12-01 14:00:00', 'kennenlernen'),
    (5, 5, 5, '2026-12-01 14:00:00', 'kennenlernen');

-- Zusatzangaben fuer die Tiere: Groesse, Pflegeaufwand und ob sie mit Kleintieren klarkommen.
UPDATE tier SET groesse_id = 2, pflegeaufwand_id = 2, kleintiere_ok = 1 WHERE id IN (1, 6, 11);
UPDATE tier SET groesse_id = 3, pflegeaufwand_id = 2, kleintiere_ok = 0 WHERE id = 16;
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 1, kleintiere_ok = 0 WHERE id IN (2, 7, 12, 17);
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 2, kleintiere_ok = 1 WHERE id IN (3, 8, 13, 4, 9, 14, 19);
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 3, kleintiere_ok = 1 WHERE id = 18;
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 1, kleintiere_ok = 1 WHERE id IN (5, 10, 15, 20);

-- Gesundheit: belastende Merkmale (ID 1-5) zaehlen im Matching, Impfung und Kastration (6, 7) nicht.
-- Bei Tier 19 ist das Merkmal bewusst unbestaetigt und bleibt deshalb ohne Wirkung.
INSERT INTO tier_gesundheit (tier_id, gesundheitsmerkmal_id, bestaetigt, geprueft_am, hinweis) VALUES
    (1, 4, 1, '2026-01-15', 'Fiktive Dauermedikation, taeglich zu geben.'),
    (5, 6, 1, '2026-02-01', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (16, 6, 1, '2026-02-01', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (16, 7, 1, '2026-02-01', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (17, 1, 1, '2026-03-10', 'Fiktive chronische Erkrankung mit regelmaessiger Kontrolle.'),
    (18, 3, 1, '2026-03-10', 'Fiktive Gelenkprobleme, ruhige Haltung noetig.'),
    (19, 2, 0, '2026-03-10', 'Allergieverdacht, noch nicht bestaetigt.');

-- Zusatzangaben fuer die Interessenten.
UPDATE interessent
SET wohnform_id = 2, balkon = 0, balkon_gesichert = 0, haushaltsgroesse = 2,
    kleintiere_vorhanden = 0, arbeitsmodell_id = 3, wunschalter_min = 1, wunschalter_max = 10,
    training_bereit = 1, tierarzt_bereit = 1, max_pflegeaufwand_id = 3
WHERE id BETWEEN 1 AND 15;

UPDATE interessent SET balkon = 1, balkon_gesichert = 1 WHERE id IN (2, 12);
UPDATE interessent SET balkon = 1, balkon_gesichert = 0 WHERE id = 7;
UPDATE interessent SET training_bereit = 0 WHERE id = 9;

UPDATE interessent
SET wohnform_id = 1, balkon = 1, balkon_gesichert = 1, haushaltsgroesse = 1,
    kleintiere_vorhanden = 1, arbeitsmodell_id = 1, wunschalter_min = 0, wunschalter_max = 8,
    training_bereit = 0, tierarzt_bereit = 1, max_pflegeaufwand_id = 2
WHERE id = 16;

-- Profil 17 sucht nur in Berlin (Suchzone 1); schliesst Brandenburg-Standorte hart aus (siehe ENTWICKLUNG.md Abschnitt 6).
UPDATE interessent
SET wohnform_id = 2, balkon = 0, balkon_gesichert = 0, haushaltsgroesse = 4,
    kleintiere_vorhanden = 0, arbeitsmodell_id = 2, wunschalter_min = 1, wunschalter_max = 12,
    training_bereit = 1, tierarzt_bereit = 1, max_pflegeaufwand_id = 3, max_suchzone_id = 1
WHERE id = 17;

UPDATE interessent
SET wohnform_id = 1, balkon = 1, balkon_gesichert = 0, haushaltsgroesse = 1,
    kleintiere_vorhanden = 1, arbeitsmodell_id = 1, wunschalter_min = 0, wunschalter_max = 6,
    training_bereit = 1, tierarzt_bereit = 1, max_pflegeaufwand_id = 2
WHERE id = 18;

UPDATE interessent
SET wohnform_id = 2, balkon = 0, balkon_gesichert = 0, haushaltsgroesse = 2,
    kleintiere_vorhanden = 0, arbeitsmodell_id = 4, wunschalter_min = 0, wunschalter_max = 15,
    training_bereit = 1, tierarzt_bereit = 1, max_pflegeaufwand_id = 3
WHERE id = 19;

UPDATE interessent
SET wohnform_id = 1, balkon = 1, balkon_gesichert = 1, haushaltsgroesse = 1,
    kleintiere_vorhanden = 0, arbeitsmodell_id = 1,
    training_bereit = 0, tierarzt_bereit = 0, max_pflegeaufwand_id = 1
WHERE id = 20;

-- Profil 13 hat absichtlich keine Erfahrung eingetragen, damit man eine offene Pruefung sieht.
INSERT INTO interessent_tiererfahrung (interessent_id, tierart_id, erfahrungslevel) VALUES
    (1, 1, 3), (2, 2, 3), (3, 3, 3), (4, 4, 3), (5, 5, 3),
    (6, 1, 3), (7, 2, 3), (8, 3, 3), (9, 4, 3), (10, 5, 3),
    (11, 1, 3), (12, 2, 3), (14, 4, 3), (15, 5, 3),
    (16, 2, 2), (16, 3, 2), (17, 1, 4), (17, 3, 2),
    (18, 4, 1), (18, 5, 1), (19, 1, 2), (19, 2, 3),
    (20, 3, 0), (20, 4, 1);

INSERT INTO interessent_groesse (interessent_id, groesse_id) VALUES
    (1, 2), (16, 1), (17, 2), (17, 3);

INSERT INTO interessent_standort (interessent_id, standort_id) VALUES
    (17, 1);


-- Demodaten-Erweiterung (Meeting-Feedback Phase 5, P5.2): 80 zusaetzliche Tiere (ids 21-100),
-- 16 je Tierart (Hund/Katze/Kaninchen/Meerschweinchen/Vogel), verteilt auf deutlich mehr der
-- oben bereits recherchierten Standorte. Vier Tiere darunter (21, 37, 53, 69+70) sind bewusst
-- als P5.3-Demonstrationspaare konstruiert, siehe team/tasks.md P5.3-Zeile fuer die genaue
-- erwartete Einordnung (sehr gut/mittel/Grenzfall/harter Ausschluss).

-- Fuenf weitere Demo-Mitarbeiterkonten (analog "Demo-Team N"), damit die neu genutzten
-- Standorte auch UI-seitig als "eigener Standort" eines Mitarbeiters testbar sind (P0.2-
-- Standortberechtigung), nicht nur per Admin-Bypass erreichbar sind wie der Rest dieser Datei.
INSERT INTO mitarbeiter (id, standort_id, name, email) VALUES
    (6, 6, 'Demo-Team 6', 'team6@example.org'),
    (7, 14, 'Demo-Team 7', 'team7@example.org'),
    (8, 16, 'Demo-Team 8', 'team8@example.org'),
    (9, 20, 'Demo-Team 9', 'team9@example.org'),
    (10, 26, 'Demo-Team 10', 'team10@example.org');

SET @pm_ist_admin = 1;

-- Merge-Nachbearbeitung (P6-1, Database & Matching Specialist): rasse_id wurde in
-- 02_profil_ergaenzungen/01_tierprofile_ergaenzen.sql auf NOT NULL umgestellt, nachdem dieser
-- Block hier bereits ohne rasse_id-Spalte geschrieben war (Rasse wird unten gezielt per UPDATE je
-- Tier gesetzt). Rasse_id hier uebergangsweise wieder NULL-faehig machen, damit dieser INSERT
-- unveraendert funktioniert; direkt nach dem Rasse-UPDATE-Block wird NOT NULL wiederhergestellt,
-- bevor irgendeine andere Datei/Rolle sich auf die Pflichtangabe verlassen koennte.
-- QA-Fund: ein blosses MODIFY COLUMN scheitert mit ERROR 1832, weil rasse_id Teil der
-- zusammengesetzten FK fk_tier_rasse ist (InnoDB-Einschraenkung, unabhaengig vom ALGORITHM).
-- Workaround: FK kurzzeitig entfernen und danach identisch wieder anlegen.
ALTER TABLE tier DROP FOREIGN KEY fk_tier_rasse;
ALTER TABLE tier MODIFY COLUMN rasse_id INT NULL;

INSERT INTO tier
(id, standort_id, tierart_id, name, geburtsdatum, geburt_geschaetzt, geschlecht,
 gewicht_kg, beschreibung, aktivitaet, min_wohnflaeche, garten_noetig,
 treppen_vermeiden, kinder_ok, hund_ok, katze_ok, min_zeit, max_allein,
 min_erfahrung, monatskosten, medizin_noetig)
VALUES
(21, 1, 1, 'Rex', '2022-06-01', 0, 'maennlich', 22, 'Fiktiver, unkomplizierter Familienhund ohne besondere Anforderungen.', 1, 20, 0, 0, 1, 1, 1, 2, 10, 0, 100, 0),
(22, 14, 1, 'Balu2', '2024-05-15', 0, 'unbekannt', 13.35, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 2, 30, 0, 0, 1, 1, 1, 1, 8, 0, 200, 0),
(23, 20, 1, 'Lasse', '2023-05-15', 1, 'maennlich', 15.57, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 2, 25, 0, 0, 1, 1, 1, 1, 3, 2, 80, 0),
(24, 23, 1, 'Finn', '2022-08-15', 1, 'weiblich', 5.56, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 2, 45, 0, 0, 0, 1, 1, 2, 3, 2, 120, 0),
(25, 25, 1, 'Jack', '2022-01-15', 1, 'maennlich', 32.66, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 1, 20, 0, 0, 0, 0, 1, 2, 6, 1, 80, 0),
(26, 18, 1, 'Buddy', '2014-04-15', 1, 'maennlich', 11.46, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 2, 70, 1, 1, 1, 1, 1, 1, 3, 0, 250, 0),
(27, 4, 1, 'Sam', '2019-06-15', 0, 'maennlich', 18.78, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 4, 30, 0, 0, 0, 1, 1, 2, 8, 0, 200, 0),
(28, 7, 1, 'Rocky', '2019-01-15', 1, 'weiblich', 5.97, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 5, 20, 0, 1, 1, 1, 1, 3, 3, 3, 100, 0),
(29, 9, 1, 'Teddy2', '2015-09-15', 1, 'weiblich', 12.43, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 1, 45, 0, 1, 1, 1, 0, 2, 8, 0, 80, 0),
(30, 11, 1, 'Nero', '2021-07-15', 1, 'maennlich', 10.47, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 1, 50, 0, 1, 1, 1, 1, 3, 6, 2, 250, 0),
(31, 13, 1, 'Max2', '2025-02-15', 1, 'unbekannt', 7.33, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 5, 20, 0, 0, 0, 0, 1, 2, 4, 2, 150, 0),
(32, 17, 1, 'Benno', '2016-05-15', 0, 'weiblich', 14.09, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 1, 75, 0, 0, 0, 1, 1, 2, 3, 0, 200, 0),
(33, 21, 1, 'Theo', '2014-05-15', 1, 'weiblich', 25.06, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 4, 75, 0, 0, 1, 1, 1, 2, 4, 1, 100, 0),
(34, 22, 1, 'Elvis', '2025-04-15', 0, 'maennlich', 13.69, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 4, 75, 1, 1, 0, 1, 0, 1, 8, 1, 250, 0),
(35, 30, 1, 'Cooper', '2021-05-15', 0, 'weiblich', 25.57, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 3, 20, 0, 0, 1, 1, 1, 2, 4, 1, 100, 0),
(36, 31, 1, 'Amigo', '2025-11-15', 1, 'weiblich', 27.19, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart hund.', 1, 55, 0, 0, 0, 0, 0, 3, 8, 0, 100, 0),
(37, 6, 2, 'Mira', '2017-11-15', 1, 'weiblich', 4.2, 'Fiktive aeltere Katze mit Allergie, braucht einen ruhigen Zweitplatz.', 4, 40, 0, 0, 1, 1, 1, 4, 6, 2, 150, 0),
(38, 8, 2, 'Kessy', '2025-12-15', 1, 'weiblich', 3.3, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 4, 30, 0, 0, 1, 1, 0, 1, 8, 0, 80, 0),
(39, 12, 2, 'Simba', '2019-05-15', 1, 'maennlich', 4.25, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 5, 30, 0, 1, 0, 1, 0, 1, 8, 0, 120, 0),
(40, 19, 2, 'Loki', '2020-02-15', 1, 'maennlich', 3.8, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 3, 25, 0, 0, 0, 1, 1, 2, 10, 0, 100, 0),
(41, 24, 2, 'Pixel', '2023-02-15', 1, 'weiblich', 3.64, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 5, 25, 0, 1, 1, 0, 1, 1, 8, 0, 80, 0),
(42, 27, 2, 'Zora', '2026-08-15', 0, 'maennlich', 3.38, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 5, 40, 0, 0, 1, 0, 1, 1, 6, 2, 80, 0),
(43, 18, 2, 'Felix2', '2017-02-15', 1, 'weiblich', 5.86, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 3, 40, 0, 0, 1, 0, 1, 1, 10, 0, 100, 0),
(44, 7, 2, 'Smilla', '2017-10-15', 1, 'unbekannt', 6.28, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 1, 45, 0, 0, 0, 1, 0, 0, 8, 1, 120, 0),
(45, 9, 2, 'Gizmo', '2023-03-15', 1, 'weiblich', 6.42, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 5, 30, 0, 0, 1, 1, 1, 0, 6, 2, 80, 0),
(46, 11, 2, 'Yuma', '2015-03-15', 0, 'maennlich', 3.4, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 1, 25, 0, 0, 1, 1, 0, 1, 8, 0, 80, 0),
(47, 13, 2, 'Nemo2', '2014-05-15', 0, 'maennlich', 4.8, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 4, 40, 0, 0, 1, 1, 0, 0, 8, 0, 100, 0),
(48, 17, 2, 'Frieda', '2019-01-15', 1, 'maennlich', 5.33, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 4, 30, 0, 0, 1, 0, 1, 2, 10, 2, 100, 0),
(49, 21, 2, 'Jonny', '2021-03-15', 1, 'maennlich', 6.02, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 3, 25, 0, 0, 1, 1, 0, 0, 8, 2, 120, 0),
(50, 22, 2, 'Stella', '2015-06-15', 1, 'maennlich', 6.49, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 5, 30, 0, 0, 1, 1, 0, 2, 8, 1, 100, 0),
(51, 33, 2, 'Moritz', '2024-08-15', 0, 'maennlich', 3.41, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 2, 25, 0, 0, 1, 1, 0, 1, 8, 0, 60, 0),
(52, 34, 2, 'Yoda', '2024-04-15', 0, 'maennlich', 4.47, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart katze.', 5, 25, 0, 1, 0, 1, 0, 1, 8, 0, 80, 0),
(53, 26, 3, 'Hoppel', '2023-02-01', 1, 'unbekannt', 2.1, 'Fiktives Kaninchen mit Handling-Bedarf, braucht erfahrene Halter.', 3, 20, 0, 0, 1, 1, 1, 1, 10, 4, 50, 0),
(54, 1, 3, 'Fluse', '2018-11-15', 0, 'weiblich', 3.26, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 3, 15, 0, 1, 1, 1, 1, 1, 6, 1, 40, 0),
(55, 2, 3, 'Karotte', '2018-03-15', 0, 'maennlich', 1.58, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 2, 20, 0, 1, 1, 0, 1, 1, 6, 0, 40, 0),
(56, 3, 3, 'Pummel', '2022-02-15', 1, 'maennlich', 3.19, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 1, 15, 0, 0, 0, 1, 1, 1, 10, 0, 60, 0),
(57, 5, 3, 'Hasi', '2023-04-15', 1, 'weiblich', 4.03, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 3, 30, 0, 0, 1, 1, 1, 2, 8, 1, 70, 0),
(58, 7, 3, 'Nibbles', '2022-01-15', 0, 'weiblich', 2.08, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 2, 25, 0, 1, 1, 0, 0, 1, 10, 2, 40, 0),
(59, 9, 3, 'Schnuffel', '2021-06-15', 1, 'maennlich', 2.88, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 3, 30, 0, 0, 1, 0, 1, 1, 8, 1, 70, 0),
(60, 11, 3, 'Muemmel', '2020-06-15', 1, 'unbekannt', 2.82, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 2, 30, 0, 0, 1, 1, 1, 2, 8, 1, 60, 0),
(61, 13, 3, 'Peter2', '2019-09-15', 1, 'weiblich', 2.83, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 1, 20, 0, 0, 1, 1, 1, 2, 10, 1, 40, 0),
(62, 17, 3, 'Benny2', '2025-11-15', 1, 'unbekannt', 4.04, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 4, 25, 0, 0, 1, 1, 1, 2, 10, 2, 40, 0),
(63, 21, 3, 'Keks2', '2018-04-15', 0, 'maennlich', 2.38, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 4, 20, 0, 1, 1, 0, 1, 1, 10, 2, 50, 0),
(64, 22, 3, 'Flummi', '2023-09-15', 1, 'unbekannt', 1.72, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 4, 25, 0, 0, 1, 0, 0, 2, 8, 2, 60, 0),
(65, 30, 3, 'Pucki', '2019-06-15', 1, 'weiblich', 4.21, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 4, 25, 0, 0, 1, 1, 0, 1, 10, 1, 50, 0),
(66, 31, 3, 'Juma', '2023-08-15', 1, 'unbekannt', 2.57, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 2, 20, 0, 0, 0, 1, 0, 2, 8, 1, 50, 0),
(67, 32, 3, 'Krick', '2022-11-15', 0, 'maennlich', 1.25, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 5, 15, 0, 0, 0, 1, 1, 1, 8, 1, 70, 0),
(68, 35, 3, 'Spotti', '2025-04-15', 0, 'weiblich', 2.2, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart kaninchen.', 4, 15, 0, 0, 1, 0, 0, 1, 6, 1, 70, 0),
(69, 16, 4, 'Keks', '2024-09-01', 1, 'weiblich', 0.9, 'Fiktives, genuegsames Meerschweinchen.', 2, 20, 0, 0, 1, 1, 1, 3, 8, 1, 80, 0),
(70, 16, 4, 'Kruemel', '2024-09-01', 1, 'maennlich', 0.9, 'Fiktives Meerschweinchen, braucht etwas haeufiger Gesellschaft als Keks.', 2, 20, 0, 0, 1, 1, 1, 3, 7.5, 1, 80, 0),
(71, 26, 4, 'Erdnuss', '2022-01-15', 1, 'weiblich', 1.47, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 1, 20, 0, 1, 1, 0, 0, 1, 12, 1, 40, 0),
(72, 1, 4, 'Flecki', '2020-11-15', 0, 'unbekannt', 0.89, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 2, 15, 0, 0, 1, 1, 1, 1, 12, 0, 40, 0),
(73, 2, 4, 'Wuschel', '2025-05-15', 1, 'maennlich', 1.17, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 1, 15, 0, 1, 1, 0, 1, 1, 10, 1, 50, 0),
(74, 3, 4, 'Moehrle', '2022-01-15', 0, 'weiblich', 0.99, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 2, 10, 0, 0, 1, 1, 1, 1, 10, 1, 50, 0),
(75, 5, 4, 'Pepsi', '2021-12-15', 0, 'maennlich', 1.01, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 4, 15, 0, 0, 1, 1, 1, 1, 12, 0, 40, 0),
(76, 9, 4, 'Nussi2', '2026-02-15', 1, 'unbekannt', 1.21, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 1, 15, 0, 1, 1, 1, 1, 1, 12, 0, 50, 0),
(77, 11, 4, 'Pummelchen', '2022-03-15', 1, 'unbekannt', 1.25, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 5, 10, 0, 1, 1, 0, 0, 2, 12, 1, 40, 1),
(78, 13, 4, 'Speedy', '2025-01-15', 1, 'maennlich', 1.35, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 5, 20, 0, 0, 1, 1, 1, 1, 8, 0, 30, 0),
(79, 17, 4, 'Fiete', '2020-06-15', 1, 'unbekannt', 1.3, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 1, 10, 0, 0, 0, 0, 0, 1, 12, 0, 30, 0),
(80, 21, 4, 'Moppel', '2025-12-15', 1, 'unbekannt', 0.74, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 1, 15, 0, 0, 1, 1, 1, 1, 10, 1, 40, 0),
(81, 22, 4, 'Pfeffer', '2021-02-15', 0, 'maennlich', 1.48, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 3, 10, 0, 0, 1, 1, 0, 1, 8, 0, 50, 0),
(82, 30, 4, 'Zimt', '2024-11-15', 1, 'maennlich', 1.12, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 5, 20, 0, 0, 1, 0, 1, 1, 12, 1, 50, 0),
(83, 31, 4, 'Keksi', '2026-02-15', 1, 'maennlich', 0.77, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 1, 20, 0, 0, 0, 0, 1, 2, 12, 0, 40, 1),
(84, 33, 4, 'Minzi', '2025-11-15', 1, 'unbekannt', 0.86, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart meerschwein.', 2, 20, 0, 0, 1, 0, 1, 1, 10, 1, 50, 0),
(85, 1, 5, 'Pipo', '2013-11-15', 0, 'maennlich', 0.11, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 2, 15, 0, 0, 1, 0, 0, 1, 12, 0, 30, 0),
(86, 2, 5, 'Hansi', '2016-05-15', 0, 'weiblich', 1.0, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 2, 15, 0, 0, 1, 1, 1, 0, 6, 2, 60, 0),
(87, 3, 5, 'Kiwi2', '2020-09-15', 1, 'maennlich', 0.26, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 2, 15, 0, 0, 1, 1, 1, 0, 10, 2, 80, 0),
(88, 5, 5, 'Lori', '2015-09-15', 0, 'maennlich', 0.11, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 2, 15, 0, 0, 1, 1, 1, 1, 8, 1, 30, 0),
(89, 7, 5, 'Sunny', '2012-11-15', 1, 'weiblich', 0.16, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 3, 20, 0, 0, 1, 1, 1, 0, 12, 1, 30, 0),
(90, 9, 5, 'Rio2', '2025-05-15', 0, 'maennlich', 0.61, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 1, 20, 0, 0, 1, 1, 1, 0, 10, 1, 30, 0),
(91, 11, 5, 'Blue', '2025-10-15', 1, 'maennlich', 0.98, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 3, 15, 0, 0, 1, 1, 1, 0, 10, 0, 30, 0),
(92, 13, 5, 'Fiete2', '2022-06-15', 0, 'maennlich', 0.94, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 5, 20, 0, 0, 0, 1, 1, 1, 10, 0, 40, 0),
(93, 17, 5, 'Picco', '2021-01-15', 0, 'unbekannt', 0.44, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 4, 20, 0, 0, 1, 1, 0, 1, 10, 0, 30, 0),
(94, 21, 5, 'Mango', '2025-07-15', 0, 'unbekannt', 0.65, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 3, 10, 0, 1, 0, 1, 1, 0, 12, 0, 40, 0),
(95, 22, 5, 'Kolibri', '2018-04-15', 1, 'unbekannt', 0.3, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 1, 20, 0, 0, 1, 0, 0, 0, 12, 2, 80, 0),
(96, 30, 5, 'Pauli', '2024-11-15', 1, 'maennlich', 0.68, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 1, 15, 0, 1, 1, 1, 0, 0, 8, 1, 40, 0),
(97, 31, 5, 'Nemo3', '2015-07-15', 1, 'maennlich', 0.83, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 1, 15, 0, 0, 1, 0, 0, 1, 6, 1, 80, 0),
(98, 32, 5, 'Toffee', '2023-04-15', 1, 'unbekannt', 0.25, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 5, 10, 0, 1, 1, 1, 1, 1, 8, 2, 60, 0),
(99, 34, 5, 'Felix3', '2026-02-15', 0, 'weiblich', 0.95, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 5, 20, 0, 0, 1, 1, 0, 0, 12, 2, 30, 0),
(100, 37, 5, 'Cora', '2020-01-15', 1, 'maennlich', 0.74, 'Fiktives Tierprofil (Demodaten-Erweiterung), Tierart vogel.', 3, 10, 0, 0, 1, 1, 1, 1, 6, 1, 40, 0);

-- Groesse, Pflegeaufwand und Kleintiervertraeglichkeit, gruppiert nach gleicher Kombination.
UPDATE tier SET groesse_id = 2, pflegeaufwand_id = 1, kleintiere_ok = 1 WHERE id IN (21);
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 1, kleintiere_ok = 1 WHERE id IN (22, 23, 27, 35, 49, 51, 53, 55, 58, 60, 62, 68, 69, 70, 72, 76, 77, 79, 81, 82, 88, 91, 97);
UPDATE tier SET groesse_id = 2, pflegeaufwand_id = 1, kleintiere_ok = 0 WHERE id IN (24, 29, 30);
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 2, kleintiere_ok = 0 WHERE id IN (25, 28, 41, 61, 66);
UPDATE tier SET groesse_id = 3, pflegeaufwand_id = 2, kleintiere_ok = 1 WHERE id IN (26);
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 2, kleintiere_ok = 1 WHERE id IN (31, 45, 46, 48, 54, 56, 57, 64, 80, 90, 93, 99);
UPDATE tier SET groesse_id = 3, pflegeaufwand_id = 1, kleintiere_ok = 1 WHERE id IN (32);
UPDATE tier SET groesse_id = 3, pflegeaufwand_id = 1, kleintiere_ok = 0 WHERE id IN (33, 34);
UPDATE tier SET groesse_id = 2, pflegeaufwand_id = 2, kleintiere_ok = 1 WHERE id IN (36, 37, 43, 92, 100);
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 3, kleintiere_ok = 1 WHERE id IN (38, 52, 63, 67, 74, 78, 86, 94, 95, 96, 98);
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 1, kleintiere_ok = 0 WHERE id IN (39, 50, 59, 65, 71, 75, 87);
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 3, kleintiere_ok = 0 WHERE id IN (40, 73, 83, 84, 85);
UPDATE tier SET groesse_id = 2, pflegeaufwand_id = 2, kleintiere_ok = 0 WHERE id IN (42, 47);
UPDATE tier SET groesse_id = 2, pflegeaufwand_id = 3, kleintiere_ok = 1 WHERE id IN (44);
UPDATE tier SET groesse_id = 2, pflegeaufwand_id = 3, kleintiere_ok = 0 WHERE id IN (89);

-- Rassen aus dem neuen Katalog (tier_rasse), gruppiert nach Rasse.
UPDATE tier SET rasse_id = 1 WHERE id IN (30, 32, 33);
UPDATE tier SET rasse_id = 2 WHERE id IN (21);
UPDATE tier SET rasse_id = 4 WHERE id IN (24, 27);
UPDATE tier SET rasse_id = 6 WHERE id IN (29);
UPDATE tier SET rasse_id = 7 WHERE id IN (35);
UPDATE tier SET rasse_id = 8 WHERE id IN (23, 36);
UPDATE tier SET rasse_id = 9 WHERE id IN (31);
UPDATE tier SET rasse_id = 10 WHERE id IN (26, 28);
UPDATE tier SET rasse_id = 11 WHERE id IN (34);
UPDATE tier SET rasse_id = 12 WHERE id IN (25);
UPDATE tier SET rasse_id = 13 WHERE id IN (22);
UPDATE tier SET rasse_id = 14 WHERE id IN (49, 50);
UPDATE tier SET rasse_id = 16 WHERE id IN (39);
UPDATE tier SET rasse_id = 17 WHERE id IN (37, 46);
UPDATE tier SET rasse_id = 18 WHERE id IN (43);
UPDATE tier SET rasse_id = 20 WHERE id IN (47);
UPDATE tier SET rasse_id = 21 WHERE id IN (45, 48);
UPDATE tier SET rasse_id = 22 WHERE id IN (40, 44, 51, 52);
UPDATE tier SET rasse_id = 23 WHERE id IN (38, 42);
UPDATE tier SET rasse_id = 24 WHERE id IN (41);
UPDATE tier SET rasse_id = 25 WHERE id IN (53, 56, 63);
UPDATE tier SET rasse_id = 26 WHERE id IN (57, 65);
UPDATE tier SET rasse_id = 27 WHERE id IN (58, 62, 68);
UPDATE tier SET rasse_id = 28 WHERE id IN (61);
UPDATE tier SET rasse_id = 29 WHERE id IN (60, 67);
UPDATE tier SET rasse_id = 30 WHERE id IN (55, 64);
UPDATE tier SET rasse_id = 32 WHERE id IN (59);
UPDATE tier SET rasse_id = 33 WHERE id IN (54, 66);
UPDATE tier SET rasse_id = 34 WHERE id IN (69, 70, 72, 75, 79, 80, 81, 84);
UPDATE tier SET rasse_id = 35 WHERE id IN (74);
UPDATE tier SET rasse_id = 36 WHERE id IN (76);
UPDATE tier SET rasse_id = 37 WHERE id IN (78, 83);
UPDATE tier SET rasse_id = 39 WHERE id IN (77);
UPDATE tier SET rasse_id = 40 WHERE id IN (71, 73, 82);
UPDATE tier SET rasse_id = 42 WHERE id IN (85, 90, 94, 98);
UPDATE tier SET rasse_id = 43 WHERE id IN (93);
UPDATE tier SET rasse_id = 44 WHERE id IN (89, 99);
UPDATE tier SET rasse_id = 45 WHERE id IN (86, 87, 97);
UPDATE tier SET rasse_id = 48 WHERE id IN (88);
UPDATE tier SET rasse_id = 49 WHERE id IN (92, 100);
UPDATE tier SET rasse_id = 50 WHERE id IN (91, 95, 96);

-- Alle Tiere haben jetzt wieder eine rasse_id (siehe ALTER TABLE-Kommentar oben) - Pflichtfeld
-- (AP7) wiederhergestellt, bevor weitere Dateien/Rollen sich darauf verlassen. FK zusammen mit
-- MODIFY wiederherstellen (siehe QA-Fund oben), unveraendert identisch zur urspruenglichen
-- Definition in 02_profil_ergaenzungen/01_tierprofile_ergaenzen.sql.
ALTER TABLE tier MODIFY COLUMN rasse_id INT NOT NULL;
ALTER TABLE tier
    ADD CONSTRAINT fk_tier_rasse FOREIGN KEY (rasse_id, tierart_id) REFERENCES tier_rasse(id, tierart_id);

INSERT INTO tier_charakter (tier_id, charakter_id) VALUES
    (21, 1),
    (22, 4),
    (22, 2),
    (23, 5),
    (24, 6),
    (24, 2),
    (25, 2),
    (26, 6),
    (27, 7),
    (27, 5),
    (28, 6),
    (28, 2),
    (29, 4),
    (29, 2),
    (30, 5),
    (31, 4),
    (32, 6),
    (33, 5),
    (33, 1),
    (34, 6),
    (35, 5),
    (35, 2),
    (36, 7),
    (36, 6),
    (37, 1),
    (38, 1),
    (39, 3),
    (39, 5),
    (40, 4),
    (41, 6),
    (42, 7),
    (43, 4),
    (44, 3),
    (45, 7),
    (46, 5),
    (46, 6),
    (47, 5),
    (48, 1),
    (49, 4),
    (50, 4),
    (50, 3),
    (51, 4),
    (52, 7),
    (53, 5),
    (54, 6),
    (55, 4),
    (55, 3),
    (56, 4),
    (56, 6),
    (57, 7),
    (57, 5),
    (58, 7),
    (59, 7),
    (60, 1),
    (61, 4),
    (62, 6),
    (62, 1),
    (63, 6),
    (64, 3),
    (64, 1),
    (65, 7),
    (66, 2),
    (67, 1),
    (67, 6),
    (68, 5),
    (69, 1),
    (70, 1),
    (71, 5),
    (71, 1),
    (72, 7),
    (73, 1),
    (74, 1),
    (74, 6),
    (75, 1),
    (76, 3),
    (77, 4),
    (77, 1),
    (78, 7),
    (79, 4),
    (79, 2),
    (80, 4),
    (80, 6),
    (81, 3),
    (82, 7),
    (83, 4),
    (83, 5),
    (84, 6),
    (84, 3),
    (85, 4),
    (85, 5),
    (86, 4),
    (86, 1),
    (87, 1),
    (88, 4),
    (89, 2),
    (90, 5),
    (90, 7),
    (91, 4),
    (91, 6),
    (92, 4),
    (92, 7),
    (93, 7),
    (93, 3),
    (94, 3),
    (95, 1),
    (96, 2),
    (96, 5),
    (97, 5),
    (98, 5),
    (98, 6),
    (99, 1),
    (99, 2),
    (100, 7);

INSERT INTO tier_beduerfnis (tier_id, beduerfnis_id, hinweis) VALUES
    (24, 7, 'Ruhiger Haushalt ist fuer dieses fiktive Tierprofil vorgesehen.'),
    (33, 4, 'Fiktiver Trainingsbedarf vor der Vermittlung.'),
    (38, 5, 'Fiktiver Bedarf an Spezialfutter.'),
    (71, 6, 'Taeglicher Auslauf ist fuer dieses fiktive Tierprofil vorgesehen.'),
    (77, 1, 'Fiktive taegliche Medikamentengabe, siehe Gesundheitseintrag.'),
    (79, 4, 'Fiktiver Trainingsbedarf vor der Vermittlung.'),
    (83, 1, 'Fiktive taegliche Medikamentengabe, siehe Gesundheitseintrag.'),
    (84, 2, 'Fiktiver gesicherter Balkon erforderlich (Ausbruchsgefahr).'),
    (95, 2, 'Fiktiver gesicherter Balkon erforderlich (Ausbruchsgefahr).');

INSERT INTO tier_gesundheit (tier_id, gesundheitsmerkmal_id, bestaetigt, geprueft_am, hinweis) VALUES
    (25, 3, 0, '2026-03-01', 'Fiktive Gelenkprobleme, ruhige Haltung empfohlen. (noch nicht bestaetigt)'),
    (27, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (30, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (33, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (35, 3, 1, '2026-03-01', 'Fiktive Gelenkprobleme, ruhige Haltung empfohlen.'),
    (36, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (37, 2, 1, '2026-04-01', 'Fiktive Futterallergie, Spezialfutter empfohlen.'),
    (38, 3, 1, '2026-03-01', 'Fiktive Gelenkprobleme, ruhige Haltung empfohlen.'),
    (38, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (41, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (42, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (44, 3, 1, '2026-03-01', 'Fiktive Gelenkprobleme, ruhige Haltung empfohlen.'),
    (46, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (47, 5, 1, '2026-03-01', 'Fiktive leichte Behinderung, keine besonderen Einschraenkungen im Alltag.'),
    (47, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (51, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (52, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (55, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (55, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (57, 3, 1, '2026-03-01', 'Fiktive Gelenkprobleme, ruhige Haltung empfohlen.'),
    (58, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (59, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (62, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (63, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (64, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (65, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (66, 5, 0, '2026-03-01', 'Fiktive leichte Behinderung, keine besonderen Einschraenkungen im Alltag. (noch nicht bestaetigt)'),
    (68, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (71, 2, 0, '2026-03-01', 'Fiktive Allergie, Ausloeser im individuellen Hinweis dokumentiert. (noch nicht bestaetigt)'),
    (72, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (73, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (75, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (77, 4, 1, '2026-02-01', 'Fiktive Dauermedikation, taeglich zu geben.'),
    (77, 2, 1, '2026-03-01', 'Fiktive Allergie, Ausloeser im individuellen Hinweis dokumentiert.'),
    (78, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (80, 1, 1, '2026-03-01', 'Fiktive chronische Erkrankung, regelmaessige Kontrolle noetig.'),
    (80, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (82, 1, 1, '2026-03-01', 'Fiktive chronische Erkrankung, regelmaessige Kontrolle noetig.'),
    (83, 4, 1, '2026-02-01', 'Fiktive Dauermedikation, taeglich zu geben.'),
    (85, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (86, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (87, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (88, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (89, 5, 1, '2026-03-01', 'Fiktive leichte Behinderung, keine besonderen Einschraenkungen im Alltag.'),
    (90, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (91, 5, 1, '2026-03-01', 'Fiktive leichte Behinderung, keine besonderen Einschraenkungen im Alltag.'),
    (91, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.'),
    (92, 5, 1, '2026-03-01', 'Fiktive leichte Behinderung, keine besonderen Einschraenkungen im Alltag.'),
    (96, 5, 1, '2026-03-01', 'Fiktive leichte Behinderung, keine besonderen Einschraenkungen im Alltag.'),
    (97, 1, 1, '2026-03-01', 'Fiktive chronische Erkrankung, regelmaessige Kontrolle noetig.'),
    (98, 7, 1, '2026-01-10', 'Kastration im fiktiven Tierprofil vermerkt.'),
    (99, 6, 1, '2026-01-10', 'Impfschutz laut fiktivem Impfpass vollstaendig.');

-- AP8 (context/CLAUDE_CODE_PRIORITAETEN.md herunterladen.md), ergaenzt nach dem Merge mit
-- feature/sql-tests-update (Database & Matching Specialist, P6-1): Reptil/Fisch (Tierart 6/7)
-- fehlten im obigen, bereits getesteten Bestand (IDs 1-100) komplett. IDs setzen bei 101 fort,
-- keine Kollision mit dem QA-Testfixture-Bereich ab 9001. Rasse aus dem in
-- 02_profil_ergaenzungen/01_tierprofile_ergaenzen.sql neu ergaenzten Katalog (IDs 51-58).
SET @pm_ist_admin = 1;

INSERT INTO tier
(id, standort_id, tierart_id, name, geburtsdatum, geburt_geschaetzt, geschlecht,
 gewicht_kg, beschreibung, aktivitaet, min_wohnflaeche, garten_noetig,
 treppen_vermeiden, kinder_ok, hund_ok, katze_ok, min_zeit, max_allein,
 min_erfahrung, monatskosten, medizin_noetig, rasse_id)
VALUES
-- Reptilien (Tierart 6) - mindestens Erfahrung gefordert, geringer Alleinzeitbedarf
(101, 6, 6, 'Spike', '2023-01-01', 1, 'maennlich', 0.4, 'Fiktive Bartagame, braucht Terrarium mit Waermelampe.', 2, 10, 0, 0, 0, 1, 1, 1, 16, 2, 55, 0, 52),
(102, 14, 6, 'Rango', '2020-06-06', 1, 'maennlich', 0.06, 'Fiktiver Leopardgecko.', 1, 8, 0, 0, 0, 1, 1, 1, 18, 2, 45, 0, 53),
(103, 20, 6, 'Draco', '2010-01-01', 1, 'unbekannt', 1.8, 'Fiktive Griechische Landschildkroete, langlebig.', 1, 12, 1, 0, 0, 1, 1, 1, 20, 3, 60, 0, 54),
(104, 27, 6, 'Pascal', '2024-08-08', 1, 'weiblich', 0.05, 'Fiktiver Jung-Leopardgecko.', 1, 8, 0, 0, 0, 1, 1, 1, 18, 2, 45, 0, 53),
(105, 31, 6, 'Yoshi', '2026-01-01', 1, 'maennlich', 0.3, 'Fiktive Jung-Bartagame.', 2, 10, 0, 0, 0, 1, 1, 1, 16, 2, 55, 0, 52),
(106, 9, 6, 'Smaug', '2005-05-05', 1, 'unbekannt', 2.1, 'Fiktive Griechische Landschildkroete, sehr langlebig.', 1, 12, 1, 0, 0, 1, 1, 1, 20, 3, 60, 0, 54),
(107, 16, 6, 'Ziggy', '2022-10-10', 1, 'unbekannt', 0.5, 'Fiktives Reptil unbekannter Art.', 1, 10, 0, 0, 0, 1, 1, 1, 18, 2, 50, 0, 51),
(108, 24, 6, 'Elliot', '2019-03-03', 1, 'maennlich', 0.45, 'Fiktive Bartagame.', 2, 10, 0, 0, 0, 1, 1, 1, 16, 2, 55, 0, 52),
-- Fische (Tierart 7) - sehr geringer Pflege-/Zeitaufwand
(109, 8, 7, 'Nemo', '2025-08-08', 1, 'unbekannt', 0.02, 'Fiktiver Guppy, braucht eingefahrenes Aquarium.', 1, 0, 0, 0, 1, 1, 1, 1, 22, 0, 25, 0, 57),
(110, 19, 7, 'Dory', '2026-06-01', 1, 'unbekannt', 0.03, 'Fiktiver Kampffisch, Jungtier.', 1, 0, 0, 0, 1, 1, 1, 1, 22, 0, 20, 0, 58),
(111, 25, 7, 'Bubbles', '2023-04-04', 1, 'unbekannt', 0.25, 'Fiktiver Goldfisch.', 1, 0, 0, 0, 1, 1, 1, 1, 22, 0, 30, 0, 56),
(112, 33, 7, 'Finn', '2024-09-09', 1, 'unbekannt', 0.02, 'Fiktiver Guppy.', 1, 0, 0, 0, 1, 1, 1, 1, 22, 0, 25, 0, 57),
(113, 4, 7, 'Splash', '2026-09-01', 1, 'unbekannt', 0.02, 'Fiktiver Kampffisch, sehr jung.', 1, 0, 0, 0, 1, 1, 1, 1, 22, 0, 20, 0, 58),
(114, 12, 7, 'Marlin', '2022-11-11', 1, 'unbekannt', 0.3, 'Fiktiver Goldfisch.', 1, 0, 0, 0, 1, 1, 1, 1, 22, 0, 30, 0, 56),
(115, 17, 7, 'Coral', '2025-02-02', 1, 'unbekannt', 0.02, 'Fiktiver Guppy.', 1, 0, 0, 0, 1, 1, 1, 1, 22, 0, 25, 0, 57),
(116, 22, 7, 'Nori', '2023-12-12', 1, 'unbekannt', 0.04, 'Fiktiver Fisch unbekannter Art.', 1, 0, 0, 0, 1, 1, 1, 1, 22, 0, 20, 0, 55);

INSERT INTO tier_charakter (tier_id, charakter_id) VALUES
    (101, 5), (102, 3), (103, 1), (104, 3), (105, 2), (106, 1), (107, 5), (108, 5),
    (109, 1), (110, 1), (111, 1), (112, 1), (113, 1), (114, 1), (115, 1), (116, 1);

-- AP4.2: Beispiel fuer Beduerfnis-ID 8 "Regelmaessige Pflege" (Katalog existierte schon, siehe
-- 01_grundlage/04_stammdaten_anlegen.sql) - fehlte im oben gemergten Bestand bislang als Beispiel.
INSERT INTO tier_beduerfnis (tier_id, beduerfnis_id, hinweis) VALUES
    (104, 8, 'Regelmaessige Pflege (Haeutungskontrolle) ist fuer dieses fiktive Tierprofil vorgesehen.');

-- AP6: Beispielhafte Verknuepfung der zwei neuen tierartspezifischen Gesundheitsmerkmale
-- (gilt_fuer_tierart_id, siehe 02_profil_ergaenzungen/01_tierprofile_ergaenzen.sql) mit je einem
-- Reptil/Fisch.
INSERT INTO tier_gesundheit (tier_id, gesundheitsmerkmal_id, bestaetigt, geprueft_am, hinweis) VALUES
    (104, 8, 1, '2026-09-15', 'Regelmaessige Haeutung beobachtet, unauffaellig.'),
    (111, 9, 1, '2026-08-01', 'Empfindlich auf Wasserwerte, woechentlicher Teilwasserwechsel noetig.');

UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 2, kleintiere_ok = 1 WHERE id IN (101, 102, 104, 105, 107, 108);
UPDATE tier SET groesse_id = 2, pflegeaufwand_id = 2, kleintiere_ok = 1 WHERE id IN (103, 106);
UPDATE tier SET groesse_id = 1, pflegeaufwand_id = 1, kleintiere_ok = 1 WHERE id BETWEEN 109 AND 116;

-- Bildverwaltung, volle Ueberarbeitung (docs/image-management-plan.md, Product-Owner-Freigabe
-- 2026-11-29, loest den vorigen P6-1-Punkt-3-Stand ab): tier.foto_url wird durch die Tabelle
-- tier_bild ersetzt (01_grundlage/03_tabellen_anlegen.sql). Von den 59 KI-generierten Demofotos
-- waren bisher 25 einem Tier zugeordnet (unten migriert, unveraendert), 34 lagen noch in
-- context/. Mit der jetzt vom Product Owner freigegebenen Rassenkatalog-Erweiterung (Gruppe C,
-- 02_profil_ergaenzungen/01_tierprofile_ergaenzen.sql:59-73) und ohne die bisherige 1:1-Regel
-- "jedes Foto nur einmal" sind davon 33 weitere zuordenbar (nur "Kornnatter.webp" bleibt mangels
-- eines weiteren, noch nicht abgebildeten Reptils unzugeordnet) - macht zusammen 58/116 Tiere
-- (50 %) mit Bild. Reihenfolge je Abschnitt: (1) rasse_id-Anpassungen an austauschbaren
-- Fuell-Tieren, damit die Rasse zum jeweiligen Foto passt, (2) beschreibung-Anpassungen (nur
-- sichtbare Merkmale: Rasse/Art/Fellfarbe, keine erfundenen Charakter-/Gesundheits-/
-- Erfahrungsangaben), (3) tier_bild-Migration (25 Bestand + 33 neu), (4) foto_url-Spalte
-- entfernen. Keine der testkritischen Tier-IDs (team/tasks.md, Datenbank & Matching-Rolle,
-- Bildabdeckung P9) wird hier in Name/Rasse/Attributen veraendert - 06_ausgabe wie gewohnt.

-- (1) Rasse-Feinschliff: austauschbare Fuell-Tiere bekommen die Rasse, die zum jetzt zugeordneten
-- Foto passt. Reine Fachkorrektur (Rasse <-> Bild), keine Matching-relevante Spalte betroffen
-- (rasse_id ist rein beschreibend, siehe ENTWICKLUNG.md Abschnitt 8a/9).
UPDATE tier SET rasse_id = 1 WHERE id IN (34); -- Elvis: Boxer -> Mischling (Malteser-/Havaneser-Mix-Foto)
UPDATE tier SET rasse_id = 5 WHERE id IN (35); -- Cooper: Dackel -> Jack Russell Terrier
UPDATE tier SET rasse_id = 15 WHERE id IN (40, 44, 49); -- Loki/Smilla/Jonny -> Europaeisch Kurzhaar (3 Farbvarianten-Fotos)
UPDATE tier SET rasse_id = 28 WHERE id IN (66); -- Juma: Farbenzwerg -> Zwergkaninchen (schwarz)
UPDATE tier SET rasse_id = 31 WHERE id IN (68); -- Spotti: Loewenkopf -> Hermelin-Kaninchen
UPDATE tier SET rasse_id = 35 WHERE id IN (80); -- Moppel: Mischling -> Glatthaar (Crested-Typ, teilt sich die Rasse mit Moehrle/74)
UPDATE tier SET rasse_id = 38 WHERE id IN (79); -- Fiete: Mischling -> Sheltie
UPDATE tier SET rasse_id = 40 WHERE id IN (81); -- Pfeffer: Mischling -> Teddy (Rex-Typ, teilt sich die Rasse mit 71/73/82)
UPDATE tier SET rasse_id = 43 WHERE id IN (90); -- Rio2: Mischling/unbekannte Art -> Wellensittich
UPDATE tier SET rasse_id = 46 WHERE id IN (87); -- Kiwi2: Kanarienvogel -> Zebrafink
UPDATE tier SET rasse_id = 47 WHERE id IN (97); -- Nemo3: Kanarienvogel -> Agapornis (Rosenkoepfchen)
UPDATE tier SET rasse_id = 59 WHERE id IN (105); -- Yoshi: Bartagame -> Gruener Leguan
UPDATE tier SET rasse_id = 61 WHERE id IN (106); -- Smaug: Griechische Landschildkroete -> Koenigspython
UPDATE tier SET rasse_id = 62 WHERE id IN (107); -- Ziggy: unbekannte Art -> Regenbogenboa
UPDATE tier SET rasse_id = 63 WHERE id IN (104); -- Pascal: Leopardgecko -> Kronengecko
UPDATE tier SET rasse_id = 64 WHERE id IN (108); -- Elliot: Bartagame -> Jemenchamaeleon
UPDATE tier SET rasse_id = 65 WHERE id IN (109); -- Nemo: Guppy -> Neonsalmler
UPDATE tier SET rasse_id = 66 WHERE id IN (112, 113); -- Finn/Splash: Guppy/Kampffisch -> Panzerwels (2 Fotos: Panzerwels.webp + "Roter von Rio.webp", siehe (3))
UPDATE tier SET rasse_id = 67 WHERE id IN (111); -- Bubbles: Goldfisch -> Platy
UPDATE tier SET rasse_id = 68 WHERE id IN (114); -- Marlin: Goldfisch -> Zebra-Harnischwels
UPDATE tier SET rasse_id = 69 WHERE id IN (115); -- Coral: Guppy -> Skalar (Segelflossler)
UPDATE tier SET rasse_id = 70 WHERE id IN (116); -- Nori: unbekannte Art -> Zwergbuntbarsch
UPDATE tier SET rasse_id = 71 WHERE id IN (52); -- Yoda: Russisch Blau -> Birma-Katze
UPDATE tier SET rasse_id = 72 WHERE id IN (95); -- Kolibri: Kakadu -> Katharinasittich
UPDATE tier SET rasse_id = 73 WHERE id IN (96); -- Pauli: Kakadu -> Bourkesittich
-- id 94 (Mango) bleibt rasse_id 42 "Mischling / unbekannte Art" (Product-Owner-Vorgabe: das
-- zugeordnete Foto zeigt eine kleine Sittich-Art ohne eindeutigen Katalog-Treffer, "Ziegensittich"
-- nur als umgangssprachliche Erwaehnung in der Beschreibung, nicht als eigene Rasse/Art).
-- ids 32/33/56/63 behalten ebenfalls ihre bisherige rasse_id (Mischling Hund bzw. Mischling
-- Kaninchen) - das jeweils neu zugeordnete Foto ist eine Variante derselben Rasse, keine andere.

-- (2) Beschreibung: nur sichtbare Merkmale ergaenzt/korrigiert (Rasse, Art, Fellfarbe/-struktur),
-- keine Charakter-, Gesundheits- oder Erfahrungsangaben (die bleiben unveraendert bzw. generisch,
-- wie bisher - nicht aus dem Foto ableitbar).
UPDATE tier SET beschreibung = 'Fiktiver Sennenhund-Mischling.' WHERE id = 32;
UPDATE tier SET beschreibung = 'Fiktiver Malteser- oder Havaneser-Mix.' WHERE id = 34;
UPDATE tier SET beschreibung = 'Fiktiver Jack Russell Terrier.' WHERE id = 35;
UPDATE tier SET beschreibung = 'Fiktive Europaeische Kurzhaar, dreifarbig (Glueckskatze-Zeichnung).' WHERE id = 40;
UPDATE tier SET beschreibung = 'Fiktive Europaeische Kurzhaar, rot getigert.' WHERE id = 44;
UPDATE tier SET beschreibung = 'Fiktive Europaeische Kurzhaar, schwarz.' WHERE id = 49;
UPDATE tier SET beschreibung = 'Fiktive Birma-Katze.' WHERE id = 52;
UPDATE tier SET beschreibung = 'Fiktiver Thueringer-Mix (Kaninchen).' WHERE id = 56;
UPDATE tier SET beschreibung = 'Fiktives Angora-Mischlingskaninchen.' WHERE id = 63;
UPDATE tier SET beschreibung = 'Fiktives Zwergkaninchen, schwarz.' WHERE id = 66;
UPDATE tier SET beschreibung = 'Fiktives Hermelin-Kaninchen.' WHERE id = 68;
UPDATE tier SET beschreibung = 'Fiktives Sheltie-Meerschweinchen.' WHERE id = 79;
UPDATE tier SET beschreibung = 'Fiktives Crested-Meerschweinchen (Glatthaar-Typ mit Kopfrosette).' WHERE id = 80;
UPDATE tier SET beschreibung = 'Fiktives Rex-Meerschweinchen (dichtes, gelocktes Fell).' WHERE id = 81;
UPDATE tier SET beschreibung = 'Fiktiver Zebrafink.' WHERE id = 87;
UPDATE tier SET beschreibung = 'Fiktiver Wellensittich, gruen-gelb.' WHERE id = 90;
UPDATE tier SET beschreibung = 'Fiktiver kleiner Sittich unbekannter Art, im Volksmund teils als "Ziegensittich" bezeichnet.' WHERE id = 94;
UPDATE tier SET beschreibung = 'Fiktiver Katharinasittich.' WHERE id = 95;
UPDATE tier SET beschreibung = 'Fiktiver Bourkesittich.' WHERE id = 96;
UPDATE tier SET beschreibung = 'Fiktiver Agapornis (Rosenkoepfchen).' WHERE id = 97;
UPDATE tier SET beschreibung = 'Fiktiver Jung-Kronengecko.' WHERE id = 104;
UPDATE tier SET beschreibung = 'Fiktiver Jung-Gruener Leguan.' WHERE id = 105;
UPDATE tier SET beschreibung = 'Fiktiver Koenigspython.' WHERE id = 106;
UPDATE tier SET beschreibung = 'Fiktive Regenbogenboa.' WHERE id = 107;
UPDATE tier SET beschreibung = 'Fiktives Jemenchamaeleon.' WHERE id = 108;
UPDATE tier SET beschreibung = 'Fiktiver Neonsalmler, braucht eingefahrenes Aquarium.' WHERE id = 109;
UPDATE tier SET beschreibung = 'Fiktiver Platy.' WHERE id = 111;
UPDATE tier SET beschreibung = 'Fiktiver Panzerwels (Corydoras-Typ).' WHERE id = 112;
UPDATE tier SET beschreibung = 'Fiktiver Panzerwels (Corydoras-Typ), Jungtier.' WHERE id = 113;
UPDATE tier SET beschreibung = 'Fiktiver Zebra-Harnischwels.' WHERE id = 114;
UPDATE tier SET beschreibung = 'Fiktiver Skalar (Segelflossler).' WHERE id = 115;
UPDATE tier SET beschreibung = 'Fiktiver Zwergbuntbarsch.' WHERE id = 116;

-- (3) tier_bild-Migration: 25 bisherige P8-2-Zuordnungen (unveraendert uebernommen, vorher per
-- UPDATE tier SET foto_url = ... gesetzt) plus 33 neu zugeordnete Fotos aus context/ (siehe (1)).
-- speicher_schluessel-Format wie vereinbart: <tierart-ordner>/<slug>.<endung> (Tierart-Ordner
-- ASCII/Kleinbuchstaben: hund, katze, kaninchen, meerschwein, vogel, reptil, fisch). Die
-- Original-Bilddateien liegen fachlich entweder noch in context/ oder bereits unter
-- ui/static/tierfotos/ (Namen der 25 Bestandszuordnungen bereits in der dort vom Frontend
-- verwendeten Slug-Form) - das physische Verschieben nach assets/images/animals/<tierart-ordner>/
-- macht die Frontend-Rolle; groesse_bytes ist die tatsaechliche Dateigroesse der Quelldatei
-- (per ls -la ermittelt). ist_ki_generiert = 1 fuer alle (keine echten Tierfotos im Demobestand),
-- hochgeladen_von = NULL (kein Mitarbeiter-Upload, Seed-Daten), hochgeladen_am = Datum dieser
-- Migration (nicht das urspruengliche P8-2-Datum, das wurde nicht separat dokumentiert).
INSERT INTO tier_bild (tier_id, speicher_schluessel, content_type, groesse_bytes, ist_ki_generiert, hochgeladen_von, hochgeladen_am) VALUES
    -- 25 migrierte Bestandszuordnungen (P8-2), unveraendert
    (16, 'hund/golden-retriever.webp', 'image/webp', 168134, 1, NULL, '2026-11-29 00:00:00'),
    (18, 'kaninchen/schlappohr-kaninchen.webp', 'image/webp', 342862, 1, NULL, '2026-11-29 00:00:00'),
    (21, 'hund/labrador-mischling.webp', 'image/webp', 203040, 1, NULL, '2026-11-29 00:00:00'),
    (24, 'hund/schaeferhund-mischling.webp', 'image/webp', 220748, 1, NULL, '2026-11-29 00:00:00'),
    (26, 'hund/beagle.webp', 'image/webp', 270098, 1, NULL, '2026-11-29 00:00:00'),
    (31, 'hund/border-collie.webp', 'image/webp', 230746, 1, NULL, '2026-11-29 00:00:00'),
    (37, 'katze/maine-coon-mischling.webp', 'image/webp', 166524, 1, NULL, '2026-11-29 00:00:00'),
    (39, 'katze/britisch-kurzhaar-bkh.webp', 'image/webp', 395074, 1, NULL, '2026-11-29 00:00:00'),
    (43, 'katze/siamkatze.webp', 'image/webp', 141732, 1, NULL, '2026-11-29 00:00:00'),
    (45, 'katze/norwegische-waldkatze.webp', 'image/webp', 142570, 1, NULL, '2026-11-29 00:00:00'),
    (47, 'katze/bengal-katze.webp', 'image/webp', 205338, 1, NULL, '2026-11-29 00:00:00'),
    (55, 'kaninchen/zwergwidder.webp', 'image/webp', 234448, 1, NULL, '2026-11-29 00:00:00'),
    (59, 'kaninchen/scheckenkaninchen.webp', 'image/webp', 298936, 1, NULL, '2026-11-29 00:00:00'),
    (60, 'kaninchen/rexkaninchen.webp', 'image/webp', 288744, 1, NULL, '2026-11-29 00:00:00'),
    (61, 'kaninchen/braunes-zwergkaninchen.webp', 'image/webp', 228492, 1, NULL, '2026-11-29 00:00:00'),
    (71, 'meerschwein/us-teddy-meerschweinchen.webp', 'image/webp', 384356, 1, NULL, '2026-11-29 00:00:00'),
    (74, 'meerschwein/glatthaar-meerschweinchen.webp', 'image/webp', 153314, 1, NULL, '2026-11-29 00:00:00'),
    (76, 'meerschwein/rosetten-meerschweinchen.webp', 'image/webp', 189680, 1, NULL, '2026-11-29 00:00:00'),
    (86, 'vogel/kanarienvogel.webp', 'image/webp', 329680, 1, NULL, '2026-11-29 00:00:00'),
    (89, 'vogel/nymphensittich.webp', 'image/webp', 245508, 1, NULL, '2026-11-29 00:00:00'),
    (93, 'vogel/blauer-wellensittich.webp', 'image/webp', 312384, 1, NULL, '2026-11-29 00:00:00'),
    (101, 'reptil/streifenkoepfige-bartagame.webp', 'image/webp', 383054, 1, NULL, '2026-11-29 00:00:00'),
    (102, 'reptil/leopardgecko.webp', 'image/webp', 344350, 1, NULL, '2026-11-29 00:00:00'),
    (103, 'reptil/griechische-landschildkroete.webp', 'image/webp', 454140, 1, NULL, '2026-11-29 00:00:00'),
    (110, 'fisch/schleier-kampffisch.webp', 'image/webp', 237558, 1, NULL, '2026-11-29 00:00:00'),
    -- 33 neu zugeordnete Fotos (Gruppe A/B/C + 3 vom Product Owner freigegebene unklare Faelle)
    (32, 'hund/sennenhund-mischling.webp', 'image/webp', 286660, 1, NULL, '2026-11-29 00:00:00'),
    (33, 'hund/mischling.webp', 'image/webp', 274798, 1, NULL, '2026-11-29 00:00:00'),
    (34, 'hund/malteser-oder-havaneser-mix.webp', 'image/webp', 256724, 1, NULL, '2026-11-29 00:00:00'),
    (35, 'hund/jack-russell-terrier.webp', 'image/webp', 295170, 1, NULL, '2026-11-29 00:00:00'),
    (40, 'katze/dreifarbige-glueckskatze.webp', 'image/webp', 162888, 1, NULL, '2026-11-29 00:00:00'),
    (44, 'katze/rot-getigerte-europaeische-kurzhaar.webp', 'image/webp', 167290, 1, NULL, '2026-11-29 00:00:00'),
    (49, 'katze/schwarze-europaeische-kurzhaar.webp', 'image/webp', 138118, 1, NULL, '2026-11-29 00:00:00'),
    (52, 'katze/birma-katze.webp', 'image/webp', 346974, 1, NULL, '2026-11-29 00:00:00'),
    (56, 'kaninchen/thueringer-kaninchen.webp', 'image/webp', 307294, 1, NULL, '2026-11-29 00:00:00'),
    (63, 'kaninchen/angora-mischlingskaninchen.webp', 'image/webp', 274036, 1, NULL, '2026-11-29 00:00:00'),
    (66, 'kaninchen/schwarzes-zwergkaninchen.webp', 'image/webp', 213498, 1, NULL, '2026-11-29 00:00:00'),
    (68, 'kaninchen/hermelin-kaninchen.webp', 'image/webp', 281884, 1, NULL, '2026-11-29 00:00:00'),
    (79, 'meerschwein/sheltie-meerschweinchen.webp', 'image/webp', 187404, 1, NULL, '2026-11-29 00:00:00'),
    (80, 'meerschwein/crested-meerschweinchen.webp', 'image/webp', 152130, 1, NULL, '2026-11-29 00:00:00'),
    (81, 'meerschwein/rex-meerschweinchen.webp', 'image/webp', 174404, 1, NULL, '2026-11-29 00:00:00'),
    (87, 'vogel/zebrafink.webp', 'image/webp', 186516, 1, NULL, '2026-11-29 00:00:00'),
    (90, 'vogel/gruen-gelber-wellensittich.webp', 'image/webp', 194948, 1, NULL, '2026-11-29 00:00:00'),
    (94, 'vogel/ziegensittich.webp', 'image/webp', 183638, 1, NULL, '2026-11-29 00:00:00'),
    (95, 'vogel/katharinasittich.webp', 'image/webp', 268146, 1, NULL, '2026-11-29 00:00:00'),
    (96, 'vogel/bourkesittich.webp', 'image/webp', 231472, 1, NULL, '2026-11-29 00:00:00'),
    (97, 'vogel/rosenkoepfchen.webp', 'image/webp', 264852, 1, NULL, '2026-11-29 00:00:00'),
    (104, 'reptil/kronengecko.webp', 'image/webp', 333016, 1, NULL, '2026-11-29 00:00:00'),
    (105, 'reptil/gruener-leguan.webp', 'image/webp', 425542, 1, NULL, '2026-11-29 00:00:00'),
    (106, 'reptil/koenigspython.webp', 'image/webp', 245372, 1, NULL, '2026-11-29 00:00:00'),
    (107, 'reptil/regenbogenboa.webp', 'image/webp', 369268, 1, NULL, '2026-11-29 00:00:00'),
    (108, 'reptil/jemenchamaeleon.webp', 'image/webp', 209578, 1, NULL, '2026-11-29 00:00:00'),
    (109, 'fisch/neonsalmler.webp', 'image/webp', 266484, 1, NULL, '2026-11-29 00:00:00'),
    (111, 'fisch/platy.webp', 'image/webp', 242248, 1, NULL, '2026-11-29 00:00:00'),
    (112, 'fisch/panzerwels.webp', 'image/webp', 231132, 1, NULL, '2026-11-29 00:00:00'),
    (113, 'fisch/roter-von-rio.webp', 'image/webp', 302732, 1, NULL, '2026-11-29 00:00:00'),
    (114, 'fisch/zebra-harnischwels.webp', 'image/webp', 220534, 1, NULL, '2026-11-29 00:00:00'),
    (115, 'fisch/skalar-segelflossler.webp', 'image/webp', 260572, 1, NULL, '2026-11-29 00:00:00'),
    (116, 'fisch/zwergbuntbarsch.webp', 'image/webp', 255508, 1, NULL, '2026-11-29 00:00:00');

-- (4) foto_url entfaellt (abgeloest durch tier_bild oben) - erst jetzt, nach der Migration aller
-- Bestandswerte, damit zu keinem Zeitpunkt Daten verloren gehen koennen.
ALTER TABLE tier DROP COLUMN foto_url;

