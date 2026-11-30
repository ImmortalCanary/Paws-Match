# Testkampagne Paws-Match: Rand-, Extrem- und Lasttests

> **Hinweis zur Nutzung:**
> Die KI hat Ausführungsberechtigung für alle
> Skripte und soll jeden Test wirklich ausführen – keine Vorschläge, keine Simulationen.

---

Du bist mit diesem Repository (`Paws-Match`) und der bereits installierten, laufenden
MySQL-Datenbank `paws_match` (Zugangsdaten in `ui/.env`, MySQL 8.4) verbunden und hast
Ausführungsberechtigung für alle Skripte. Die Datenbank ist fertig installiert – führe
KEINE Neuinstallation durch. Deine Aufgabe ist eine **vollständige Testkampagne**:
Randfälle, Extremfälle, Lasttests, Nebenläufigkeit und UI. **Führe jeden Test wirklich
aus.** Erzeuge dabei keine Änderungen an bestehender Fachlogik (Views, Prozeduren,
Trigger, Demodaten bleiben unverändert); neue Testartefakte legst du ausschließlich
unter `paws_and_match/07_tests/`, `ui/tests/` und `docs/` an.

Stelle vor Beginn sicher, dass die drei originalen Testdateien (`01_orts_tests.sql`,
`02_matching_tests.sql`, `03_prozedur_tests.sql`) auf der laufenden Datenbank grün
durchlaufen (Kurzcheck mit „ALLE … TESTS BESTANDEN", keine Neuinstallation). Falls
nicht: stoppe und berichte. 
Erstelle pro Phase mindestens einen Agent, der sich um diese Aufgaben kümmert. 

## Phase 0 – Testdaten-Infrastruktur

Erstelle eine Prozedur `sp_testdaten_generieren(p_tiere INT, p_interessenten INT,
p_bewerbungen INT)`, die realistisch verteilte synthetische Daten erzeugt
(Tierarten/Gewichte aus den Katalogen, Standorte über alle Suchzonen,
Gesundheitsmerkmale mit ~10 % belastenden Fällen, Charakterzüge, Bewerbungen über
Status verteilt). IDs ab 900001, keine Kollision mit Demodaten, Löschprozedur
`sp_testdaten_aufräumen()` dazu. Alle nachfolgenden Tests müssen wiederholbar sein
(Rollback-Transaktionen oder sauberes Aufräumen).

## Phase 1 – Constraint-Grenzfälle (jede Grenze beidseitig)

Für jede CHECK-Bedingung je ein gültiger Grenzfall und ein direkt daneben liegender
ungültiger:

- `zeit_stunden`/`allein_stunden` (0, 24, 24,1 einzeln; Summe exakt 24 vs. 24,1)
- `erfahrung` (0/5 vs. -1/6), `aktivitaet` (1/5 vs. 0/6)
- `max_entfernung_km` (5/250 vs. 4/255 sowie 7 für die MOD-5-Prüfung)
- Koordinaten (±90/±180 vs. ±90,000001; nur Breite ohne Länge)
- E-Mail (gültig, ohne Punkt, mit Leerzeichen, leerer String vs. NULL)
- PLZ (00000/99999 vs. 1234/abc)
- UNIQUE-Verletzungen (doppelte Interessenten-E-Mail, doppelte Bewerbung desselben
  Paares, doppelte Vermittlung derselben Bewerbung)
- FK-/Löschschutz (Bewerbung auf nicht existierendes Tier, Löschversuch Tierheim mit
  Standorten, Tier mit Historie, Interessent mit Historie)
- Feldlängen: `nachricht` mit 501 Zeichen, `name` mit 121+ Zeichen, `pseudonym` mit
  81+ Zeichen

## Phase 2 – Trigger-Tests (Positiv- UND Negativfall je Trigger)

- `trg_bewerbung_pruefen`: Bewerbung auf Tier in jedem Einzelstatus (`reserviert`,
  `vermittelt`, `verstorben`, `geloescht`, `nicht_vermittelbar`) und auf inaktiven
  Interessenten; Erfolgsfall mit verfügbarem Tier + aktivem Profil.
- `trg_tier_reservierung`: Reservierung auf Bewerbung für ein anderes Tier; auf
  abgelehnte/zurückgezogene Bewerbung; Statuswechsel `reserviert → verfuegbar` inkl.
  Zurücksetzen von `reserviert_fuer_bewerbung_id` (CHECK muss beide Richtungen
  erzwingen).
- `trg_tier_standort_pruefen_insert/update`: direktes INSERT/UPDATE ohne
  Session-Variablen (muss blockieren – Fail-closed), mit Mitarbeiter vom falschen
  Standort, mit `@pm_ist_admin = 1` (Bypass), und der legitime Erfolgsfall.
- `trg_vermittlung_pruefen` / `trg_vermittlung_beenden_pruefen`: direktes INSERT in
  `vermittlung`; Wiedereröffnen einer beendeten Vermittlung (`beendet_am` zurück auf
  NULL); UPDATE ohne Reservierung.
- `trg_termin_pruefen`: Termin durch Mitarbeiter eines fremden Standorts.
- Benachrichtigungs-Trigger: Status-UPDATE auf denselben Wert darf KEINE Zeile
  erzeugen; `zurueckgezogen` darf keine erzeugen; jeder neue Termin (inkl. automatische
  Nachkontrolle) genau eine; Massen-UPDATE über 1.000 Bewerbungen erzeugt exakt die
  erwartete Anzahl.

## Phase 3 – Prozeduren (Vorbedingungen, Idempotenz, Transaktionen)

- `sp_vermitteln`: ohne jeden Termin; mit Termin `status = 'vorgeschlagen'`; mit
  `abgesagtem` Termin; mit Gespräch statt Kennenlernen (und umgekehrt); wenn das Tier
  für eine ANDERE Bewerbung reserviert ist; mit konkurrierenden offenen Bewerbungen
  (müssen abgelehnt werden); doppelter Aufruf derselben Bewerbung (idempotent);
  Nachkontrolltermin exakt `vermittelt_am + einstellung.nachkontrolle_tage` und bei
  Wiederholung genau einer; Benachrichtigung erzeugt.
- `sp_reservieren` / `sp_reservierung_aufheben`: Mehrfachaufruf, Aufheben ohne
  Reservierung, Reservieren einer bereits für andere Bewerbung reservierten Situation,
  Statuskette `offen → in_pruefung` bei Reservierung.
- `sp_vermittlung_beenden`: alle drei Gründe mit korrektem Folgetierstatus
  (`rueckgabe → verfuegbar`, `verstorben → verstorben`, `sonstiges →
  nicht_vermittelbar`); `beendet_am < vermittelt_am` (CHECK); erneuter Aufruf auf
  beendeter Vermittlung; Benachrichtigung mit Sondermeldung bei `verstorben`.
- `sp_interessent_loeschen`: ohne Bewerbungen (Cascade-Löschung aller Profildaten
  verifizieren), mit Bewerbungen (Anonymisierung: persönliche Felder geleert,
  Bewerbungen zurückgezogen, Historie bleibt), mit laufender Reservierung.
- `sp_tier_loeschen`: ohne Historie (physische Löschung) vs. mit Bewerbung (Status
  `geloescht`, Historie bleibt).
- `sp_termin_status_setzen`: alle illegalen Übergänge (`abgesagt → bestaetigt`,
  `vorgeschlagen → vorgeschlagen`, `storniert → irgendwas`), beide Parameter NULL,
  beide gesetzt, fremder Mitarbeiter, fremder Interessent; Erfolgsfälle je Richtung.
- `fn_bezirk_id` / `fn_bezirk_id_pflicht`: exakte Treffer, Umlaute,
  Groß-/Kleinschreibung, Ortsteil-Aliase, Tippfehler mit 1 Fehler bei 4–5 Buchstaben,
  2 Fehlern bei längeren, 3 Fehlern (muss NULL), mehrdeutige Treffer (muss NULL),
  `fn_bezirk_id_pflicht` muss Fehler statt NULL werfen.

## Phase 4 – Matching-Score-Extremfälle

- Interessent mit komplett leeren Profildaten (alle Kategorien NULL, `match_prozent`
  NULL, `datenabdeckung_prozent = 0`, kein Crash, kein falscher Score); Tier ohne
  Geburtsdatum.
- `min_zeit = 0`, `max_allein = 0`, `min_wohnflaeche = 0`, `monatskosten = 0` (alle
  Divisions-Sonderfälle der Passungsformeln).
- Budget exakt gleich / 1,99× / 2,0× / minimal unter `monatskosten` (0,5 / knapp 1,0 /
  1,0 / 0); Aktivitätsabstand 0 bis 4.
- Gewichtungssumme 99 und 101 (muss `match_prozent` auf NULL setzen), fehlende
  Kategorie in `matching_gewichtung` (`gewichtung_vollstaendig = 0`).
- Mindestscore-Stellschraube in `matching_einstellung` auf 0 und 100.
- Entfernung exakt an der Umkreisgrenze (±0,1 km), Interessent ohne Koordinate
  (`pruefung_offen`), Wunschstandort schlägt Entfernungswert.
- Charakter (keine Wünsche, keine Tier-Charaktere, 100 % Treffer, 0 Treffer).
- Vertraeglichkeit alle vier Kombinationen je Tierart (ok / unverträglich aber nicht
  im Haushalt = 0,5 / unverträglich und im Haushalt = 0 / keine Angabe = NULL).
- Konsistenzprüfung: `sp_vorschlaege_fuer_interessent`-Ergebnis muss exakt der View
  `matching_vorschlaege_alle` mit Mindestscore entsprechen (für 20 zufällige
  Interessenten gegenprüfen).

## Phase 5 – Last- und Skalierungstests

Mit `sp_testdaten_generieren` die Stufen 1.000 / 10.000 / 100.000 Tiere × 1.000 /
10.000 / 100.000 Interessenten aufbauen (soweit in vernünftiger Zeit möglich; kleinere
Stufen vollständig, große mindestens 10k × 10k). Pro Stufe messen und protokollieren:

1. Laufzeit + `EXPLAIN ANALYZE` von `SELECT … FROM matching_score WHERE
   interessent_id = <x>` und `FROM matching_score WHERE tier_id = <x>`.
2. Laufzeit von `sp_vorschlaege_fuer_interessent` und `sp_vorschlaege_fuer_tier`.
3. Wachstumsverhalten: linear oder quadratisch (CROSS JOIN tier × interessent)?
   Dokumentiere `Created_tmp_disk_tables`, verwendete Indizes (oder Table-Scan),
   Temp-Table-Größe.
4. Vorschlagsprozedur bei einem Interessenten mit 50.000 passenden Tieren:
   Ergebnisgröße, Speicherverhalten, gibt es ein LIMIT?
5. Massen-UPDATE `UPDATE tier SET … WHERE standort_id = <x>` über 50.000 Zeilen
   (Trigger-Kaskade `trg_tier_standort_pruefen_update` mit Subquery pro Zeile) –
   Laufzeit.
6. 10.000 erzeugte Benachrichtigungen; Lesezeit „Meine Benachrichtigungen" für einen
   Interessenten mit 5.000 ungelesenen Einträgen (mit und ohne
   `idx_benachrichtigung_interessent` – vergleiche per `EXPLAIN`).
7. Historien-Wachstum: 1 Mio. beendete Vermittlungen simulieren (oder mindestens 100k)
   – prüfe, ob Matching-Views über `status = 'verfuegbar'` + Index filtern oder die
   Historie scannen.

## Phase 6 – Nebenläufigkeit und Sperrverhalten

Simuliere mit Python-Threads (je eigener DB-Verbindung):

1. 100 gleichzeitige `sp_reservieren`-Aufrufe auf **dasselbe** Tier/dieselbe Bewerbung
   – genau einer darf den Status setzen, alle anderen dürfen keinen inkonsistenten
   Zustand erzeugen.
2. 100 gleichzeitige Bewerbungen auf dasselbe Tier – alle dürfen anlegen (Tier bleibt
   `verfuegbar`), aber keine darf das Tier in einen ungültigen Zustand bringen.
3. Gleichzeitiges `sp_vermitteln` von zwei Mitarbeitern auf dieselbe Bewerbung – genau
   eine Vermittlung darf entstehen (UNIQUE + Trigger).
4. Gleichzeitiges Anlegen von Interessenten mit derselben E-Mail – genau einer
   erfolgreich.
5. Deadlock-Verhalten: gleichzeitige Transaktionen auf Tier + Bewerbung in umgekehrter
   Reihenfolge – dokumentiere Fehlermeldungen und ob die DB sauber auflöst.
6. Mehrfachklick-Schutz: zweifaches Tier-Anlegen mit demselben `tier_anlage_token` –
   muss dieselbe `tier_id` zurückgeben, nur ein Tier darf entstehen.

## Phase 7 – Robustheit und Sonderfälle

1. Leere Datenbank (frisch installiert, keine Demodaten): alle Matching-Views, beide
   Vorschlagsprozeduren, alle Löschprozeduren ohne Fehler.
2. Umlaute/Sonderzeichen roundtrip: Tierheim „Köln-Tierheim süd", Bezirk „Pankow",
   `ß`/`ü`/`é` in Name, Beschreibung, Benachrichtigungstext – Insert, Select,
   UI-Ausgabe.
3. Zeitzonen/Grenzen: `zeitpunkt` am Monats-/Jahresende (29.02., 31.12. 23:59),
   Nachkontrolltermin bei Schaltjahr.
4. NULL-Exzesse: alle optionalen Felder eines Tieres/Interessenten gleichzeitig NULL –
   Matching darf nicht crashen.
5. UI-Session-Timeout: Login, 20 Minuten Inaktivität simulieren (Session-Manipulation),
   danach Aktion – muss sauber abgelehnt werden; zusätzlich Login mit falschem Passwort
   5× (Rate-Limit/Sperrverhalten dokumentieren), bcrypt-Hash-Verifikation.
6. Datenstatus-Felder: Tierheim mit `datenstatus = 'zu_pruefen'` – darf es in
   Matching/Ausgabe auftauchen? Verifiziere das dokumentierte Verhalten.

## Phase 8 – Bericht

Schreibe alles nach `docs/testbericht-extremfaelle.md`:

1. **Zusammenfassung:** Gesamtanzahl Tests, bestanden/gescheitert je Phase, kritische
   Funde zuerst.
2. **Detailtabellen je Phase:** Testfall | Erwartung | Tatsächlich | Status
   (PASS/FAIL) | Fundstelle (Datei/Zeile).
3. **Skalierungstabelle:** Datenstufe | Laufzeit Matching-View | Laufzeit Prozedur |
   EXPLAIN-Kurzfassung | linear/quadratisch | Temp-Tables auf Disk.
4. **Skalierungskurve:** Laufzeit vs. Datenmenge (log-log) als Bild (PNG via
   matplotlib) und als Tabelle.
5. **Nebenläufigkeits-Ergebnisse:** je Szenario erwartete vs. tatsächliche Konsistenz.
6. **Schwachstellen mit Priorisierung** (P0 = Datenverlust/Korruption, P1 = falsches
   Ergebnis, P2 = Performance) und konkreten Lösungsvorschlägen (z. B.
   Kandidaten-Vorfilter vor dem CROSS JOIN, Pagination, Batch-Berechnung,
   Materialisierung) – nur als Empfehlung, ohne Implementierung.
7. **Empfohlene Betriebsgrenze** für die Präsentation: „performant bis X Tiere × Y
   Interessenten bei Z ms Antwortzeit".
8. **Anhang:** vollständige Testausführungs-Logs (gekürzt auf relevante Ausschnitte).

## Abschluss

Führe alle vier Testdateien (drei originale + `04_extrem_tests.sql`) und `pytest`
komplett aus und bestätige, dass alles grün ist und die Demodaten unverändert sind
(Zeilenanzahl-Vergleich vor/nach). Gib mir im Chat eine Kurzzusammenfassung der **fünf
wichtigsten Funde** mit Priorität und eine Einschätzung, ob das System für die
Präsentation als „produktionsreif auf Demo-Niveau" bezeichnet werden kann.

Commite am Ende alle neuen Testartefakte und den Bericht in einem eigenen Commit:
„Extrem- und Lasttestkampagne mit Bericht".
