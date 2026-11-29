# Paws & Match – Architektur-, Qualitäts- und Deployment-Review

Stand: 2026-11-29, Branch `feature/benutzeroberflaeche`, letzter Commit `9c9aae7`.
Grundlage: `context/Paws-Match_Architecture-Review_v2.md`. Alle Befunde wurden gegen den
**aktuellen** Repository-Stand verifiziert, nicht gegen einen früheren ZIP-Snapshot
übernommen. Mitwirkende: Database & Matching Specialist, Backend Engineer, Frontend
Engineer, QA & Test Engineer (je ein dedizierter Analyse-Durchlauf), plus vertiefte
Hosting-Recherche (zwei Runden). Diese Runde ist **ausschließlich Review und Planung** –
außer dieser Datei wurde nichts verändert, verschoben oder gelöscht.

## Zusammenfassung

- **Architektur beibehalten.** Alle vier fachlichen Perspektiven (DB/Matching, Prozeduren/
  Trigger, UI, Test) kommen unabhängig zum selben Schluss: kein Framework-Wechsel, keine
  separate Backend-API, keine physische Trennung in `frontend/`/`backend/`/`database/`-
  Ordner. Begründung in Abschnitt 4.
- **Hosting-Empfehlung:** Azure Container Apps + Azure Database for MySQL Flexible Server
  (Azure for Students). Details und Alternativenvergleich in Abschnitt 5.
- **Vor jeder öffentlichen Bereitstellung sind 6 P0-Maßnahmen nötig** (Abschnitt 6) –
  insbesondere: kein root/leeres Passwort mehr, destruktive Installation entschärfen,
  CI darf nicht durch übersprungene Tests fälschlich grün werden, Admin-Demozugang auf der
  öffentlichen Instanz deaktivieren.
- **Terminhinweis:** Die Vorlage nennt 2026-11-29 (heute) als Zieldatum für die öffentliche
  Bereitstellung, verlangt aber ausdrücklich zuerst Review+Freigabe vor jeder Umsetzung.
  Eine sichere öffentliche Bereitstellung **heute** ist angesichts der P0-Liste unrealistisch,
  ohne Qualität zu opfern. Empfehlung: P0-Umsetzung priorisiert vor der Prüfung am
  2026-12-03 anstreben, mit einem lokalen Demo-Fallback (siehe Abschnitt 7), falls das
  Hosting-Setup nicht rechtzeitig steht. Qualität hat laut Auftrag ausdrücklich Vorrang vor
  Geschwindigkeit.
- **Keine fachliche Matching-/Vermittlungsregel wird durch diesen Review infrage gestellt**
  oder geändert.

---

## 1. Ist-Architektur

Dreischichtiges, datenbankzentriertes Modell:

1. **Datenschicht** (`paws_and_match/01_grundlage` … `06_ausgabe`): Schema, Constraints,
   Trigger, eine dreistufige View-Pipeline (`matching_entscheidung` → `matching_kriterien`/
   `matching_score` → `matching_vorschlaege`) sowie Ausgabe-Views.
2. **Prozeduren-/Trigger-Schicht** (`05_prozeduren`, zugehörige Trigger in
   `01_grundlage/03_tabellen_anlegen.sql`): Reservierung, Vermittlung, Löschen – mit
   Transaktionsklammer, Fehlerbehandlung und Sperrlogik.
3. **Oberfläche** (`ui/`): dünner Streamlit-Client, der Views liest und Prozeduren aufruft;
   `ui/queries.py` ist vollständig framework-unabhängig (kein `import streamlit`).

### Nachgewiesene Stärken (neu zusammengetragen, zuvor nicht gebündelt dokumentiert)

- Konsequente 3NF mit sauberen n:m-Zwischentabellen (`tier_charakter`,
  `interessent_tierart`, `tier_beduerfnis`/`interessent_beduerfnis`,
  `interessent_tiererfahrung`, `tier_gesundheit`; `tier_rasse` mit zusammengesetztem FK
  `(id, tierart_id)` gegen Tierart-Inkonsistenz).
- Generierte Spalte `vermittlung.aktives_tier` + `UNIQUE`
  (`01_grundlage/03_tabellen_anlegen.sql:298-299`) erzwingt „höchstens eine aktive
  Vermittlung pro Tier" auf Datenbankebene – unabhängig von Anwendungscode.
- Trigger (`trg_vermittlung_pruefen`, `trg_vermittlung_beenden_pruefen`,
  `trg_tier_reservierung`, `trg_tier_standort_pruefen_*`, `trg_termin_pruefen`) verhindern
  direkte Umgehung der Prozeduren – **fail-closed per Design**, nicht nur Konvention.
- Alle 7 schreibenden Prozeduren folgen demselben Muster: `EXIT HANDLER FOR SQLEXCEPTION`
  → `ROLLBACK; RESIGNAL;`, konsistente Sperrreihenfolge (`tier` vor `bewerbung`,
  `SELECT ... FOR UPDATE`), sprechende `SIGNAL SQLSTATE '45000'`-Fehlermeldungen, die
  `ui/db.py:213`/`ui/db.py:221` unverändert an die Oberfläche durchreicht.
- Matching-Gewichte (11 Kategorien, Summe exakt 100, `04_matching/02_matching_score.sql:
  32-35`) werden zusätzlich laufzeitseitig validiert (`gewichtung_vollstaendig`), nicht nur
  angenommen.
- 19 harte Kriterien (`04_matching/01_matching_entscheidung.sql:62-83`) und die
  Gesundheits-/Alltagsrhythmus-Formeln decken sich exakt mit `context/ENTWICKLUNG.md`
  Abschnitt 4.
