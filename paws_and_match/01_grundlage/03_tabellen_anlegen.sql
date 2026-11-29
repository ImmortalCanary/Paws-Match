-- Basistabellen sowie die Trigger fuer Bewerbung und Vermittlung.
USE paws_match;
SET NAMES utf8mb4;

CREATE TABLE tierheim (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(120) NOT NULL,
    email VARCHAR(150),
    website VARCHAR(1000),
    datenstatus ENUM('verifiziert', 'zu_pruefen') NOT NULL DEFAULT 'zu_pruefen',
    quelle_url VARCHAR(1000),
    geprueft_am DATE,
    CONSTRAINT ck_tierheim_email CHECK (email IS NULL OR email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$')
) ENGINE = InnoDB;

CREATE TABLE standort (
    id INT PRIMARY KEY AUTO_INCREMENT,
    tierheim_id INT NOT NULL,
    name VARCHAR(120) NOT NULL,
    art ENUM('tierheim', 'auffangstation', 'katzenhaus', 'pflegestellen', 'pflegeverein') NOT NULL DEFAULT 'tierheim',
    ort_id INT NOT NULL,
    bezirk_id INT NULL,
    strasse VARCHAR(150),
    plz CHAR(5),
    breitengrad DECIMAL(9,6),
    laengengrad DECIMAL(9,6),
    quelle_url VARCHAR(1000),
    geprueft_am DATE,
    datenstatus ENUM('verifiziert', 'zu_pruefen') NOT NULL DEFAULT 'zu_pruefen',
    kapazitaet INT NULL,
    CONSTRAINT fk_standort_tierheim FOREIGN KEY (tierheim_id) REFERENCES tierheim(id),
    CONSTRAINT fk_standort_ort FOREIGN KEY (ort_id) REFERENCES ort(id),
    CONSTRAINT fk_standort_bezirk FOREIGN KEY (bezirk_id) REFERENCES bezirk(id),
    CONSTRAINT ck_standort_kapazitaet CHECK (kapazitaet IS NULL OR kapazitaet > 0),
    CONSTRAINT ck_standort_plz CHECK (plz IS NULL OR plz REGEXP '^[0-9]{5}$'),
    CONSTRAINT ck_standort_breitengrad CHECK (breitengrad BETWEEN -90 AND 90),
    CONSTRAINT ck_standort_laengengrad CHECK (laengengrad BETWEEN -180 AND 180),
    CONSTRAINT ck_standort_koordinatenpaar CHECK (
        (breitengrad IS NULL AND laengengrad IS NULL)
        OR (breitengrad IS NOT NULL AND laengengrad IS NOT NULL)
    )
) ENGINE = InnoDB;

CREATE TABLE mitarbeiter (
    id INT PRIMARY KEY AUTO_INCREMENT,
    standort_id INT NOT NULL,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    CONSTRAINT fk_mitarbeiter_standort FOREIGN KEY (standort_id) REFERENCES standort(id),
    CONSTRAINT ck_mitarbeiter_email CHECK (email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$')
) ENGINE = InnoDB;

CREATE TABLE tierart (
    id INT PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE
) ENGINE = InnoDB;

CREATE TABLE interessent (
    id INT PRIMARY KEY AUTO_INCREMENT,
    pseudonym VARCHAR(80) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    bezirk_id INT NULL,
    aktiv BOOLEAN NOT NULL DEFAULT TRUE,
    max_suchzone_id INT NULL,
    max_entfernung_km SMALLINT NULL,
    wohnflaeche DECIMAL(6,2),
    garten BOOLEAN,
    etage INT,
    aufzug BOOLEAN,
    kinder BOOLEAN,
    hund_vorhanden BOOLEAN,
    katze_vorhanden BOOLEAN,
    zeit_stunden DECIMAL(4,1),
    allein_stunden DECIMAL(4,1),
    erfahrung INT,
    budget DECIMAL(8,2),
    medizin_bereit BOOLEAN,
    aktivitaet INT,
    CONSTRAINT fk_interessent_bezirk FOREIGN KEY (bezirk_id) REFERENCES bezirk(id),
    CONSTRAINT fk_interessent_max_suchzone FOREIGN KEY (max_suchzone_id) REFERENCES suchzone(id),
    -- Ohne Bezirk geht nur bei anonymisierten Profilen, die sind immer inaktiv.
    CONSTRAINT ck_interessent_bezirk CHECK (aktiv = 0 OR bezirk_id IS NOT NULL),
    CONSTRAINT ck_interessent_email CHECK (email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$'),
    CONSTRAINT ck_interessent_aktiv CHECK (aktiv IN (0, 1)),
    CONSTRAINT ck_interessent_wohnflaeche CHECK (wohnflaeche >= 0),
    CONSTRAINT ck_interessent_garten CHECK (garten IN (0, 1)),
    CONSTRAINT ck_interessent_etage CHECK (etage >= 0),
    CONSTRAINT ck_interessent_aufzug CHECK (aufzug IN (0, 1)),
    CONSTRAINT ck_interessent_kinder CHECK (kinder IN (0, 1)),
    CONSTRAINT ck_interessent_hund CHECK (hund_vorhanden IN (0, 1)),
    CONSTRAINT ck_interessent_katze CHECK (katze_vorhanden IN (0, 1)),
    CONSTRAINT ck_interessent_zeit CHECK (zeit_stunden BETWEEN 0 AND 24),
    CONSTRAINT ck_interessent_alleinzeit CHECK (allein_stunden BETWEEN 0 AND 24),
    CONSTRAINT ck_interessent_tagesstunden CHECK (zeit_stunden + allein_stunden <= 24),
    CONSTRAINT ck_interessent_erfahrung CHECK (erfahrung BETWEEN 0 AND 5),
    CONSTRAINT ck_interessent_budget CHECK (budget >= 0),
    CONSTRAINT ck_interessent_medizin CHECK (medizin_bereit IN (0, 1)),
    CONSTRAINT ck_interessent_aktivitaet CHECK (aktivitaet BETWEEN 1 AND 5),
    CONSTRAINT ck_interessent_max_entfernung CHECK (
        max_entfernung_km IS NULL OR
        (max_entfernung_km BETWEEN 5 AND 250 AND MOD(max_entfernung_km, 5) = 0)
    )
) ENGINE = InnoDB;

CREATE TABLE tier (
    id INT PRIMARY KEY AUTO_INCREMENT,
    standort_id INT NOT NULL,
    tierart_id INT NOT NULL,
    name VARCHAR(80) NOT NULL,
    geburtsdatum DATE,
    geburt_geschaetzt BOOLEAN NOT NULL DEFAULT FALSE,
    geschlecht ENUM('weiblich', 'maennlich', 'unbekannt') NOT NULL DEFAULT 'unbekannt',
    gewicht_kg DECIMAL(6,2),
    beschreibung TEXT,
    -- 'geloescht' = archiviert (Historie/FK-Constraints bleiben bestehen, kein Hard-Delete):
    -- sp_tier_loeschen setzt diesen Status statt das Tier zu entfernen, wenn eine Bewerbung
    -- existiert. Fachlich eigenstaendig, nicht zu verwechseln mit 'nicht_vermittelbar'
    -- (= nicht adoptierbar, aber weiterhin aktiv verwaltet).
    -- 'verstorben': Tier wurde bereits vermittelt und ist danach verstorben (AP16). Ebenfalls
    -- eigenstaendig, da weder 'nicht_vermittelbar' (= vor der Vermittlung gesperrt) noch
    -- 'geloescht' (= administrativ entfernt) dieselbe fachliche Bedeutung haben. Jede Ausgabe/
    -- jedes Matching, das bereits auf status = 'verfuegbar' filtert (siehe matching_vorschlaege),
    -- schliesst beide neuen Werte automatisch mit aus, ohne Logikaenderung.
    status ENUM('verfuegbar', 'reserviert', 'vermittelt', 'nicht_vermittelbar', 'geloescht', 'verstorben') NOT NULL DEFAULT 'verfuegbar',
    -- Bei 'reserviert' muss feststehen, fuer welche Bewerbung reserviert wurde (Fremdschluessel
    -- weiter unten, nach CREATE TABLE bewerbung, da bewerbung hier noch nicht existiert).
    reserviert_fuer_bewerbung_id INT NULL,
    aktivitaet INT,
    min_wohnflaeche DECIMAL(6,2),
    garten_noetig BOOLEAN,
    treppen_vermeiden BOOLEAN,
    kinder_ok BOOLEAN,
    hund_ok BOOLEAN,
    katze_ok BOOLEAN,
    min_zeit DECIMAL(4,1),
    max_allein DECIMAL(4,1),
    min_erfahrung INT,
    monatskosten DECIMAL(8,2),
    medizin_noetig BOOLEAN,
    CONSTRAINT fk_tier_standort FOREIGN KEY (standort_id) REFERENCES standort(id),
    CONSTRAINT fk_tier_tierart FOREIGN KEY (tierart_id) REFERENCES tierart(id),
    CONSTRAINT ck_tier_geburt_geschaetzt CHECK (geburt_geschaetzt IN (0, 1)),
    CONSTRAINT ck_tier_gewicht CHECK (gewicht_kg > 0),
    CONSTRAINT ck_tier_aktivitaet CHECK (aktivitaet BETWEEN 1 AND 5),
    CONSTRAINT ck_tier_min_wohnflaeche CHECK (min_wohnflaeche >= 0),
    CONSTRAINT ck_tier_garten_noetig CHECK (garten_noetig IN (0, 1)),
    CONSTRAINT ck_tier_treppen CHECK (treppen_vermeiden IN (0, 1)),
    CONSTRAINT ck_tier_kinder_ok CHECK (kinder_ok IN (0, 1)),
    CONSTRAINT ck_tier_hund_ok CHECK (hund_ok IN (0, 1)),
    CONSTRAINT ck_tier_katze_ok CHECK (katze_ok IN (0, 1)),
    CONSTRAINT ck_tier_min_zeit CHECK (min_zeit BETWEEN 0 AND 24),
    CONSTRAINT ck_tier_max_allein CHECK (max_allein BETWEEN 0 AND 24),
    CONSTRAINT ck_tier_tagesstunden CHECK (min_zeit + max_allein <= 24),
    CONSTRAINT ck_tier_min_erfahrung CHECK (min_erfahrung BETWEEN 0 AND 5),
    CONSTRAINT ck_tier_monatskosten CHECK (monatskosten >= 0),
    CONSTRAINT ck_tier_medizin CHECK (medizin_noetig IN (0, 1)),
    CONSTRAINT ck_tier_reservierung CHECK (
        (status = 'reserviert' AND reserviert_fuer_bewerbung_id IS NOT NULL)
        OR (status <> 'reserviert' AND reserviert_fuer_bewerbung_id IS NULL)
    ),
    INDEX idx_tier_status_art (status, tierart_id, standort_id)
) ENGINE = InnoDB;

-- Serverseitige Mehrfachklick-Sperre beim Tier-Anlegen (P0.1/P0.3): die Oberflaeche erzeugt
-- pro Formularinstanz einen Client-Token; die PK-Eindeutigkeit verhindert, dass ein zweiter
-- Aufruf mit demselben Token erneut einfuegt (er bekommt stattdessen die schon angelegte
-- tier_id zurueck). Keine eigene Bereinigung/Ablaufzeit vorgesehen (geringes Datenvolumen).
CREATE TABLE tier_anlage_token (
    token VARCHAR(64) PRIMARY KEY,
    tier_id INT NULL,
    erstellt_am TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_tier_anlage_token_tier FOREIGN KEY (tier_id) REFERENCES tier(id) ON DELETE CASCADE
) ENGINE = InnoDB;

CREATE TABLE charakter (
    id INT PRIMARY KEY,
    name VARCHAR(60) NOT NULL UNIQUE
) ENGINE = InnoDB;

CREATE TABLE tier_charakter (
    tier_id INT NOT NULL,
    charakter_id INT NOT NULL,
    PRIMARY KEY (tier_id, charakter_id),
    CONSTRAINT fk_tier_charakter_tier FOREIGN KEY (tier_id) REFERENCES tier(id) ON DELETE CASCADE,
    CONSTRAINT fk_tier_charakter_charakter FOREIGN KEY (charakter_id) REFERENCES charakter(id)
) ENGINE = InnoDB;

CREATE TABLE interessent_charakter (
    interessent_id INT NOT NULL,
    charakter_id INT NOT NULL,
    PRIMARY KEY (interessent_id, charakter_id),
    CONSTRAINT fk_interessent_charakter_interessent FOREIGN KEY (interessent_id) REFERENCES interessent(id) ON DELETE CASCADE,
    CONSTRAINT fk_interessent_charakter_charakter FOREIGN KEY (charakter_id) REFERENCES charakter(id)
) ENGINE = InnoDB;

CREATE TABLE interessent_tierart (
    interessent_id INT NOT NULL,
    tierart_id INT NOT NULL,
    PRIMARY KEY (interessent_id, tierart_id),
    CONSTRAINT fk_interessent_tierart_interessent FOREIGN KEY (interessent_id) REFERENCES interessent(id) ON DELETE CASCADE,
    CONSTRAINT fk_interessent_tierart_tierart FOREIGN KEY (tierart_id) REFERENCES tierart(id)
) ENGINE = InnoDB;

CREATE TABLE beduerfnis (
    id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE
) ENGINE = InnoDB;

CREATE TABLE tier_beduerfnis (
    tier_id INT NOT NULL,
    beduerfnis_id INT NOT NULL,
    hinweis VARCHAR(250),
    PRIMARY KEY (tier_id, beduerfnis_id),
    CONSTRAINT fk_tier_beduerfnis_tier FOREIGN KEY (tier_id) REFERENCES tier(id) ON DELETE CASCADE,
    CONSTRAINT fk_tier_beduerfnis_beduerfnis FOREIGN KEY (beduerfnis_id) REFERENCES beduerfnis(id)
) ENGINE = InnoDB;

CREATE TABLE interessent_beduerfnis (
    interessent_id INT NOT NULL,
    beduerfnis_id INT NOT NULL,
    bestaetigt BOOLEAN NOT NULL,
    PRIMARY KEY (interessent_id, beduerfnis_id),
    CONSTRAINT fk_interessent_beduerfnis_interessent FOREIGN KEY (interessent_id) REFERENCES interessent(id) ON DELETE CASCADE,
    CONSTRAINT fk_interessent_beduerfnis_beduerfnis FOREIGN KEY (beduerfnis_id) REFERENCES beduerfnis(id),
    CONSTRAINT ck_interessent_beduerfnis_bestaetigt CHECK (bestaetigt IN (0, 1))
) ENGINE = InnoDB;

CREATE TABLE merkliste (
    interessent_id INT NOT NULL,
    tier_id INT NOT NULL,
    erstellt_am TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (interessent_id, tier_id),
    CONSTRAINT fk_merkliste_interessent FOREIGN KEY (interessent_id) REFERENCES interessent(id) ON DELETE CASCADE,
    CONSTRAINT fk_merkliste_tier FOREIGN KEY (tier_id) REFERENCES tier(id) ON DELETE CASCADE
) ENGINE = InnoDB;

-- Generische Stellschrauben des Tierheims (AP12), Vorbild: matching_einstellung
-- (04_matching/03_matching_vorschlaege.sql) - selbes Muster (schluessel/wert/beschreibung),
-- aber eigene Tabelle, da der Wertebereich hier keine Prozentzahl 0-100 ist, sondern z. B. eine
-- Anzahl Tage. Wert bewusst INT (nicht DECIMAL wie bei matching_einstellung), weil
-- "nachkontrolle_tage" eine Ganzzahl Tage ist und Backend Engineer (P6-7b) direkt per
-- DATE_ADD(vermittelt_am, INTERVAL wert DAY) damit rechnet.
CREATE TABLE einstellung (
    schluessel VARCHAR(40) PRIMARY KEY,
    wert INT NOT NULL,
    beschreibung VARCHAR(200) NOT NULL,
    CONSTRAINT ck_einstellung_wert CHECK (wert > 0)
) ENGINE = InnoDB;

INSERT INTO einstellung (schluessel, wert, beschreibung) VALUES
    ('nachkontrolle_tage', 365, 'Tage nach einer Vermittlung, nach denen automatisch ein Nachkontrolltermin vorgeschlagen wird.');

-- Bewerbung, Termin und Vermittlung sind Historie. Darum kein Cascade, Loeschen wird hier blockiert.
CREATE TABLE bewerbung (
    id INT PRIMARY KEY AUTO_INCREMENT,
    interessent_id INT NOT NULL,
    tier_id INT NOT NULL,
    status ENUM('offen', 'in_pruefung', 'abgelehnt', 'zurueckgezogen', 'angenommen') NOT NULL DEFAULT 'offen',
    erstellt_am TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    notiz TEXT,
    CONSTRAINT uq_bewerbung_paar UNIQUE (interessent_id, tier_id),
    CONSTRAINT fk_bewerbung_interessent FOREIGN KEY (interessent_id) REFERENCES interessent(id),
    CONSTRAINT fk_bewerbung_tier FOREIGN KEY (tier_id) REFERENCES tier(id)
) ENGINE = InnoDB;

-- Erst jetzt moeglich, weil bewerbung auf tier zeigt und tier auf bewerbung zurueckverweist.
-- Kein ON DELETE: Bewerbungen werden fachlich nie geloescht, die Reservierung kann also nie auf
-- eine geloeschte Bewerbung zeigen.
ALTER TABLE tier
    ADD CONSTRAINT fk_tier_reservierung FOREIGN KEY (reserviert_fuer_bewerbung_id) REFERENCES bewerbung(id);

CREATE TABLE termin (
    id INT PRIMARY KEY AUTO_INCREMENT,
    bewerbung_id INT NOT NULL,
    mitarbeiter_id INT NOT NULL,
    zeitpunkt DATETIME NOT NULL,
    art ENUM('gespraech', 'kennenlernen', 'nachkontrolle') NOT NULL,
    -- AP11 (context/CLAUDE_CODE_PRIORITAETEN.md herunterladen.md): Backend Engineer (P6-2) braucht
    -- einen Status, um Terminvorschlag/Bestaetigung/Aenderung/Absage abzubilden und abgesagte/
    -- stornierte Termine aus aktiven Ansichten auszuschliessen. Ob der ENUM-Wert 'gespraech'
    -- fachlich den "Vermittlungstermin" aus AP11 abdeckt oder ein eigener Wert noetig ist, bleibt
    -- als offene Frage in team/decisions.md (Backend Engineer) - hier nur das Statusfeld selbst,
    -- keine Aenderung an den bestehenden 'art'-Werten.
    status ENUM('vorgeschlagen', 'bestaetigt', 'abgesagt', 'storniert') NOT NULL DEFAULT 'vorgeschlagen',
    CONSTRAINT fk_termin_bewerbung FOREIGN KEY (bewerbung_id) REFERENCES bewerbung(id),
    CONSTRAINT fk_termin_mitarbeiter FOREIGN KEY (mitarbeiter_id) REFERENCES mitarbeiter(id)
) ENGINE = InnoDB;

CREATE TABLE vermittlung (
    id INT PRIMARY KEY AUTO_INCREMENT,
    bewerbung_id INT NOT NULL UNIQUE,
    tier_id INT NOT NULL,
    mitarbeiter_id INT NOT NULL,
    vermittelt_am DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    beendet_am DATETIME NULL,
    beendigungsgrund ENUM('rueckgabe', 'verstorben', 'sonstiges') NULL,
    notiz TEXT,
    aktives_tier INT GENERATED ALWAYS AS (CASE WHEN beendet_am IS NULL THEN tier_id ELSE NULL END) STORED,
    CONSTRAINT uq_vermittlung_aktives_tier UNIQUE (aktives_tier),
    CONSTRAINT fk_vermittlung_bewerbung FOREIGN KEY (bewerbung_id) REFERENCES bewerbung(id),
    CONSTRAINT fk_vermittlung_tier FOREIGN KEY (tier_id) REFERENCES tier(id),
    CONSTRAINT fk_vermittlung_mitarbeiter FOREIGN KEY (mitarbeiter_id) REFERENCES mitarbeiter(id),
    CONSTRAINT ck_vermittlung_zeitraum CHECK (beendet_am IS NULL OR beendet_am >= vermittelt_am),
    CONSTRAINT ck_vermittlung_beendigung CHECK (
        (beendet_am IS NULL AND beendigungsgrund IS NULL)
        OR (beendet_am IS NOT NULL AND beendigungsgrund IS NOT NULL)
    )
) ENGINE = InnoDB;

-- AP15 (context/CLAUDE_CODE_PRIORITAETEN.md herunterladen.md): Ereignis-Log, keine reine
-- Statusanzeige - jede Zeile ist eine abgeschlossene, bereits fertig formulierte Benachrichtigung
-- (Text wird von der schreibenden Prozedur/dem Trigger vorformuliert, siehe P6-7b), keine
-- Logik/Uebersetzung im Frontend. Nur fuer Interessenten (AP15-Scope, keine Mitarbeiter-
-- Benachrichtigungen gefordert). `bewerbung_id` ist bewusst NULLABLE: deckt alle in AP15
-- genannten Ereignisse ab (Termin, Bewerbung, Reservierung, Vermittlung, verstorben haengen alle
-- an einer bewerbung_id), erlaubt aber auch rein profilbezogene Benachrichtigungen ohne
-- Bewerbungsbezug, ohne das Schema spaeter aendern zu muessen. Kein ON DELETE auf bewerbung_id
-- (Historie, wird nie geloescht, siehe Kommentar an bewerbung oben) - wird also nie ausgeloest.
-- Bewusst keine Ereignistyp-/Kategorie-Spalte (kein Ueberbau laut Vorgabe): AP15 verlangt nur
-- Text, Zeitstempel, Empfaenger, Gelesen/Ungelesen - Frontend kann bei Bedarf ueber eine optionale
-- `bewerbung_id` zum jeweiligen Tier/Termin verlinken. Spalte heisst `nachricht`, nicht `text`
-- (TEXT ist ein SQL-Datentypname, als Spaltenname bewusst vermieden).
CREATE TABLE benachrichtigung (
    id INT PRIMARY KEY AUTO_INCREMENT,
    interessent_id INT NOT NULL,
    bewerbung_id INT NULL,
    erstellt_am TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    nachricht VARCHAR(500) NOT NULL,
    gelesen BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_benachrichtigung_interessent FOREIGN KEY (interessent_id) REFERENCES interessent(id) ON DELETE CASCADE,
    CONSTRAINT fk_benachrichtigung_bewerbung FOREIGN KEY (bewerbung_id) REFERENCES bewerbung(id),
    CONSTRAINT ck_benachrichtigung_gelesen CHECK (gelesen IN (0, 1)),
    INDEX idx_benachrichtigung_interessent (interessent_id, gelesen, erstellt_am)
) ENGINE = InnoDB;

-- Bildverwaltung (docs/image-management-plan.md, Product Owner-Freigabe 2026-11-29): loest die
-- bisherige Einzelspalte tier.foto_url ab (siehe ALTER TABLE tier DROP COLUMN foto_url am Ende
-- von 03_demo_daten/01_demo_profile.sql, nach der Datenmigration der bisherigen 25 Zuordnungen).
-- UNIQUE(tier_id): aktueller Scope ist weiterhin "hoechstens ein Bild pro Tier" (keine Galerie),
-- jetzt aber ohne die Einschraenkung, dass derselbe Speicherschluessel (dieselbe Bilddatei) nur
-- einmal verwendet werden darf - mehrere Tiere derselben Rasse/Art koennen also dasselbe
-- Rassefoto teilen (kein UNIQUE auf speicher_schluessel). ON DELETE CASCADE auf tier_id: ein
-- geloeschtes/archiviertes Tier (sp_tier_loeschen setzt nur status = 'geloescht', loescht die
-- Zeile selbst nicht) behaelt sein Bild; ein tatsaechlich entferntes Tier (nur in Testfixtures,
-- siehe 07_tests) nimmt die Bildzeile mit, kein verwaister Verweis.
CREATE TABLE tier_bild (
    id                  INT AUTO_INCREMENT PRIMARY KEY,
    tier_id             INT NOT NULL UNIQUE,
    speicher_schluessel VARCHAR(255) NOT NULL,
    content_type        VARCHAR(100) NOT NULL,
    groesse_bytes       INT NOT NULL,
    ist_ki_generiert    BOOLEAN NOT NULL DEFAULT 0,
    hochgeladen_von     INT NULL,
    hochgeladen_am      DATETIME NOT NULL,
    CONSTRAINT fk_tier_bild_tier FOREIGN KEY (tier_id) REFERENCES tier(id) ON DELETE CASCADE,
    CONSTRAINT fk_tier_bild_mitarbeiter FOREIGN KEY (hochgeladen_von) REFERENCES mitarbeiter(id),
    CONSTRAINT ck_tier_bild_ist_ki_generiert CHECK (ist_ki_generiert IN (0, 1)),
    CONSTRAINT ck_tier_bild_groesse CHECK (groesse_bytes > 0)
) ENGINE = InnoDB;

DELIMITER $$

CREATE TRIGGER trg_bewerbung_pruefen
BEFORE INSERT ON bewerbung
FOR EACH ROW
BEGIN
    DECLARE v_status VARCHAR(30);

    SELECT status INTO v_status FROM tier WHERE id = NEW.tier_id FOR UPDATE;

    IF v_status <> 'verfuegbar' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tier ist nicht verfuegbar.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM interessent WHERE id = NEW.interessent_id AND aktiv = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Interessentenprofil ist nicht aktiv.';
    END IF;
END$$

CREATE TRIGGER trg_vermittlung_pruefen
BEFORE INSERT ON vermittlung
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM bewerbung b
        JOIN tier t ON t.id = b.tier_id
        JOIN mitarbeiter m ON m.standort_id = t.standort_id
        WHERE b.id = NEW.bewerbung_id
          AND b.tier_id = NEW.tier_id
          AND b.status = 'angenommen'
          AND m.id = NEW.mitarbeiter_id
          AND t.status = 'reserviert'
          AND t.reserviert_fuer_bewerbung_id = NEW.bewerbung_id
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Vermittlung nur ueber sp_vermitteln abschliessen.';
    END IF;
END$$

-- Eine Reservierung muss immer zu einer laufenden Bewerbung fuer genau dieses Tier gehoeren.
CREATE TRIGGER trg_tier_reservierung
BEFORE UPDATE ON tier
FOR EACH ROW
BEGIN
    IF NEW.reserviert_fuer_bewerbung_id IS NOT NULL THEN
        IF NOT EXISTS (
            SELECT 1 FROM bewerbung b
            WHERE b.id = NEW.reserviert_fuer_bewerbung_id
              AND b.tier_id = NEW.id
              AND b.status IN ('offen', 'in_pruefung', 'angenommen')
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Reservierung braucht eine laufende Bewerbung fuer dieses Tier.';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_vermittlung_beenden_pruefen
BEFORE UPDATE ON vermittlung
FOR EACH ROW
BEGIN
    IF OLD.beendet_am IS NOT NULL AND NEW.beendet_am IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Eine beendete Vermittlung kann nicht wieder geoeffnet werden.';
    END IF;

    -- Gleiches Vorgehen wie beim Vermitteln: die Prozedur reserviert das Tier vorher.
    IF NOT (NEW.beendet_am <=> OLD.beendet_am) THEN
        IF NOT EXISTS (
            SELECT 1 FROM tier t
            WHERE t.id = NEW.tier_id
              AND t.status = 'reserviert'
              AND t.reserviert_fuer_bewerbung_id = NEW.bewerbung_id
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Vermittlung nur ueber sp_vermittlung_beenden beenden.';
        END IF;
    END IF;
END$$

-- P0.2: serverseitige Standortberechtigung beim direkten Tier-Schreiben aus der Oberflaeche
-- (ui/queries.py fuehrt INSERT/UPDATE auf tier ohne Prozeduraufruf aus). Vertrag mit den
-- schreibenden Prozeduren in 05_prozeduren: diese setzen vor ihrem eigenen UPDATE/DELETE auf
-- tier `SET @pm_ist_admin = 1;` als bewussten Bypass (sie haben bereits eine eigene, staerkere
-- Standortpruefung ueber ihren p_mitarbeiter-Parameter). Fail-closed per Design: sind die
-- Sitzungsvariablen nicht gesetzt (NULL), wird blockiert, nicht durchgelassen.
CREATE TRIGGER trg_tier_standort_pruefen_insert
BEFORE INSERT ON tier
FOR EACH ROW
BEGIN
    IF NOT (@pm_ist_admin <=> 1) THEN
        IF NOT EXISTS (
            SELECT 1 FROM mitarbeiter
            WHERE id = @pm_mitarbeiter_id AND standort_id = NEW.standort_id
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres.';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_tier_standort_pruefen_update
BEFORE UPDATE ON tier
FOR EACH ROW
BEGIN
    IF NOT (@pm_ist_admin <=> 1) THEN
        IF NOT EXISTS (
            SELECT 1 FROM mitarbeiter
            WHERE id = @pm_mitarbeiter_id AND standort_id = NEW.standort_id
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres.';
        END IF;
    END IF;
END$$

-- Backend Engineer, AP11/bekannter Gap (team/roadmap.md): bisher pruefte kein Trigger, ob der
-- eingetragene Mitarbeiter ueberhaupt am Standort des betroffenen Tieres arbeitet. Termine werden
-- direkt per INSERT angelegt (keine eigene Prozedur, siehe ui/queries.py:termin_anlegen), darum
-- hier als Trigger statt in einer Prozedur.
CREATE TRIGGER trg_termin_pruefen
BEFORE INSERT ON termin
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM bewerbung b
        JOIN tier t ON t.id = b.tier_id
        JOIN mitarbeiter m ON m.standort_id = t.standort_id
        WHERE b.id = NEW.bewerbung_id
          AND m.id = NEW.mitarbeiter_id
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres dieser Bewerbung.';
    END IF;
END$$

-- P6-7b (AP15): "neuer Terminvorschlag" fuer jede Terminart (auch die automatisch von
-- sp_vermitteln angelegte Nachkontrolle, siehe 05_vermitteln.sql - bewusst nicht ausgenommen,
-- ist fachlich ebenfalls ein neuer Terminvorschlag). AFTER INSERT statt in einer Prozedur, weil
-- Termine weiterhin direkt per INSERT angelegt werden (siehe trg_termin_pruefen oben) - so greift
-- die Benachrichtigung unabhaengig vom Schreibpfad. Natuerlich idempotent: ein INSERT erzeugt
-- immer genau einen neuen Termin und damit genau eine Benachrichtigung, kein Wiederholungsrisiko.
CREATE TRIGGER trg_termin_benachrichtigen
AFTER INSERT ON termin
FOR EACH ROW
BEGIN
    INSERT INTO benachrichtigung (interessent_id, bewerbung_id, nachricht)
    SELECT b.interessent_id, b.id,
           CONCAT('Neuer Terminvorschlag fuer ', t.name, ': ',
               CASE NEW.art
                   WHEN 'gespraech' THEN 'Gespraech'
                   WHEN 'kennenlernen' THEN 'Kennenlernen'
                   ELSE 'Nachkontrolle'
               END,
               ' am ', DATE_FORMAT(NEW.zeitpunkt, '%d.%m.%Y um %H:%i Uhr'), '.')
    FROM bewerbung b JOIN tier t ON t.id = b.tier_id
    WHERE b.id = NEW.bewerbung_id;
END$$

-- P6-7b (AP15): "Bewerbung geprueft/angenommen/abgelehnt". AFTER UPDATE statt in jeder einzelnen
-- Prozedur, weil bewerbung.status an mehreren Stellen direkt per UPDATE geaendert wird (sowohl aus
-- ui/queries.py:bewerbung_status_setzen ohne eigene Prozedur, als auch intern in
-- sp_reservieren/sp_vermitteln) - ein Trigger deckt alle Schreibpfade einheitlich ab, statt die
-- Benachrichtigungslogik mehrfach zu duplizieren. 'zurueckgezogen' (Interessent zieht die eigene
-- Bewerbung zurueck, z. B. sp_interessent_loeschen) ist bewusst ausgenommen - niemand muss ueber
-- die eigene soeben ausgefuehrte Aktion benachrichtigt werden, und es steht auch nicht in der
-- AP15-Ereignisliste. Idempotent per Bedingung OLD.status <> NEW.status: ein UPDATE, das den
-- Status nicht tatsaechlich aendert (z. B. ein wiederholter Aufruf), erzeugt keine Zeile.
CREATE TRIGGER trg_bewerbung_benachrichtigen
AFTER UPDATE ON bewerbung
FOR EACH ROW
BEGIN
    IF NEW.status <> OLD.status AND NEW.status IN ('in_pruefung', 'angenommen', 'abgelehnt') THEN
        INSERT INTO benachrichtigung (interessent_id, bewerbung_id, nachricht)
        VALUES (
            NEW.interessent_id, NEW.id,
            CASE NEW.status
                WHEN 'in_pruefung' THEN 'Ihre Bewerbung wird jetzt geprueft.'
                WHEN 'angenommen' THEN 'Ihre Bewerbung wurde angenommen.'
                ELSE 'Ihre Bewerbung wurde abgelehnt.'
            END
        );
    END IF;
END$$

-- Backend Engineer, Bildverwaltung (docs/image-management-plan.md Abschnitt 2/4/9): tier_bild
-- ist eine eigene Tabelle, der bestehende Standort-Trigger auf `tier`
-- (trg_tier_standort_pruefen_insert/_update) deckt sie nicht automatisch ab. Gleiches
-- fail-closed-Muster wie dort: @pm_ist_admin/@pm_mitarbeiter_id werden vom Aufrufer gesetzt
-- (Session-Variablen, siehe ui/queries.py:tier_speichern fuer das Vorbild bei Direktschreibzugriffen
-- bzw. sp_tier_foto_setzen/sp_tier_foto_loeschen in 05_prozeduren/10_tier_foto_setzen.sql und
-- 11_tier_foto_loeschen.sql fuer den Prozedur-Zugriffspfad); NULL zaehlt als "kein Admin". Je ein
-- Trigger pro Ereignis, da MySQL keine Mehrfachereignis-Trigger erlaubt - inhaltlich identisch zur
-- einen in der Planungsrunde benannten Pruefung, nur auf INSERT/UPDATE/DELETE aufgeteilt (DELETE
-- zusaetzlich zu den beiden Vorbild-Triggern auf tier, weil tier_bild im Gegensatz zu tier per
-- DELETE statt per Status-Update entfernt wird, siehe sp_tier_foto_loeschen).
CREATE TRIGGER trg_tier_bild_standort_pruefen_insert
BEFORE INSERT ON tier_bild
FOR EACH ROW
BEGIN
    IF NOT (@pm_ist_admin <=> 1) THEN
        IF NOT EXISTS (
            SELECT 1 FROM tier t
            JOIN mitarbeiter m ON m.standort_id = t.standort_id
            WHERE t.id = NEW.tier_id AND m.id = @pm_mitarbeiter_id
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres.';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_tier_bild_standort_pruefen_update
BEFORE UPDATE ON tier_bild
FOR EACH ROW
BEGIN
    IF NOT (@pm_ist_admin <=> 1) THEN
        IF NOT EXISTS (
            SELECT 1 FROM tier t
            JOIN mitarbeiter m ON m.standort_id = t.standort_id
            WHERE t.id = NEW.tier_id AND m.id = @pm_mitarbeiter_id
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres.';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_tier_bild_standort_pruefen_delete
BEFORE DELETE ON tier_bild
FOR EACH ROW
BEGIN
    IF NOT (@pm_ist_admin <=> 1) THEN
        IF NOT EXISTS (
            SELECT 1 FROM tier t
            JOIN mitarbeiter m ON m.standort_id = t.standort_id
            WHERE t.id = OLD.tier_id AND m.id = @pm_mitarbeiter_id
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Mitarbeiter gehoert nicht zum Standort des Tieres.';
        END IF;
    END IF;
END$$

DELIMITER ;
