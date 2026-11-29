# Testbericht: Extrem-, Last- und Robustheitskampagne (Paws & Match)

Abschlussbericht zu Phase 8 aus `context/Testfälle.md`. Grundlage sind die acht
Durchläufe der Phase-10-Kampagne (`team/tasks.md`, Einträge P10-0 bis P10-7) sowie
`docs/lasttest-rohdaten-phase5.md` (Rohdaten Last-/Skalierungstests). Dieser Bericht
fasst zusammen und priorisiert; er wiederholt keine Messungen, die bereits real
ausgeführt und dort protokolliert sind. Alle genannten Zahlen stammen aus tatsächlich
ausgeführten Testläufen gegen die lokale MySQL-Instanz (127.0.0.1:3399, MySQL 8.4.13,
`paws_match`) bzw. aus real ausgeführtem `pytest ui/tests`.

Zwei Befunde aus dieser Kampagne sind bereits als offene Fragen in
`team/decisions.md` an den Product Owner protokolliert (siehe Abschnitt 6) und werden
hier nur eingeordnet, nicht neu entschieden:
- Non-Determinismus/Performance der Matching-Views (Phase 5, `team/decisions.md`
  Eintrag 2026-11-29 „Priorisierung eines Last-/Skalierungsbefunds…“).
- Fehlendes Login-Rate-Limit (Phase 7, `team/decisions.md` Eintrag 2026-11-29
  „Priorisierung eines Sicherheitsbefunds…“).

---

## 1. Zusammenfassung

**Gesamtanzahl Tests (finale Vollregression, real ausgeführt, siehe Anhang für die
vollständigen Befehle):**

| Testlauf | Ergebnis |
|---|---|
| `01_orts_tests.sql` | 62/62 bestanden |
| `02_matching_tests.sql` | 56/56 bestanden |
| `03_prozedur_tests.sql` | 114/114 bestanden (inkl. Demodaten-Fingerprint-Test) |
| `04_extrem_tests.sql` | 162/162 bestanden |
| **SQL-Tests gesamt** | **394/394, 0 Fehlschläge** |
| `pytest ui/tests -q` | **137 passed**, 0 failed (39 Warnings, keine Fehler) |
| **Gesamt (SQL + Python)** | **531 Tests, 531 bestanden, 0 gescheitert** |

Bestanden/gescheitert je Phase (aus `04_extrem_tests.sql`, kumulative Zählung wie im
Testlauf selbst geführt):

| Phase (Testfälle.md) | Neue Tests in dieser Phase | Kumuliert bestanden | Status |
|---|---|---|---|
| Phase 0 – Testdaten-Infrastruktur | kein eigener Testfall-Zähler (Prozedur-Verifikation, siehe P10-0) | – | PASS (alle Verifikationsschritte erfolgreich) |
| Phase 1 – Constraint-Grenzfälle | 46 | 46/46 | PASS |
| Phase 2 – Trigger-Tests | 36 | 82/82 | PASS |
| Phase 3 – Prozeduren/`fn_bezirk_id` | 14 | 96/96 | PASS |
| Phase 4 – Matching-Score-Extremfälle | 34 | 130/130 | PASS |
| Phase 5 – Last-/Skalierungstests | kein `test_ergebnis`-Zähler (Messungen, siehe Abschnitt 3/4) | – | PASS (mit dokumentierten Grenzen, siehe dort) |
| Phase 6 – Nebenläufigkeit | 6 Szenarien (`pytest`) | 6/6 | PASS |
| Phase 7 – Robustheit/Sonderfälle | 32 (SQL) + 7 (`pytest`) | 162/162 (SQL) | PASS |

**Kritische Funde zuerst (Details und Priorisierung in Abschnitt 6):**

1. **P0/P1-Kandidat (zur Entscheidung vorgelegt, siehe `team/decisions.md`):**
   Alle drei Matching-Views materialisieren pro Abfrage einen vollständigen,
   ungefilterten `CROSS JOIN tier × interessent`, bevor nach `interessent_id`/`tier_id`
   gefiltert wird. Das führt zu echtem **Non-Determinismus**: dieselbe Prozedur
   (`sp_vorschlaege_fuer_interessent`) lief bei identischer Datenmenge (1.000×1.000)
   für einen Interessenten ohne Treffer in 0,4–0,7 s, für einen mit echten Treffern in
   2 min 53,9 s.
2. **P1-Kandidat:** Kein `LIMIT`/keine Pagination in `sp_vorschlaege_fuer_interessent`
   (`01_vorschlaege_fuer_interessent.sql:39`), `sp_vorschlaege_fuer_tier`
   (`02_vorschlaege_fuer_tier.sql:39`) und `ui/queries.py::vermittlungen()` (Zeile
   908 ff.) – Ergebnismenge strukturell unbegrenzt.
3. **Sicherheitsbefund (zur Entscheidung vorgelegt):** Kein Rate-Limit/keine Sperre
   nach falschen Login-Versuchen (`ui/auth.py::pruefe_anmeldung()`, Zeile 73 ff.) –
   5 falsche Passwörter verhalten sich wie 1 Versuch.
4. **Datenstatus-Verhalten bestätigt wie dokumentiert (kein Bug):**
   `datenstatus = 'zu_pruefen'` wird in keiner Matching-View und keiner
   `ui/queries.py`-Funktion gefiltert – entspricht der README-Dokumentation, ist aber
   in der Demodatenbank folgenreich, da alle 33 Standorte `zu_pruefen` sind.
5. **Keine Dateninkonsistenz unter Nebenläufigkeit gefunden:** Alle 6 Phase-6-Szenarien
   (konkurrierende Reservierung/Bewerbung/Vermittlung/Interessentenanlage, Deadlock,
   Mehrfachklick-Schutz) verhielten sich korrekt – keine doppelten Schreibvorgänge,
   kein inkonsistenter Zustand, InnoDB löst den konstruierten Deadlock sauber auf.

