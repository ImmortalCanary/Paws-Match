-- Dedizierter, eingeschraenkter MySQL-Anwendungsbenutzer fuer die Streamlit-Oberflaeche
-- (P0-1, docs/architecture-review.md Abschnitt 6, F2/F3): ersetzt den root-Zugriff aus
-- ui/.env.example fuer eine Azure-/Produktivinstallation.
--
-- NICHT Teil der nummerierten Installationsreihenfolge 1-29/30 (README.md Abschnitt 3) und
-- NICHT Teil von scripts/reset_demo.sh: dieses Skript legt einen MySQL-Benutzer auf
-- Serverebene an (kein Anwendungsdatum), wird bewusst separat/manuell bei der
-- Produktivinstallation ausgefuehrt (mit root/einem Server-Admin-Konto) und danach nicht
-- bei jeder Neuinstallation wiederholt. Setzt voraus, dass die Datenbank paws_match und alle
-- Tabellen/Views/Prozeduren bereits per README-Installationsreihenfolge angelegt wurden.
--
-- PASSWORT: Platzhalter unten MUSS vor dem produktiven Einsatz ersetzt werden - entweder
-- hier im Skript durch ein eigenes, starkes Passwort vor der Ausfuehrung, oder (empfohlen
-- fuer Azure) durch eine serverseitige Secret-/Umgebungsvariablen-Verwaltung: Azure Database
-- for MySQL Flexible Server legt Benutzer ueblicherweise ueber den Server-Admin-Parameter/
-- die Azure-CLI an, das Passwort selbst gehoert dann in ein Container-Apps-Secret oder Azure
-- Key Vault (siehe docs/architecture-review.md Abschnitt 5/P2-4), NIE in dieses Skript oder
-- ins Repository. Der Platzhalter dient nur der lokalen Dokumentation/zum Durchtesten gegen
-- die lokale Testinstanz vor dem eigentlichen Azure-Einsatz (siehe P0-1-Akzeptanzkriterium).
--
-- Host '%' (nicht 'localhost'): die Streamlit-Oberflaeche laeuft in einem separaten
-- Container (Azure Container Apps) und verbindet sich nie lokal auf demselben Host wie der
-- MySQL-Server - Azure Database for MySQL Flexible Server unterstuetzt ohnehin keine
-- host-basierte Zugriffsbeschraenkung wie ein selbstgehosteter Server (Zugriffskontrolle
-- laeuft dort stattdessen ueber Firewall-Regeln/TLS+Zugangsdaten, siehe F15/ADR-3).
CREATE USER IF NOT EXISTS 'paws_app'@'%' IDENTIFIED BY 'BITTE_VOR_PRODUKTIVBETRIEB_ERSETZEN';

-- --- Lesezugriff: komplettes Anwendungsschema -----------------------------------------
-- Die Oberflaeche liest aus praktisch dem gesamten Schema (Stammdaten/Kataloge, Profile,
-- Ablauftabellen, Einstellungen, alle 7 Views der Matching-Pipeline und der Ortssuche) -
-- siehe F3: "Rechtekonzept muss den Grossteil des Schemas beruecksichtigen, nicht nur
-- EXECUTE". Ein einziges GRANT auf das ganze Schema (SELECT ist die schreibgeschuetzte,
-- risikoarme Seite von Least-Privilege) ist robuster als eine Tabelle-fuer-Tabelle-Liste, die
-- bei jeder neuen Spalte/Tabelle/View gepflegt werden muesste und sonst stillschweigend
-- veraltet. Views selbst laufen mit SQL SECURITY DEFINER (MySQL-Standard), brauchen also kein
-- eigenes GRANT auf die zugrunde liegenden Tabellen fuer die View-Nutzung - dieses SELECT
-- deckt zusaetzlich die Faelle ab, in denen ui/queries.py direkt (nicht ueber eine View) auf
-- Basistabellen liest (siehe Liste unten).
GRANT SELECT ON paws_match.* TO 'paws_app'@'%';