- Ortsmodell (`bundesland→ort→bezirk+alias`, `fn_bezirk_id` mit Normalisierung +
  Levenshtein-Fallback) ist für ein Studienprojekt ungewöhnlich ausgereift.
- `ui/queries.py` (955 Zeilen): ausschließlich parametrisierte Platzhalter (`%s`), alle
  dynamisch gebauten SQL-Fragmente interpolieren nur feste, hartkodierte Spalten-/
  Tabellennamen aus Modulkonstanten – **keine SQL-Injection-Oberfläche gefunden**.
  `ui/auth.py` trennt reine Logik (kein Streamlit-Import) sauber von Sitzungsfunktionen.
- UI depliziert keine Autorisierungsprüfung, sondern verlässt sich bewusst auf
  DB-Trigger/Prozeduren (konsistent mit dem Architekturprinzip "keine Fachlogik in der UI").
- Testabdeckung: 62+56+114 SQL-Tests (alle grün, 2× idempotente Vollinstallation) + 115
  pytest-Tests (alle grün) – siehe Abschnitt 7.
- Bereits zuvor offene Befunde sind inzwischen behoben (verifiziert, nicht nur behauptet):
  doppelter Spezialbedürfnis-Datenpfad entfernt (`team/decisions.md` 2026-11-26),
  `06_ausgabe`-Sortierung an README/Prozeduren angeglichen, `termin`-Standortprüfung über
  `trg_termin_pruefen` ergänzt, `sp_interessent_loeschen` gibt Tiere vor dem Zurückziehen
  korrekt frei.

---

## 2. Befunde (mit Datei-/Zeilenreferenz, Auswirkung, Status)

