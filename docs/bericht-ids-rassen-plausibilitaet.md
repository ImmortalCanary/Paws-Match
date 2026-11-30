# Bericht: IDs, Rassen und Plausibilität der Tieraufnahme (vor Deployment)

Analysebericht zu drei vermuteten Problemen kurz vor dem Deployment: ID-Sprünge auf
~9000+, ungefiltertes Rassen-Dropdown im Tier-Formular, und fehlende/zu grobe
Plausibilitätsprüfung bei Gewicht und Geburtsdatum. Erarbeitet auf Branch
`fix/ids-rassen-plausibilitaet`. Es wurden **keine neuen Features** umgesetzt und
**keine bestehenden IDs umnummeriert**; die Demodaten sind unverändert (vorher/nachher
geprüft, siehe Abschnitt 4). Alle Zahlen in Abschnitt 2 stammen aus einem real
ausgeführten Testlauf gegen die lokale Wegwerf-Testinstanz
(`%LOCALAPPDATA%\paws_mysql_test`, Schema `paws_match`, Port 3399) — die Hauptdatenbank
wurde nicht berührt. **Dieser Bericht enthält noch keine Code-Änderungen** — die ist erst
nach Freigabe dieses Berichts vorgesehen.

---

## 1. Zusammenfassung

| Aufgabe | Einordnung | Befund bestätigt? |
|---|---|---|
| 1. AUTO_INCREMENT-Sprung auf ~9000+ | Testartefakt (kein Fehler im Produktionscode) | Ja, empirisch reproduziert und per Reset behoben |
| 2. Rassen-Dropdown zeigt alle Rassen | Echter UX-Fehler (DB-Schutz war und bleibt intakt) | Ja, Ursache im Code eindeutig lokalisiert |
| 3. Gewicht/Alter ohne tierartspezifische Grenze | Echte Lücke (nur `gewicht_kg > 0` als DB-Constraint) | Ja, Lücke bestätigt, Demodaten unauffällig |

Zusätzlich ein **unabhängiger Befund außerhalb des Auftragsumfangs** (Abschnitt 5), der
nicht Teil dieses Auftrags ist und separat verfolgt werden sollte.

---

## 2. Aufgabe 1 — AUTO_INCREMENT-Drift (IDs ab ~9000)

### 2.1 Codefunde

- `ui/tests/test_prozess.py`, Fixture `vorgang()` (Zeilen 25–37): fügt explizit
  `INSERT INTO tier/interessent/bewerbung (id, ...) VALUES (9001, ...)` ein. Teardown
  löscht die Zeilen (`DELETE ... WHERE id = 9001`, Zeilen 43–57), setzt aber nie
  `AUTO_INCREMENT` zurück.
- `ui/tests/test_robustheit_phase7.py` (Zeile 35, 78): dasselbe Muster mit
  `TEST_ID = 957301` für `tier`.
- `paws_and_match/07_tests/03_prozedur_tests.sql` (Zeilen 671–674) ist die **einzige**
  Stelle im gesamten Repo mit
  `ALTER TABLE tier/interessent/bewerbung/vermittlung AUTO_INCREMENT = 1;` — dieses
  SQL-Skript wird von `pytest ui/tests` nicht mit aufgerufen.
- `ui/tests/conftest.py` (Zeile 3, 20–21): bestätigt explizit die Konvention
  "Testdaten bekommen IDs ab 9001" und dass Tests "gegen die installierte
  Demodatenbank" laufen — dieselbe Instanz wie Demodaten/manuelle Nutzung, keine
  Trennung.
- Produktionscode (`ui/queries.py`, Zeilen 296–298, 490–492) vergibt nie explizite IDs,
  sondern nutzt durchgängig `cursor.lastrowid` — der Fehler liegt ausschließlich in der
  Testinfrastruktur, nicht im Anwendungscode.
- Tabellen `tier`, `interessent`, `bewerbung` sind regulär
  `INT PRIMARY KEY AUTO_INCREMENT` (`01_grundlage/03_tabellen_anlegen.sql`), keine
  ID-Zonen-Reservierung auf Schema-Ebene.

### 2.2 Live-Messung (Wegwerf-Instanz, Vollinstallation)

| Tabelle | Demo-Max(id) | AUTO_INCREMENT frisch | AUTO_INCREMENT nach SQL-Tests + `pytest` | AUTO_INCREMENT nach Reset |
|---|---|---|---|---|
| `tier` | 116 | 117 | 957303 (Insert ergab id=957302) | 117 |
| `interessent` | 20 | 21 | 9010 | 21 |
| `bewerbung` | 5 | 6 | 9002 | 6 |
| `vermittlung` | – (leer) | 1 | 1 (siehe Fußnote) | 1 |