-- --- Schreibzugriff: nur die Tabellen, auf die ui/queries.py und ui/auth.py nachweislich
-- direkt per INSERT/UPDATE/DELETE schreiben (per Grep ermittelt, siehe Begruendung je
-- Tabelle). EXECUTE auf Prozeduren (unten) deckt NICHT aus, da die Oberflaeche bewusst an
-- vielen Stellen direkt auf Tabellen schreibt statt ausschliesslich Prozeduren zu rufen
-- (Architekturentscheidung laut docs/architecture-review.md Abschnitt 4, P2-5 als
-- optionale spaetere Reduktion dieser Flaeche vorgemerkt). Nur die tatsaechlich benutzten
-- Operationen je Tabelle, kein pauschales DELETE auf Tabellen, die die Oberflaeche nie
-- direkt loescht (z. B. tier/interessent - deren harte Loeschpfade laufen ausschliesslich
-- ueber sp_tier_loeschen/sp_interessent_loeschen, siehe EXECUTE-Liste unten).

-- tier: tier_speichern() legt an (INSERT) und bearbeitet (UPDATE); Hard-Delete nur ueber
-- sp_tier_loeschen (EXECUTE genuegt dafuer, kein direktes DELETE noetig).
GRANT INSERT, UPDATE ON paws_match.tier TO 'paws_app'@'%';

-- tier_anlage_token: Mehrfachklick-Sperre beim Tier-Neuanlegen (tier_speichern/
-- _token_reservieren) - INSERT des Tokens, UPDATE traegt die tier_id nach.
GRANT INSERT, UPDATE ON paws_match.tier_anlage_token TO 'paws_app'@'%';

-- tier_charakter, tier_beduerfnis: _zuordnung_setzen() in tier_speichern() loescht die
-- bisherige n:m-Zuordnung komplett und fuegt die neue Auswahl ein (DELETE + INSERT, kein
-- UPDATE auf diesen reinen Zuordnungstabellen).
GRANT INSERT, DELETE ON paws_match.tier_charakter TO 'paws_app'@'%';
GRANT INSERT, DELETE ON paws_match.tier_beduerfnis TO 'paws_app'@'%';

-- tier_gesundheit: _gesundheit_setzen() in tier_speichern(), gleiches Muster (DELETE + INSERT).
GRANT INSERT, DELETE ON paws_match.tier_gesundheit TO 'paws_app'@'%';

-- interessent: interessent_speichern() legt an (INSERT) und bearbeitet (UPDATE); Loeschen/
-- Anonymisieren nur ueber sp_interessent_loeschen (EXECUTE).
GRANT INSERT, UPDATE ON paws_match.interessent TO 'paws_app'@'%';

-- interessent_tierart, interessent_groesse, interessent_charakter, interessent_standort,
-- interessent_tiererfahrung, interessent_beduerfnis: alle fuenf werden in
-- interessent_speichern() nach demselben Muster (DELETE + INSERT) neu gesetzt.
GRANT INSERT, DELETE ON paws_match.interessent_tierart TO 'paws_app'@'%';
GRANT INSERT, DELETE ON paws_match.interessent_groesse TO 'paws_app'@'%';
GRANT INSERT, DELETE ON paws_match.interessent_charakter TO 'paws_app'@'%';
GRANT INSERT, DELETE ON paws_match.interessent_standort TO 'paws_app'@'%';
GRANT INSERT, DELETE ON paws_match.interessent_tiererfahrung TO 'paws_app'@'%';
GRANT INSERT, DELETE ON paws_match.interessent_beduerfnis TO 'paws_app'@'%';

-- merkliste: merken()/merken_entfernen() - INSERT IGNORE bzw. DELETE auf genau eine Zeile.
GRANT INSERT, DELETE ON paws_match.merkliste TO 'paws_app'@'%';

