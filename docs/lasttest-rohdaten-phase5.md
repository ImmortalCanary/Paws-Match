# Rohdaten Phase 5 — Last- und Skalierungstests

Rohdaten/Messergebnisse zu `context/Testfälle.md` Phase 5. Reiner Datenanhang (Befund-
Priorisierung, Empfehlungen und Fließtext-Bericht folgen in Phase 8 durch einen späteren
Durchlauf). Jede Messung wurde tatsächlich gegen die laufende lokale MySQL-Instanz
(127.0.0.1:3399, MySQL 8.4.13, `paws_match`) ausgeführt, kein Wert ist geschätzt, sofern
nicht ausdrücklich als Extrapolation gekennzeichnet.

Werkzeuge: `mysql.exe` CLI gegen `127.0.0.1:3399`, `sp_testdaten_generieren`/
`sp_testdaten_aufraeumen` aus `paws_and_match/07_tests/00_testdaten_infrastruktur.sql`,
Zeitmessung per Bash `time` (Wall-Clock inkl. Verbindungsaufbau, als Näherung dokumentiert)
sowie `EXPLAIN ANALYZE` für Server-interne Laufzeit.

Baseline vor Beginn (Demodaten, unverändert gehalten während der gesamten Phase):
`tier=116, interessent=20, bewerbung=5, standort=33, vermittlung=0, termin=5,
benachrichtigung=5, tierheim=39, bezirk=42, ort=31`.

Precheck vor Beginn: `01_orts_tests.sql` 62/62, `02_matching_tests.sql` 56/56,
`03_prozedur_tests.sql` 114/114, `04_extrem_tests.sql` 130/130 (Summe 362/362, 0 Fehler) —
identisch mit dem in `team/tasks.md` P10-4 dokumentierten Stand.

Verfügbarer Festplattenspeicher vor Beginn: Laufwerk C: 69 GB frei (von 237 GB), Datenverzeichnis
`%LOCALAPPDATA%\paws_mysql_test\data` ca. 220 MB.

Architektur-Referenz für die Interpretation der Zahlen (Code gelesen, nicht angenommen):
`matching_entscheidung` (`paws_and_match/04_matching/01_matching_entscheidung.sql`) und
`matching_kriterien`/`matching_score` (`paws_and_match/04_matching/02_matching_score.sql`)
bilden beide **CROSS JOIN tier × interessent** über die komplette Tabelle (Zeile 37 bzw.
Zeile 79), unabhängig von jeder äußeren `WHERE`-Bedingung. `matching_kriterien` besteht aus
elf `UNION ALL`-Zweigen über dieses Produkt, `matching_score` aggregiert das per `GROUP BY`
in einer `punkte`-CTE. Keines der drei Matching-Views (`matching_entscheidung`,
`matching_kriterien`/`matching_score`, `matching_vorschlaege_alle`/`matching_vorschlaege` in
`03_matching_vorschlaege.sql`) referenziert die Tabelle `vermittlung`
(`grep -n vermittlung paws_and_match/04_matching/*.sql` → 0 Treffer).

---

## Stufe 1: 1.000 Tiere × 1.000 Interessenten

Erzeugung: `CALL sp_testdaten_generieren(1000, 1000, 5000)` → 1,08 s. Gesamtbestand danach
(Demodaten + Fixtur): 1116 Tiere, 1020 Interessenten (T×I ≈ 1.138.320 Paare).