Serverparameter: `auto_increment_increment = 1`, `auto_increment_offset = 1`,
`innodb_autoinc_lock_mode = 2` — Standardwerte, keine ungewöhnliche Serverkonfiguration;
nur zur Vollständigkeit dokumentiert, keine Änderung nötig.

Fußnote `vermittlung`: Zähler blieb bei 1, weil der Testpfad, der echte
`vermittlung`-Zeilen erzeugt hätte, wegen eines unabhängigen Befunds (fehlende Prozedur
`sp_termin_status_setzen`, siehe Abschnitt 5) vorzeitig abbrach — keine Widerlegung des
Befunds, nur Erklärung der Null-Bewegung bei dieser einen Tabelle.

**Reproduktion:** Tier ohne explizite ID angelegt → `id = 117` (= Demo-Max+1, wie
erwartet). Danach volle Suite gelaufen (`01_orts_tests` 62/62, `02_matching_tests`
56/56, `03_prozedur_tests` 100/114 — 14 Fehlschläge durch den unabhängigen Befund in
Abschnitt 5, nicht durch dieses Thema —, `pytest ui/tests` 119 passed/12 failed, gleiche
unabhängige Ursache). Danach erneut ein Tier ohne explizite ID angelegt →
`id = 957302`, exakt `TEST_ID = 957301` aus `test_robustheit_phase7.py` + 1 — bestätigt
den Verdacht eindeutig. Anschließend `ALTER TABLE ... AUTO_INCREMENT = 1` ausgeführt →
drittes Tier ohne explizite ID → wieder `id = 117`. Kein bestehender Datensatz wurde
dabei umnummeriert, MySQL hebt den Zähler lediglich auf `MAX(id)+1` an.

### 2.3 Einordnung je Fund

1. **Frischer Zustand (AUTO_INCREMENT = Demo-Max+1):** normale Lücke — Verhalten exakt
   wie erwartet, kein Fund.
2. **Sprung auf 9002+/957302+ nach Testlauf:** Testartefakt — verursacht durch
   hartkodierte IDs in `test_prozess.py`/`test_robustheit_phase7.py`, die beim Teardown
   gelöscht, aber nie per AUTO_INCREMENT-Reset ausgeglichen werden, weil `pytest ui/tests`
   den einzigen vorhandenen Reset (`03_prozedur_tests.sql`) nicht aufruft.
3. **Rückkehr auf Demo-Max+1 nach manuellem Reset:** bestätigt, dass der vorhandene
   Reset-Mechanismus das Symptom vollständig behebt, ohne Seiteneffekt.
4. **`auto_increment_increment`/`-offset`/`innodb_autoinc_lock_mode`:** Konfiguration,
   Standardwerte — nur dokumentiert, keine Änderung.

### 2.4 Vorgeschlagene minimale Behebung (Scope mit Product Owner abgestimmt)

- Ein Aufräumskript/-schritt, der nach **jedem vollständigen automatisierten Testlauf**
  (SQL-Tests + `pytest ui/tests`) `ALTER TABLE tier/interessent/bewerbung/vermittlung
  AUTO_INCREMENT = 1;` ausführt — Erweiterung des bestehenden `db-full-verify`-Ablaufs
  bzw. der vorhandenen Stelle in `03_prozedur_tests.sql`, so dass sie auch nach dem
  `pytest`-Lauf greift.
- Dieser Schritt wird in `context/ENTWICKLUNG.md` und README als Pflichtschritt **vor
  dem Deployment** dokumentiert.
- Bewusst **keine** zweite, dedizierte Test-Datenbank/Schema (höherer Infrastruktur-
  Aufwand) — der reguläre volle Reinstall vor Abgabe (Skript 01 löscht die DB ohnehin
  und lädt Demodaten frisch) deckt den Rest ab.

---

## 3. Aufgabe 2 — Tierart → zulässige Rassen (Formularfehler)

### 3.1 Befund

- `ui/seiten/mitarbeiter_tiere.py`: Tierart-Auswahl (Zeile 342) und Rasse-Auswahl
  (Zeile 349) liegen beide **innerhalb** desselben `st.form(...)` (Zeilen 335–482).
  `alle_rassen` wird **vor** dem Formular aus dem ungefilterten `queries.rassen()`
  gebaut (Zeile 306–308). Streamlit-Formulare werten Widget-Änderungen erst beim
  Submit aus — eine Tierart-Auswahl kann die Rasse-Liste im selben Durchlauf nie
  filtern. Der vorhandene Code-Kommentar (Zeilen 344–348) bestätigt, dass dies bekannt,
  aber bislang nicht behoben ist.
- Eine gefilterte Variante existiert bereits und wird nur nicht genutzt:
  `queries.rassen(tierart_id=None)` (`ui/queries.py`, Zeilen 31–40) filtert bei Angabe
  einer `tierart_id` per `WHERE tierart_id = %s`.