| ID | Befund | Beleg | Auswirkung | Status |
|---|---|---|---|---|
| F1 | Destruktive Initialisierung: `DROP DATABASE IF EXISTS paws_match;` | `paws_and_match/01_grundlage/01_datenbank_anlegen.sql:1-2` | Jede versehentliche Re-Ausführung des Install-Pfads löscht die Produktivdatenbank vollständig | Verifiziert |
| F2 | Root-Benutzer, leeres Passwort als Fallback, keine TLS-Konfiguration | `ui/db.py:22-28` (Defaults), Verbindungsaufbau `ui/db.py:42-58` (kein `ssl_mode`/`ssl_ca`) | Kritisches P0-Risiko für jede Online-Bereitstellung; für Azure zusätzlich: Flexible Server erzwingt TLS 1.2 standardmäßig (`require_secure_transport=ON`) – aktuelle Verbindung würde ohne Anpassung nicht funktionieren | Verifiziert |
| F3 | Kein GRANT/CREATE-USER-Skript existiert; `EXECUTE` auf die 9 Prozeduren allein würde **nicht** ausreichen, da `ui/queries.py` an vielen Stellen direkt auf Tabellen schreibt (u. a. `tier`, `interessent` + Unterprofiltabellen, `merkliste`, `benachrichtigung`, `bewerbung`, `termin`, `matching_gewichtung`, `matching_einstellung`) | Backend-Review, Grep über `ui/queries.py` | Least-Privilege-Benutzer braucht direkte Tabellenrechte auf den Großteil des Schemas, nicht nur `EXECUTE` – Rechtekonzept muss das vorab berücksichtigen | Verifiziert |
| F4 | `ui/tests/conftest.py` überspringt bei nicht erreichbarer DB **alle** Tests, meldet aber `exit code 0` | `ui/tests/conftest.py:24-50`; reproduziert: `PAWS_DB_PORT=1 pytest ui/tests -q` → „115 skipped in 3.96s", Exitcode 0 | Eine CI, die nur den Exit-Code prüft, würde fälschlich grün laufen, obwohl kein einziger Test wirklich gelaufen ist | **Reproduziert** (QA) |
| F5 | Dokumentierte Zahlen veraltet: README.md nennt 36 Tabellen/8 Prozeduren/10 Trigger/100 Tiere/62+56+88 SQL-Tests/107 pytest-Tests; tatsächlich 39/9/13/116/62+56+114/115. Detailtabellen README Abschnitt 8 (Zeilen 666-700) listen sogar nur 7 von 9 Prozeduren und 8 von 13 Triggern. `context/ENTWICKLUNG.md:105-108` referenziert noch die inzwischen entfernten Balkon-/Training-Kriterien | README.md:59-74, 666-700; ENTWICKLUNG.md:105-108 vs. heutige `information_schema`-Abfrage und Testläufe | Keine funktionale Auswirkung, aber Dokumentations-Drift seit Phase P6-5/P6-7/P7 nicht nachgezogen – relevant für die Prüfungsdarstellung | **Verifiziert, heute frisch erhoben** |
| F6 | `@pm_ist_admin`-Session-Variable wird am Ende jeder Prozedur zurückgesetzt, aber **nicht** im `EXIT HANDLER`-Fehlerpfad | `05_prozeduren/03_reservieren.sql:55-57` u. a. (gleiches Muster in 04/05/06/08) | Wirft die geklammerte `UPDATE tier` eine SQLException, bliebe eine gepoolte Verbindung theoretisch mit gesetzter Variable im Pool – aktuell **nicht ausnutzbar**, weil jeder bestehende Schreibpfad die Variable selbst explizit setzt; fragiles, unausgesprochenes Vertragsmuster für künftigen Code | Verifiziert, derzeit nicht exploitierbar |
| F7 | 4 Interessenten-Seiten (`matches.py`, `merkliste.py`, `meine_bewerbungen.py`, `benachrichtigungen.py`) prüfen Zugriff inline über `auth.interessent_id() is None` statt einheitlich `auth.require(auth.INTERESSENT)` wie alle anderen geschützten Seiten | Grep-Abgleich gegen `admin_auswertung.py:43`, `mitarbeiter_tiere.py:22` etc. | Kein Datenleck (ohne `profil_id` läuft keine Query mit echten Daten), aber inkonsistentes Muster, von `ui/tests/test_seiten.py` nicht negativ abgedeckt | Verifiziert |
| F8 | `ui/requirements.txt`: nur Untergrenzen, keine Python-Versionsfixierung (`runtime.txt`/`pyproject.toml` fehlen), `pytest` in derselben Datei wie Laufzeitabhängigkeiten | `ui/requirements.txt` (7 Zeilen) | Reproduzierbarkeit einer späteren Installation nicht garantiert; Produktionsinstallation zieht unnötig Testwerkzeug mit | Verifiziert |
| F9 | Gemeinsames Demo-Passwort `paws2026` für Admin + 10 Mitarbeiterkonten steht öffentlich in `ui/README.md` | `ui/README.md` Demokonten-Tabelle | Bei Online-Gang kann jeder als Admin Matching-Gewichte/Mindestscore verändern | Verifiziert; **Gegenmaßnahme bereits entschieden** (`team/decisions.md` 2026-11-29: Admin-Demozugang auf öffentlicher Instanz deaktivieren) |
| F10 | Interessenten-Anmeldung nur über E-Mail, vorhersagbares Schema `profil1..profil20@example.org` | `ui/auth.py` (`profil_nach_email`), `ui/README.md` | IDOR-artiges Muster, nur Demodaten betroffen; vom Product Owner als bewusste Demonstrator-Einschränkung akzeptiert | Verifiziert; **Disclaimer bereits umgesetzt** (`ui/seiten/start.py`, P7-9) |
| F11 | Zwei unabhängige volle `CROSS JOIN`s über Tier×Interessent in `matching_entscheidung` und `matching_kriterien` (keine Vorfilterung auf `status='verfuegbar'`/`aktiv=1`) | `04_matching/01_matching_entscheidung.sql:36-37`, `02_matching_score.sql:78-79` | Bewusste Architekturentscheidung (ermöglicht Begründungen auch für nicht verfügbare/inaktive Paare), vergrößert aber nachweislich die Laufzeit bei großen Datenmengen (bereits in QA-Performance-Messungen in `team/roadmap.md` enthalten) | Verifiziert; **kein Bug**, optionale spätere Optimierung (geteilte Basis-CTE) nur mit Rücksprache |
| F12 | Keine echten Mehrverbindungs-Nebenläufigkeitstests (zwei parallele Sessions, die um dasselbe Tier konkurrieren) | `07_tests/03_prozedur_tests.sql` läuft sequenziell in einer Session | Sperrverhalten ist analytisch korrekt (konsistente `FOR UPDATE`-Reihenfolge), aber nicht durch einen echten Race-Test belegt | Bereits zuvor in `team/roadmap.md` dokumentiert, hier erneut bestätigt |
| F13 | `ui/tests/test_bausteine.py` (5 echte Unit-Tests ohne DB-Zugriff) ist unnötig an die globale, DB-gated `conftest.py`-Fixture gekoppelt (laut eigenem Docstring) | `ui/tests/test_bausteine.py:1-7` | Diese 5 Tests laufen nie ohne DB, obwohl sie keine bräuchten – verhindert einen schnellen, DB-losen CI-Smoke-Job | Verifiziert |
| F14 | Streamlit teilt bei dupliziertem Browser-Tab (kopiertes `sessionStorage`) denselben `session_state` | Plattformeigenschaft, nicht im Code dieses Repos verifizierbar | Geringes Risiko: wer zuerst als Mitarbeiter/Admin angemeldet war, wäre im duplizierten Tab auch angemeldet, bis neue Session entsteht | Dokumentiert, durch 20-Min-Timeout teilweise entschärft |
| F15 | Azure-Netzwerkmodus (öffentlich mit Firewall vs. privates VNet) ist bei Servererstellung **dauerhaft festgelegt**; Container Apps ohne VNet-Integration hat keine statische ausgehende IP | Microsoft Learn `concepts-networking` | IP-Allowlisting ist ohne zusätzliche VNet-Integration auf Container-Apps-Seite nicht praktikabel; pragmatische Wahl: öffentlicher Zugriff + Firewall-Regel „Azure-Dienste zulassen", abgesichert über TLS+Zugangsdaten statt IP | Verifiziert (offizielle Doku) |
| F16 | Azure-PITR-Wiederherstellungsdauer ist variabel und für eine 10–15-minütige Live-Prüfung unkalkulierbar | Microsoft Learn `concepts-backup-restore` | Backup/Restore-Demo für die Prüfung am 2026-12-03 sollte lokal (`mysqldump`/Restore gegen die lokale Testinstanz) vorgeführt werden, nicht live in der Cloud | Verifiziert (offizielle Doku) |

---

## 3. Sichere Isolation der öffentlichen Demo (bewusste Demonstrator-Ausnahmen)

Die vereinfachte Interessentenidentifikation und die öffentlichen Demo-Zugänge sind
**akzeptierte Projektentscheidungen** und werden hier nicht infrage gestellt. Bewertet wird
ausschließlich die sichere Isolation:

- **Nur synthetische Daten:** bestätigt, Demoprofile/-tiere sind durchgehend
  Fantasie-/Testdaten (`paws_and_match/03_demo_daten/`), keine echten personenbezogenen
  Daten gefunden.