-- benachrichtigung: benachrichtigungen_als_gelesen_markieren() setzt ausschliesslich das
-- gelesen-Flag (UPDATE). Neue Benachrichtigungen entstehen ausschliesslich serverseitig in
-- Triggern/Prozeduren (INSERT nicht von der Oberflaeche benoetigt).
GRANT UPDATE ON paws_match.benachrichtigung TO 'paws_app'@'%';

-- bewerbung: bewerbung_anlegen() (INSERT), bewerbung_status_setzen() (UPDATE); weitere
-- Statusuebergaenge (Reservierung/Vermittlung) ausschliesslich ueber Prozeduren (EXECUTE).
GRANT INSERT, UPDATE ON paws_match.bewerbung TO 'paws_app'@'%';

-- termin: termin_anlegen() fuegt einen Terminvorschlag ein (status erhaelt den
-- Spalten-Default 'vorgeschlagen'); Statuswechsel danach ausschliesslich ueber
-- sp_termin_status_setzen (EXECUTE).
GRANT INSERT ON paws_match.termin TO 'paws_app'@'%';

-- matching_gewichtung, matching_einstellung: Admin-Einstellungsseiten (gewichtung_speichern(),
-- mindestscore_setzen()) aendern ausschliesslich bestehende Zeilen (UPDATE), legen nie neue
-- Kategorien/Schluessel an.
GRANT UPDATE ON paws_match.matching_gewichtung TO 'paws_app'@'%';
GRANT UPDATE ON paws_match.matching_einstellung TO 'paws_app'@'%';

-- benutzerkonto: NICHT in ui/queries.py, sondern in ui/auth.py gefunden (siehe Hinweis an
-- Team Lead/Frontend Engineer/QA in der Abschlussmeldung) - Admin legt Mitarbeiterkonten an
-- (INSERT), setzt ein neues Passwort oder (de)aktiviert ein Konto (UPDATE). Kein direktes
-- DELETE auf Konten in der Oberflaeche gefunden.
GRANT INSERT, UPDATE ON paws_match.benutzerkonto TO 'paws_app'@'%';

-- --- Ausfuehrungsrecht: alle 12 Fachprozeduren (keine der beiden Testhilfsprozeduren aus
-- 07_tests/00_testdaten_infrastruktur.sql - die sind nur fuer QA gegen die Testinstanz
-- gedacht, nie fuer die Oberflaeche/Produktivinstanz).
GRANT EXECUTE ON PROCEDURE paws_match.sp_vorschlaege_fuer_interessent TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_vorschlaege_fuer_tier TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_reservieren TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_reservierung_aufheben TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_vermitteln TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_vermittlung_beenden TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_interessent_loeschen TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_tier_loeschen TO 'paws_app'@'%';
-- sp_tier_endgueltig_loeschen (05_prozeduren/12_termine_statuslogik.sql): endgueltiges Loeschen
-- eines Tieres samt Bewerbungen, Terminen und Vermittlungen. Die Prozedur laeuft mit den Rechten
-- ihres Definers, paws_app braucht dafuer also nur EXECUTE, kein DELETE auf diese Tabellen.
GRANT EXECUTE ON PROCEDURE paws_match.sp_tier_endgueltig_loeschen TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_termin_status_setzen TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_tier_foto_setzen TO 'paws_app'@'%';
GRANT EXECUTE ON PROCEDURE paws_match.sp_tier_foto_loeschen TO 'paws_app'@'%';

-- Ausdruecklich KEIN CREATE/DROP/ALTER/INDEX/TRIGGER/EVENT/GRANT OPTION o. ae. - dieser
-- Benutzer kann keine DDL-Anweisung ausfuehren (P0-1-Akzeptanzkriterium: negativ zu testen,
-- z. B. "CREATE TABLE x (...)" oder "GRANT ... TO ..." muss mit Zugriffsfehler scheitern).
FLUSH PRIVILEGES;
