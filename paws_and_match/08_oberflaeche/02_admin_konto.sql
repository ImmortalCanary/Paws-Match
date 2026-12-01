-- Adminkonto fuer die Oberflaeche - bewusst in einem eigenen, optionalen Skript getrennt von
-- 01_benutzerkonten.sql (P0-3, docs/architecture-review.md Abschnitt 6/ADR-5,
-- team/decisions.md 2026-11-29/2026-12-01).
--
-- Hintergrund: eine kuenftige oeffentlich erreichbare Azure-Instanz soll NUR
-- 01_benutzerkonten.sql ausfuehren (Tabelle benutzerkonto + Mitarbeiter-Demokonten, die dort
-- bewusst online nutzbar bleiben) und diesen Schritt auslassen - der Admin-Demozugang
-- (Matching-Gewichte/Mindestscore aendern) soll auf einer oeffentlichen Instanz nicht
-- automatisch mitgeseedet werden. Fuer die lokale Testinstanz bzw. Praesentationen weiterhin
-- bewusst zusaetzlich ausfuehren (siehe README.md Abschnitt 3, Installationsreihenfolge).
--
-- Setzt voraus, dass 01_benutzerkonten.sql (Tabelle benutzerkonto) bereits ausgefuehrt wurde.
-- Passwort: siehe internes Entwicklungsprotokoll (team/decisions.md 2026-12-01) - nicht mehr
-- oeffentlich dokumentiert. Der Hash ist ein bcrypt-Hash; die Oberflaeche prueft ihn mit der
-- Bibliothek bcrypt.
USE paws_match;
SET NAMES utf8mb4;

INSERT INTO benutzerkonto (email, passwort_hash, rolle, mitarbeiter_id) VALUES
    ('admin@example.org', '$2b$10$J.4d98B5nGggpMl5cfwVyuH3PELAx20qUa9vHD79vvjbNHBQu6fFG', 'admin', NULL);

SELECT rolle, COUNT(*) AS konten FROM benutzerkonto GROUP BY rolle;
