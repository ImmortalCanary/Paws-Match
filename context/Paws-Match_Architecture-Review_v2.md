# Paws & Match – Architektur-, Qualitäts- und Deployment-Review

## Ziel und Rahmenbedingungen

Paws & Match ist ein Hochschulprojekt im Modul Datenbanken mit angestrebter Bewertung im Einser-Bereich. Die Anwendung soll möglichst am 29.11.2026 öffentlich bereitgestellt werden. Die Präsentationsprüfung am 03.12.2026 dauert 45–60 Minuten einschließlich 10–15 Minuten Live-Demo; die endgültige Abgabe erfolgt im Januar. Qualität, fachliche Korrektheit und begründbare Entscheidungen haben Vorrang vor Geschwindigkeit.

Analysiere eigenständig den vollständigen aktuellen Repository-Stand einschließlich Python, SQL, Tests, README, context und CLAUDE.md (falls vorhanden). Berücksichtige bestehende Projektvorgaben. Frühere Befunde beziehen sich auf einen ZIP-Snapshot und sind zu verifizieren, nicht ungeprüft zu übernehmen.

## 1. Ergebnisoffene Architekturentscheidung

Bewerte die bestehende datenbankzentrierte Architektur und Repository-Struktur. Vergleiche Beibehaltung, gezielte Modularisierung als Schichtenmonolith und, sofern fachlich sinnvoll, einen Framework-Wechsel (z. B. Django oder separate API mit Frontend). Es gibt keine Pflicht zur physischen Trennung in frontend/, backend/ und database/ oder zum Einsatz zusätzlicher Dienste.

Untersuche insbesondere Verantwortlichkeiten, Kohäsion, Kopplung, Importpfade, Testbarkeit, Transaktionsgrenzen und die Abhängigkeit von Streamlit. Prüfe `ui/queries.py`, `ui/auth.py`, `ui/db.py`, die Seitenmodule sowie die SQL-Verzeichnisse `01_grundlage` bis `08_oberflaeche`. Beurteile, ob eine Aufteilung tatsächlich Nutzen bringt. Erhalte die SQL-basierte Matching- und Vermittlungslogik grundsätzlich; vermeide doppelte Fachlogik, unnötige Schichten und rein kosmetisches Refactoring. Die nummerierte SQL-Installationsreihenfolge darf nicht verloren gehen.

Empfiehl die passendste Architektur unabhängig von der Deadline; bewerte den Umsetzungsaufwand und die Risiken separat. Falls keine wesentliche Architekturänderung erforderlich ist, begründe dies ausdrücklich. Bei Änderungen liefere einen Ziel-Verzeichnisbaum und eine Zuordnung betroffener Dateien einschließlich Imports, Installationspfaden und Tests.

## 2. Konkrete Befunde überprüfen

- `paws_and_match/01_grundlage/01_datenbank_anlegen.sql`: destruktive Initialisierung (`DROP DATABASE IF EXISTS`). Sichere Erstinstallation, getrennte Reset-Skripte, versionierte nicht destruktive Migrationen, Stammdaten/Demodaten und Wiederherstellung prüfen.
- `ui/db.py`: Root-/Leerpasswort-Fallback. Explizite Hosting-Konfiguration, dedizierter Anwendungsbenutzer, Least Privilege, Secrets, TLS, Connection Pooling und Transaktionsverwaltung prüfen. Installations- und Laufzeitrechte trennen.
- `ui/tests/conftest.py`: mögliches Überspringen von Tests bei fehlender Datenbank. CI darf nicht fälschlich erfolgreich sein. Unit- und Integrationstests sinnvoll trennen; SQL-Tests verbindlich ausführen und Ergebnisse einschließlich Skips ausweisen.
- `ui/queries.py` und `ui/auth.py`: Umfang, gemischte Verantwortlichkeiten und Streamlit-Kopplung prüfen; nur bei nachgewiesenem Nutzen modularisieren.
- `ui/requirements.txt`: reproduzierbare Python-Version und Abhängigkeiten, geeignete Versionsfixierung und Testabhängigkeiten prüfen.
- README und technische Dokumentation: tatsächlichen Datenbankbestand (Tabellen, Views, Routinen, Trigger) und Testzahlen nach Installation ermitteln und Abweichungen dokumentieren.

### Bewusste Ausnahmen für den Demonstrator

Die vereinfachte Interessentenidentifikation per E-Mail (`ui/auth.py`, `ui/seiten/fragebogen.py`) und öffentlich bekannte Demo-Zugänge (`ui/seiten/anmelden.py`, `paws_and_match/08_oberflaeche/01_benutzerkonten.sql`) sind ausdrücklich akzeptierte Projektentscheidungen. Fordere deshalb nicht pauschal eine neue Passwortanmeldung oder die Entfernung der Demo-Zugänge. Dokumentiere diese Einschränkungen und ihre Konsequenzen.