Keine der 531 real ausgeführten Tests ist fehlgeschlagen. Die beiden unter 1./3.
genannten Funde sind **Architektur-/Sicherheitsfragen, keine fehlgeschlagenen Tests** –
das zugrunde liegende Verhalten ist genau das gemessene, erwartete Verhalten des
aktuellen Codes, nur fachlich/sicherheitstechnisch möglicherweise unerwünscht.

---

## 2. Detailtabellen je Phase

Bei Hunderten von constraint-/trigger-/formel-Einzeltests wird pro Testgruppe
zusammengefasst (nicht jede der 394 SQL- bzw. 137 Python-Einzelzeilen), mit
Fundstelle als Datei + Zeilenbereich. Alle Gruppen aus `team/tasks.md` P10-0 bis
P10-7 sind abgedeckt.

### Phase 0 – Testdaten-Infrastruktur (P10-0)

| Testfall | Erwartung | Tatsächlich | Status | Fundstelle |
|---|---|---|---|---|
| `sp_testdaten_generieren(50,20,30)` erzeugt realistisch verteilte Daten, IDs ≥ 900001 | Korrekte Verteilung über Tierarten/Bezirke/Status, keine FK-Fehlpaarung | 50/20/30 Zeilen korrekt verteilt, 0 FK-Fehlpaarungen (LEFT-JOIN-Gegenprobe) | PASS | `paws_and_match/07_tests/00_testdaten_infrastruktur.sql` |
| `sp_testdaten_aufraeumen()` entfernt alle Testzeilen ≥ 900001 | Zeilenanzahl vor/nach exakt identisch | `tier 116/116, interessent 20/20, bewerbung 5/5`, keine Reste in Nebentabellen | PASS | ebenda |
| Wiederholbarkeit (2× generieren+aufräumen), Leerlauf `(0,0,0)`, Doppelaufruf Aufräumen | Fehlerfrei, idempotent | Alle Fälle fehlerfrei | PASS | ebenda |
| Parametervalidierung (`p_bewerbungen > p_tiere*p_interessenten`, Parameter außerhalb 0–300000) | Fehler erwartet | Fehler ausgelöst wie erwartet | PASS | ebenda |
| Drei originale Testdateien nach Infrastruktur-Installation | weiterhin grün | 62/56/114 unverändert grün | PASS | `01_orts_tests.sql`, `02_matching_tests.sql`, `03_prozedur_tests.sql` |

### Phase 1 – Constraint-Grenzfälle (46 Tests, `04_extrem_tests.sql` Z. 69–300)

| Testgruppe | Erwartung | Tatsächlich | Status | Fundstelle |
|---|---|---|---|---|
| 1. `zeit_stunden`/`allein_stunden` (0/24 vs. 24,1, Summe 24 vs. 24,1) – 6 Tests | Grenzwerte gültig, direkt daneben ungültig | Alle 6 PASS; ein Erwartungstext generalisiert, da `zeit_stunden=24,1` zwei CHECKs gleichzeitig verletzt (dokumentiert) | PASS | Z. 69–95 |
| 2. `erfahrung` (0/5 vs. −1/6), `aktivitaet` (1/5 vs. 0/6) – 8 Tests | Grenzen beidseitig korrekt erzwungen | 8/8 PASS | PASS | Z. 97–121 |
| 3. `max_entfernung_km` (5/250 vs. 4/255, 7 für MOD-5) – 5 Tests | Grenzen + Schrittweite erzwungen | 5/5 PASS | PASS | Z. 123–140 |
| 4. Koordinaten (±90/±180 vs. 90,000001/180,000001, Breite ohne Länge) – 5 Tests | Grenzen + Paarzwang erzwungen | 5/5 PASS | PASS | Z. 142–160 |
| 5. E-Mail (gültig, ohne Punkt, Leerzeichen, leer, NULL) – 5 Tests | CHECK bzw. NOT NULL greift | 5/5 PASS | PASS | Z. 162–182 |
| 6. PLZ (00000/99999 vs. 1234/abcde) – 4 Tests | Grenzen + Format erzwungen | 4/4 PASS | PASS | Z. 184–198 |
| 7. UNIQUE (E-Mail, Bewerbungspaar, Vermittlung) – 3 Tests | Duplikat abgelehnt | 3/3 PASS | PASS | Z. 200–245 |
| 8. FK-/Löschschutz (Bewerbung auf unbekanntes Tier, Tierheim/Tier/Interessent mit Historie) – 4 Tests | FK-Schutz greift | 4/4 PASS | PASS | Z. 247–272 |
| 9. Feldlängen (`nachricht` 500/501, `name` 120/121, `pseudonym` 80/81) – 6 Tests | Grenze gültig, direkt darüber „Data too long" | 6/6 PASS | PASS | Z. 274–300 |

### Phase 2 – Trigger-Tests (36 Tests, `04_extrem_tests.sql` Z. 302–629)