**Zentraler Befund (Punkt 1+3 kombiniert):** `EXPLAIN ANALYZE SELECT * FROM matching_score
WHERE interessent_id = 900500` lief **4 min 6,83 s** (241 Zeilen zurückgeliefert wären es
nie geworden, es wurde nur die eine `interessent_id`-Zeile selektiert). Der ausgeführte Plan
materialisiert die komplette `basis`-CTE (`Materialize CTE basis if needed`, cost=1,37e6,
rows=1,14e6) **einmal** und scannt sie danach zehnmal (je einmal pro `UNION ALL`-Zweig in
`matching_kriterien`, cost je Scan ≈1750-2700 ms). Das reine `EXPLAIN` (ohne `ANALYZE`, nur
Kostenschätzung, keine Ausführung) bestätigt den Grund: die `matching_entscheidung`-Seite
(`d`) bekommt den Filter `interessent_id = 900500` tatsächlich in die zugrunde liegende
`profil`-CTE hineingereicht (`Single-row index lookup on e using PRIMARY
(interessent_id='900500', ...)`, nur noch 1116 Zeilen, eine pro Tier) — **aber** die
`punkte`-CTE (aggregiert aus `matching_kriterien`/`basis`) wird **immer vollständig über
alle Tier×Interessent-Paare der gesamten Datenbank materialisiert**, bevor per Index auf die
gewünschten `(tier_id, interessent_id)`-Schlüssel zugegriffen wird. Die Filterung wird also
nicht in die teure Aggregation hineingereicht.

**Entscheidender Nebenbefund (Non-Determinismus):** Ob diese teure Materialisierung
tatsächlich bezahlt werden muss, hängt NICHT von der gewählten `interessent_id` selbst ab,
sondern davon, ob über die `eignung='geeignet'`-Filterung von `matching_vorschlaege_alle`
mindestens EIN Treffer für diesen Interessenten existiert:

| Abfrage | interessent_id | Treffer | Laufzeit (real, kein EXPLAIN) |
|---|---|---|---|
| `SELECT COUNT(*) FROM matching_score WHERE interessent_id=X` (kein `eignung`-Filter, immer voll) | 900500 (synthetisch) | 1116 (alle Tiere, Score immer berechnet) | **3 min 22,8 s** |
| `CALL sp_vorschlaege_fuer_interessent(900500)` (= `matching_vorschlaege`, `eignung='geeignet'`-Filter) | 900500 (synthetisch) | 0 | **0,43-0,65 s** |
| `CALL sp_vorschlaege_fuer_interessent(1)` (Demo-Interessent, hat echte Treffer) | 1 | 34 | **2 min 53,9 s** |
| `SELECT ... FROM matching_vorschlaege WHERE interessent_id=900500` (identische Abfrage wie die Prozedur, direkt) | 900500 | 0 | 0,65 s |

Interpretation: Die teure `punkte`-Materialisierung wird offenbar per Nested-Loop **lazy**
(„if needed") ausgeführt, angetrieben von der günstigen, gefilterten `d`-Seite
(`matching_entscheidung`). Liefert `d` für diesen einen Interessenten **keine einzige**
`eignung='geeignet'`-Zeile, wird nie in die teure `punkte`-Struktur hineingeprobt — die
Abfrage bleibt unter einer Sekunde. Sobald **mindestens ein** geeignetes Paar existiert
(z. B. Demo-Interessent 1), wird die komplette Kreuzmenge der GESAMTEN Datenbank einmal
materialisiert, und die Abfrage kostet Minuten, auch wenn am Ende nur 34 Zeilen
zurückkommen. Eine direkte `matching_score`-Abfrage ohne `eignung`-Filter (z. B. durch eine
künftige UI-Erweiterung oder einen Admin-Bericht) ist **immer** teuer, unabhängig vom
Interessenten.

`sp_vorschlaege_fuer_tier` wurde aus Zeitgründen nicht zusätzlich separat gemessen (baut auf
derselben `matching_vorschlaege`-View auf, identisches Kostenmodell nur mit vertauschten
Rollen von Tier/Interessent — durch die symmetrische CROSS-JOIN-Struktur ist keine
abweichende Größenordnung zu erwarten).

Aufräumen: `CALL sp_testdaten_aufraeumen()` nach Stufe 1, Baseline-Zeilenzahlen danach
exakt wiederhergestellt (geprüft).

---

## Wachstumskurve (Punkt 3): kleinere Kalibrierpunkte statt 10k/100k voll ausgeführt

Um das Wachstumsverhalten ohne stundenlange Einzelmessungen zu belegen, wurde dieselbe
„immer volle Kosten"-Messung (`SELECT COUNT(*) FROM matching_score WHERE interessent_id=X`,
kein `eignung`-Filter, erzwingt in jedem Fall die volle Kreuzmenge) bei mehreren kleineren
Datengrößen wiederholt (jeweils generiert, gemessen, sofort wieder aufgeräumt):

