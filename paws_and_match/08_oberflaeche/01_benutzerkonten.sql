-- Anmeldedaten fuer die Oberflaeche: Tabelle benutzerkonto plus ein Demokonto je Mitarbeiter.
--
-- Das Adminkonto wird bewusst NICHT mehr hier angelegt, sondern in einem eigenen, optionalen
-- Folgeskript (02_admin_konto.sql, siehe dort fuer die Begruendung) - P0-3,
-- docs/architecture-review.md Abschnitt 6/ADR-5, team/decisions.md 2026-11-29/2026-12-01:
-- eine kuenftige oeffentliche Azure-Instanz soll den Admin-Demozugang nicht automatisch
-- mitseeden, waehrend die Mitarbeiter-Demokonten dort weiterhin online nutzbar bleiben sollen.
-- Lokale/Praesentations-Installationen fuehren weiterhin beide Skripte aus (siehe README.md
-- Abschnitt 3).
USE paws_match;
SET NAMES utf8mb4;

DROP TABLE IF EXISTS benutzerkonto;

CREATE TABLE benutzerkonto (
    id INT PRIMARY KEY AUTO_INCREMENT,
    email VARCHAR(150) NOT NULL UNIQUE,
    passwort_hash VARCHAR(255) NOT NULL,
    rolle ENUM('mitarbeiter', 'admin') NOT NULL,
    -- Admins haengen an keinem Standort, Mitarbeiterkonten immer.
    mitarbeiter_id INT NULL,
    aktiv BOOLEAN NOT NULL DEFAULT TRUE,
    angelegt_am DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_benutzerkonto_mitarbeiter FOREIGN KEY (mitarbeiter_id) REFERENCES mitarbeiter(id),
    CONSTRAINT uq_benutzerkonto_mitarbeiter UNIQUE (mitarbeiter_id),
    CONSTRAINT ck_benutzerkonto_rolle CHECK (
        (rolle = 'admin' AND mitarbeiter_id IS NULL)
        OR (rolle = 'mitarbeiter' AND mitarbeiter_id IS NOT NULL)
    ),
    CONSTRAINT ck_benutzerkonto_email CHECK (email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$'),
    CONSTRAINT ck_benutzerkonto_aktiv CHECK (aktiv IN (0, 1))
) ENGINE = InnoDB;

-- Mitarbeiter-Demokonten. Passwort fuer alle: siehe internes Entwicklungsprotokoll
-- (team/decisions.md 2026-12-01) - nicht mehr oeffentlich dokumentiert.
-- Der Hash ist ein bcrypt-Hash; die Oberflaeche prueft ihn mit der Bibliothek bcrypt.
INSERT INTO benutzerkonto (email, passwort_hash, rolle, mitarbeiter_id)
SELECT m.email, '$2b$10$J.4d98B5nGggpMl5cfwVyuH3PELAx20qUa9vHD79vvjbNHBQu6fFG', 'mitarbeiter', m.id
FROM mitarbeiter m;

SELECT rolle, COUNT(*) AS konten FROM benutzerkonto GROUP BY rolle;
