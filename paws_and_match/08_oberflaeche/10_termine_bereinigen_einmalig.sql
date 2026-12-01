-- EINMALIGES Aufraeumen bestehender Daten (nicht Teil der CI).
--
-- Setzt veraltete offene Termine auf 'storniert', die vor Einfuehrung der Trigger aus
-- 05_prozeduren/12_termine_statuslogik.sql entstanden sind: Termine zu abgelehnten oder
-- zurueckgezogenen Bewerbungen, zu beendeten Vermittlungen und zu verstorbenen, nicht
-- vermittelbaren oder archivierten Tieren. Vergangene bestaetigte Termine bleiben als
-- Historie stehen. Das Skript kann gefahrlos mehrfach laufen.
USE paws_match;
SET NAMES utf8mb4;

UPDATE termin t
JOIN bewerbung b ON b.id = t.bewerbung_id
JOIN tier ti ON ti.id = b.tier_id
SET t.status = 'storniert'
WHERE (t.status = 'vorgeschlagen' OR (t.status = 'bestaetigt' AND t.zeitpunkt >= NOW()))
  AND (
        b.status IN ('abgelehnt', 'zurueckgezogen')
        OR ti.status IN ('verstorben', 'nicht_vermittelbar', 'geloescht')
        OR EXISTS (
            SELECT 1 FROM vermittlung v
            WHERE v.bewerbung_id = b.id AND v.beendet_am IS NOT NULL
        )
  );

SELECT ROW_COUNT() AS stornierte_termine;