- **Der DB-Schutz war nie betroffen:** `fk_tier_rasse` ist ein funktionierender
  Composite-Fremdschlüssel `(rasse_id, tierart_id) REFERENCES tier_rasse(id,
  tierart_id)` (`paws_and_match/02_profil_ergaenzungen/01_tierprofile_ergaenzen.sql`,
  Zeile 65, gestützt durch `uq_tier_rasse_id UNIQUE (id, tierart_id)`, Zeile 10) — ein
  Mismatch würde beim Speichern abgelehnt, nur mit einer generischen Fehlermeldung statt
  einer verständlichen.
- `ui/db.py`, `verstaendlicher_fehler()` (Zeilen 207–253) übersetzt FK-Verletzungen
  (1451/1452) aktuell nur generisch ("Dieser Eintrag hängt mit anderen Daten
  zusammen…", Zeilen 244–248) — keine spezifische Meldung für `fk_tier_rasse`.
- Kein bestehendes Muster im Projekt für "Selector außerhalb Form, gefilterter
  Dependent-Dropdown innerhalb Form" (alle anderen `st.form`-Seiten geprüft) — die
  Behebung ist neue, eng begrenzte UI-Logik, keine Architekturänderung.

### 3.2 Vorgeschlagene Behebung

1. Tierart-Auswahl aus dem `st.form` herausziehen, per `on_change`/Session-State einen
   sofortigen Rerun auslösen, danach `queries.rassen(tierart_id)` gefiltert aufrufen;
   `rasse_id` bei Tierart-Wechsel zurücksetzen.
2. `ui/db.py`: spezifische Meldung für `fk_tier_rasse` ergänzen (analog zum
   bestehenden `_CONSTRAINT_TEXTE`-Muster), z. B. "Die gewählte Rasse passt nicht zur
   Tierart." Der generische FK-Fallback bleibt für alle anderen Fälle bestehen.
3. Keine neue Taxonomie, keine Schema-Änderung — `fk_tier_rasse` bleibt unverändert.

---

## 4. Aufgabe 3 — Plausibilität der Tieraufnahme (Gewicht/Alter)

### 4.1 Ist-Stand

- `tier.gewicht_kg` hat nur `ck_tier_gewicht CHECK (gewicht_kg > 0)`
  (`01_grundlage/03_tabellen_anlegen.sql`, Zeile 143) — keine Obergrenze.
- `tier.geburtsdatum` hat **keinerlei** DB-Constraint.
- UI (`mitarbeiter_tiere.py`, Zeilen 376–387): `date_input` mit fixem
  `min_value=1990-01-01`/`max_value=heute` für **alle** Tierarten; `gewicht_kg` über
  `formulare.zahl(..., maximum=200.0)` (Helper in `ui/formulare.py`, Zeilen 26–45)
  ebenfalls einheitlich für alle Tierarten.

### 4.2 Demodaten-Check

Alle 116 Demo-Tiere (`paws_and_match/03_demo_daten/01_demo_profile.sql`) wurden gegen
die im Auftrag vorgeschlagenen Startgrenzen geprüft (Hund 100 kg/30 J., Katze 15/30,
Kaninchen 12/15, Meerschweinchen 3/12, Vogel 5/90, Reptil 60/100, Fisch 25/50) — **jedes
einzelne liegt komfortabel innerhalb dieser Grenzen.** Die ältesten/auffälligsten Fälle:
Hund "Buddy"/"Theo" (~12,6 Jahre, Grenze 30), Reptil "Draco"/"Smaug" (~16,9/21,6 Jahre,
Grenze 100). **Keine Demodaten-Anpassung nötig.**

**Nachtrag (Umsetzung):** Diese manuelle Prüfung galt den im Bericht ausgewerteten Werten,
hat aber einen generischen Platzhalter übersehen — drei der 15 ältesten "Bestand"-Tiere
(Meerschweinchen-IDs 4/9/14) tragen `gewicht_kg = 5`, denselben Platzhalterwert wie die
übrigen Tierarten in diesem Batch, unabhängig von der Tierart vergeben. Beim realen
Testlauf gegen die Trigger schlug das für Meerschweinchen (ursprüngliche Grenze 3 kg) fehl.
Gemäß Leitplanke ("Bei Verstößen die Grenzen anpassen, nicht die Demodaten") wurde die
Meerschweinchen-Obergrenze auf 5 kg angehoben, die Demodaten blieben unverändert.

### 4.3 Widerspruch gefunden: feste Untergrenze 1990

Die vorgeschlagenen Artgrenzen (Reptil 100 J., Fisch 50 J., Vogel 90 J.) würden
Geburtsjahre deutlich vor 1990 zulassen. Die aktuelle feste UI-Untergrenze 1990
(`mitarbeiter_tiere.py`, Zeile 378) ist für diese Arten **zu streng** und sollte durch
eine tierartabhängige Untergrenze ersetzt werden (`heute − max_alter_jahre` je
Tierart), statt eines pauschalen Fixdatums.

### 4.4 Gewählte Variante (Entscheidung lag laut Auftrag bei der Umsetzung)

**Kleine Grenzwerttabelle (`tierart_grenzwert`) + Trigger-Paar**, nicht nur UI-Konstanten
plus eine grobe DB-Obergrenze. Begründung:

- MySQL-CHECK-Constraints können nicht auf andere Tabellen zugreifen — ein
  belastbarer, tierartspezifischer DB-Schutz benötigt ohnehin einen Trigger.
- Das Projekt nutzt dieses Muster bereits durchgängig für andere
  Datenqualitätsregeln (`ck_tier_*`-Constraints, `trg_tier_standort_pruefen_insert`/
  `_update`-Trigger-Paar).
- Eine Tabelle erlaubt spätere Anpassung der Grenzwerte ohne Schema-/Code-Änderung.
- `context/CLAUDE_CODE_PRIORITAETEN.md herunterladen.md` (AP7) fordert bereits explizit
  "keine globalen Altersgrenzen verwenden, die für alle Tierarten identisch sind" —
  stützt den tierartspezifischen Ansatz.

Geplante Umsetzung (nach Freigabe):

1. Neue Tabelle `tierart_grenzwert(tierart_id INT PRIMARY KEY REFERENCES tierart(id),
   max_gewicht_kg DECIMAL(6,2), max_alter_jahre INT)`.
2. Trigger-Paar auf `tier` (`trg_tier_gewicht_alter_pruefen_insert`/`_update`), prüft
   nur wenn `gewicht_kg`/`geburtsdatum` gesetzt sind (beide bleiben optional), per
   `SIGNAL SQLSTATE '45000'` mit deutscher ASCII-Meldung bei Verstoß. Geburtsdatum darf
   zusätzlich nie in der Zukunft liegen.
3. UI zeigt dieselben Grenzen vorab (tierartabhängiges Maximum/Minimum aus
   `tierart_grenzwert`, neue kleine Query-Funktion).
4. Exakt am Grenzwert gültig, knapp darüber ungültig.

**Startwerte (vorläufig, vom Team zu bestätigen):**
Hund 100 kg/30 J., Katze 15/30, Kaninchen 12/15, Meerschweinchen 5/12 (aus dem Auftrag
vorgeschlagen waren 3/12, siehe Nachtrag in Abschnitt 4.2), Vogel 5/90, Reptil 60/100,
Fisch 25/50. Offener Punkt, siehe `team/decisions.md`.

---

## 5. Unabhängiger Befund außerhalb des Auftragsumfangs

Bei der Live-Messung für Aufgabe 1 schlugen 14 von 114 Tests in
`03_prozedur_tests.sql` sowie 12 von 131 `pytest ui/tests`-Tests fehl — Ursache ist eine
**fehlende Prozedur `sp_termin_status_setzen`**, nicht die hier untersuchten Themen.
Dieser Befund liegt außerhalb des Auftrags ("keine neuen Features", Fokus ausschließlich
auf IDs/Rassen/Plausibilität) und wurde nicht weiter untersucht oder behoben. Empfehlung:
als separater Punkt in `team/tasks.md` aufnehmen und an die Backend-Engineer-Rolle
(zuständig für `05_prozeduren`) übergeben.

---

## 6. Nächste Schritte

Dieser Bericht ist zur Freigabe vorgelegt. Nach Freigabe:

1. Umsetzung der drei Behebungen (Abschnitte 2.4, 3.2, 4.4) durch
   db-matching-specialist (Grenzwerttabelle + Trigger, Reset-Schritt) und
   frontend-engineer (Rasse-Filter, Fehlertext, tierartabhängige UI-Grenzen), parallel
   möglich (unterschiedliche Dateien).
2. qa-test-engineer ergänzt gezielte Tests (ID nach Aufräumen, Rasse/Tierart-Mismatch,
   Gewicht/Alter je Tierart an der Grenze, Fehlermeldungstexte) und fährt anschließend
   den vollen Regressionslauf.
3. code-reviewer prüft jede Änderung vor Integration.
4. README.md-Aktualisierung je Änderung.
5. Ein Commit je Aufgabe (3 Commits) auf diesem Branch, erst nach QA-grün und
   Code-Review-Freigabe.
6. Offene Punkte für `team/decisions.md`: vorläufige Grenzwerte (Abschnitt 4.4),
   unabhängiger Befund (Abschnitt 5).