| Stufe (Fixtur) | Gesamt Tiere (T) | Gesamt Interessenten (I) | T×I | Laufzeit (real) | `Created_tmp_disk_tables` |
|---|---|---|---|---|---|
| 100×100 | 216 | 120 | 25.920 | 4,11 s | nicht gemessen |
| 300×300 | 416 | 320 | 133.120 | 28,11 s | **3** (von 10 `Created_tmp_tables`) |
| 1.000×1.000 | 1.116 | 1.020 | 1.138.320 | 202,8 s (3 min 22,8 s) | nicht erneut gemessen (s. 300er-Stufe) |

Wachstumsexponent (Zeit ∝ (T×I)^k, aus den drei Punkten paarweise berechnet):
- 100→300: k ≈ 1,18
- 300→1000: k ≈ 0,92
- 100→1000: k ≈ 1,03

Das bestätigt empirisch **k ≈ 1 bezogen auf T×I**, also **quadratisch in der Datenmenge N**
(wenn T und I beide proportional zu N wachsen, wie es die Testfälle.md-Stufen 1k/10k/100k
vorsehen) — kein linearer, sondern ein echter quadratischer Zusammenhang, zusätzlich
verschärft durch Platten-Temp-Tables bereits ab ca. 133.000 Paaren
(`Created_tmp_disk_tables=3`, `tmp_table_size`/`max_heap_table_size` stehen auf den
MySQL-Standardwerten 16 MB, siehe `SELECT @@tmp_table_size, @@max_heap_table_size` zu
Beginn der Session).

**Indexnutzung in der Kreuzmenge selbst:** `EXPLAIN` zeigt für die `basis`-CTE durchgehend
`Table scan on i` (alle Interessenten) kombiniert mit einem indexierten Zugriff auf
`standort`/`tier` (`Index lookup on t using fk_tier_standort`); ein `CROSS JOIN` ohne
einschränkendes Prädikat kann grundsätzlich nicht über einen Index verkürzt werden — das ist
keine fehlende Indexierung, sondern eine strukturelle Eigenschaft eines unbedingten
Kreuzprodukts.

---

## Stufe 2: 10.000 Tiere × 10.000 Interessenten

Erzeugung: `CALL sp_testdaten_generieren(10000, 10000, 20000)` → **5,14 s** (10116 Tiere,
10020 Interessenten, 20005 Bewerbungen danach in der DB). Plattenverbrauch danach: 275 MB
(von 220 MB zuvor, also +55 MB für 10.000 Tiere/Interessenten/Bewerbungen plus
Nebentabellen) — unkritisch bei 69 GB frei.

**Abgebrochene Messung (Zeitbudget-Regel angewendet):** `CALL
sp_vorschlaege_fuer_interessent(905000)` (ein beliebiger, nicht gezielt ausgewählter
synthetischer Interessent) überschritt **mehrfach die 180-Sekunden-Marke** und wurde nach
Prüfung von `SHOW FULL PROCESSLIST` (Query lief zu diesem Zeitpunkt bereits 196 s,
`State: executing`) aktiv per `KILL QUERY` abgebrochen — bewusst, gemäß Vorgabe „wenn eine
Messung nicht innerhalb weniger Minuten abschließt, abbrechen", statt stundenlang zu warten.
Dieses Ergebnis selbst ist bereits aussagekräftig: Bei 10.000×10.000 reicht die
„Glücks-Abkürzung" aus Stufe 1 (kein `geeignet`-Treffer → sofortige Rückgabe) nicht mehr
zuverlässig aus, weil die Wahrscheinlichkeit, dass ein zufälliger Interessent **mindestens
ein** geeignetes Tier hat, mit wachsender Tiermenge steigt — die teure Kreuzmengenberechnung
wird damit in der Praxis zum Normalfall, nicht zur Ausnahme.

