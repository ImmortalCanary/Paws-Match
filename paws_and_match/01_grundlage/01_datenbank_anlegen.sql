-- Non-destruktiv (P0-4, docs/architecture-review.md Abschnitt 6/ADR-4): legt die Datenbank nur
-- an, falls sie noch nicht existiert. Eine vorhandene Datenbank mit echten Daten wird hier NIE
-- geloescht - dadurch ist die normale, nummerierte Installationsreihenfolge sicher gegen
-- versehentlichen Komplettverlust durch einen erneuten Lauf (z. B. in CI/Produktivbetrieb).
--
-- Fuer einen bewussten kompletten Neuaufbau (lokale Testinstanz, Idempotenz-Tests,
-- scripts/reset_demo.sh) gibt es das separate, nie automatisch aufgerufene Skript
-- 00_datenbank_zuruecksetzen.sql im selben Ordner - das muss vorher von Hand ausgefuehrt werden.
--
-- 0900_ai_ci ist der Standard von MySQL 8. Mit unicode_ci gab es Fehler bei Textvergleichen in Funktionen.
CREATE DATABASE IF NOT EXISTS paws_match
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;

USE paws_match;