- **Keine Infrastruktur-/DB-Admin-Rechte für Demokonten:** aktuell indirekt dadurch
  gegeben, dass die Oberfläche selbst keine DDL-Operationen anbietet; sobald F2/F3
  umgesetzt sind (dedizierter Anwendungsbenutzer ohne DDL-Rechte), ist das auch auf
  DB-Ebene erzwungen, nicht nur durch UI-Verzicht.
- **Rollen-/Standortgrenzen:** durch Trigger fail-closed auf DB-Ebene erzwungen (siehe
  Abschnitt 1), nicht nur durch UI-Filterung.
- **Verbleibendes Risiko F9/F10:** siehe Tabelle oben – Gegenmaßnahmen bereits
  entschieden (Admin-Demo deaktivieren, Disclaimer), Umsetzung von F9 ist Teil der
  P0-Liste (Abschnitt 6), F10 ist bereits umgesetzt.
- **Empfehlung, falls F9 nicht rechtzeitig umsetzbar ist:** zugriffsbeschränkte Demo (z. B.
  Link nur an Prüfer:innen, nicht in Suchmaschinen/öffentlichen Kanälen verbreiten) statt
  ungeschützter Veröffentlichung, bis die Admin-Deaktivierung steht.

---

## 4. Architekturvergleich (ergebnisoffen)

**Variante A – Beibehaltung der datenbankzentrierten Architektur (empfohlen).**
Alle vier unabhängigen Domänen-Reviews kommen zum selben Ergebnis:

- *DB/Matching-Perspektive:* Die dreistufige View-Pipeline ist bereits sauber geschichtet
  und durch 56+114+62 SQL-Tests sehr genau abgesichert. Das eigentliche Skalierungsproblem
  (CROSS-JOIN-Kosten, F11) ist ein SQL-Optimierungsproblem, kein Schichtenproblem – eine
  Portierung nach Python würde es nicht lösen, sondern verschärfen (kein deklaratives
  Query-Rewriting mehr).
- *Prozeduren/Trigger-Perspektive:* Die Schicht ist intern kohärent, konsequent einheitlich
  und testabgedeckt. Die eigentliche Kopplungsschwäche liegt nicht in den Prozeduren,
  sondern darin, dass die UI *zusätzlich* direkt auf Tabellen schreibt (F3) – ein
  zusätzlicher API-Dienst würde dieses Problem verdoppeln statt lösen, da die
  DB-Garantien (fail-closed-Trigger) ohnehin nicht ersetzbar sind, ohne die Sicherheit bei
  jedem anderen Zugriffsweg (z. B. einem künftigen Admin-Tool) zu verlieren.
- *UI-Perspektive:* `queries.py`/die reinen Teile von `auth.py` sind bereits ohne
  Streamlit testbar; `ui/tests/test_seiten.py` deckt Routing/Rollenzugriff bereits über
  `AppTest` ab. Kein identifizierter Performance-, Test- oder Wartbarkeitsengpass, der einen
  Wechsel rechtfertigen würde.
- *Übergreifend:* Die Vorlage verlangt ausdrücklich, Architekturvarianten **kritisch** zu
  hinterfragen, nicht nur zu bestätigen – alle drei Reviews kommen unabhängig voneinander
  (nicht abgestimmt) zum selben Ergebnis, was die Empfehlung stärkt, statt sie nur zu
  behaupten.

**Variante B – gezielte Modularisierung als Schichtenmonolith.** Geprüft und verworfen:
kein nachgewiesener Kohäsions-/Kopplungs-Mangel, der eine Aufteilung von `queries.py`
rechtfertigen würde (keine Zirkularität, keine Testbarkeitsprobleme). Einzige konkrete,
risikoarme Verbesserung in diese Richtung: F7 (einheitliche Autorisierungsprüfung), siehe
P1 in Abschnitt 6 – kein Strukturwechsel.