**Extrapolation (nicht gemessen, aus der Wachstumskurve oben abgeleitet, k≈1 bezogen auf
T×I):** Gesamt T×I bei 10.000×10.000 ≈ 10.116 × 10.020 ≈ 101.362.320 (≈89× mehr als Stufe 1
mit 1.138.320). Hochgerechnet aus den 202,8 s der Stufe 1 ergäbe das rechnerisch ca.
**18.000 s ≈ 5 Stunden** für eine erzwungene volle Berechnung (`matching_score` ohne
Eignungsfilter) bei dieser Stufe — bewusst **nicht ausgeführt**, um die Instanz nicht
stundenlang zu blockieren (genau das vom Auftrag benannte Risiko).

Aufräumen: `CALL sp_testdaten_aufraeumen()` nach Stufe 2 (2,64 s), Baseline wiederhergestellt
(geprüft).

---

## Stufe 3: 100.000 Tiere × 100.000 Interessenten — nur Kostenschätzung, keine Ausführung

Gemäß Auftrag (expliziter Risikohinweis: CROSS JOIN bei 100k×100k = ~10 Mrd. Kombinationen)
wurde **keine** erzwungene volle Berechnung versucht. Stattdessen wurde die reale Datenmenge
im Rahmen der Historien-Simulation (Stufe/Item 7 unten) tatsächlich auf 100.116 Tiere ×
100.020 Interessenten gebracht und dort ein reines `EXPLAIN` (Kostenschätzung, **keine**
Ausführung, Kosten von Sekundenbruchteilen) erhoben:

```
Materialize CTE basis if needed  (cost=16.6e+9..16.6e+9 rows=9.82e+9)
```

Das bestätigt die Größenordnung aus der Aufgabenstellung fast exakt: **9,82 Mrd.** geschätzte
Zeilen in der materialisierten Kreuzmenge (erwartet ca. 10,01 Mrd. aus 100.116×100.020,
Abweichung durch den tatsächlichen GROUP-BY/JOIN-Overhead der Kostenschätzung). Mit derselben
Kalibrierung wie oben (202,8 s für 1.138.320 Zeilen) ergäbe eine erzwungene volle Ausführung
rechnerisch ca. **1.750.000 s ≈ 20 Tage** — eindeutig außerhalb jedes vertretbaren
Testzeitbudgets, daher **nicht ausgeführt**, exakt wie im Auftrag als Risiko benannt.

Row-Erzeugung selbst (ohne Matching-Abfrage) ist dagegen unkritisch: die 100.000
Tiere+100.000 Interessenten für die Historien-Simulation wurden in den Setup-Skripten unten
in deutlich unter einer Minute erzeugt (reine `INSERT ... SELECT`, kein CROSS JOIN).

---

## Item 4: Vorschlagsprozedur bei sehr vielen passenden Tieren (Ziel 50.000, nicht erreichbar)

**Nicht wie im Ziel (50.000 passende Tiere für einen Interessenten) simuliert — bewusst
begründet, kein übersehener Punkt:** Angesichts des oben belegten Kostenmodells (sobald ein
Interessent auch nur ein `eignung='geeignet'`-Tier hat, wird die GESAMTE
Tier×Interessent-Kreuzmenge der Datenbank einmal berechnet) würde das gezielte Erzeugen von
50.000 tatsächlich geeigneten Treffern für einen einzelnen Interessenten voraussichtlich eine
Datenmenge erfordern, die in der Nähe oder oberhalb der bereits als nicht ausführbar
eingestuften 100k×100k-Stufe liegt (jede der zahlreichen Hart-Ausschlusskriterien in
`matching_entscheidung`, z. B. Tierartwunsch, Suchzone, Entfernung, Budget, Wohnfläche, hätte
für 50.000 von z. B. 100.000 generierten Tieren gleichzeitig positiv ausfallen müssen).

**Stattdessen per Code-Prüfung (beide Prozedurdateien vollständig gelesen) und per realer
Beobachtung aus Stufe 1 belegt:**