| Testgruppe | Erwartung | Tatsächlich | Status | Fundstelle |
|---|---|---|---|---|
| 1. `trg_bewerbung_pruefen` (5 Nicht-verfügbar-Status + inaktiver Interessent + Erfolgsfall) – 7 Tests | Blockiert bei nicht `verfuegbar`/inaktiv, erfolgreich sonst | 7/7 PASS | PASS | Z. 310–359 |
| 2. `trg_tier_reservierung` + `ck_tier_reservierung` (beide Richtungen) – 7 Tests | Reservierung nur auf passende, offene Bewerbung; Rücksetzen korrekt | 7/7 PASS (1. Lauf durch `trg_tier_standort_pruefen_update`-Bypass-Vergessen fehlgeschlagen, selbst korrigiert) | PASS | Z. 360–419 |
| 3. `trg_tier_standort_pruefen_insert/_update` fail-closed/Bypass/legitim – 8 Tests | Ohne Session-Var blockiert, Admin-Bypass funktioniert, richtiger Mitarbeiter erfolgreich | 8/8 PASS | PASS | Z. 420–470 |
| 4. `trg_vermittlung_pruefen`/`trg_vermittlung_beenden_pruefen` – 5 Tests | Direktes INSERT ohne Vorbedingung blockiert, Wiedereröffnen blockiert | 5/5 PASS | PASS | Z. 471–531 |
| 5. `trg_termin_pruefen` + `trg_termin_benachrichtigen` – 3 Tests | Fremder Standort blockiert, genau 1 Benachrichtigung je Termin/Nachkontrolle | 3/3 PASS | PASS | Z. 532–566 |
| 6. `trg_bewerbung_benachrichtigen` No-Op-Regeln – 2 Tests | Status-UPDATE auf gleichen Wert / `zurueckgezogen` erzeugt 0 Zeilen | 2/2 PASS | PASS | Z. 567–591 |
| 7. Massen-UPDATE über 1.000 Bewerbungen – 2 Tests | Erwartete Benachrichtigungsanzahl exakt dynamisch berechnet | 800 erwartet, 800 tatsächlich; Demodaten danach unverändert | PASS | Z. 592–629 |

### Phase 3 – Prozeduren/Funktionen (14 Tests, `04_extrem_tests.sql` Z. 630–848)

| Testfall | Erwartung | Tatsächlich | Status | Fundstelle |
|---|---|---|---|---|
| `sp_vermitteln` mit nur vorgeschlagenem Termin | Blockiert | Blockiert wie erwartet | PASS | Z. 667–687 |
| `sp_vermitteln` doppelter Aufruf derselben Bewerbung | Zweiter Aufruf schlägt sauber fehl, keine Duplikate | Bestätigt; „idempotent" = fehlerfrei-fehlschlagend, nicht still-erfolgreich (Interpretationshinweis an Product Owner, siehe `team/decisions.md`-Historie) | PASS | Z. 688–724 |
| `sp_reservieren`-Mehrfachaufruf auf bereits reservierte eigene Bewerbung | Fehler | Fehler wie erwartet | PASS | Z. 725–740 |
| `sp_vermittlung_beenden` Grund `sonstiges` → `nicht_vermittelbar` | Korrekter Folgetierstatus | Bestätigt | PASS | Z. 741–747 |
| `ck_vermittlung_zeitraum` (`beendet_am < vermittelt_am`) | CHECK blockiert | CHECK greift | PASS | Z. 748–809 |
| `fn_bezirk_id` 3 Tippfehler bei langem Wort | NULL (keine Erkennung) | NULL bestätigt (Levenshtein-Distanz vorab auf 3 verifiziert) | PASS | Z. 810–830 |
| `fn_bezirk_id` synthetisch mehrdeutiger Treffer (Distanz 1 zu zwei Kandidaten) | NULL | NULL bestätigt | PASS | Z. 831–848 |
| Bereits vorhandene Abdeckung geprüft, nicht dupliziert (`sp_interessent_loeschen`, `sp_tier_loeschen`, `sp_termin_status_setzen`, Nachkontrolltermin-Arithmetik u. a.) | – | In `03_prozedur_tests.sql` bereits vollständig abgedeckt, keine neuen Tests nötig | – | `paws_and_match/07_tests/03_prozedur_tests.sql` |

### Phase 4 – Matching-Score-Extremfälle (34 Tests, `04_extrem_tests.sql` Z. 849–1251)

| Testgruppe | Erwartung | Tatsächlich | Status | Fundstelle |
|---|---|---|---|---|
| Leeres Interessentenprofil + Tier ohne Geburtsdatum | Kein Crash, `match_prozent` NULL | Bestätigt; `datenabdeckung_prozent` real minimal 20,0 (nie 0, siehe Befund unten) | PASS* | Z. 861–918 |
| Divisions-Sonderfälle `min_zeit=0`/`max_allein=0`/`min_wohnflaeche=0`/`monatskosten=0` | Definierte Sonderwerte statt Crash/Division durch 0 | Bestätigt inkl. dokumentierter CASE-Reihenfolge-Asymmetrie (NULL vs. 0 je nach Spalte) | PASS | Z. 919–1002 |
| Budget-Verhältnisse (0,5×/1,99×/2,0×/0) + Aktivitätsabstand (0–4) | Erwartete Stufenwerte | Exakt bestätigt (0,5/0,995/1,0/0) | PASS | Z. 1003–1042 |
| Gewichtungssumme 99/101 (`match_prozent` NULL), fehlende Kategorie (`gewichtung_vollstaendig=0`) | Wie beschrieben, inkl. Wiederherstellung der Originalwerte | Bestätigt, Originalwerte nach Test exakt wiederhergestellt | PASS | Z. 1043–1068 |
| Mindestscore 0 und 100 | Exakte Teilmengen aus `matching_vorschlaege_alle` | Bestätigt, Einstellung danach zurückgesetzt | PASS | Z. 1069–1073 |
| Entfernung an Umkreisgrenze (±0,1 km), ohne Koordinate, Wunschstandort schlägt Entfernung | `pruefung_offen` bzw. korrekte Kategorie | Bestätigt (Koordinaten-Deltas vorher auf 100,00/100,10 km kalibriert) | PASS | Z. 1074–1125 |
| Charakter (keine Wünsche/keine Tier-Charaktere/100 %/0 %) | NULL bzw. Extremwerte | Bestätigt | PASS | Z. 1126–1168 |
| Verträglichkeit alle 4 Kombinationen (ok/0,5/0/NULL) | Wie Formel | Bestätigt | PASS | Z. 1169–1203 |
| Konsistenzprüfung `sp_vorschlaege_fuer_interessent` vs. `matching_vorschlaege_alle`, 20 Interessenten | 0 Abweichungen | 0 Abweichungen, 286 Zeilen beiderseits identisch | PASS | Z. 1204–1251 |