Prüfe dennoch die sichere Isolation der öffentlichen Demo: ausschließlich synthetische Daten, keine Infrastruktur-/Datenbankadministrationsrechte für Demokonten, keine echten personenbezogenen Daten, kontrollierte Schreib-/Löschrechte, Rollen- und Standortgrenzen, Schutz vor Missbrauch und Wiederherstellbarkeit. Weise verbleibende Risiken transparent aus. Falls sichere Isolation nicht gewährleistet ist, empfehle eine zugriffsbeschränkte Demo statt ungeschützter Veröffentlichung. Unterscheide Demonstrator und echte Produktivanwendung.

## 3. Fachliche und technische Qualität

Prüfe ER-Modell, Kardinalitäten, Normalisierung, Constraints, referenzielle Integrität, Trigger, Transaktionen, Fehlerbehandlung und konkurrierende Reservierungen/Vermittlungen. Validiere Matching-Kriterien, Gewichtungen, Ausschlussgründe, fehlende Angaben und Grenzfälle. Analysiere relevante Indizes und Ausführungspläne mit EXPLAIN, sofern eine isolierte Datenbank verfügbar ist. Prüfe parametrisierte Abfragen, objektbezogene Autorisierung, Session-Verhalten und negative Tests. Bewerte auch Stärken und bereits korrekt gelöste Probleme.

Führe vorhandene Tests ausschließlich in einer isolierten Umgebung aus. Keine destruktiven Skripte gegen bestehende Datenbanken. Trenne statische Befunde von tatsächlich reproduzierten Ergebnissen und nicht überprüfbaren Annahmen.

## 4. Hosting und Deployment

Evaluiere Azure for Students (direkt oder über GitHub Student Developer Pack) als bevorzugten Kandidaten: Azure App Service oder Container Apps mit Azure Database for MySQL Flexible Server. Vergleiche Railway, Render und Hetzner als Alternativen. Prüfe anhand aktueller offizieller Dokumentation und, soweit verfügbar, tatsächlicher Abonnementbedingungen: Kosten/Guthaben, Quotas, Regionen, MySQL-Version, Stored Procedures, Trigger, Views, DEFINER/SQL SECURITY, Serverparameter, Rechte, TLS, private Netzwerkoptionen, Persistenz, Backups, Streamlit-WebSockets und Startverhalten. Kennzeichne nicht verifizierte Tarife oder Kompatibilität.

Entwickle ein reproduzierbares, möglichst portables Deployment-Konzept mit geeigneter Python-Konfiguration, Docker/Docker Compose soweit sinnvoll, GitHub Actions, sicheren Secrets, Datenbankinitialisierung und Migrationen. Definiere Smoke- und End-to-End-Tests der gehosteten Demo, Wiederherstellung und lokale Backup-Demo für die Prüfung. Keine kostenpflichtigen Ressourcen anlegen oder öffentlich deployen ohne Freigabe.

## 5. Ergebnis und weiteres Vorgehen

Erstelle `docs/architecture-review.md` mit:

1. Ist-Architektur und nachgewiesenen Stärken.
2. Befunden mit konkreten Datei-/Zeilenreferenzen, Auswirkungen, Evidenz und Lösungsvorschlägen.
3. Vergleich der Architekturvarianten und begründeter Empfehlung (auch Beibehaltung zulässig), gegebenenfalls Zielstruktur und Dateizuordnung.
4. Hosting-Vergleich und konkretem Deployment-Konzept einschließlich Kostenannahmen und offenen Voraussetzungen.
5. Priorisiertem Maßnahmenplan: P0 = Voraussetzung für sichere öffentliche Demo; P1 = wesentliche fachliche/technische Qualität; P2 = optionale Verbesserungen. Je Maßnahme Nutzen, Aufwand, Risiko, Abhängigkeiten und überprüfbare Akzeptanzkriterien. Deadline und fachliche Priorität getrennt bewerten.
6. Teststrategie, Regressionstests, Rückfalloptionen und offenen Entscheidungen. Dokumentiere wesentliche Architekturentscheidungen in geeigneter Form (z. B. kurze ADRs).

Zunächst ausschließlich Review und Planung durchführen. Abgesehen vom Review-Dokument keine Implementierungsdateien verändern, verschieben oder löschen. Warte auf ausdrückliche Freigabe. Danach Änderungen in kleinen nachvollziehbaren Schritten mit Tests und Git-Commits umsetzen. Keine vorhandenen Funktionen oder fachlichen Regeln ohne begründete Entscheidung entfernen.