- `paws_and_match/05_prozeduren/01_vorschlaege_fuer_interessent.sql` Zeile 34-39 und
  `02_vorschlaege_fuer_tier.sql` Zeile 34-39: **kein `LIMIT`** in beiden Prozeduren, nur
  `ORDER BY match_prozent DESC, datenabdeckung_prozent DESC, <id>`. Das Ergebnis ist
  strukturell unbegrenzt — bei 50.000 echten Treffern würden alle 50.000 Zeilen samt
  Sortierung über die komplette Treffermenge zurückgegeben, keine Seitenweise
  Begrenzung/Pagination auf SQL-Ebene vorhanden.
- Real beobachtet (Stufe 1, Demo-Interessent 1, 34 Treffer): die komplette Treffermenge wird
  in einem Rutsch zurückgegeben, keine abgeschnittene/angedeutete Ausgabe.
- Die UI (`ui/queries.py`, siehe `vermittlungen()`-Befund bei Item 7 für dasselbe Muster)
  zeigt an mehreren Stellen keine serverseitige `LIMIT`/Pagination für wachsende
  Ergebnismengen — das ist ein wiederkehrendes Architekturmuster, nicht auf die
  Matching-Vorschläge beschränkt.

**Schlussfolgerung für Item 4 (ohne eigene Entscheidung/Implementierung, nur Befund):** Bei
50.000 tatsächlichen Treffern wäre mit einer sehr großen, unsortiert aus der DB in den
Anwendungsspeicher geladenen Ergebnismenge zu rechnen (50.000 Zeilen × mehrere Textspalten
inkl. `begruendung`), ohne jede Möglichkeit, über SQL eine „Seite" davon anzufordern. Das ist
eine Kandidatenstelle für Pagination/`LIMIT`, siehe Empfehlung in Phase 8 (dort zu
priorisieren, hier nur dokumentiert).

---

## Item 5: Massen-UPDATE über 50.000 Zeilen (Trigger-Kaskade `trg_tier_standort_pruefen_update`)

Setup (nicht Teil der Messung): `CALL sp_testdaten_generieren(50000, 50, 0)` → 6,02 s, danach
Umverteilung aller 50.000 erzeugten Tiere auf `standort_id = 1`
(`SET @pm_ist_admin=1; UPDATE tier SET standort_id = 1 WHERE id BETWEEN 900001 AND 950000;`)
→ 6,14 s, Ergebnis 50.008 Tiere an Standort 1 (50.000 neue + 8 bereits vorhandene
Demo-Tiere an diesem Standort).

**Gemessene Operation (Trigger aktiv, kein Admin-Bypass):**
```sql
SET @pm_mitarbeiter_id = 1;  -- Mitarbeiter 1 ist real an Standort 1 beschaeftigt
SET @pm_ist_admin = NULL;
UPDATE tier SET beschreibung = CONCAT('Lasttest-Massenupdate ', NOW()) WHERE standort_id = 1;
```
**Ergebnis: 50.008 Zeilen betroffen, Laufzeit 6,82 s** (≈ 136 µs/Zeile für die
pro-Zeile-Subquery `trg_tier_standort_pruefen_update`, die bei jeder einzelnen der 50.008
Zeilen `SELECT 1 FROM mitarbeiter WHERE id=@pm_mitarbeiter_id AND standort_id=NEW.standort_id`
ausführt). **Kein Performanceproblem** in dieser Größenordnung — die Trigger-Kaskade skaliert
hier linear und bleibt im einstelligen Sekundenbereich, deutlich unterhalb der in
Testfälle.md befürchteten Kritikalität der Matching-Views.

Aufräumen: `CALL sp_testdaten_aufraeumen()` (2,73 s), Baseline wiederhergestellt (geprüft,
inkl. `standort`-Zeilenzahl unverändert 33 — es wurde kein neuer Standort angelegt, nur
bestehender `standort_id=1` wiederverwendet).

---

## Item 6: 10.000 Benachrichtigungen, Lesezeit bei 5.000 ungelesenen Einträgen

Setup: ein Test-Interessent (`sp_testdaten_generieren(0, 1, 0)` → ID 900001) erhält 5.000
ungelesene + 2.000 gelesene Benachrichtigungen (direktes `INSERT`, keine blockierenden
Trigger auf `benachrichtigung`); weitere 3.000 Benachrichtigungen verteilt über die 20
Demo-Interessenten füllen auf **10.005 Benachrichtigungen gesamt** auf. Setup-Laufzeit
0,53 s.