**Variante C – Framework-Wechsel (Django) oder separate API+Frontend.** Verworfen: keine
identifizierte Schwachstelle, die dadurch behoben würde; signifikanter Aufwand/Risiko kurz
vor Abgabe/Prüfung ohne nachweisbaren Nutzen. Würde zudem Fachlogik auf zwei Systeme
verteilen (Risiko aus `team/architecture.md` bereits als zu vermeidender „Bug" benannt).

**Entscheidung:** Architektur bleibt unverändert. **Keine physische Trennung** in
`frontend/`/`backend/`/`database/`-Ordner (siehe ADR-1/ADR-2 in Abschnitt 8) – damit ist
die zuvor offene Frage nach einer Ordnerumstrukturierung durch diesen ergebnisoffenen
Review beantwortet: eine Umstrukturierung würde keinen nachgewiesenen Nutzen bringen.
Die bestehende nummerierte SQL-Installationsreihenfolge bleibt vollständig erhalten.

Einzige empfohlene, risikoarme Verbesserung Richtung „mehr Logik in Prozeduren": die noch
direkten UI-Schreibzugriffe auf Dauer schrittweise in weitere schmale Prozeduren
verlagern (reduziert zugleich die Least-Privilege-Grant-Oberfläche aus F3) – als P2
eingestuft, kein Strukturwechsel, keine Dringlichkeit.

---

## 5. Hosting-Vergleich und Deployment-Konzept

### Vergleichstabelle

| Kriterium | **Azure (Container Apps + MySQL Flexible Server)** | Railway | Render | Hetzner (VPS) |
|---|---|---|---|---|
| Kosten (Studi-Kontext) | $100/Jahr-Guthaben + großzügige kostenlose Kontingente; Flexible Server B1MS 12 Monate kostenlos (Erstnutzer) | ~$5/Monat Hobby-Tier für Always-on + managed DB | **Kein managed MySQL** – nur Postgres/Redis (offiziell re-bestätigt) | ~€5,50/Monat VPS, kein Studierendenrabatt |
| MySQL-Version/Kompatibilität | **Bestätigt MySQL 8.4 GA**, InnoDB/MEMORY unterstützt (Schema nutzt ausschließlich diese beiden – selbst verifiziert, siehe unten), Prozeduren/Trigger/`utf8mb4_0900_ai_ci` ohne Einschränkung, `log_bin_trust_function_creators` default `ON` → Trigger-Erstellung funktioniert ohne manuelle Serverparameter-Änderung | Managed MySQL als Docker-Image, Verweis auf MySQL-8.4-Referenzdoku, **Versionstag nicht exakt gepinnt** (semi-verifiziert) | entfällt (kein MySQL) | volle Kontrolle, exakte Zielversion 8.4.13 selbst installierbar |
| Architektur-Passung (Streamlit = Dauerprozess + WebSocket) | **WebSocket offiziell bestätigt** (Container-Apps-Ingress-Doku); App Service ungeeignet (1 h/Tag-Freikontingent-Limit) | nativ always-on ab Hobby-Tier | für den reinen Web-Service-Teil geeignet, DB-Lücke macht es irrelevant | volle Kontrolle, kein Plattformlimit |
| TLS | TLS 1.2 standardmäßig erzwungen (`require_secure_transport=ON`) – **Anpassung an `ui/db.py` nötig** (F2) | nicht offiziell dokumentiert (unverifiziert) | – | selbst konfigurierbar |
| Netzwerk | Verbindungsmodus bei Servererstellung dauerhaft fix (F15); pragmatisch: öffentlich + Firewall-Regel jetzt, VNet als P2 | privat per Default, öffentlicher Zugriff nur über expliziten TCP-Proxy | – | volle Kontrolle, eigene Firewall (`ufw`) |
| Backups | 7 Tage Standard-Retention (1–35 konfigurierbar), bis 100 % des Speichers kostenlos, PITR unterstützt, aber Restore-Dauer variabel (F16 – nicht live in der Prüfung vorführen) | native PITR via kontinuierlichem Binlog-Archiv, bis zu 7 Tage | – | volle Eigenverantwortung |
| Secrets | Container-Apps-Secrets (schnell einsatzbereit) oder Key Vault-Referenzen (zentrale Rotation/Audit, P2) | Umgebungsvariablen verschlüsselt im Dashboard | – | eigenes Secret-Handling |
| Betriebsaufwand | Mittel (Azure-Portal/CLI-Einarbeitung, dafür viel vorkonfiguriert) | Niedrig | Niedrig, aber DB-Lücke erzwingt Mehraufwand | Hoch (OS-Patches, MySQL-Admin, Monitoring, Backups alles selbst) |

**Empfehlung:** Azure Container Apps + Azure Database for MySQL Flexible Server (Azure for
Students via GitHub Student Developer Pack). Einzige geprüfte Option mit vollständig
offiziell bestätigter Kompatibilität zur gesamten SQL-/Python-Implementierung ohne
Anpassungsbedarf am Schema selbst. Render scheidet hart aus (kein managed MySQL,
heute erneut offiziell bestätigt). Railway bleibt valide Rückfalloption (siehe Abschnitt 7).
Hetzner bietet die größte technische Kontrolle, aber den höchsten Betriebsaufwand – für
die Zeitspanne bis zur Prüfung das größte Risiko.

**Selbst verifiziert (Team Lead):** `grep -rn "ENGINE\s*=" paws_and_match/` → ausschließlich
`ENGINE = InnoDB` (alle produktiven Tabellen) bzw. `ENGINE = MEMORY` (nur die
Scratch-Tabellen der drei SQL-Testdateien unter `07_tests/`) – beide von Flexible Server
unterstützt, kein inkompatibles Storage-Engine-Feature im Schema.

### Deployment-Konzept (Plan, nichts umgesetzt)

- **Docker/Compose:** ein `Dockerfile` (Python-Version passend zu `ui/requirements.txt`
  fixiert, siehe F8) für die Streamlit-App; `docker-compose.yml` ausschließlich für lokale
  Paritätstests (App-Container + Wegwerf-MySQL-8.4-Container) – rein additiv, berührt nicht
  den bestehenden QA-Workflow gegen die lokale Windows-Testinstanz.
- **GitHub Actions, 3 Stufen (Konzept, keine Datei erstellt):**
  1. *Test* (jeder Push/PR): MySQL-Service-Container im Runner, alle 24 Installationsskripte
     in Reihenfolge, danach die 3 SQL-Testdateien + `pytest ui/tests` – macht das
     Skip-Risiko aus F4 in der CI strukturell unmöglich (DB ist immer vorhanden).
  2. *Build* (nur bei Merge nach `main`, nach bestandenen Tests): Image bauen, nach
     GHCR/ACR mit Commit-SHA-Tag pushen.
  3. *Deploy* (manuelles Freigabe-Gate über ein GitHub Environment, Reviewer: Product
     Owner): `az containerapp update` auf den neuen Tag. Bevorzugt Azure-native
     GitHub-OIDC-Föderation statt dauerhaft gespeichertem Secret.
- **DB-Init/Migration unter Erhalt der Nummerierung:** die 24-Skript-Sequenz wird genau
  einmal bei der Erstprovisionierung ausgeführt (bewusster, gegateter Schritt); das
  destruktive Skript 01 (F1) wird **nie** in einen Pfad eingebunden, den ein künftiger Push
  erneut auslösen kann. Künftige Schemaänderungen werden additive neue Skripte nach
  `08_oberflaeche`, kein erneuter Lauf von Skript 01.
- **Smoke-/E2E-Plan (nur lesend):** HTTP 200 auf der Startseite, Galerie-Seite zeigt
  erwarteten Markertext, Sidebar-DB-Status zeigt „verbunden", ein festgelegtes
  Demo-Konto kann die (nur lesende) Matches-Seite öffnen. **Bewusst ausgeschlossen:** jeder
  schreibende Ablauf (Reservierung/Vermittlung/Admin-Einstellungen) gegen die öffentliche
  Demo-DB – der bleibt ausschließlich durch die bestehende pytest-Suite gegen die isolierte
  lokale DB abgedeckt.
- **Backup-/Restore-Demo für die Prüfung:** lokal per `mysqldump`/Restore gegen die
  bereits funktionierende lokale Testinstanz vorführen (schnell, vollständig kontrollierbar);
  Azure-PITR nur als Portal-Konfiguration zeigen, nicht live ausführen (F16).

### Offene Voraussetzungen

- Azure-for-Students-Zugang über das GitHub Student Developer Pack muss noch aktiviert
  werden (Account-Verifizierung).
- Exakte aktuelle Kreditkonditionen ($100/Jahr, Verlängerungsbedingungen) nicht in dieser
  Runde erneut geprüft (aus vorheriger Rechercherunde übernommen).
- Least-Privilege-Grant-Liste (F3) muss vor dem ersten Deployment konkret ausformuliert
  werden (DB-seitig).

---

## 6. Priorisierter Maßnahmenplan

**Hinweis zur Priorisierung:** P0/P1/P2 bewerten fachliche/technische Notwendigkeit,
unabhängig vom Termin. Die Spalte „Zeitdruck" bewertet separat, ob eine Maßnahme vor dem
29.11./03.12. zeitkritisch ist oder auch danach (bis zur Abgabe im Januar) erledigt werden
kann.

### P0 – Voraussetzung für eine sichere öffentliche Demo

| ID | Maßnahme | Bezug | Nutzen | Aufwand | Risiko | Abhängigkeiten | Akzeptanzkriterium | Zeitdruck |
|---|---|---|---|---|---|---|---|---|
| P0-1 | Dedizierter, eingeschränkter MySQL-Anwendungsbenutzer statt root/leeres Passwort; Grant-Liste gemäß F3 (direkte Tabellenrechte + `EXECUTE`, kein DDL) | F2, F3, F12 | Schließt das kritischste Sicherheitsrisiko vor jeder Online-Bereitstellung | Mittel (neues GRANT-Skript + `ui/db.py`-Konfigurationsanpassung) | Mittel (Gefahr, ein benötigtes Recht zu vergessen – Rollback-Plan: Zugriff testweise gegen lokale Instanz vor Azure-Einsatz) | DB-seitiges Grant-Design (Database Specialist) + UI-seitige Konfiguration (Frontend) abgestimmt | App verbindet sich erfolgreich mit Nicht-root-Nutzer; derselbe Nutzer kann keine DDL-Anweisung ausführen (negativ getestet) | Ja, vor jeder Online-Bereitstellung |
| P0-2 | TLS-Verbindung in `ui/db.py` für die Azure-Zielumgebung (lokal unverändert ohne TLS) | F2 | Pflicht für Azure Flexible Server (`require_secure_transport=ON`) | Gering (Connector-Parameter, umgebungsabhängig) | Gering | P0-1 (gleicher Verbindungsaufbau) | Verbindung zu Azure gelingt nur mit aktivierter TLS; lokale Entwicklung bleibt unverändert funktionsfähig | Ja, vor Azure-Deployment |
| P0-3 | Admin-Demozugang auf der öffentlichen Instanz deaktivieren (lokal/Präsentation weiter nutzbar) | F9 | Verhindert, dass jeder Online-Besucher Matching-Gewichte/Mindestscore verändern kann | Gering–Mittel (umgebungsabhängige Seed-Variante nötig) | Gering | Deployment-/Seeding-Konzept (Abschnitt 5) | Login mit `admin@example.org`/`paws2026` schlägt auf der öffentlichen Instanz fehl; Mitarbeiter-Demokonten funktionieren weiter | Ja, vor Online-Gang |
| P0-4 | Destruktive Installation entschärfen: `01_datenbank_anlegen.sql` non-destruktiv (`CREATE DATABASE IF NOT EXISTS`), `DROP DATABASE` in separates, nie automatisch aufgerufenes Reset-Skript auslagern | F1 | Verhindert versehentlichen Komplettverlust der Produktivdaten durch einen erneuten Installationslauf | Gering | Gering (reine Skript-Aufteilung, Nummerierung bleibt) | — | Der für Deployment/CI genutzte Installationspfad enthält kein `DROP DATABASE` mehr | Ja, vor Online-Gang |
| P0-5 | CI so gestalten, dass übersprungene Tests nicht als Erfolg zählen (DB-Service-Container erzwingen und/oder Skip-Anzahl hart prüfen) | F4 | Verhindert eine strukturell „falsch-grüne" Qualitätssicherung | Gering–Mittel (Teil des GitHub-Actions-Konzepts aus Abschnitt 5) | Gering | — | Ein bewusst simulierter DB-Ausfall in einem CI-Testlauf führt zu einem fehlschlagenden, nicht grünen Job | Ja, vor erster produktiver CI-Nutzung |
| P0-6 | Transparenzhinweis zur vereinfachten Interessentenanmeldung | F10 | Nutzer:innen wissen, dass keine echten Daten eingegeben werden sollten | Erledigt | — | — | Hinweistext sichtbar auf der Startseite | **Bereits umgesetzt** (P7-9) |

### P1 – wesentliche fachliche/technische Qualität

| ID | Maßnahme | Bezug | Nutzen | Aufwand | Risiko | Abhängigkeiten | Akzeptanzkriterium |
|---|---|---|---|---|---|---|---|
| P1-1 | README.md/ENTWICKLUNG.md-Zahlen auf den aktuellen Stand bringen (Tabellen/Prozeduren/Trigger/Tiere/Testzahlen, Detailtabellen Abschnitt 8) | F5 | Dokumentation stimmt mit der Prüfungssituation überein | Gering | Gering | — | Alle genannten Zahlen stimmen mit einer frischen `information_schema`-Abfrage + aktuellem Testlauf überein |
| P1-2 | `@pm_ist_admin` auch im `EXIT HANDLER`-Fehlerpfad zurücksetzen (oder verbindliches Set-Muster für jeden künftigen rohen Tabellenschreibzugriff dokumentieren) | F6 | Schließt eine latente, aktuell nicht ausnutzbare Schwachstelle, bevor sie es wird | Gering (5 Dateien, gleiches Muster) | Gering–Mittel (Backend Engineer selbst empfiehlt vorherige Abstimmung mit Database Specialist/Code Reviewer, da Trigger-Vertrag berührt) | Kurze Abstimmung vor Umsetzung | Ein erzwungener SQLException-Fehlerfall mitten in der Transaktion hinterlässt die Variable zurückgesetzt (Testfall) |
| P1-3 | Einheitliche Autorisierungsprüfung (`auth.require(auth.INTERESSENT)`) auf den 4 betroffenen Seiten ergänzen | F7 | Konsistenz mit dem dokumentierten Rollenmodell, bessere Testbarkeit | Gering | Gering | — | Negative Rollenzugriffstests analog zu den übrigen Seiten ergänzt und grün |
| P1-4 | `ui/requirements.txt`: Python-Version fixieren, Obergrenzen/Lockfile ergänzen, `pytest` in eigene Datei auslagern | F8 | Reproduzierbare Installation, schlankere Produktionsumgebung | Gering | Gering | — | Frisches `pip install` in sauberer Umgebung liefert reproduzierbar dieselben Versionen |
| P1-5 | `test_bausteine.py` von der DB-Gate-Fixture entkoppeln (z. B. `ui/tests/unit/` mit eigenem `conftest.py`) | F13 | Ermöglicht einen schnellen, DB-losen CI-Smoke-Job | Gering | Gering | — | Die 5 Tests laufen und bestehen ohne verfügbare DB-Verbindung |

### P2 – optionale Verbesserungen

| ID | Maßnahme | Bezug | Hinweis |
|---|---|---|---|
| P2-1 | VNet-Integration/privates Netzwerk statt öffentlich+Firewall | F15 | Nur verfolgen, wenn nach P0 noch Zeit bleibt; muss bei Servererstellung mitgedacht werden (nicht nachträglich umschaltbar) |
| P2-2 | Gemeinsame Basis-CTE für `matching_entscheidung`/`matching_kriterien` statt zweier unabhängiger CROSS JOINs | F11 | Nur mit Rücksprache, da der View-Graph der 3-stufigen Pipeline betroffen ist |
| P2-3 | Echte Mehrverbindungs-Race-Tests (zwei parallele Sessions um dasselbe Tier) | F12 | Kein bekannter aktueller Bug, nur zusätzliche Absicherung |
| P2-4 | Azure Key Vault statt einfacher Container-Apps-Secrets | — | Zentrale Rotation/Audit, nicht erforderlich für den Termin |
| P2-5 | Direkte UI-Tabellenschreibzugriffe schrittweise in weitere schmale Prozeduren verlagern | F3 | Reduziert langfristig die Least-Privilege-Grant-Oberfläche; kein Strukturwechsel |

---

## 7. Teststrategie, Regression, Rückfalloptionen, offene Entscheidungen

**Aktuelle Testabdeckung (heute verifiziert bzw. aus demselben Sitzungsverlauf
übernommen, siehe `team/tasks.md` Phase 7):**
- SQL-Tests: 62 (Orts) + 56 (Matching) + 114 (Prozeduren) = 232, alle bestanden, 2×
  idempotente Vollinstallation fehlerfrei.
- pytest: 115 bestanden, 0 fehlgeschlagen (zuletzt heute erneut gegen den
  Sidebar-/Disclaimer-Stand bestätigt: „115 passed, 23 warnings in 62.28s").
- Unit- vs. Integrationstest-Einordnung: SQL-Tests sind strukturell 100 % DB-Integrationstests
  (sinnvoll nicht weiter aufteilbar); von den 115 pytest-Tests sind ca. 110 echte
  Integrationstests gegen die lebende Demo-DB, 5 (`test_bausteine.py`) sind echte
  Unit-Tests, aber unnötig DB-gated (F13/P1-5).

**Rückfalloptionen, falls Azure bis zur Prüfung nicht rechtzeitig steht:**
1. **Railway** als einfachere Alternative (siehe Abschnitt 5) – weniger Einrichtungsaufwand,
   aber MySQL-Version/TLS nicht offiziell so verbindlich dokumentiert wie bei Azure.
2. **Hetzner** als Variante mit voller Kontrolle, falls kein Managed-MySQL-Angebot
   rechtzeitig nutzbar ist – höherer Betriebsaufwand, aber keine Plattform-Limits.
3. **Lokale Demo ohne öffentliche URL** (Bildschirmfreigabe bei der Prüfung) – falls die
   P0-Liste nicht rechtzeitig vollständig umsetzbar ist, ist das der sicherste Fallback:
   Qualität/Korrektheit hat laut Auftrag ausdrücklich Vorrang vor einer unsicheren
   öffentlichen Bereitstellung.

**Offene Entscheidungen für den Product Owner:**
- Endgültige Freigabe, mit der P0-Umsetzung zu beginnen (diese Review-Runde hat
  ausdrücklich noch nichts umgesetzt).
- Bestätigung der Azure-Empfehlung oder Vorgabe einer anderen Plattform.
- Genaue Least-Privilege-Grant-Liste (P0-1) kurz mit Database Specialist abstimmen, bevor
  das GRANT-Skript geschrieben wird.
- Reihenfolge-Entscheidung, falls nicht genug Zeit für alle P0-Punkte vor dem 2026-12-03
  bleibt: welche Punkte sind für die Prüfung selbst zwingend (eher P0-3/P0-4/P0-6, da sie
  auch ohne Azure-Deployment lokal demonstrierbar sind) vs. welche nur für einen
  tatsächlichen Online-Gang nötig sind (P0-1/P0-2/P0-5 sind nur relevant, sobald wirklich
  öffentlich gehostet wird).

---

## 8. Architekturentscheidungen (ADRs, kurz)

**ADR-1: Datenbankzentrierte Architektur beibehalten.**
Kontext: Ergebnisoffene Prüfung von Beibehaltung vs. Modularisierung vs. Framework-Wechsel.
Entscheidung: Beibehaltung, keine separate Backend-API, kein Framework-Wechsel.
Konsequenz: Fachlogik bleibt einfach (einmal in SQL), vorhandene Testabdeckung bleibt
gültig; künftige Erweiterungen folgen weiter dem Muster „Prozedur/Trigger, nicht Python".

**ADR-2: Keine physische Trennung in frontend/backend/database-Ordner.**
Kontext: Ursprünglicher Wunsch nach "Backend an einem Ort". Dieser Review-Auftrag stellt
das explizit ergebnisoffen und ohne Pflicht zur Trennung zur Diskussion.
Entscheidung: Bestehende Ordnerstruktur (`paws_and_match/`, `ui/`) bleibt erhalten, da keine
der vier Domänen-Reviews einen nachgewiesenen Nutzen einer Umstrukturierung fand und die
nummerierte Installationsreihenfolge sonst zusätzlich risikobehaftet wäre.
Konsequenz: Die eingangs gestellte Frage nach einer Backend-Ordner-Beschreibung ist damit
gegenstandslos.

**ADR-3: Azure Container Apps + Azure Database for MySQL Flexible Server als
Hosting-Ziel (zur Bestätigung durch den Product Owner).**
Kontext: Deployment nicht über Streamlit Community Cloud, Azure for Students gewünscht.
Entscheidung (Empfehlung): Azure Container Apps (nicht App Service, wegen 1h/Tag-Limit) +
MySQL Flexible Server, öffentlicher Zugriff + Firewall zunächst (VNet als P2).
Konsequenz: `ui/db.py` braucht TLS-fähige Konfiguration (P0-2); Deployment-Konzept gemäß
Abschnitt 5.

**ADR-4: Destruktive Installation von nicht-destruktivem Pfad trennen.**
Kontext: F1.
Entscheidung: `01_datenbank_anlegen.sql` wird non-destruktiv; `DROP DATABASE` wandert in ein
separates, nie automatisch ausgeführtes Reset-Skript.
Konsequenz: Nummerierung/Installationsreihenfolge bleibt vollständig erhalten (P0-4).

**ADR-5: Demo-Zugänge – Admin deaktivieren, Interessenten-Login per Disclaimer statt
Code-Änderung.**
Bereits in `team/decisions.md` (2026-11-29) festgehalten; hier nur referenziert (F9/F10,
P0-3/P0-6).

---

## Anhang: Quellen (Hosting-Recherche)

- Azure Database for MySQL Flexible Server – Limitations: Microsoft Learn,
  `concepts-limitations`
- Serverparameter/Binärlogging: Microsoft Learn, `concepts-server-parameters`
- TLS/Sicherheit: Microsoft Learn, `security-tls`
- Netzwerk: Microsoft Learn, `concepts-networking`
- Backup/Restore: Microsoft Learn, `concepts-backup-restore`
- Azure Container Apps Ingress (WebSocket-Unterstützung): Microsoft Learn,
  `ingress-overview`
- Azure Container Apps Secrets: Microsoft Learn, `manage-secrets`
- Azure for Students: `azure.microsoft.com/free/students`
- Render Pricing/Produktdoku (kein managed MySQL): `render.com/pricing` und
  Produktdokumentation
- Railway Pricing/Produktdoku: `railway.com/pricing`
- Hetzner Cloud: `hetzner.com/cloud` (Preisangaben, keine weitere Vertiefung in dieser
  Runde)
- GitHub Student Developer Pack: `education.github.com/pack`

Einzelne Tarif-/Kompatibilitätsangaben, die nicht offiziell verifiziert werden konnten
(z. B. exakte Railway-MySQL-Versionsfixierung, Railway-TLS-Erzwingung), sind in Abschnitt 5
ausdrücklich als „nicht offiziell verifiziert" gekennzeichnet, nicht als Tatsache
behandelt.