\* Ein dokumentierter Befund ohne Testfehler: `datenabdeckung_prozent` kann strukturell nie 0 erreichen (Kategorie „Tierart" ist immer erfasst), wörtlich erwartete „0" in `Testfälle.md` war so nicht erreichbar – als Beobachtung, nicht als Fehlschlag gewertet (bereits mit Team Lead abgestimmt, siehe `team/tasks.md` P10-4).

### Phase 5 – Last- und Skalierungstests

Keine Pass/Fail-Tabelle (Messungen, keine Assertions) – siehe Abschnitt 3/4 für die
Skalierungstabelle/-kurve und `docs/lasttest-rohdaten-phase5.md` für alle Rohdaten/
Befehle. Kurzstatus je Punkt aus `Testfälle.md`:

| Punkt | Status | Fundstelle |
|---|---|---|
| 1–3. Laufzeit/`EXPLAIN`/Wachstumsverhalten | Vollständig gemessen (100×100 bis 1.000×1.000 voll, 10k×10k Datenaufbau real + abgebrochene Messung, 100k×100k nur `EXPLAIN`-Kostenschätzung) | `docs/lasttest-rohdaten-phase5.md` Z. 38–180 |
| 4. 50.000 passende Tiere | Nicht wie im Ziel simulierbar (begründet), stattdessen Code-Beleg „kein LIMIT" | `docs/lasttest-rohdaten-phase5.md` Z. 182–216 |
| 5. Massen-UPDATE 50.000 Zeilen | Gemessen: 6,82 s, linear, unkritisch | `docs/lasttest-rohdaten-phase5.md` Z. 219–244 |
| 6. 10.000 Benachrichtigungen, Lesezeit | Gemessen, Index-Befund dokumentiert | `docs/lasttest-rohdaten-phase5.md` Z. 246–296 |
| 7. Historienwachstum (100.000 Vermittlungen) | Real aufgebaut, Matching-Views referenzieren `vermittlung` nachweislich nicht | `docs/lasttest-rohdaten-phase5.md` Z. 298–364 |

### Phase 6 – Nebenläufigkeit (6/6 Szenarien, `ui/tests/test_nebenlaeufigkeit_phase6.py`)

Siehe Abschnitt 5 für die Detailtabelle (erwartet vs. tatsächlich je Szenario).

### Phase 7 – Robustheit und Sonderfälle (32 SQL-Tests + 7 Python-Tests)

| Punkt | Erwartung | Tatsächlich | Status | Fundstelle |
|---|---|---|---|---|
| 1. Tier/Interessent mit jeder optionalen Spalte NULL, alle 5 Matching-Views + beide Vorschlagsprozeduren + beide Löschprozeduren | Kein Crash | Bestätigt, `match_prozent` korrekt NULL | PASS | `04_extrem_tests.sql` Z. 1258–1272 |
| 2. Umlaute/Sonderzeichen-Roundtrip (ß/ü/ö/ä/é in 7 Feldern) | Bytegleicher Roundtrip | 7/7 bestätigt, zusätzlich UI-Seitenaufbau ohne Mojibake | PASS | `04_extrem_tests.sql` Z. 1273–1372; `ui/tests/test_umlaute.py` (Phase-7-Ergänzung in `test_robustheit_phase7.py` Z. 95–117) |
| 3. Zeitzonen/Schaltjahr (31.12. 23:59, 29.02.) | Werterhaltung, Nachkontrolltermin-Formel korrekt über Schaltjahr | Bestätigt (eigener Rechenfehler im Testentwurf selbst gefunden/korrigiert) | PASS | `04_extrem_tests.sql` Z. 1422–1476 |
| 4. NULL-Exzesse | Kein Crash | Mit Punkt 1 kombiniert bestätigt | PASS | `04_extrem_tests.sql` Z. 1258–1272 |
| 5a. Session-Timeout (20 Min.) | Zugriff nach Ablauf abgelehnt | Bestätigt, Gegenprobe (1 Min.) bleibt angemeldet | PASS | `ui/tests/test_robustheit_phase7.py` Z. 118–179 |
| 5b. 5× falsches Passwort, bcrypt-Verifikation | Rate-Limit dokumentieren, Hash-Format prüfen | **Kein Rate-Limit vorhanden** (Befund, siehe Abschnitt 6 P1/Sicherheit); bcrypt-Hash bestätigt echtes bcrypt | PASS (als Test), Befund offen | `ui/tests/test_robustheit_phase7.py` Z. 180–223; `ui/auth.py` Z. 73 ff. |
| 6. `datenstatus='zu_pruefen'` in Matching/Ausgabe | Dokumentiertes Verhalten verifizieren | Bestätigt: keine View/Query filtert nach `datenstatus`, entspricht README | PASS | `04_extrem_tests.sql` Z. 1373–1421 |

---

## 3. Skalierungstabelle

Alle Werte real gemessen, sofern nicht ausdrücklich als „extrapoliert"/„Kostenschätzung" gekennzeichnet (Quelle: `docs/lasttest-rohdaten-phase5.md`).

| Datenstufe (T×I) | Laufzeit Matching-View (`matching_score`, erzwungen voll, ohne `eignung`-Filter) | Laufzeit Prozedur (`sp_vorschlaege_fuer_interessent`) | EXPLAIN-Kurzfassung | linear/quadratisch | Temp-Tables auf Disk |
|---|---|---|---|---|---|
| 100×100 (216×120 real) | 4,11 s | – (nicht einzeln gemessen) | `basis`-CTE materialisiert, Table-Scan auf `interessent` | Kalibrierpunkt | nicht gemessen |
| 300×300 (416×320 real) | 28,11 s | – | wie oben | k≈1,18 (100→300) | **3** von 10 `Created_tmp_tables` (Disk) |
| 1.000×1.000 (1.116×1.020 real) | 202,8 s (3 min 22,8 s) | 173,9 s (Demo-Interessent mit 34 Treffern) / 0,4–0,7 s (Interessent ohne Treffer) | `d`-Seite nutzt Index auf `interessent_id`, `punkte`-CTE trotzdem einmal vollständig materialisiert (cost≈1,37e6, rows≈1,14e6) | k≈0,92 (300→1000); k≈1,03 (100→1000) gesamt | ja (ab ≈133.000 Paaren) |
| 10.000×10.000 (10.116×10.020 real aufgebaut) | Abgebrochen nach >196 s (`KILL QUERY`, Zeitbudget-Regel) | Abgebrochen nach >196 s | nicht erhoben (Abbruch vor Planermittlung relevant) | extrapoliert ≈5 h (nicht gemessen) | zu erwarten (Trend ab 300er-Stufe) |
| 100.000×100.000 (100.116×100.020 real aufgebaut, nur für Historien-Item 7) | **Nicht ausgeführt** – nur `EXPLAIN` (Kostenschätzung) | nicht ausgeführt | `Materialize CTE basis if needed (cost=16,6e9, rows=9,82e9)` | extrapoliert ≈20 Tage (nicht gemessen) | zu erwarten |

Zusätzliche, vom Matching-Kostenmodell unabhängige Lastpunkte (zur Einordnung, nicht Teil der CROSS-JOIN-Skalierung):

| Operation | Datenmenge | Laufzeit | Charakter |
|---|---|---|---|
| Massen-UPDATE `tier` (Trigger-Subquery `trg_tier_standort_pruefen_update`) | 50.008 Zeilen | 6,82 s | linear, unkritisch |
| Benachrichtigungen lesen (Produktionsquery, ungefiltert) | 7.000 Zeilen | 0,29 s | linear; Index hilft nur bei Gleichheit, nicht bei Sortierung |
| Vermittlungs-Historie lesen (admin. Übersicht, ungefiltert) | 100.000 Zeilen | 2,27 s | linear, indexierte Nested-Loops |

---

## 4. Skalierungskurve

![Skalierungskurve: Laufzeit vs. Datenmenge (log-log)](skalierungskurve-phase5.png)

Log-log-Darstellung der erzwungen vollen `matching_score`-Messung (ohne
`eignung`-Filter, garantiert immer die teure Kreuzmenge). Gefüllte Punkte = real
gemessen; offene Punkte = Extrapolation aus der gemessenen Wachstumsrate, bewusst
nicht ausgeführt (Zeitbudget-Risiko, siehe `docs/lasttest-rohdaten-phase5.md`).

| Datenstufe | T×I (Paare) | Laufzeit | Status |
|---|---|---|---|
| 100×100 | 25.920 | 4,11 s | gemessen |
| 300×300 | 133.120 | 28,11 s | gemessen |
| 1.000×1.000 | 1.138.320 | 202,8 s | gemessen |
| 10.000×10.000 | ≈101.362.320 | ≈18.000 s (≈5 h) | extrapoliert (k≈1,0–1,2) |
| 100.000×100.000 | ≈10.013.602.320 | ≈1.750.000 s (≈20 Tage) | extrapoliert (k≈1,0–1,2); `EXPLAIN`-Kostenschätzung real erhoben (cost=16,6 Mrd., rows=9,82 Mrd.) |

Die drei gemessenen Punkte ergeben einen Wachstumsexponenten von k≈1,0–1,2 bezogen
auf T×I (siehe `docs/lasttest-rohdaten-phase5.md` Z. 104–115) – das entspricht
**quadratischem Wachstum in der Datenmenge N**, wenn T und I beide proportional zu N
wachsen (wie in den Testfälle.md-Stufen vorgesehen).

---

## 5. Nebenläufigkeits-Ergebnisse (Phase 6)

Alle Szenarien real mit Python-Threads (je eigener DB-Verbindung) gegen die laufende
Instanz ausgeführt, dreimal wiederholt (18/18 Einzelläufe grün). Quelle:
`ui/tests/test_nebenlaeufigkeit_phase6.py`.

| # | Szenario | Erwartete Konsistenz | Tatsächliche Konsistenz | Status | Fundstelle |
|---|---|---|---|---|---|
| 1 | 100× `sp_reservieren` auf dieselbe Bewerbung | Genau 1 Erfolg, kein inkonsistenter Zustand | 1 Erfolg + 99× sauberer Fehler („Reservierung in diesem Status nicht moeglich."), Endzustand korrekt (`tier.status='reserviert'`) | PASS | `test_nebenlaeufigkeit_phase6.py:72` |
| 2 | 100 gleichzeitige Bewerbungen auf dasselbe Tier | Alle 100 erfolgreich, Tier bleibt `verfuegbar` | 100/100 Erfolge, 0 Fehler, Tier `verfuegbar` | PASS | `test_nebenlaeufigkeit_phase6.py:145` |
| 3 | 2 Mitarbeiter, gleichzeitig `sp_vermitteln` auf dieselbe Bewerbung | Genau 1 Vermittlung | 1 Erfolg + 1× sauberer Fehler, `COUNT(vermittlung)=1` | PASS | `test_nebenlaeufigkeit_phase6.py:215` |
| 4 | 100 gleichzeitige Interessentenanlagen, identische E-Mail | Genau 1 Erfolg | 1 Erfolg + 99× Fehler 1062 (UNIQUE) | PASS | `test_nebenlaeufigkeit_phase6.py:304` |
| 5 | Deadlock: Tier/Bewerbung in umgekehrter Sperrreihenfolge | InnoDB löst auf, DB bleibt sauber lesbar | 1 Erfolg + 1× `1213 (40001) Deadlock found`, danach sauber lesbar, kein Timeout | PASS | `test_nebenlaeufigkeit_phase6.py:379` |
| 6 | 2× gleichzeitiges Tier-Anlegen mit identischem `tier_anlage_token` | Dieselbe `tier_id`, nur 1 Tier | Beide Aufrufe liefern dieselbe `tier_id`, `COUNT(tier)=1` | PASS | `test_nebenlaeufigkeit_phase6.py:457` |

**Ergebnis:** In keinem der 6 Szenarien wurde eine Dateninkonsistenz, ein Hänger oder
eine stillschweigend doppelte Schreiboperation gefunden. Die bestehende
Sperrreihenfolge in `sp_reservieren`/`sp_vermitteln` (`FOR UPDATE`) verhindert
Deadlocks im Normalbetrieb; Szenario 5 umgeht diese Reihenfolge bewusst mit rohem SQL,
um einen echten Deadlock zu erzwingen – das bestätigt die Schutzwirkung, statt einen
Bug zu belegen.

---

## 6. Schwachstellen mit Priorisierung

Priorisierung: **P0** = Datenverlust/Korruption, **P1** = falsches Ergebnis, **P2** =
Performance. Nur Empfehlungen, keine Implementierung vorgenommen.

### P0/P1-Kandidat – Matching-Performance-Non-Determinismus (CROSS JOIN ohne Vorfilter)

**Befund:** `matching_entscheidung`, `matching_kriterien`/`matching_score` und
`matching_vorschlaege(_alle)` (`04_matching/01_matching_entscheidung.sql:37`,
`02_matching_score.sql:79`) bilden einen ungefilterten `CROSS JOIN tier ×
interessent` über die komplette Tabelle. Ein `WHERE interessent_id=X` erreicht nur
die günstige `matching_entscheidung`-Seite, nicht die teure `punkte`-Aggregation –
die wird pro Abfrage immer einmal **vollständig** über alle Tiere×Interessenten der
Datenbank materialisiert, sobald mindestens ein `eignung='geeignet'`-Treffer
existiert.

**Warum das mehr ist als reine P2-Performance (Begründung, keine eigene
Entscheidung):** Die Laufzeit hängt nicht nur von der Datenmenge ab, sondern vom
Zufall, ob irgendwo in der Datenbank ein einziges geeignetes Tier für diesen
Interessenten existiert – real gemessen 0,4–0,7 s vs. 2 min 53,9 s bei identischer
Datenmenge (1.000×1.000), je nachdem. Das ist kein „langsam bei viel Last", sondern
„unvorhersagbar langsam, sobald ein Treffer existiert" – und ein Treffer ist der
Normalfall, nicht die Ausnahme. Für eine Produktivinstanz mit wachsendem Tierbestand
bedeutet das: Antwortzeiten können ohne Vorwarnung von Sekundenbruchteilen auf
mehrere Minuten springen, abhängig von Daten, die der Endnutzer nicht sieht. Das
Team stuft das als **mindestens P1 (potenziell gravierender als reine Quadratik)**
ein, möchte aber die endgültige P0/P1-vs-P2-Einordnung nicht selbst vorwegnehmen –
siehe die bereits gestellte, noch offene Frage in `team/decisions.md` (Eintrag
2026-11-29).

**Lösungsvorschläge (nur Empfehlung):**
- **Kandidaten-Vorfilter vor dem CROSS JOIN:** harte Ausschlusskriterien (Tierart,
  Standort/Suchzone, Budget, Wohnfläche) bereits in einer indexierten `WHERE`/`JOIN`-
  Bedingung anwenden, bevor die teure Score-Aggregation läuft, statt sie erst nach
  der vollen Materialisierung herauszufiltern.
- **Materialisierung je Einzelabfrage vermeiden:** für den Einzelfall
  „ein Interessent" bzw. „ein Tier" eine eigene, auf diese eine Zeile reduzierte
  Berechnungsvariante der Prozeduren anbieten, statt über die allgemeine
  Mehrfach-CROSS-JOIN-View zu gehen.
- **Batch-/Materialisierungsstrategie:** `matching_score` zeitgesteuert oder
  ereignisgetrieben in eine materialisierte Tabelle vorrechnen (Refresh bei
  Tier-/Interessentenänderung), statt bei jeder Leseanfrage neu zu berechnen.
- **Pagination/`LIMIT`** in `sp_vorschlaege_fuer_interessent`/`_fuer_tier` (siehe
  nächster Punkt) würde das Symptom „große Ergebnismenge" lindern, aber nicht die
  zugrunde liegende teure Materialisierung selbst beheben.

### P1 – Fehlendes `LIMIT`/Pagination

**Befund:** `sp_vorschlaege_fuer_interessent` (`01_vorschlaege_fuer_interessent.sql:39`),
`sp_vorschlaege_fuer_tier` (`02_vorschlaege_fuer_tier.sql:39`) und
`ui/queries.py::vermittlungen()` (Zeile 908 ff.) geben die komplette, unsortiert
nicht begrenzte Ergebnismenge zurück. Bei realistisch wachsenden Datenmengen (z. B.
50.000 echte Treffer für einen Interessenten) wäre das eine sehr große, in einem
Rutsch in den Anwendungsspeicher geladene Ergebnismenge.

**Lösungsvorschlag:** `LIMIT`/`OFFSET`-Parameter (oder Keyset-Pagination über
`match_prozent`/`id`) in beiden Prozeduren und in `vermittlungen()` ergänzen; UI
entsprechend um Seitennavigation erweitern.

### P2 – Index-Mismatch bei Benachrichtigungen

**Befund:** Der vorhandene Index `idx_benachrichtigung_interessent (interessent_id,
gelesen, erstellt_am)` ist für ein `WHERE gelesen=0`-Szenario ideal (liefert Treffer
und Sortierung ohne Filesort), wird aber von der tatsächlichen Produktionsquery
(`ui/queries.py::benachrichtigungen()`, Zeile 735 ff.) nicht so genutzt, da diese nie
nach `gelesen` filtert – es bleibt ein zusätzlicher Filesort-Schritt. Bei der realen
Demodatenmenge (Faktor < 10.000) ist das messtechnisch nicht relevant, würde aber bei
wachsender Historie je Interessent zunehmend spürbar.

**Lösungsvorschlag:** entweder die Query um eine `gelesen`-Vorfilterung ergänzen
(z. B. zwei getrennte Abfragen „ungelesen zuerst" + „Rest nachladen"), oder den Index
um eine zusätzliche, zur tatsächlichen Sortierung passende Variante ergänzen – beides
nur als Kandidat, keine Implementierung vorgenommen (nicht QA-Dateibereich).

### P2 – Platten-Temp-Tables ab ≈133.000 Tier×Interessent-Paaren

**Befund:** `Created_tmp_disk_tables > 0` bereits ab der 300er-Testdatenstufe
(`tmp_table_size`/`max_heap_table_size` auf MySQL-Standard 16 MB). Folge der oben
beschriebenen vollständigen CROSS-JOIN-Materialisierung, kein eigenständiges Problem.

**Lösungsvorschlag:** nachrangig gegenüber der strukturellen CROSS-JOIN-Lösung oben;
falls diese nicht kurzfristig umgesetzt wird, könnte eine Erhöhung von
`tmp_table_size`/`max_heap_table_size` die Symptomschwelle nach oben verschieben
(reine Linderung, keine strukturelle Lösung).

### Sicherheitsbefund (zur Entscheidung vorgelegt, nicht eigenständig als P0–P2 der Matching-Logik eingeordnet) – Kein Login-Rate-Limit

**Befund:** Weder `benutzerkonto` (keine Fehlversuchszähler-/Sperrspalte) noch
`ui/auth.py::pruefe_anmeldung()` (Zeile 73 ff.) zählen, verzögern oder sperren nach
falschen Passworteingaben. 5 falsche Versuche hintereinander verhalten sich wie 1
Versuch.

**Lösungsvorschlag:** Fehlversuchszähler + zeitbasierte Sperre (z. B. nach 5
Fehlversuchen 60–300 s Sperre) in `benutzerkonto` ergänzen und in
`pruefe_anmeldung()` auswerten. Bereits als offene Frage an den Product Owner
vorgelegt (Einordnung Demo-Limit vs. zu behebender Befund), hier nicht neu
entschieden.

---

## 7. Empfohlene Betriebsgrenze

Aus den **real gemessenen** Werten (Abschnitt 3, keine Extrapolation):

> **Performant bis ca. 1.000 Tiere × 1.000 Interessenten, solange kein Interessent
> einen `eignung='geeignet'`-Treffer hat (Antwortzeit < 1 s).**
> **Sobald mindestens ein Treffer existiert, kostet dieselbe Abfrage bei dieser
> Datenmenge bereits ca. 174–203 Sekunden** (gemessen: 173,9 s für
> `sp_vorschlaege_fuer_interessent` mit 34 echten Treffern, 202,8 s für die erzwungen
> volle `matching_score`-Berechnung).

Mit anderen Worten: Es gibt **keine** Datenstufe in den real gemessenen Bereichen
(100×100 bis 1.000×1.000), bei der die Matching-Abfrage für einen Interessenten mit
echten Treffern durchgehend unter einer Sekunde bliebe – bereits bei 300×300 lag die
erzwungen volle Berechnung bei 28,11 s. Die einzige verlässlich performante
Betriebsgrenze im aktuellen Architekturzustand ist daher eng:

> **Empfehlung für die Präsentation:** „Demo-Niveau performant bei der aktuellen
> Demodatenmenge (116 Tiere × 20 Interessenten, Antwortzeiten im
> Millisekundenbereich, nicht separat in Phase 5 gemessen, aber durch alle
> 394+137 funktionalen Tests gegen genau diese Datenmenge belegt). Ab ca. 300–1.000
> Tieren/Interessenten mit realistischer Trefferquote ist mit Antwortzeiten im
> Bereich von Sekunden bis mehreren Minuten zu rechnen – **nicht** für einen
> Live-Produktivbetrieb mit wachsendem Tierbestand geeignet, ohne vorher die unter
> Abschnitt 6 empfohlene Architekturänderung (Vorfilter vor dem CROSS JOIN bzw.
> Materialisierung) umzusetzen."

10.000×10.000 und 100.000×100.000 sind im aktuellen Architekturzustand **nicht**
praxistauglich (extrapoliert ≈5 Stunden bzw. ≈20 Tage für eine erzwungen volle
Berechnung) und daher ausdrücklich **nicht** als Betriebsgrenze empfehlbar, ohne
vorherige strukturelle Änderung.

---

## 8. Anhang: Testausführungs-Logs (repräsentative Auszüge)

Alle Befehle real gegen `127.0.0.1:3399` (`paws_match`) ausgeführt mit
`mysql.exe -uroot -h127.0.0.1 -P3399 --default-character-set=utf8mb4 < <datei>`
sowie `pytest ui/tests -q` (Projekt-venv).

### Finale Vollregression (dieser Durchlauf, 2026-11-29)

```
=== 01_orts_tests.sql ===
...
tests  bestanden  fehlgeschlagen  gesamtergebnis
62     62         0               ALLE ORTS-TESTS BESTANDEN

=== 02_matching_tests.sql ===
...
tests  bestanden  fehlgeschlagen  gesamtergebnis
56     56         0               ALLE MATCHING-TESTS BESTANDEN

=== 03_prozedur_tests.sql ===
...
112  Tier ohne Historie loeschbar                                kein Fehler                      kein Fehler                      OK
113  Tier geloescht inkl. Charakter, Beduerfnis und Merkliste    0                                 0                                 OK
114  Demodaten nach den Tests unveraendert                       d17411edeafff9c6431a9e5b3d3628b1 d17411edeafff9c6431a9e5b3d3628b1 OK
tests  bestanden  fehlgeschlagen  gesamtergebnis
114    114        0               ALLE PROZEDUR-TESTS BESTANDEN

=== 04_extrem_tests.sql ===
...
160  Nachkontrolltermin-Formel: Schaltjahr-Vermittlung (29.02.2028) + 365 Tage ueberlaeuft auf 28.02.2029  2029-02-28 09:00:00  2029-02-28 09:00:00  1
161  Nachkontrolltermin-Formel: Jahreswechsel, Vermittlung 31.12. 23:59:59 + 1 Tag                          2026-01-01 23:59:59  2026-01-01 23:59:59  1
162  Phase 7 Aufraeumen vollstaendig: keine Reste >= 957000 in allen betroffenen Tabellen                   0                    0                    1
tests  bestanden  fehlgeschlagen  gesamtergebnis
162    162        0               ALLE EXTREM-TESTS BESTANDEN
```

**Gesamtzähler SQL:** 62 + 56 + 114 + 162 = **394 Tests, 394 bestanden, 0
fehlgeschlagen.**

```
$ .venv/Scripts/python.exe -m pytest ui/tests -q
........................................................................ [ 52%]
.................................................................        [100%]
============================== warnings summary ===============================
ui/tests/test_lesen.py: 4 warnings
ui/tests/test_nebenlaeufigkeit_phase6.py: 16 warnings
ui/tests/test_prozess.py: 9 warnings
ui/tests/test_seiten.py: 10 warnings
  .../ui/db.py:144: DeprecationWarning: Call to deprecated function stored_results...
-- Docs: https://docs.pytest.org/en/stable/how-to/capture-warnings.html
137 passed, 39 warnings in 100.95s (0:01:40)
```

**Gesamtzähler Python:** **137 Tests, 137 bestanden, 0 fehlgeschlagen** (alle
Warnings sind eine vorhandene `DeprecationWarning` aus `ui/db.py`, keine
Testfehler).

### Demodaten-Zeilenanzahl: Vergleich vor/nach der finalen Vollregression

| Tabelle | Vor (= Phase-0-Baseline) | Nach (dieser Durchlauf) |
|---|---|---|
| `tier` | 116 | 116 |
| `interessent` | 20 | 20 |
| `bewerbung` | 5 | 5 |
| `standort` | 33 | 33 |
| `vermittlung` | 0 | 0 |
| `termin` | 5 | 5 |
| `benachrichtigung` | 5 | 5 |
| `tierheim` | 39 | 39 |
| `bezirk` | 42 | 42 |
| `ort` | 31 | 31 |
| `mitarbeiter` | 10 | 10 |
| `benutzerkonto` | 11 | 11 |

Exakt identisch – Demodaten durch die gesamte Kampagne (Phase 0 bis zu diesem
Abschlusslauf) nachweislich unverändert, zusätzlich durch den Fingerprint-Test
`03_prozedur_tests.sql:114` bestätigt (`d17411edeafff9c6431a9e5b3d3628b1` vor und
nach identisch).

### Repräsentative Auszüge je Testgruppe (aus früheren Phasendurchläufen,
Originalprotokolle liegen in `team/tasks.md` P10-0 bis P10-7)

- Phase 1, Gruppe 1 (`zeit_stunden`/`allein_stunden`): „ALLE EXTREM-TESTS BESTANDEN"
  nach 46/46, dreimal wiederholt identisch.
- Phase 2, Gruppe 7 (Massen-UPDATE 1.000 Bewerbungen): erwartete Anzahl dynamisch aus
  `COUNT(*) WHERE status <> 'in_pruefung'` berechnet, 800 erwartet = 800 tatsächlich.
- Phase 5 (Lasttests): siehe `docs/lasttest-rohdaten-phase5.md` für die vollständigen
  Konsolenausgaben (`EXPLAIN ANALYZE`, `SHOW FULL PROCESSLIST`, `KILL QUERY`).
- Phase 6 (Nebenläufigkeit): `pytest ui/tests/test_nebenlaeufigkeit_phase6.py -v -s`,
  18/18 Einzelläufe über drei Wiederholungen grün, u. a. `1213 (40001): Deadlock
  found when trying to get lock; try restarting transaction` in Szenario 5 als
  erwartetes (nicht fehlerhaftes) Ergebnis protokolliert.
- Phase 7 (Robustheit): `pytest ui/tests/test_robustheit_phase7.py -v`, 7/7 bestanden,
  inkl. `test_fuenf_falsche_passwoerter_hintereinander_kein_rate_limit` (bestätigt den
  Sicherheitsbefund aus Abschnitt 6).

---

*Erstellt im Rahmen von `team/tasks.md` P10-8 (QA & Test Engineer). Keine Fachlogik
(Views/Prozeduren/Trigger/Demodaten) verändert. Neue/geänderte Dateien dieser
Kampagne: siehe Checkpoint P10-8 in `team/tasks.md`.*

**Nachtrag (P10-9, Code-Review-Nachbesserung):** Nach dem Code-Review wurden in
`00_testdaten_infrastruktur.sql` (Z. 71) und `04_extrem_tests.sql` (Z. 914/916) zwei
echte UTF-8-Umlaute außerhalb des dokumentierten Umlaut-Testblocks auf ASCII
korrigiert (`context/ENTWICKLUNG.md` §2). Reine Konventionskorrekturen an
Meldungs-/Kommentartext, **kein Testfall-Inhalt geändert**. Finale Vollregression
danach erneut 394/394 (SQL), Demodaten unverändert – Details siehe `team/tasks.md`
P10-9.