**(a) Tatsächliche Produktions-Query** (`ui/queries.py::benachrichtigungen()`, Zeile
742-750 — **filtert nicht nach `gelesen`**, lädt immer die komplette Historie eines
Interessenten):
```sql
SELECT id, erstellt_am, nachricht, gelesen, bewerbung_id
FROM benachrichtigung WHERE interessent_id = 900001 ORDER BY erstellt_am DESC;
```
7.000 Zeilen (5.000 ungelesen + 2.000 gelesen), **0,29 s**.
- Mit Index (`idx_benachrichtigung_interessent (interessent_id, gelesen, erstellt_am)`):
  `Index lookup ... (interessent_id=900001)` cost=701, danach **zusätzlicher `Sort`-Schritt**
  (Filesort), weil ohne `gelesen`-Filter die Indexreihenfolge (gruppiert nach `gelesen`,
  dann `erstellt_am`) die geforderte Gesamt-Sortierung über beide `gelesen`-Gruppen hinweg
  NICHT liefert.
- Ohne Index (`IGNORE INDEX`): `Table scan` cost=1001 + Filter + derselbe `Sort`-Schritt.
- **Befund:** Der Index hilft hier nur bei der `interessent_id`-Gleichheit (cost 701 vs.
  1001), **nicht** beim Vermeiden des Sortierschritts, weil die Produktions-Query das
  `gelesen`-Präfix des Index gar nicht nutzt (kein `WHERE gelesen=...`). Der Index ist für
  die tatsächlich ausgeführte App-Query nur teilweise passend.

**(b) Wörtliches Testfälle.md-Szenario** (`WHERE interessent_id=... AND gelesen=0`, wie es
z. B. eine Badge-Zähler-Query oder ein künftiger „nur ungelesen"-Filter ausführen würde):
- Mit Index: `Index lookup ... (interessent_id=900001, gelesen=0) (reverse)` — liefert die
  5.000 Zeilen **direkt in der geforderten Sortierreihenfolge**, **kein** separater
  `Sort`-Schritt, cost=501.
- Ohne Index: `Table scan` cost=1001 + Filter + `Sort` (Filesort).
- Bei nur 10.005 Zeilen insgesamt ist die reale Wand-Zeit in beiden Fällen ca. 0,29 s
  (Datenmenge zu klein, um den Unterschied in Sekunden sichtbar zu machen) — der
  strukturelle Unterschied (ein Index-Zugriff ohne Sort vs. Tabellenscan + Filter + Sort)
  ist aber im Ausführungsplan eindeutig belegt und würde bei wachsender Gesamtmenge
  (>10.005) zunehmend spürbar.

**Einordnung (nur Befund, keine Änderung vorgenommen):** Der vorhandene Index ist für ein
`gelesen=0`-gefiltertes Szenario ideal zugeschnitten, wird von der tatsächlichen
Produktionsabfrage aber nicht in dieser Form genutzt, weil diese nie nach `gelesen` filtert.

Aufräumen: manuelles `DELETE ... WHERE nachricht LIKE 'Lasttest-Benachrichtigung (andere)%'`
für die 3.000 Zeilen bei Demo-Interessenten (liegen außerhalb des von
`sp_testdaten_aufraeumen()` automatisch erfassten Bereichs `interessent_id >= 900001`) plus
`CALL sp_testdaten_aufraeumen()` für Interessent 900001 (CASCADE entfernt dessen 7.000
Benachrichtigungen automatisch). Baseline danach exakt wiederhergestellt (`benachrichtigung`
wieder bei 5), geprüft.

---

## Item 7: Historien-Wachstum (100.000 beendete Vermittlungen)

**Zielgröße 100.000 erreicht** (nach einem Korrekturdurchlauf, siehe unten). Aufbau rein
set-basiert (kein `sp_vermitteln`/`sp_vermittlung_beenden`-Aufruf, da deren Prozedurlogik
keinen Massen-Modus kennt), aber unter **echter** Beachtung von `trg_vermittlung_pruefen`
(keine Admin-Bypass-Möglichkeit für diesen Trigger, siehe `03_tabellen_anlegen.sql` Zeile
380-398 — jede eingefügte `vermittlung`-Zeile musste eine tatsächlich dazu passende
`bewerbung.status='angenommen'` + `tier.status='reserviert'` +
`tier.reserviert_fuer_bewerbung_id` + einen real am Tier-Standort beschäftigten Mitarbeiter
vorweisen):

1. `sp_testdaten_generieren(100000, 100000, 0)` (Tiere/Interessenten, keine
   Bewerbungen aus dem Generator, da dessen bijektive div/mod-Paarbildung bei
   `p_tiere=p_interessenten=p_bewerbungen` fälschlich alle Bewerbungen auf denselben
   Tier-Datensatz abgebildet hätte).
2. Eigene 1:1-Paarbildung Tier↔Interessent↔Bewerbung (`900000+k` auf allen drei Seiten),
   Status direkt `angenommen`.
3. **Erster Versuch unvollständig:** von den 100.000 Bewerbungen erhielten zunächst nur
   **30.306** tatsächlich eine `vermittlung`-Zeile, weil `trg_vermittlung_pruefen` einen am
   `tier.standort_id` beschäftigten Mitarbeiter verlangt und **nur 10 von 33 Standorten
   überhaupt Mitarbeiter haben** (`SELECT COUNT(DISTINCT standort_id) FROM mitarbeiter` → 10)
   — die generierten Tiere waren zyklisch über alle 33 Standorte verteilt. Durch eigenen
   Fehler im selben Setup-Skript (ein zu pauschales `UPDATE tier SET status='vermittelt' ...`
   über den gesamten ID-Bereich, nicht nur die bereits vermittelten 30.306) wurden zusätzlich
   die restlichen ~69.694 Tiere vorzeitig auf `status='vermittelt'` gesetzt und verloren ihre
   `reserviert`/`reserviert_fuer_bewerbung_id`-Vorbedingung. **Selbst erkannt und behoben:**
   Tiere auf die 10 tatsächlich besetzten Standorte umverteilt, betroffene Tiere wieder auf
   `reserviert` zurückgesetzt, fehlende `vermittlung`-Zeilen nachträglich eingefügt. Danach
   **100.000 von 100.000 Bewerbungen mit Vermittlung, alle mit `beendet_am` gesetzt**
   (`beendigungsgrund='rueckgabe'`, `vermittelt_am`/`beendet_am` über die letzten ~100/~90
   Tage gestaffelt, realistisch verteilt). Gesamtlaufzeit aller drei Setup-Skripte
   (Generierung + Korrektur) ca. 83 s.

**Kernbefund (Code-Beleg, siehe Architektur-Referenz oben):** Keines der Matching-Views
referenziert `vermittlung`. Matching-Entscheidungen hängen ausschließlich von `tier.status`
ab (indexiert über `idx_tier_status_art (status, tierart_id, standort_id)`), nicht vom
Inhalt der Historie. Historienwachstum kann die Matching-Performance strukturell nicht
beeinflussen — unabhängig davon bestätigt.

**Empirisch getestet:** die administrative „Vermittlungen"-Übersicht
(`ui/queries.py::vermittlungen()`, Zeile 908-932, ungefiltert — kein `standort_id`, kein
`nur_aktive`) über die vollen 100.000 Historieneinträge:
```sql
SELECT v.id, ... FROM vermittlung v
JOIN tier t ON t.id=v.tier_id JOIN standort s ON s.id=t.standort_id
JOIN bewerbung b ON b.id=v.bewerbung_id JOIN interessent i ON i.id=b.interessent_id
JOIN mitarbeiter m ON m.id=v.mitarbeiter_id
ORDER BY v.vermittelt_am DESC;
```
**100.000 Zeilen, 2,27 s.** `EXPLAIN` zeigt ausschließlich indexierte
Nested-Loop-Zugriffe (`fk_tier_standort`, `fk_vermittlung_tier`, Primärschlüssel) — lineares,
unkritisches Wachstum, fundamental anderes Kostenprofil als die Matching-Views. Einziger
Schwachpunkt: kein Index auf `vermittlung.vermittelt_am`, der abschließende `Sort` ist ein
Filesort über die komplette (unbegrenzte, `LIMIT`-lose) Ergebnismenge — bei weiterem
Wachstum (z. B. 1 Mio.) würde dieser Sort-Schritt linear mitwachsen; bei 100.000 Zeilen war
er mit 2,27 s Gesamtlaufzeit noch unauffällig.

Reale Datengröße zum Zeitpunkt dieser Messung: 100.116 Tiere, 100.020 Interessenten, 100.005
Bewerbungen, 100.000 Vermittlungen (alle beendet) — das ist zugleich die reale ~100k×100k-
Stufe, an der die `EXPLAIN`-Kostenschätzung für Stufe 3 oben erhoben wurde. Plattenverbrauch
zu diesem Zeitpunkt: 731 MB (von 220 MB Baseline) — unkritisch.

Aufräumen: `CALL sp_testdaten_aufraeumen()` (24,25 s für diese große Fixtur, deckt laut
Code auch `vermittlung WHERE tier_id >= 900001` ab). Baseline exakt wiederhergestellt
(`tier=116, interessent=20, bewerbung=5, vermittlung=0, termin=5, benachrichtigung=5,
standort=33, tierheim=39, bezirk=42, ort=31`), geprüft.

---

## Abschlussverifikation

Nach Abschluss aller Stufen: `01_orts_tests.sql` 62/62, `02_matching_tests.sql` 56/56,
`03_prozedur_tests.sql` 114/114, `04_extrem_tests.sql` 130/130 (Summe 362/362, 0 Fehler) —
identisch zum Precheck vor Beginn. Keine Fachlogik/Views/Prozeduren/Trigger verändert, keine
neuen Indizes angelegt. Alle Zeilenanzahlen (Demodaten) vor und nach der gesamten Phase 5
identisch.

**Zusammenfassung der wichtigsten Zahlen für Phase 8:**

| Messgröße | Wert |
|---|---|
| Wachstumsgesetz (Matching-Score, erzwungen voll) | quadratisch in N (k≈1,0-1,2 bezogen auf T×I, aus drei Messpunkten 100/300/1000) |
| Laufzeit bei 1k×1k (erzwungen voll, ein Interessent) | 202,8 s |
| Laufzeit bei 1k×1k (Vorschlagsprozedur, Demo-Interessent mit echten Treffern) | 173,9 s (2 min 53,9 s) |
| Laufzeit bei 1k×1k (Vorschlagsprozedur, Interessent ohne jeden Treffer) | 0,4-0,7 s |
| Extrapoliert 10k×10k (erzwungen voll) | ≈ 5 Stunden (nicht gemessen) |
| Extrapoliert 100k×100k (erzwungen voll) | ≈ 20 Tage (nicht gemessen); `EXPLAIN`-Kostenschätzung real erhoben: 9,82 Mrd. Zeilen, cost=16,6 Mrd. |
| `Created_tmp_disk_tables` | bereits ab ≈133.000 Tier×Interessent-Paaren > 0 (Plattentemp statt Speicher) |
| Massen-UPDATE 50.008 Zeilen inkl. Trigger-Subquery | 6,82 s (linear, unkritisch) |
| Benachrichtigungen lesen (7.000 Zeilen, Produktionsquery) | 0,29 s; Index hilft nur bei Gleichheit, nicht beim Sort (Query filtert nie nach `gelesen`) |
| Benachrichtigungen lesen (5.000 Zeilen, `gelesen=0`-gefiltert, Index) | kein Sort nötig (Index liefert Reihenfolge direkt) |
| Vermittlungs-Historie 100.000 Zeilen (ungefiltert, admin. Übersicht) | 2,27 s (linear, unkritisch) |
| Matching-Views vs. `vermittlung`-Tabelle | keine Referenz (Code-Beleg), Historienwachstum beeinflusst Matching nicht |
| Fehlendes `LIMIT` | `sp_vorschlaege_fuer_interessent`/`_fuer_tier` (bestätigt), `vermittlungen()` in `ui/queries.py` (bestätigt) |

---
