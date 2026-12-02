# Paws & Match: Tierheim-Datenbank mit Matching

Unser Projekt für das Modul Datenbanken: eine MySQL-Datenbank, die Tiere aus Berliner
Tierheimen mit passenden Menschen zusammenbringt. Jede Entscheidung soll nachvollziehbar
sein und eine Begründung haben.

In dieser Datei haben wir alles zusammengeschrieben, was man zum Verstehen des Projekts
braucht: Idee, Tabellen, Algorithmus, Abläufe, Demodaten, Tests und Ergebnisse. Sie ist
auch die Grundlage für unsere Präsentation (Gliederung in
[Abschnitt 13](#13-gliederung-für-die-präsentation)).

- Installation (Reihenfolge der SQL-Skripte): [Abschnitt 3](#3-aufbau-des-repositories-und-installation)
- Oberfläche (Aufbau, Start, Tests): [Abschnitt 16](#16-benutzungsoberfläche)
- Konventionen und Änderungsprotokoll: [context/ENTWICKLUNG.md](context/ENTWICKLUNG.md)
- Testbericht der Extrem- und Lasttests: [docs/testbericht-extremfaelle.md](docs/testbericht-extremfaelle.md)

---

## Inhalt

1. [Die Idee in einem Satz](#1-die-idee-in-einem-satz)
2. [Das Projekt in Zahlen](#2-das-projekt-in-zahlen)
3. [Aufbau des Repositories und Installation](#3-aufbau-des-repositories-und-installation)
4. [Datenmodell: alle Tabellen](#4-datenmodell-alle-tabellen)
5. [Der Vermittlungsprozess](#5-der-vermittlungsprozess)
6. [Der Matching-Algorithmus](#6-der-matching-algorithmus)
7. [Rechenbeispiel: Bello und Profil 17](#7-rechenbeispiel-bello-und-profil-17)
8. [Views, Prozeduren und Trigger](#8-views-prozeduren-und-trigger)
9. [Datenqualität, Datenschutz und Löschkonzept](#9-datenqualität-datenschutz-und-löschkonzept)
10. [Demodaten und Ergebnisse](#10-demodaten-und-ergebnisse)
11. [Tests](#11-tests)
12. [Designentscheidungen, Grenzen und Ausblick](#12-designentscheidungen-grenzen-und-ausblick)
13. [Gliederung für die Präsentation](#13-gliederung-für-die-präsentation)
14. [Glossar](#14-glossar)
15. [Quellen](#15-quellen)
16. [Benutzungsoberfläche](#16-benutzungsoberfläche)

---

## 1. Die Idee in einem Satz

Tierheime tragen ihre Tiere ein, Interessenten ihre Lebenssituation. Die Datenbank prüft
zuerst harte Ausschlusskriterien (z. B. „Hund braucht Garten“) und berechnet dann für alle
passenden Paare einen Score von 0 bis 100 %, der zeigt, wie gut Tier und Mensch
zusammenpassen.

**Warum?** Viele Tiere kommen zurück ins Tierheim, weil die Vermittlung nicht gepasst hat
(zu wenig Zeit, falsche Wohnung, Ärger mit anderen Tieren im Haushalt). Mit einem
nachvollziehbaren Matching können die Mitarbeitenden gezielt die richtigen Leute ansprechen.

**Worauf wir geachtet haben**
- Jede Ablehnung hat einen Grund, den man sich anzeigen lassen kann.
- Fehlen Angaben, wird nicht geraten, sondern „Prüfung offen“ gemeldet.
- Matching und Vermittlungsregeln liegen in SQL; die Streamlit-Oberfläche bietet getrennte Bereiche für Interessenten, Mitarbeitende und Administration.
- Es gibt eine feste Installationsreihenfolge und selbstprüfende SQL-Tests.

---

## 2. Das Projekt in Zahlen

| Kennzahl | Wert |
|---|---|
| Tabellen | 41 (40 im Kerninstall + `benutzerkonto` aus dem UI-Setup) |
| Views (Sichten) | 7 |
| Gespeicherte Prozeduren | 14 (12 Fachprozeduren + 2 Testhilfen) |
| Gespeicherte Funktionen | 5 |
| Trigger | 21 |
| Harte Kriterien | 19 |
| Gewichtete Score-Kategorien | 11 |
| Orte | Berlin + 30 vorbereitete Brandenburger Gemeinden, 42 Bezirke/Gemeindemittelpunkte und 96 Berliner Ortsteile |
| Organisations-Stammdaten | 39 recherchierte Organisationen und 33 Standorte in Berlin und Brandenburg |
| Tiere / Interessenten / Organisationen / Standorte | 116 / 20 / 39 / 33 |
| Rassenkatalog / Tierfotos | 73 Rassen / 58 von 116 Tieren mit Foto (KI-generierte Demobilder, Tabelle `tier_bild`) |
| Demo: geprüfte Tier-Mensch-Paare | 2.320 (116 × 20, `matching_entscheidung`): 286 geeignet, 72 Prüfung offen, 1.962 ausgeschlossen |
| Demo: Vorschläge | 286 (`matching_vorschlaege`, an der laufenden Datenbank gemessen am 2026-11-30) |
| Automatische Tests | 62 Orts- + 56 Matching- + 114 Prozedur- + 181 Extrem-/Randfall-Tests (SQL, zusammen 413) + 141 pytest-Tests = 554, alle bestanden (QA-Vollverifikation, Stand 2026-11-30) |
| Ziel-/Testsystem | MySQL Community Server 8.4.13; Vollinstallation zweimal hintereinander (Idempotenz) zuletzt am 2026-11-29 fehlerfrei verifiziert |

---

## 3. Aufbau des Repositories und Installation

```
README.md                    <- diese Datei (einzige Gesamtdokumentation, inkl. Installationsreihenfolge)
CLAUDE.md                    <- Arbeitsanweisungen für die Agentenorchestrierung
context/                     <- ENTWICKLUNG.md (Konventionen, Änderungsprotokoll), Testfälle.md
docs/                        <- Testbericht, Lasttest-Rohdaten, Architektur-Review, Plan Bildverwaltung
team/                        <- Roadmap, Task-Board, Entscheidungsprotokoll, Architekturüberblick
scripts/bilder_seed.py       <- stellt die Demo-Tierfotos für die lokale Oberfläche bereit
assets/images/animals/       <- versionierte Demo-Tierfotos (KI-generiert), nach Tierart sortiert
ui/                          <- Streamlit-Oberfläche (siehe Abschnitt 16, Tests unter ui/tests)
paws_and_match/
  01_grundlage/              <- Datenbank, Orte, Basistabellen mit Triggern, Stammdaten
  02_profil_ergaenzungen/    <- erweiterte Tier- und Interessentenprofile
  03_demo_daten/             <- ausgedachte Beispieldaten
  04_matching/               <- Matching: Entscheidung, Score, Vorschläge
  05_prozeduren/             <- Vorschläge, Reservierung, Vermittlung, Termine, Löschen, Tierfotos
  06_ausgabe/                <- Beispielausgabe für einen Interessenten
  07_tests/                  <- automatische Tests und Testdaten-Infrastruktur
  08_oberflaeche/            <- optional: Anmeldekonten für die Oberfläche
```

**Datenbankinstallation:** Die 29 SQL-Dateien aus der Tabelle unten in genau dieser Reihenfolge
in **einer** Sitzung ausführen (MySQL Workbench oder `mysql`-Konsole, Zeichensatz UTF-8).
Man braucht MySQL 8.0.16 oder neuer (wegen CHECK-Constraints, CTEs und `JSON_TABLE`); Zielversion
und Testsystem ist MySQL 8.4.13. Für die drei UI-Rollen Interessent, Mitarbeitende und
Administration folgt anschließend als Schritt 30 das Benutzerkonten-Skript (Mitarbeiterkonten)
und optional als Schritt 31 das Adminkonto-Skript (siehe unten und Abschnitt 16).

**Nicht-destruktiv:** Schritt 1 (`CREATE DATABASE IF NOT EXISTS`) legt die Datenbank `paws_match`
nur an, falls sie noch nicht existiert, und löscht dabei nie vorhandene Daten. Dadurch ist die
normale Installationsreihenfolge sicher gegen versehentlichen Komplettverlust durch einen
erneuten Lauf (z. B. in CI/Produktivbetrieb). Views werden mit `CREATE OR REPLACE` angelegt,
Prozeduren vorher mit `DROP ... IF EXISTS` entfernt - beides bleibt wiederholbar, ohne Daten zu
verlieren. Für einen bewusst gewünschten kompletten Neuaufbau (lokale Testinstanz,
Idempotenz-Tests, Demo-Reinstallation) gibt es das separate, **nie automatisch aufgerufene**
Skript `01_grundlage/00_datenbank_zuruecksetzen.sql` (`DROP DATABASE IF EXISTS`) - das muss vor
Schritt 1 bewusst von Hand ausgeführt werden, und genau das übernimmt
`scripts/reset_demo.sh` für die lokale Testinstanz automatisch (siehe dort).

| Schritt | Datei | Was passiert |
|---|---|---|
| 1 | `01_grundlage/01_datenbank_anlegen.sql` | Datenbank anlegen, falls noch nicht vorhanden (UTF-8, nicht-destruktiv) |
| 2 | `01_grundlage/02_orte_anlegen.sql` | Bundesländer, Berlin, Bezirke, Ortsteile, Bezirkserkennung |
| 3 | `01_grundlage/03_tabellen_anlegen.sql` | 21 Basistabellen (u. a. Bewerbung, Termin, Vermittlung, `benachrichtigung`, `tier_bild`) und 12 Trigger |
| 4 | `01_grundlage/04_stammdaten_anlegen.sql` | Tierarten, Charaktereigenschaften, Bedürfnisse |
| 5 | `02_profil_ergaenzungen/01_tierprofile_ergaenzen.sql` | Rassenkatalog (73 Rassen), Größe, Pflegeaufwand, Gesundheit, Kleintierverträglichkeit |
| 6 | `02_profil_ergaenzungen/02_interessentenprofile_ergaenzen.sql` | Wohnform, Balkon, Arbeitsmodell, Wünsche, Erfahrung |
| 7 | `02_profil_ergaenzungen/03_tierart_grenzwerte_anlegen.sql` | Grenzwerttabelle `tierart_grenzwert` (höchstes Gewicht/Alter je Tierart) und Trigger-Paar, das Gewicht und Geburtsdatum beim Tier-Anlegen/-Ändern dagegen prüft |
| 8 | `03_demo_daten/01_demo_profile.sql` | Organisationen und Standorte, 116 Tiere (je 20 Hunde/Katzen/Kaninchen/Meerschweinchen/Vögel, je 8 Reptilien/Fische), 20 Interessenten, Bewerbungen, Termine, Zuordnung der Tierfotos |
| 9 | `04_matching/01_matching_entscheidung.sql` | View für die harten Kriterien |
| 10 | `04_matching/02_matching_score.sql` | Kategorien, Gewichtung und Views für Kriterien und Score |
| 11 | `04_matching/03_matching_vorschlaege.sql` | Einstellungen (Mindestscore) und View mit allen Vorschlägen |
| 12 | `05_prozeduren/01_vorschlaege_fuer_interessent.sql` | passende Tiere für einen Interessenten |
| 13 | `05_prozeduren/02_vorschlaege_fuer_tier.sql` | passende Interessenten für ein Tier |
| 14 | `05_prozeduren/03_reservieren.sql` | Tier für eine Bewerbung reservieren |
| 15 | `05_prozeduren/04_reservierung_aufheben.sql` | Reservierung wieder aufheben |
| 16 | `05_prozeduren/05_vermitteln.sql` | Vermittlung abschließen (braucht bestätigten Gesprächs-/Kennenlerntermin, legt die Nachkontrolle an) |
| 17 | `05_prozeduren/06_vermittlung_beenden.sql` | Vermittlung beenden (Rückgabe, verstorben, sonstiges) |
| 18 | `05_prozeduren/07_interessent_loeschen.sql` | Löschen oder Anonymisieren |
| 19 | `05_prozeduren/08_tier_loeschen.sql` | Tier hart löschen (ohne Historie) oder archivieren (mit Historie) |
| 20 | `05_prozeduren/09_termin_status_setzen.sql` | Terminstatus setzen (vorgeschlagen/bestätigt/abgesagt/storniert) |
| 21 | `05_prozeduren/10_tier_foto_setzen.sql` | Tierfoto hochladen/ersetzen |
| 22 | `05_prozeduren/11_tier_foto_loeschen.sql` | Tierfoto löschen |
| 23 | `05_prozeduren/12_termine_statuslogik.sql` | Trigger, die veraltete offene Termine automatisch `storniert` setzen (abgelehnte/zurückgezogene Bewerbung, beendete Vermittlung, Tier verstorben/nicht vermittelbar/archiviert), sowie `sp_tier_endgueltig_loeschen` (Tier samt Historie unwiderruflich löschen) |
| 24 | `06_ausgabe/01_matching_ausgabe.sql` | Ergebnisübersicht für Profil 17 |
| 25 | `07_tests/00_testdaten_infrastruktur.sql` | Hilfsprozeduren für synthetische Last-/Testdaten (`sp_testdaten_generieren`/`_aufraeumen`) |
| 26 | `07_tests/01_orts_tests.sql` | 62 Tests zu Orten und Bezirkserkennung |
| 27 | `07_tests/02_matching_tests.sql` | 56 Tests zum Matching |
| 28 | `07_tests/03_prozedur_tests.sql` | 114 Tests zu Vorschlägen, Reservierung, Vermittlung, Löschen und Standortberechtigung |
| 29 | `07_tests/04_extrem_tests.sql` | 181 Rand-/Extremfalltests (Constraints, Trigger, Prozeduren, Matching-Score, Robustheit, AP7-Plausibilitätsgrenzen) |
| 30 | `08_oberflaeche/01_benutzerkonten.sql` | optional, nur für die Oberfläche: Tabelle `benutzerkonto` mit 10 Mitarbeiter-Demokonten |
| 31 | `08_oberflaeche/02_admin_konto.sql` | optional, nur für die Oberfläche: 1 Adminkonto (auf einer künftigen öffentlichen Instanz bewusst ausgelassen, siehe unten) |

Schritt 30/31 laufen bewusst **nach** den Tests, die Schritte 1 bis 29 bleiben davon unberührt.
Weil Schritt 1 nicht mehr destruktiv ist, reicht es, Schritt 30/31 einmalig nach der ersten
Installation auszuführen; nur nach einem bewussten kompletten Neuaufbau (siehe oben,
`01_grundlage/00_datenbank_zuruecksetzen.sql`) müssen sie erneut laufen. Schritt 31 ist dabei
bewusst ein eigener, optionaler Schritt: Für eine künftige öffentlich erreichbare Instanz
(Azure) wird **nur** Schritt 30 ausgeführt, Schritt 31 (Adminkonto `admin@example.org`) bleibt
dort aus - der Admin-Demozugang soll online nicht automatisch mitgeseedet werden, die
Mitarbeiter-Demokonten bleiben online nutzbar (Product-Owner-Entscheidung, siehe
`team/decisions.md` 2026-11-29/2026-12-01 und `docs/architecture-review.md` P0-3/ADR-5). Für
die lokale Testinstanz und Präsentationen weiterhin bewusst beide Schritte ausführen. Die
Testskripte (25 bis 29) prüfen sich selbst und zeigen am Ende eine Zusammenfassung
(`ALLE ... TESTS BESTANDEN`); Details in [Abschnitt 11](#11-tests).

**Least-Privilege-Anwendungsbenutzer (nicht Teil der nummerierten Reihenfolge):** Für eine
Produktiv-/Azure-Installation legt `08_oberflaeche/03_anwendungsbenutzer_anlegen.sql` einen
dedizierten MySQL-Benutzer mit eingeschränkten Rechten an (statt `root`, siehe `ui/.env.example`
und `docs/architecture-review.md` P0-1) - direkte Tabellenrechte nur auf die Tabellen, auf die
die Oberfläche nachweislich direkt schreibt, plus `EXECUTE` auf die 12 Fachprozeduren, keine
DDL-Rechte. Dieses Skript wird separat/manuell bei der Produktivinstallation ausgeführt, nie als
Teil der normalen Reihenfolge oder von `scripts/reset_demo.sh`.

**Einmaliges Aufräumen bei einer bereits laufenden Installation (ebenfalls nicht Teil der
nummerierten Reihenfolge):** `08_oberflaeche/10_termine_bereinigen_einmalig.sql` setzt auf einer
schon länger laufenden Datenbank nachträglich die offenen Termine auf `storniert`, die vor den
Triggern aus Schritt 23 entstanden sind (siehe dort). Bei einer frischen Installation braucht es
dieses Skript nicht, da es dann keine solchen Altdaten gibt; es ist deshalb auch nicht Teil der
CI. Gefahrlos mehrfach ausführbar.

---

## 4. Datenmodell: alle Tabellen

### 4.1 Überblick (ER-Diagramm)

Das Diagramm zeigt das vollständige Modell in einer einzigen Ansicht: alle 41 Tabellen, alle
56 Fremdschlüsselbeziehungen und (bis auf neun reine Auswahllisten-Kataloge) alle Attribute mit
Schlüsseln (PK/FK/UK) und Optionalität. Die neun Kataloge `tierart`, `charakter`, `beduerfnis`,
`wohnform`, `tier_groesse`, `pflegeaufwand`, `arbeitsmodell`, `bundesland` und `suchzone`
bestehen nur aus Name, Rang oder Kürzel und erscheinen darum ohne eigene Attributliste als
schlichter Knoten; ihre Spalten stehen in Abschnitt 4.3 bzw. 4.8. Wie sich das Modell aus dem
ersten Entwurf entwickelt hat, steht in
[Abschnitt 4.9](#49-entwicklung-des-er-modells-erster-entwurf-und-aktueller-stand). Die
Kardinalitäten sind aus dem Schema abgeleitet: ein Kreis auf der Elternseite heißt, dass der
Verweis optional ist (Fremdschlüssel darf `NULL` sein), und auf der Kindseite bedeutet „null
oder ein“ statt „null bis viele“, dass höchstens ein Datensatz verweisen darf (`UNIQUE`).
Abkürzungen in den Attributlisten: PK = Primärschlüssel, FK = Fremdschlüssel, UK = eindeutig
(`UNIQUE`), `optional` = darf `NULL` sein; fehlt beides, ist das Attribut Pflicht und nicht
eindeutig. `PK, FK` heißt: die Spalte ist gleichzeitig Primär- und Fremdschlüssel (z. B. bei
1:1-Erweiterungen oder zusammengesetzten Primärschlüsseln von Zuordnungstabellen).

**Kardinalität direkt am Diagramm:** Jede Beziehung ist zusätzlich zur Krähenfuß-Notation
mit ihrem Typ beschriftet, in Klammern am Ende des Beziehungsnamens:

| Beschriftung | Beziehungstyp | Woran man es erkennt | Beispiel |
|---|---|---|---|
| `(1:1)` | eins-zu-eins | eine einzelne Beziehungslinie zwischen zwei Entitäten, auf beiden Seiten endet die Notation auf `\|` (höchstens/genau eine) | `tier \|\|--o\| tier_bild` |
| `(1:n)` | eins-zu-viele | eine einzelne Beziehungslinie, eine Seite endet auf `\|` (eine), die andere auf `{` (viele) | `standort \|\|--o{ tier` |
| `(n:m)` | viele-zu-viele | *zwei* `(1:n)`-Beziehungslinien, die beide auf dieselbe Zuordnungstabelle zeigen (deren Primärschlüssel aus genau diesen zwei Fremdschlüsseln besteht) | `interessent \|\|--o{ interessent_tierart` **+** `tierart \|\|--o{ interessent_tierart` |

Jede n:m-Beziehung aus Abschnitt 4.5 erscheint im Diagramm also als Paar von zwei `(n:m)`-markierten
Linien in dieselbe Zuordnungstabelle — eine echte direkte n:m-Linie zwischen zwei Entitäten gibt es
im relationalen Modell nicht, sie wird immer über eine eigene Tabelle aufgelöst (siehe Legende
oben). `||` vs. `|o` am Tabellenende sagt zusätzlich, ob die "Eins"-Seite jeweils Pflicht oder
optional ist (siehe Erklärung zu Kreis/Strich oben).

```mermaid
erDiagram
    bewerbung |o--o{ benachrichtigung : "betrifft (1:n)"
    interessent ||--o{ benachrichtigung : "erhaelt (1:n)"
    mitarbeiter |o--o| benutzerkonto : "Login von (1:1)"
    interessent ||--o{ bewerbung : "stellt (1:n)"
    tier ||--o{ bewerbung : "erhaelt (1:n)"
    ort ||--o{ bezirk : "gliedert (1:n)"
    bezirk ||--o{ bezirk_alias : "auch genannt (1:n)"
    tierart |o--o{ gesundheitsmerkmal : "gilt fuer (1:n)"
    arbeitsmodell |o--o{ interessent : "arbeitet im Modell (1:n)"
    bezirk |o--o{ interessent : "wohnt in (1:n)"
    suchzone |o--o{ interessent : "sucht bis Zone (1:n)"
    pflegeaufwand |o--o{ interessent : "akzeptiert bis (1:n)"
    wohnform |o--o{ interessent : "wohnt in Form (1:n)"
    beduerfnis ||--o{ interessent_beduerfnis : "betrifft (n:m)"
    interessent ||--o{ interessent_beduerfnis : "bestaetigt (n:m)"
    charakter ||--o{ interessent_charakter : "gewuenscht (n:m)"
    interessent ||--o{ interessent_charakter : "wuenscht (n:m)"
    tier_groesse ||--o{ interessent_groesse : "gewuenscht (n:m)"
    interessent ||--o{ interessent_groesse : "wuenscht (n:m)"
    interessent ||--o{ interessent_standort : "bevorzugt (n:m)"
    standort ||--o{ interessent_standort : "bevorzugt von (n:m)"
    interessent ||--o{ interessent_tierart : "wuenscht (n:m)"
    tierart ||--o{ interessent_tierart : "gewuenscht (n:m)"
    interessent ||--o{ interessent_tiererfahrung : "hat (n:m)"
    tierart ||--o{ interessent_tiererfahrung : "Erfahrung mit (n:m)"
    matching_kategorie ||--o| matching_gewichtung : "gewichtet (1:1)"
    interessent ||--o{ merkliste : "merkt (n:m)"
    tier ||--o{ merkliste : "gemerkt (n:m)"
    standort ||--o{ mitarbeiter : "beschaeftigt (1:n)"
    bundesland ||--o{ ort : "umfasst (1:n)"
    suchzone |o--o{ ort : "gruppiert (1:n)"
    bezirk |o--o{ standort : "liegt in (1:n)"
    ort ||--o{ standort : "Gemeinde von (1:n)"
    tierheim ||--o{ standort : "betreibt (1:n)"
    bewerbung ||--o{ termin : "hat (1:n)"
    mitarbeiter ||--o{ termin : "fuehrt (1:n)"
    tier_groesse |o--o{ tier : "Groesse von (1:n)"
    pflegeaufwand |o--o{ tier : "Aufwand von (1:n)"
    tier_rasse ||--o{ tier : "Rasse von (1:n)"
    bewerbung |o--o{ tier : "reserviert fuer (1:n)"
    standort ||--o{ tier : "beherbergt (1:n)"
    tierart ||--o{ tier : "ist Art von (1:n)"
    tier |o--o{ tier_anlage_token : "legt an (1:n)"
    beduerfnis ||--o{ tier_beduerfnis : "betrifft (n:m)"
    tier ||--o{ tier_beduerfnis : "hat (n:m)"
    mitarbeiter |o--o{ tier_bild : "laedt hoch (1:n)"
    tier ||--o| tier_bild : "hat Foto (1:1)"
    charakter ||--o{ tier_charakter : "beschreibt (n:m)"
    tier ||--o{ tier_charakter : "hat (n:m)"
    gesundheitsmerkmal ||--o{ tier_gesundheit : "betrifft (n:m)"
    tier ||--o{ tier_gesundheit : "hat (n:m)"
    tierart ||--o{ tier_rasse : "hat Rassen (1:n)"
    tierart ||--o| tierart_grenzwert : "begrenzt (1:1)"
    bewerbung ||--o| vermittlung : "fuehrt zu (1:1)"
    mitarbeiter ||--o{ vermittlung : "schliesst ab (1:n)"
    tier ||--o{ vermittlung : "betrifft (1:n)"

    benachrichtigung {
        int id PK
        int interessent_id FK
        int bewerbung_id FK
        timestamp erstellt_am
        varchar nachricht
        boolean gelesen
    }
    benutzerkonto {
        int id PK
        varchar email UK
        varchar passwort_hash
        enum rolle "mitarbeiter/admin"
        int mitarbeiter_id FK
        boolean aktiv
        datetime angelegt_am
    }
    bewerbung {
        int id PK
        int interessent_id FK
        int tier_id FK
        enum status "offen/in_pruefung/abgelehnt/zurueckgezogen/angenommen"
        timestamp erstellt_am
        text notiz "optional"
    }
    bezirk {
        int id PK
        int ort_id FK
        varchar name
        varchar schluessel "optional"
        varchar suchname
        decimal breitengrad "optional"
        decimal laengengrad "optional"
    }
    bezirk_alias {
        int id PK
        int bezirk_id FK
        varchar name
        varchar suchname
    }
    einstellung {
        varchar schluessel PK
        int wert
        varchar beschreibung
    }
    gesundheitsmerkmal {
        int id PK
        varchar name UK
        varchar beschreibung "optional"
        boolean belastend
        int gilt_fuer_tierart_id FK
    }
    interessent {
        int id PK
        varchar pseudonym
        varchar email UK
        int bezirk_id FK
        boolean aktiv
        int max_suchzone_id FK
        smallint max_entfernung_km "optional"
        decimal wohnflaeche "optional"
        boolean garten "optional"
        int etage "optional"
        boolean aufzug "optional"
        boolean kinder "optional"
        boolean hund_vorhanden "optional"
        boolean katze_vorhanden "optional"
        decimal zeit_stunden "optional"
        decimal allein_stunden "optional"
        int erfahrung "optional"
        decimal budget "optional"
        boolean medizin_bereit "optional"
        int aktivitaet "optional"
        int wohnform_id FK
        boolean balkon "optional"
        boolean balkon_gesichert "optional"
        int haushaltsgroesse "optional"
        boolean kleintiere_vorhanden "optional"
        int arbeitsmodell_id FK
        decimal wunschalter_min "optional"
        decimal wunschalter_max "optional"
        boolean training_bereit "optional"
        boolean tierarzt_bereit "optional"
        int max_pflegeaufwand_id FK
    }
    interessent_beduerfnis {
        int interessent_id PK, FK
        int beduerfnis_id PK, FK
        boolean bestaetigt
    }
    interessent_charakter {
        int interessent_id PK, FK
        int charakter_id PK, FK
    }
    interessent_groesse {
        int interessent_id PK, FK
        int groesse_id PK, FK
    }
    interessent_standort {
        int interessent_id PK, FK
        int standort_id PK, FK
    }
    interessent_tierart {
        int interessent_id PK, FK
        int tierart_id PK, FK
    }
    interessent_tiererfahrung {
        int interessent_id PK, FK
        int tierart_id PK, FK
        int erfahrungslevel
    }
    matching_einstellung {
        varchar schluessel PK
        decimal wert
        varchar beschreibung
    }
    matching_gewichtung {
        varchar kriterium PK, FK
        decimal gewicht
    }
    matching_kategorie {
        varchar name PK
        varchar beschreibung
    }
    merkliste {
        int interessent_id PK, FK
        int tier_id PK, FK
        timestamp erstellt_am
    }
    mitarbeiter {
        int id PK
        int standort_id FK
        varchar name
        varchar email UK
    }
    ort {
        int id PK
        int bundesland_id FK
        varchar name
        char ags UK
        int suchzone_id FK
        boolean aktiv
    }
    standort {
        int id PK
        int tierheim_id FK
        varchar name
        enum art "tierheim/auffangstation/katzenhaus/pflegestellen/pflegeverein"
        int ort_id FK
        int bezirk_id FK
        varchar strasse "optional"
        char plz "optional"
        decimal breitengrad "optional"
        decimal laengengrad "optional"
        varchar quelle_url "optional"
        date geprueft_am "optional"
        enum datenstatus "verifiziert/zu_pruefen"
        int kapazitaet "optional"
    }
    termin {
        int id PK
        int bewerbung_id FK
        int mitarbeiter_id FK
        datetime zeitpunkt
        enum art "gespraech/kennenlernen/nachkontrolle"
        enum status "vorgeschlagen/bestaetigt/abgesagt/storniert"
    }
    tier {
        int id PK
        int standort_id FK
        int tierart_id FK
        varchar name
        date geburtsdatum "optional"
        boolean geburt_geschaetzt
        enum geschlecht "weiblich/maennlich/unbekannt"
        decimal gewicht_kg "optional"
        text beschreibung "optional"
        enum status "verfuegbar/reserviert/vermittelt/nicht_vermittelbar/geloescht/verstorben"
        int reserviert_fuer_bewerbung_id FK
        int aktivitaet "optional"
        decimal min_wohnflaeche "optional"
        boolean garten_noetig "optional"
        boolean treppen_vermeiden "optional"
        boolean kinder_ok "optional"
        boolean hund_ok "optional"
        boolean katze_ok "optional"
        decimal min_zeit "optional"
        decimal max_allein "optional"
        int min_erfahrung "optional"
        decimal monatskosten "optional"
        boolean medizin_noetig "optional"
        int rasse_id FK
        int groesse_id FK
        int pflegeaufwand_id FK
        boolean kleintiere_ok "optional"
    }
    tier_anlage_token {
        varchar token PK
        int tier_id FK
        timestamp erstellt_am
    }
    tier_beduerfnis {
        int tier_id PK, FK
        int beduerfnis_id PK, FK
        varchar hinweis "optional"
    }
    tier_bild {
        int id PK
        int tier_id FK
        varchar speicher_schluessel
        varchar content_type
        int groesse_bytes
        boolean ist_ki_generiert
        int hochgeladen_von FK
        datetime hochgeladen_am
    }
    tier_charakter {
        int tier_id PK, FK
        int charakter_id PK, FK
    }
    tier_gesundheit {
        int tier_id PK, FK
        int gesundheitsmerkmal_id PK, FK
        boolean bestaetigt
        date geprueft_am
        varchar hinweis "optional"
    }
    tier_rasse {
        int id PK
        int tierart_id FK
        varchar name
    }
    tierart_grenzwert {
        int tierart_id PK, FK
        decimal max_gewicht_kg
        int max_alter_jahre
    }
    tierheim {
        int id PK
        varchar name
        varchar email "optional"
        varchar website "optional"
        enum datenstatus "verifiziert/zu_pruefen"
        varchar quelle_url "optional"
        date geprueft_am "optional"
    }
    vermittlung {
        int id PK
        int bewerbung_id FK
        int tier_id FK
        int mitarbeiter_id FK
        datetime vermittelt_am
        datetime beendet_am "optional"
        enum beendigungsgrund "rueckgabe/verstorben/sonstiges; optional"
        text notiz "optional"
        int aktives_tier UK "berechnet"
    }
```

Die 40 Tabellen des Kerninstalls haben wir in sieben Gruppen eingeteilt. Dazu kommt als 41. Tabelle
`benutzerkonto` aus dem optionalen UI-Setup (Schritt 30/31, siehe Abschnitt 16).

| Gruppe | Tabellen | Anzahl |
|---|---|---|
| A. Organisation | `tierheim`, `standort`, `mitarbeiter` | 3 |
| B. Kataloge (Auswahllisten) | `tierart`, `charakter`, `beduerfnis`, `tier_rasse`, `tier_groesse`, `pflegeaufwand`, `gesundheitsmerkmal`, `wohnform`, `arbeitsmodell`, `tierart_grenzwert` | 10 |
| C. Profile | `tier`, `tier_bild`, `interessent`, `tier_anlage_token` | 4 |
| D. Zuordnungen (n:m) | `tier_charakter`, `tier_beduerfnis`, `tier_gesundheit`, `interessent_tierart`, `interessent_charakter`, `interessent_beduerfnis`, `interessent_groesse`, `interessent_standort`, `interessent_tiererfahrung` | 9 |
| E. Ablauf der Vermittlung | `merkliste`, `bewerbung`, `termin`, `vermittlung`, `benachrichtigung` | 5 |
| F. Einstellungen | `matching_kategorie`, `matching_gewichtung`, `matching_einstellung`, `einstellung` | 4 |
| G. Orte | `bundesland`, `suchzone`, `ort`, `bezirk`, `bezirk_alias` | 5 |
| (UI-Setup) | `benutzerkonto` | 1 |

Abkürzungen: PK = Primärschlüssel, FK = Fremdschlüssel, UQ = eindeutig.
`BOOLEAN` heißt 1 = ja, 0 = nein, `NULL` = unbekannt.

### 4.2 Gruppe A: Organisation

Zu dieser Gruppe gehört auch `benutzerkonto`, die 41. Tabelle aus dem optionalen UI-Setup
(Schritt 30/31). Entitäten, Attribute, Schlüssel und Beziehungen dieser Gruppe sind Teil des
Gesamtmodells in [Abschnitt 4.1](#41-überblick-er-diagramm) (PK Primärschlüssel,
FK Fremdschlüssel, UK eindeutig, `optional` = darf `NULL` sein).

**`tierheim`**: ein Tierschutzverein bzw. Träger

| Spalte | Typ | Bedeutung |
|---|---|---|
| id | INT, PK | Nummer |
| name | VARCHAR | Name der Organisation |
| email | VARCHAR, nullable | veröffentlichter allgemeiner Kontakt (Format geprüft) |
| website, quelle_url | VARCHAR | offizielle Website und verwendeter Verzeichnislink |
| datenstatus, geprueft_am | ENUM, DATE | Herkunftsprüfung; Verzeichnis-Snapshot startet als `zu_pruefen` |

**`standort`**: Gebäude bzw. Filiale eines Tierheims

| Spalte | Typ | Bedeutung |
|---|---|---|
| id | INT, PK | Nummer |
| tierheim_id | FK → tierheim | Träger |
| name | VARCHAR | Name der Einrichtung oder des Vermittlungsnetzwerks |
| art | ENUM | Tierheim, Auffangstation, Katzenhaus, Pflegestellen oder Pflegeverein |
| ort_id | FK → ort | Gemeinde, in der die Einrichtung oder der Verein tätig ist |
| bezirk_id | FK → bezirk, nullable | Bezirk; bei Pflegestellennetzen nur Bezirksmittelpunkt |
| strasse, plz | nullable | veröffentlichte Anschrift; keine privaten Vorstandsadressen |
| breitengrad, laengengrad | nullable | OpenStreetMap-Koordinate, alternativ Bezirksschwerpunkt |
| kapazitaet | nullable INT > 0 | NULL, wenn keine Kapazität veröffentlicht ist |
| quelle_url, geprueft_am, datenstatus | VARCHAR/DATE/ENUM | Quelle, Abrufdatum und Prüfstatus des Standorts |

**`mitarbeiter`**: Beschäftigte eines Standorts

| Spalte | Typ | Bedeutung |
|---|---|---|
| id | INT, PK | Nummer |
| standort_id | FK → standort | Arbeitsort (darf nur Tiere dieses Standorts vermitteln) |
| name, email | VARCHAR | fiktives Demo-Team mit example.org-Adresse |

**`benutzerkonto`** (optional, Schritt 30/31): Anmeldung der Mitarbeitenden und Administration

| Spalte | Typ | Bedeutung |
|---|---|---|
| id | INT, PK | Nummer |
| email | VARCHAR, UQ | Anmeldename (Format geprüft) |
| passwort_hash | VARCHAR | bcrypt-Hash, nie Klartext |
| rolle | ENUM | `mitarbeiter` oder `admin` |
| mitarbeiter_id | FK → mitarbeiter, UQ, optional | Pflicht für Mitarbeiterkonten, bei Admin `NULL` (per CHECK) |
| aktiv, angelegt_am | BOOLEAN, DATETIME | Konto aktiv, Anlagezeitpunkt |

### 4.3 Gruppe B: Kataloge

Entitäten, Attribute, Schlüssel und Beziehungen dieser Gruppe sind Teil des Gesamtmodells in
[Abschnitt 4.1](#41-überblick-er-diagramm) (PK Primärschlüssel, FK Fremdschlüssel, UK eindeutig,
`optional` = darf `NULL` sein). Dort ohne eigene Attributliste (reine Auswahllisten) erscheinen
`tierart`, `charakter`, `beduerfnis`, `wohnform`, `tier_groesse`, `pflegeaufwand` und
`arbeitsmodell`; ihre vollständigen Spalten stehen in der folgenden Tabelle. `tier_rasse`,
`gesundheitsmerkmal` und `tierart_grenzwert` haben Fremdschlüssel bzw. fachlich relevante
Attribute und sind darum im Gesamtdiagramm bereits mit voller Attributliste enthalten.

| Tabelle | Spalten | Inhalt (Stammdaten) |
|---|---|---|
| `tierart` | id, name | Hund, Katze, Kaninchen, Meerschweinchen, Vogel, Reptil, Fisch |
| `charakter` | id, name | ruhig, verspielt, schüchtern, kontaktfreudig, eigenständig, aktiv, sozial |
| `beduerfnis` | id, name | 1 tägliche Medikamentengabe, 2 gesicherter Balkon, 3 Vergesellschaftung, 4 Training, 5 Spezialfutter, 6 täglicher Auslauf, 7 ruhiger Haushalt, 8 regelmäßige Pflege |
| `tier_rasse` | id, tierart_id, name | 73 Rassen je Tierart, auch für Reptilien und Fische (Rasse passt immer zur Tierart des Tieres) |
| `tier_groesse` | id, name, rang | klein (1), mittel (2), groß (3) |
| `pflegeaufwand` | id, name, rang | niedrig (1), mittel (2), hoch (3) |
| `gesundheitsmerkmal` | id, name, beschreibung, belastend, gilt_fuer_tierart_id | chronische Erkrankung, Allergie, Gelenkprobleme, Medikamentengabe, Behinderung (alle `belastend = 1`), geimpft, kastriert (`belastend = 0`); dazu zwei tierartspezifische Merkmale (Häutungsprobleme nur für Reptilien, Wasserqualität-Empfindlichkeit nur für Fische, beide `belastend = 1`). `gilt_fuer_tierart_id` steuert nur, welche Merkmale die Oberfläche je Tierart anbietet (NULL = für alle), ändert aber nichts am Matching. |
| `wohnform` | id, name | Wohnung, Haus, Reihenhaus, WG, sonstige |
| `arbeitsmodell` | id, name, anwesenheit | vor Ort (0,25), zu Hause (1,0), hybrid (0,75), wechselnde Zeiten (0,5), keine Erwerbstätigkeit (1,0) |
| `tierart_grenzwert` | tierart_id, max_gewicht_kg, max_alter_jahre | höchstes plausibles Gewicht/Alter je Tierart (Hund 100 kg/30 J., Katze 15/30, Kaninchen 12/15, Meerschweinchen 5/12, Vogel 5/90, Reptil 60/100, Fisch 25/50); vorläufige Werte, Team-Bestätigung ausstehend (siehe `team/decisions.md`) |

Über den Rang bei Größe und Pflegeaufwand kann man vergleichen, z. B. ob der Pflegeaufwand
eines Tieres höher ist als das, was jemand leisten möchte. `belastend` bei den
Gesundheitsmerkmalen trennt echten Mehraufwand (chronische Erkrankung) von reiner
Dokumentation (geimpft); `anwesenheit` sagt, welchen Anteil des Tages jemand üblicherweise
zu Hause ist. Beides geht in den Score ein.

### 4.4 Gruppe C: Profile

Entitäten, Attribute, Schlüssel und Beziehungen dieser Gruppe sind Teil des Gesamtmodells in
[Abschnitt 4.1](#41-überblick-er-diagramm) (PK Primärschlüssel, FK Fremdschlüssel, UK eindeutig,
`optional` = darf `NULL` sein).

**`tier`**: ein Tier im Tierheim und was es von seinem neuen Zuhause braucht

| Spalte | Typ | Bedeutung |
|---|---|---|
| id | INT, PK | Nummer |
| standort_id | FK → standort | Wo das Tier lebt |
| tierart_id | FK → tierart | Hund, Katze, … |
| rasse_id | FK → tier_rasse, Pflicht | Rasse (Pflichtangabe, passt per zusammengesetztem FK zur Tierart) |
| name | VARCHAR | Name |
| geburtsdatum, geburt_geschaetzt | DATE, BOOLEAN | Alter (ggf. geschätzt) |
| geschlecht | ENUM | weiblich / männlich / unbekannt |
| gewicht_kg, beschreibung | | Beschreibende Angaben |
| status | ENUM | verfuegbar, reserviert, vermittelt, nicht_vermittelbar (vor der Vermittlung gesperrt), geloescht (archiviert, Historie bleibt), verstorben (nach einer Vermittlung verstorben). Nur `verfuegbar` erscheint in Matching und Galerie. |
| reserviert_fuer_bewerbung_id | FK → bewerbung | bei `reserviert` Pflicht: für welche Bewerbung (sonst NULL, per CHECK) |
| aktivitaet | 1–5 | Energielevel (1 = ruhig, 5 = sehr aktiv) |
| groesse_id | FK → tier_groesse | klein / mittel / groß |
| pflegeaufwand_id | FK → pflegeaufwand | niedrig / mittel / hoch |
| min_wohnflaeche | m² | Mindestwohnfläche |
| garten_noetig | BOOLEAN | Garten erforderlich |
| treppen_vermeiden | BOOLEAN | keine Treppen ohne Aufzug |
| kinder_ok, hund_ok, katze_ok, kleintiere_ok | BOOLEAN | verträglich mit Kindern / Hunden / Katzen / Kleintieren |
| min_zeit | Stunden/Tag | Mindestbetreuungszeit |
| max_allein | Stunden/Tag | maximal allein |
| min_erfahrung | 0–5 | nötige Erfahrung mit dieser Tierart |
| monatskosten | € | erwartete Kosten pro Monat |
| medizin_noetig | BOOLEAN | medizinische Versorgung nötig |

**`tier_bild`**: höchstens ein hinterlegtes Foto je Tier (Referenz + Metadaten, keine BLOBs)

| Spalte | Typ | Bedeutung |
|---|---|---|
| id | INT, PK | Nummer |
| tier_id | FK → tier, UQ | Tier, dem das Foto gehört (höchstens eine Zeile je Tier) |
| speicher_schluessel | VARCHAR | Pfad/Schlüssel im aktiven Bildspeicher (lokal oder Azure Blob Storage), Format `<tierart-ordner>/<name>.<endung>`. Mehrere Tiere derselben Rasse dürfen dieselbe Datei verwenden, deshalb ist die Spalte nicht eindeutig. |
| content_type, groesse_bytes | VARCHAR, INT | Metadaten der Bilddatei |
| ist_ki_generiert | BOOLEAN | kennzeichnet KI-generierte Demobilder (die Oberfläche zeigt dann ein Badge „KI-generiertes Bild“) |
| hochgeladen_von, hochgeladen_am | FK → mitarbeiter (optional), DATETIME | wer/wann hochgeladen (NULL bei Demo-Seed) |

Die Tabelle enthält nur Verweise und Metadaten, keine Bilddaten. Die Dateien selbst liegen im
Bildspeicher (lokal unter `ui/static/tierfotos/`, optional Azure Blob Storage). Die Demobilder
stammen aus `assets/images/animals/` und werden mit `scripts/bilder_seed.py` bereitgestellt
(Details in [Abschnitt 16](#16-benutzungsoberfläche)). Seit der Bildverwaltung gibt es die Spalte
`tier.foto_url` nicht mehr. Von 116 Demotieren haben 58 ein Foto. Ändern dürfen die Fotos nur
Mitarbeitende des Standorts (bzw. Administration): Die Trigger
`trg_tier_bild_standort_pruefen_insert/_update/_delete` prüfen das serverseitig, die Prozeduren
`sp_tier_foto_setzen` und `sp_tier_foto_loeschen` sind dafür die vorgesehenen Wege.

**`tier_anlage_token`**: Hilfstabelle gegen doppeltes Anlegen. Legt die Oberfläche ein Tier per
Token an, liefert ein zweiter Aufruf mit demselben Token (Doppelklick, Neuladen) die schon
angelegte `tier_id` zurück, statt ein zweites Tier zu erzeugen.

**`interessent`**: ein Mensch, der ein Tier aufnehmen möchte, und seine Lebenssituation

| Spalte | Typ | Bedeutung |
|---|---|---|
| id | INT, PK | Nummer |
| pseudonym | VARCHAR | Anzeigename (kein Klarname nötig) |
| email | VARCHAR, UQ | Kontakt |
| bezirk_id | FK → bezirk | Wohnbezirk aus der Auswahlliste (Nähe); Pflicht bei aktiven Profilen |
| aktiv | BOOLEAN | Profil sichtbar/aktiv |
| max_suchzone_id | FK → suchzone (optional) | größte Suchzone, aus der Tiere in Frage kommen (harter Filter) |
| max_entfernung_km | SMALLINT (optional) | Umkreis in km, nur 5 bis 250 in 5er-Schritten (harter Filter) |
| wohnflaeche | m² | Wohnungsgröße |
| wohnform_id | FK → wohnform | Wohnung, Haus, … |
| garten, balkon, balkon_gesichert | BOOLEAN | Außenbereiche (gesicherter Balkon nur mit Balkon, per CHECK) |
| etage, aufzug | INT, BOOLEAN | Stockwerk und Aufzug |
| haushaltsgroesse, kinder | INT, BOOLEAN | Personen im Haushalt, Kinder |
| hund_vorhanden, katze_vorhanden, kleintiere_vorhanden | BOOLEAN | vorhandene Tiere |
| zeit_stunden | Stunden/Tag | verfügbare Zeit für das Tier |
| allein_stunden | Stunden/Tag | wie lange das Tier allein wäre |
| arbeitsmodell_id | FK → arbeitsmodell | Arbeitssituation |
| erfahrung | 0–5 | allgemeine Tiererfahrung |
| budget | €/Monat | verfügbares Budget |
| medizin_bereit, tierarzt_bereit, training_bereit | BOOLEAN | Bereitschaft zu Medikamenten, Tierarzt, Training |
| max_pflegeaufwand_id | FK → pflegeaufwand | maximal akzeptierter Pflegeaufwand |
| aktivitaet | 1–5 | eigenes Aktivitätslevel |
| wunschalter_min, wunschalter_max | Jahre | gewünschtes Alter des Tieres |

### 4.5 Gruppe D: Zuordnungen (n:m-Beziehungen)

Entitäten, Attribute, Schlüssel und Beziehungen dieser Gruppe sind Teil des Gesamtmodells in
[Abschnitt 4.1](#41-überblick-er-diagramm) (PK Primärschlüssel, FK Fremdschlüssel, UK eindeutig,
`optional` = darf `NULL` sein). Jede dieser neun Zuordnungstabellen löst genau eine n:m-Beziehung
zwischen zwei Entitäten auf; ihr Primärschlüssel ist jeweils die Kombination beider
Fremdschlüssel (`PK, FK`).

Ein Tier kann mehrere Charakterzüge haben und ein Mensch mehrere Wünsche. Dafür gibt es
Zuordnungstabellen, deren Primärschlüssel aus beiden IDs besteht.

| Tabelle | Bedeutung | Zusatzspalten |
|---|---|---|
| `tier_charakter` | Charakter des Tieres | keine |
| `tier_beduerfnis` | verbindliche Bedürfnisse des Tieres | hinweis |
| `tier_gesundheit` | Gesundheitsmerkmale | bestaetigt, geprueft_am, hinweis |
| `interessent_tierart` | gewünschte Tierarten | keine |
| `interessent_charakter` | gewünschte Charakterzüge | keine |
| `interessent_beduerfnis` | Zusage zu einem Bedürfnis | bestaetigt (1 = ja, 0 = abgelehnt) |
| `interessent_groesse` | gewünschte Größen | keine |
| `interessent_standort` | bevorzugte Standorte | keine |
| `interessent_tiererfahrung` | Erfahrung je Tierart | erfahrungslevel 0–5 |

Wird ein Tier oder Interessent gelöscht, verschwinden diese Einträge automatisch mit
(ON DELETE CASCADE).

### 4.6 Gruppe E: Ablauf der Vermittlung

Entitäten, Attribute, Schlüssel und Beziehungen dieser Gruppe sind Teil des Gesamtmodells in
[Abschnitt 4.1](#41-überblick-er-diagramm) (PK Primärschlüssel, FK Fremdschlüssel, UK eindeutig,
`optional` = darf `NULL` sein).

| Tabelle | Bedeutung | Wichtige Spalten / Regeln |
|---|---|---|
| `merkliste` | Tier gemerkt | (interessent_id, tier_id), erstellt_am |
| `bewerbung` | Bewerbung auf ein Tier | status: offen, in_pruefung, abgelehnt, zurueckgezogen, angenommen; pro Paar nur eine Bewerbung (UQ) |
| `termin` | Gespräch, Kennenlernen, Nachkontrolle | bewerbung_id, mitarbeiter_id, zeitpunkt, art; `status`: vorgeschlagen (Standard), bestaetigt, abgesagt, storniert. Der Trigger `trg_termin_pruefen` verlangt, dass der Mitarbeiter am Standort des Tieres arbeitet. |
| `benachrichtigung` | Ereignislog für Interessenten (Termin, Bewerbungsstatus, Reservierung, Vermittlung, Rückgabe/Tod) | interessent_id, bewerbung_id (optional), erstellt_am, nachricht, gelesen. Nur Anzeige: die Oberfläche liest daraus und setzt höchstens `gelesen`. Löscht man einen Interessenten, verschwinden seine Meldungen (Cascade). |
| `vermittlung` | abgeschlossene Vermittlung | bewerbung_id (UQ), tier_id, mitarbeiter_id, vermittelt_am, beendet_am, beendigungsgrund (rueckgabe / verstorben / sonstiges, nur zusammen mit beendet_am); die berechnete Spalte `aktives_tier` sorgt dafür, dass ein Tier nur eine aktive Vermittlung haben kann. Nach dem Beenden wird `aktives_tier` NULL, dasselbe Tier kann also erneut vermittelt werden |

Diese Tabellen sind die Historie. Sie werden nie automatisch gelöscht und verhindern, dass
Tiere oder Personen mit Vorgeschichte aus Versehen gelöscht werden.

### 4.7 Gruppe F: Einstellungen

Entitäten, Attribute, Schlüssel und Beziehungen dieser Gruppe sind Teil des Gesamtmodells in
[Abschnitt 4.1](#41-überblick-er-diagramm) (PK Primärschlüssel, FK Fremdschlüssel, UK eindeutig,
`optional` = darf `NULL` sein). `einstellung` und `matching_einstellung` haben keine
Fremdschlüsselbeziehung zu anderen Tabellen, nur `matching_gewichtung` verweist per
`kriterium` auf `matching_kategorie`.

**`matching_kategorie`**: welche Score-Kategorien es überhaupt gibt (11 Zeilen). Damit steht
die Anzahl nirgends mehr als Zahl im Code.

**`matching_gewichtung`**: wie wichtig jede Kategorie ist (eine Zeile je Kategorie,
zusammen genau 100)

| Kategorie | Gewicht |
|---|---|
| Tierart | 20 |
| Aktivität | 13 |
| Zeit | 13 |
| Wohnsituation | 13 |
| Erfahrung | 9 |
| Verträglichkeit | 9 |
| Gesundheit | 7 |
| Alltagsrhythmus | 5 |
| Budget | 4 |
| Charakter | 4 |
| Nähe | 3 |
| **Summe** | **100** |

**`matching_einstellung`**: Stellschrauben des Tierheims als Schlüssel-Wert-Paare. Im Moment
steht dort nur `mindestscore` (Standard 50), also ab wie viel Prozent ein geeignetes Paar
vorgeschlagen wird.

Gewichte und Mindestscore kann man in den Tabellen ändern, ohne an der SQL-Logik etwas
anzufassen.

**`einstellung`**: allgemeine Schlüssel-Wert-Einstellungen für den Vermittlungsablauf (ganzzahlig,
größer 0). Im Moment steht dort `nachkontrolle_tage` (Standard 365): so viele Tage nach einer
Vermittlung schlägt `sp_vermitteln` automatisch einen Nachkontrolltermin vor.

### 4.8 Gruppe G: Orte und Bezirkserkennung

Entitäten, Attribute, Schlüssel und Beziehungen dieser Gruppe sind Teil des Gesamtmodells in
[Abschnitt 4.1](#41-überblick-er-diagramm) (PK Primärschlüssel, FK Fremdschlüssel, UK eindeutig,
`optional` = darf `NULL` sein). `bundesland` und `suchzone` sind reine Auswahllisten und
erscheinen dort ohne eigene Attributliste; ihre Spalten stehen in der folgenden Tabelle.

Ortsangaben speichern wir nicht als Freitext, sondern als Verweis auf einen Eintrag aus einer
festen Liste (Dropdown). So landen keine Tippfehler oder unterschiedlichen Schreibweisen in
der Datenbank. Aufbau von groß nach klein:

| Tabelle | Spalten | Inhalt |
|---|---|---|
| `bundesland` | id (amtlicher Länderschlüssel), name, kuerzel | alle 16 Bundesländer |
| `suchzone` | id, name, reihenfolge | Berlin, Berliner Umland, weiteres Brandenburg |
| `ort` | id, bundesland_id, name, ags, suchzone_id, aktiv | Berlin und 30 Brandenburger Gemeinden |
| `bezirk` | id, ort_id, name, schluessel, suchname, Koordinaten | 12 Berliner Bezirke sowie Gemeinde-Mittelpunkte |
| `bezirk_alias` | id, bezirk_id, name, suchname | 101 Einträge (92 Berliner Ortsteile und frühere Bezirke, 9 für Brandenburger Orte), z. B. Prenzlauer Berg gehört zu Pankow (alle 96 Ortsteile werden erkannt, gleichnamige wie „Spandau“ über den Bezirksnamen) |

**Dropdown:** Die View `bezirk_auswahl` liefert alle Bezirke der aktiven Orte in Berlin und
Brandenburg.

**Suchgebiet und Entfernung:** Interessenten können optional eine maximale Suchzone und einen
Umkreis von 5 bis 250 km in 5-km-Schritten angeben. Beide Angaben wirken als harte Matching-
Filter. Für die Entfernung verwenden wir den Mittelpunkt des Bezirks des Interessenten und die
OSM-Koordinate des Standorts (oder, falls nicht verfügbar, den Bezirksmittelpunkt). Die private
Wohnadresse wird nicht gespeichert.

**Freitext verstehen (z. B. wenn später echte Daten importiert werden):** Die Funktion
`fn_bezirk_id('Neuköln', NULL)` sucht den passenden Bezirk in drei Schritten:

1. **Vereinheitlichen** (`fn_text_normalisieren`): alles klein, ä wird ae, ö wird oe,
   ü wird ue, ß wird ss, Leerzeichen, Bindestriche und Klammern fallen weg. Ein „Bezirk“ am
   Anfang wird ignoriert. „Neukölln“, „NEUKOELLN“ und „neukölln “ werden so alle zu `neukoelln`.
2. **Exakt suchen** in Bezirksnamen und Ortsteilen, auch wenn der Ortsname davor oder
   dahinter steht („Berlin-Mitte“, „Lichtenberg (Berlin)“).
3. **Tippfehler erlauben** (`fn_levenshtein`): Der ähnlichste Name wird genommen, wenn er
   bei 4 bis 5 Buchstaben höchstens 1 Zeichen und ab 6 Buchstaben höchstens 2 Zeichen
   abweicht und es nur einen solchen Treffer gibt. Beispiele: „Neuköln“ wird Neukölln,
   „Spandua“ wird Spandau, „NeukÃ¶lln“ (kaputte Umlaute) wird Neukölln.

Ist eine Angabe unbekannt oder passt sie zu mehreren Bezirken, kommt `NULL` zurück. Geraten
wird also nie. `fn_bezirk_id_pflicht('…')` gibt in so einem Fall stattdessen eine Fehlermeldung
aus, das ist für Importe gedacht. Mit dem zweiten Parameter von `fn_bezirk_id` kann man die
Suche auf einen Ort beschränken. Das wird wichtig, sobald es z. B. „Mitte“ in Berlin und
in Hamburg gibt.

**Erweiterung auf ganz Deutschland:** neue Zeilen in `ort` (mit Gemeindeschlüssel aus dem
amtlichen Gemeindeverzeichnis) und `bezirk` eintragen und `aktiv = 1` setzen. Orte ohne
Bezirke bekommen einen Bezirk mit dem Ortsnamen. Tabellen, Matching und Erkennung müssen
dafür nicht geändert werden, das haben wir in einem Test mit Hamburg ausprobiert.

### 4.9 Entwicklung des ER-Modells: erster Entwurf und aktueller Stand

**Erster Entwurf.** Das ursprüngliche Modell bestand aus vier Tabellen: Tierheim, Tier, Interessent
und Bewerbung. Es konnte vier Fragen prüfen (Kinder, Katzen, Treppen, Alleinbleibedauer) und
behandelte `NULL` schon damals als „unbekannt“ und nicht als „nein“.

```mermaid
erDiagram
    tierheim ||--o{ tier : "betreut"
    tier ||--o{ bewerbung : "betrifft"
    interessent ||--o{ bewerbung : "stellt"

    tierheim {
        int tierheim_id PK
        varchar name
        varchar ort
    }
    tier {
        int tier_id PK
        int tierheim_id FK
        varchar name
        varchar tierart "Hund/Katze"
        date geburtsdatum "optional"
        boolean geburtsdatum_geschaetzt
        varchar status "verfuegbar/reserviert/vermittelt"
        boolean kinder_vertraeglich "optional"
        boolean katzen_vertraeglich "optional"
        boolean braucht_treppenfrei "optional"
        decimal max_allein_stunden "optional"
        text medizinische_hinweise "optional"
    }
    interessent {
        int interessent_id PK
        varchar vorname
        varchar nachname
        boolean kinder_im_haushalt "optional"
        boolean katzen_im_haushalt "optional"
        boolean zugang_treppenfrei "optional"
        decimal allein_stunden "optional"
    }
    bewerbung {
        int bewerbung_id PK
        int tier_id FK
        int interessent_id FK
        timestamp erstellt_am
        varchar status "offen/in_pruefung/abgelehnt/zurueckgezogen/angenommen"
    }
```

**Aktueller Stand.** Das heutige Modell ist das vollständige Diagramm aus Abschnitt 4.1 – alle
Entitäten, Attribute, Schlüssel, Kardinalitäten und Optionalitäten in einem einzigen Modell; die
Gruppen 4.2 bis 4.8 erklären es nur noch in Worten.

| Merkmal | Erster Entwurf | Aktueller Stand |
|---|---|---|
| Tabellen | 4 | 41 |
| Attribute | 27 | 216 |
| Fremdschlüssel | 3 | 56 |
| CHECK-Constraints | 5 | 79 |
| UNIQUE-Constraints | 1 (Tier und Interessent je Bewerbung) | 30 |
| Trigger | keine | 18 |
| Tierart | Textfeld mit zwei erlaubten Werten (Hund, Katze) | Katalog mit 7 Tierarten, dazu 73 Rassen, Größen und Pflegeaufwand |
| Standort | `tierheim` mit Ort als Freitext | Träger (`tierheim`), Standorte, Ort und Bezirk als Auswahllisten mit 101 Ortsteil-Schreibweisen, Koordinaten und Suchzonen |
| Person | Vor- und Nachname | Pseudonym, kein Klarname |
| Matching-Daten | 4 Merkmale je Seite (Kinder, Katzen, Treppen, Alleinzeit) | 27 Spalten am Tier, 31 am Interessenten, dazu Zuordnungstabellen für Wünsche, Charakter, Bedürfnisse und Erfahrung |
| Gesundheit | ein Freitextfeld `medizinische_hinweise` | Katalog aus 9 Merkmalen, je Tier bestätigt oder nur vermutet, mit Kennzeichen „belastend“ |
| Tierstatus | 3 Werte | 6 Werte, dazu die Reservierung auf eine bestimmte Bewerbung |
| Ablauf | nur die Bewerbung | Merkliste, Bewerbung, Termin mit Status, Vermittlung mit Historie und Beendigungsgrund, Benachrichtigung |
| Mitarbeitende und Rechte | nicht vorhanden | Mitarbeitende je Standort, Anmeldekonten, Standortberechtigung per Trigger |
| Bilder | nicht vorhanden | `tier_bild` mit Verweis auf den Bildspeicher |
| Einstellungen | nicht vorhanden | Gewichtung, Kategorien, Mindestscore, Nachkontrolle-Frist als Tabellen |
| Matching | vier Wahr-Falsch-Prüfungen | 19 harte Kriterien und ein Score aus 11 gewichteten Kategorien |

**Was gleich geblieben ist:**
- Der Kern aus Tier, Interessent und Bewerbung mit genau einer Bewerbung je Paar.
- Fehlende Angaben bleiben `NULL` und werden nicht geraten.
- Die Bewerbung ist ein echter Vorgang, kein berechnetes Ergebnis. Das Matching wird immer aus den aktuellen Daten gerechnet.

**Warum sich das Modell so verändert hat:**
- **Kataloge statt Textfeldern:** Schreibvarianten wie „Neukölln“ und „Neukoelln“ wären sonst verschiedene Werte, und ein Matching über Tierart, Größe oder Bezirk wäre nicht verlässlich.
- **Zuordnungstabellen statt Spalten:** Ein Mensch wünscht mehrere Tierarten, Größen und Charakterzüge. Das lässt sich nur mit n:m-Tabellen sauber speichern.
- **Mehr Prozess:** Aus „Bewerbung“ wurde ein Ablauf aus Reservierung, Termin, Vermittlung, Rückgabe und Nachkontrolle. Das braucht Historie, Zustandsregeln und Trigger.
- **Datenschutz:** Interessenten erscheinen nur mit Pseudonym.
- **Nachvollziehbarkeit:** Weil jede Entscheidung eine Begründung haben soll, brauchte jedes Kriterium eigene Spalten statt eines Freitexts.

---

## 5. Der Vermittlungsprozess

Der Zielablauf (Product-Owner-Entscheidung vom 2026-11-28) lautet: Bewerbung, Prüfung,
Terminvorschlag, Gespräch bzw. Kennenlernen, Entscheidung, Vermittlung, Nachkontrolle.

```mermaid
flowchart TD
    A[Tier erfasst<br/>Status: verfuegbar] --> B[Matching schlaegt passende Menschen vor<br/>View matching_vorschlaege]
    B --> C[Interessent merkt sich das Tier<br/>Tabelle merkliste, optional]
    C --> D[Bewerbung<br/>Status: offen]
    B --> D
    D -->|Interessent zieht zurueck| Z[Bewerbung: zurueckgezogen]
    D -->|Mitarbeitende lehnen ab| AB[Bewerbung: abgelehnt]
    D --> T[Termin Gespraech oder Kennenlernen<br/>vorgeschlagen, dann bestaetigt]
    T --> R[sp_reservieren, optional<br/>Tier: reserviert fuer diese Bewerbung<br/>Bewerbung: in_pruefung]
    R --> F{sp_vermitteln}
    T --> F
    F -->|Fehler, z. B. kein bestaetigter Termin| H[Alles wird zurueckgerollt]
    F -->|ok| G[Tier: vermittelt<br/>Bewerbung: angenommen<br/>andere Bewerbungen: abgelehnt]
    G --> I[Termin Nachkontrolle<br/>automatisch vorgeschlagen<br/>Benachrichtigung an den Interessenten]
    I --> J{sp_vermittlung_beenden}
    J -->|rueckgabe| A
    J -->|verstorben| V[Tier: verstorben]
    J -->|sonstiges| K[Tier: nicht_vermittelbar]
```

Das Reservieren ist optional: `sp_vermitteln` funktioniert mit und ohne vorherige Reservierung.

**Status eines Tieres**

```mermaid
stateDiagram-v2
    [*] --> verfuegbar
    verfuegbar --> reserviert : sp_reservieren
    reserviert --> verfuegbar : sp_reservierung_aufheben
    verfuegbar --> vermittelt : sp_vermitteln
    reserviert --> vermittelt : sp_vermitteln
    vermittelt --> verfuegbar : sp_vermittlung_beenden (rueckgabe)
    vermittelt --> verstorben : sp_vermittlung_beenden (verstorben)
    vermittelt --> nicht_vermittelbar : sp_vermittlung_beenden (sonstiges)
    verfuegbar --> geloescht : sp_tier_loeschen (mit Historie)
    reserviert --> geloescht : sp_tier_loeschen (mit Historie)
```

`sp_tier_loeschen` archiviert ein Tier mit Historie aus jedem Status, im Diagramm stehen nur die üblichen Fälle. Ein reserviertes Tier wird dabei zuerst freigegeben. Der Status `nicht_vermittelbar` entsteht nur durch `sp_vermittlung_beenden` mit dem Grund `sonstiges`.

Die drei Endzustände bedeuten Verschiedenes: `nicht_vermittelbar` heißt „aus fachlichen Gründen
gesperrt“, `verstorben` „nach einer Vermittlung verstorben“ und `geloescht` „administrativ
archiviert“. Nur `verfuegbar` erscheint in Matching und Galerie, die anderen Status fallen
automatisch heraus.

**Status eines Termins**

```mermaid
stateDiagram-v2
    [*] --> vorgeschlagen : neuer Termin (INSERT)
    vorgeschlagen --> bestaetigt : sp_termin_status_setzen
    vorgeschlagen --> abgesagt : sp_termin_status_setzen
    vorgeschlagen --> storniert : sp_termin_status_setzen
    bestaetigt --> abgesagt : sp_termin_status_setzen
    bestaetigt --> storniert : sp_termin_status_setzen
```

`abgesagt` und `storniert` sind Endzustände. Einen Termin vorzuschlagen braucht keine eigene
Prozedur: ein normales `INSERT` setzt den Status automatisch auf `vorgeschlagen`, und
`trg_termin_pruefen` stellt sicher, dass der Mitarbeiter am Standort des Tieres arbeitet.
`sp_termin_status_setzen(termin, neuer_status, mitarbeiter, interessent)` wird mit genau einem
der beiden Parameter `mitarbeiter` oder `interessent` aufgerufen (der andere ist `NULL`). Die
übergebene Person muss zur Bewerbung des Termins gehören, so können sowohl das Tierheim als auch
die Interessenten auf einen Terminvorschlag reagieren.

**Schutzregeln (Trigger und Prozedur)**
- Bewerben kann man sich nur auf verfügbare Tiere und nur mit aktivem Profil.
- Der Status `reserviert` geht nur zusammen mit einer laufenden Bewerbung für genau dieses Tier:
  ein CHECK (`ck_tier_reservierung`) erzwingt, dass die Bewerbungsnummer gesetzt ist, ein Trigger
  prüft, dass sie wirklich zu diesem Tier gehört. Reserviert, ohne dass jemand weiß für wen, kann
  also nicht passieren. `sp_reservieren` setzt eine offene Bewerbung dabei automatisch auf
  `in_pruefung`. Ein zweiter Aufruf für ein schon reserviertes Tier bricht mit einer Fehlermeldung
  ab (Reservierung in diesem Status nicht möglich), es entsteht nichts doppelt.
- Eine Vermittlung kann nur über `sp_vermitteln` angelegt werden, direkte Einträge werden blockiert.
- `sp_vermitteln` prüft, ob die Bewerbung existiert, ob der Mitarbeiter am Standort des Tieres
  arbeitet, ob das Profil aktiv ist und ob der Status passt. Ist das Tier für eine *andere*
  Bewerbung reserviert, bricht die Prozedur ab. Zusätzlich verlangt sie einen **bestätigten
  Termin** (`art` Gespräch oder Kennenlernen, `status = bestaetigt`) für dieselbe Bewerbung,
  ein bloß vorgeschlagener Termin genügt nicht. Alles läuft in einer Transaktion, geht etwas
  schief, wird nichts gespeichert.
- Andere offene Bewerbungen für dasselbe Tier werden automatisch abgelehnt (mit Hinweis in der Notiz).
- Nach einer erfolgreichen Vermittlung legt `sp_vermitteln` genau einen **Nachkontrolltermin** an
  (`art = nachkontrolle`, Status `vorgeschlagen`, Datum = Vermittlungsdatum plus
  `einstellung.nachkontrolle_tage`, aktuell 365 Tage). Weil ein Tier zurückgegeben und erneut
  vermittelt werden kann, entsteht je Bewerbung genau eine Nachkontrolle.
- Beenden kann eine Vermittlung nur `sp_vermittlung_beenden`, ebenfalls per Trigger abgesichert.
  Eine einmal beendete Vermittlung lässt sich nicht wieder öffnen, die Historie bleibt ehrlich.
  Grund `rueckgabe`: das Tier ist wieder `verfuegbar`. Grund `verstorben`: das Tier bekommt den
  eigenen Status `verstorben` und bleibt dauerhaft aus Matching und Galerie. Grund `sonstiges`:
  das Tier wird `nicht_vermittelbar`. Die alte Vermittlung bleibt in jedem Fall als Historie stehen.
- Tiere ändern darf nur, wer am Standort des Tieres arbeitet (oder Administration):
  `trg_tier_standort_pruefen_insert/_update` prüfen das auch bei direkten Schreibzugriffen. Der
  Schutz ist fail-closed, sind die dafür nötigen Sitzungsvariablen nicht gesetzt, wird blockiert
  statt durchgelassen. Die schreibenden Prozeduren setzen sie bewusst selbst, weil sie schon eine
  eigene, strengere Standortprüfung haben.

**Benachrichtigungen:** Alle Ereignisse, die Interessenten betreffen, landen automatisch in der
Tabelle `benachrichtigung` (Abschnitt 4.6), unabhängig davon, auf welchem Weg sie ausgelöst
wurden:
- `trg_termin_benachrichtigen` meldet jeden neuen Termin (auch die automatische Nachkontrolle).
- `trg_bewerbung_benachrichtigen` meldet jeden Wechsel des Bewerbungsstatus auf `in_pruefung`,
  `angenommen` oder `abgelehnt`, egal ob per Prozedur oder per direktem `UPDATE`.
- `sp_reservieren`, `sp_reservierung_aufheben`, `sp_vermitteln`, `sp_vermittlung_beenden` und
  `sp_termin_status_setzen` schreiben zusätzlich eigene, genauere Meldungen. Bei `verstorben`
  kommt eine eigene, deutlich erkennbare Zusatzmeldung dazu.

Alle Schreibwege sind durch die jeweilige Geschäftsregel (Statusvorbedingungen, Zustandsmaschine)
von selbst idempotent: ein wiederholter oder ungültiger Aufruf erreicht das `INSERT` in
`benachrichtigung` gar nicht erst, es entstehen keine doppelten Meldungen.

---

## 6. Der Matching-Algorithmus

### 6.1 Überblick: drei Stufen

```mermaid
flowchart TD
    P[Alle Tiere x alle Interessenten<br/>Demo: 116 x 20 = 2320 Paare] --> S1
    S1[Stufe 1: 19 harte Kriterien<br/>View matching_entscheidung] -->|ausgeschlossen| X[Score 0 %<br/>mit Begruendung]
    S1 -->|pruefung_offen| O[Kein Score<br/>fehlende Angaben werden genannt]
    S1 -->|geeignet| S2[Stufe 2: 11 gewichtete Kategorien<br/>Views matching_kriterien und matching_score]
    GW[(matching_gewichtung<br/>Summe genau 100)] --> S2
    S2 --> GV{Gewichtung gueltig?}
    GV -->|nein| NS[Kein Score, keine Vorschlaege]
    GV -->|ja| S3{Stufe 3: Vorschlag?<br/>View matching_vorschlaege}
    MS[(matching_einstellung<br/>mindestscore, Standard 50)] --> S3
    S3 -->|Score >= Mindestscore, Tier verfuegbar,<br/>Profil aktiv| V[Vorschlag]
    S3 -->|sonst| N[kein Vorschlag]
```

Man kann es sich so vorstellen: Stufe 1 ist der Türsteher (darf das Paar überhaupt rein?),
Stufe 2 die Benotung (wie gut passt es?) und Stufe 3 die Empfehlungsliste.

### 6.2 Stufe 1: harte Kriterien (Ampel)

Jedes Kriterium bekommt eine Ampelfarbe:

| Farbe | Bedeutung |
|---|---|
| grün (erfüllt) | Anforderung erfüllt oder für dieses Tier egal |
| gelb (Prüfung offen) | Angaben fehlen oder ein Bedürfnis ist noch nicht bestätigt |
| rot (ausgeschlossen) | Anforderung ist sicher nicht erfüllt |

Ist ein Kriterium rot, ist das Paar *ausgeschlossen*. Sonst führt ein gelbes Kriterium zu
*pruefung_offen*. Nur wenn alles grün ist, ist das Paar *geeignet*. Die Gründe werden immer
als Text mitgeliefert.

| # | Kriterium | rot, wenn … |
|---|---|---|
| 1 | Tierartwunsch | die Tierart nicht zu den Wünschen gehört (gar keine Wünsche: gelb) |
| 2 | Garten | Tier braucht Garten, Mensch hat keinen |
| 3 | Treppen | Tier soll Treppen meiden, Wohnung liegt oben ohne Aufzug |
| 4 | Kinderverträglichkeit | Kinder im Haushalt, Tier nicht kinderverträglich |
| 5 | Hundeverträglichkeit | Hund vorhanden, Tier nicht hundeverträglich |
| 6 | Katzenverträglichkeit | Katze vorhanden, Tier nicht katzenverträglich |
| 7 | Kleintierverträglichkeit | Kleintiere vorhanden, Tier nicht kleintierverträglich |
| 8 | Wohnfläche | Wohnung kleiner als Mindestfläche |
| 9 | Betreuungszeit | weniger Zeit als das Tier braucht |
| 10 | Alleinzeit | Tier wäre länger allein als erlaubt |
| 11 | Tierartspezifische Erfahrung | Erfahrung mit dieser Tierart zu gering |
| 12 | Monatliches Budget | Budget kleiner als Monatskosten |
| 13 | Medizinische Versorgung | Tier braucht Medikamente, Mensch nicht bereit |
| 14 | Tierarztbereitschaft | Tier braucht Medizin, Mensch lehnt Tierarztbesuche ab |
| 15 | Pflegeaufwand | Pflegeaufwand des Tieres höher als akzeptiert |
| 16 | Bedürfnis abgelehnt | Mensch hat ein Bedürfnis des Tieres ausdrücklich abgelehnt |
| 17 | Bedürfnisse bestätigt | nie rot, nur gelb: ein Bedürfnis des Tieres ist noch nicht bestätigt |
| 18 | Suchzone | der Standort liegt außerhalb der ausgewählten Zone |
| 19 | Entfernung | der Standort liegt außerhalb des eingestellten Umkreises; bei unbekannter Entfernung gelb |

Training (Bedürfnis-ID 4) und gesicherter Balkon (ID 2) haben keine eigenen Kriterien
mehr (vormals 15/17): Sie liefen doppelt über die direkten Spalten `training_bereit`/
`balkon`+`balkon_gesichert` **und** über Kriterium 16/17 (`interessent_beduerfnis`),
das als generischer Mechanismus für beliebige Bedürfnis-IDs sowieso schon vorhanden war
und von der UI beim Speichern automatisch aus denselben Spalten abgeleitet wird
(`ui/queries.py`, `BEDUERFNIS_AUS_PROFILFELD`). Seit 2026-11-26 zählt dafür nur noch
der generische Pfad (Product-Owner-Entscheidung, siehe `team/decisions.md`).
Medikamente (ID 1) bleiben als **zwei** eigene Kriterien (13, 14) bestehen: Kriterium 13
prüft zusätzlich `tier.medizin_noetig` (unabhängig von einer `tier_beduerfnis`-Zeile), und
Kriterium 14 (Tierarztbereitschaft) hat gar keine Entsprechung im generischen Mechanismus
(kein eigener `beduerfnis`-Katalogeintrag für Tierarztbesuche) – beide wären beim Entfernen
ersatzlos weggefallen, nicht nur dedupliziert.

Für alle Kriterien gilt: Fehlt eine Angabe, die man braucht, ist das Ergebnis gelb.

### 6.3 Stufe 2: der Score (0 bis 100 %)

Für jedes geeignete Paar bekommt jede der 11 Kategorien einen Wert zwischen 0 und 1
(Teilpassung). Der Score ist die gewichtete Summe:

```
Score (%) = Σ ( Teilpassung der Kategorie × Gewicht der Kategorie )      (Gewichte = 100)
```

**Die Idee dahinter („Reserve“):** Ein harter Grenzwert sagt nur, *ob* etwas reicht. Der Score
soll zeigen, *wie gut* es passt. Wer die Mindestanforderung genau erfüllt, bekommt die halbe
Punktzahl, wer doppelt so viel bietet wie nötig, die volle.

```
Reserve(Wert, Mindestwert) = 0,5 + 0,5 × (Wert − Mindestwert) / Mindestwert   (begrenzt auf 0 … 1)
```

| Angebot im Verhältnis zur Anforderung | Teilpassung |
|---|---|
| unter dem Minimum | 0 (fliegt aber schon in Stufe 1 raus) |
| genau das Minimum (100 %) | 0,5 |
| 150 % | 0,75 |
| 200 % oder mehr | 1,0 |
| Tier hat keine Anforderung (Minimum 0) | 1,0 |

**Die 11 Kategorien** (welche es gibt, steht in `matching_kategorie`)

| Kategorie | Gewicht | So wird der Wert berechnet |
|---|---|---|
| Tierart | 20 | Durchschnitt aus: Tierart gewünscht (1/0), Größe (Wunschgröße = 1, eine Stufe daneben = 0,5, zwei = 0) und Alter (im Wunschbereich = 1, pro Jahr daneben 0,2 weniger). Wer keine Größe oder kein Alter angegeben hat, bei dem zählt das nicht mit. |
| Aktivität | 13 | 1 − \|Aktivität Tier − Aktivität Mensch\| / 4, also gleich = 1 und ganz verschieden = 0 |
| Zeit | 13 | Durchschnitt aus Betreuungszeit (Reserve) und Alleinzeit (genau am Maximum = 0,5, nie allein = 1) |
| Wohnsituation | 13 | Reserve der Wohnfläche gegenüber der Mindestfläche |
| Erfahrung | 9 | Minimum erreicht = 0,5, Höchststufe 5 = 1, dazwischen linear |
| Verträglichkeit | 9 | Durchschnitt über Kinder, Hunde, Katzen, Kleintiere: verträglich = 1, unverträglich aber nicht im Haushalt = 0,5 (das schränkt später ein) |
| Gesundheit | 7 | Hat das Tier kein bestätigtes *belastendes* Gesundheitsmerkmal, gibt es 1. Sonst zählt die Bereitschaft des Menschen: Durchschnitt aus `medizin_bereit` und `tierarzt_bereit`. Unbestätigte Merkmale (bloßer Verdacht) zählen nicht mit. |
| Alltagsrhythmus | 5 | 1 − (1 − max_allein / 8) × (1 − Anwesenheit laut Arbeitsmodell). Je kürzer ein Tier allein bleiben darf, desto wichtiger ist, dass jemand zu Hause ist; ab 8 h Alleinzeit ist das Arbeitsmodell egal. |
| Budget | 4 | Reserve des Budgets gegenüber den Monatskosten |
| Charakter | 4 | Anteil der gewünschten Charakterzüge, die das Tier hat |
| Nähe | 3 | Wunschstandort = 1, sonst sinkt der Wert mit der Entfernung bis auf 0 |

**Fehlende Angaben:** Eine Kategorie ohne Daten gibt 0 Punkte, wir bewerten also lieber
vorsichtig. Wie viel vom Gewicht wirklich auf Daten beruht, zeigt die Datenabdeckung
(z. B. 95 % heißt: 5 Gewichtspunkte fehlen).

**Gültige Gewichtung:** Einen Score gibt es nur, wenn jede Kategorie aus `matching_kategorie`
ein Gewicht hat und die Gewichte zusammen 100 ergeben. Sonst gibt es weder Score noch Vorschläge.

### 6.4 Stufe 3: Vorschläge

Ein Paar wird vorgeschlagen, wenn alles davon zutrifft:

1. Eignung = *geeignet* (alle 19 Kriterien grün)
2. das Tier ist *verfügbar*
3. das Interessentenprofil ist *aktiv*
4. die Gewichtung ist gültig
5. der Score erreicht den Mindestscore aus `matching_einstellung` (Standard 50 %)

Sortiert wird nach Score (höchster zuerst) und dann nach Datenabdeckung.
Diese Regeln stehen nur an einer Stelle, in der View `matching_vorschlaege`. Prozeduren,
Ausgabe und Tests benutzen alle diese View.

Für eine Vorschau mit einem *anderen* Mindestscore als dem gespeicherten (z. B. ein
Regler in der Oberfläche, der zeigt, wie viele Vorschläge ein anderer Wert ergäbe) gibt es
`matching_vorschlaege_alle`: dieselbe View, aber ohne Punkt 5 – wer eine andere Schwelle
braucht, filtert selbst mit `match_prozent >= <Wert>` und baut die übrigen vier Regeln
nicht noch einmal nach.

---

## 7. Rechenbeispiel: Bello und Profil 17

**Bello** (Hund, groß, ca. 6 Jahre, Standort Mitte): sehr aktiv (5), braucht 70 m² und
einen Garten, mindestens 3 h Betreuung, höchstens 4 h allein, Hundeerfahrung ab 3,
350 € im Monat, verträglich mit Kindern und Hunden, aber nicht mit Katzen und Kleintieren,
Charakter verspielt und aktiv, Bedürfnis täglicher Auslauf.

**Profil 17** (Pankow): 100 m² mit Garten, Kinder und ein Hund im Haushalt, 8 h Zeit,
3 h allein, Budget 500 €, Aktivität 4, Hundeerfahrung 4, wünscht Hund oder Kaninchen,
Größe mittel/groß, Alter 1–12 Jahre, Charakter verspielt und kontaktfreudig,
Wunschstandort Mitte, hat „täglicher Auslauf“ bestätigt.

**Stufe 1:** alle 19 Kriterien sind grün, das Paar ist also *geeignet*.

**Stufe 2:**

| Kategorie | Rechnung | Teilpassung | × Gewicht | Punkte |
|---|---|---|---|---|
| Tierart | Hund gewünscht (1), groß gewünscht (1), Alter passt (1) | 1,00 | 20 | 20,00 |
| Aktivität | 1 − \|5 − 4\| / 4 | 0,75 | 13 | 9,75 |
| Zeit | Betreuung 8 h statt 3 h = 1,0; allein 3 h von max. 4 h = 0,625; Durchschnitt | 0,81 | 13 | 10,56 |
| Wohnsituation | 0,5 + 0,5 × (100 − 70) / 70 | 0,71 | 13 | 9,29 |
| Erfahrung | 0,5 + 0,5 × (4 − 3) / (5 − 3) | 0,75 | 9 | 6,75 |
| Verträglichkeit | Kinder 1, Hund 1, Katze 0,5, Kleintiere 0,5; Durchschnitt | 0,75 | 9 | 6,75 |
| Gesundheit | Bello ist nur geimpft und kastriert, kein belastendes Merkmal | 1,00 | 7 | 7,00 |
| Alltagsrhythmus | Profil 17 ist überwiegend zu Hause (Anwesenheit 1,0) | 1,00 | 5 | 5,00 |
| Budget | 0,5 + 0,5 × (500 − 350) / 350 | 0,71 | 4 | 2,86 |
| Charakter | 1 von 2 Wünschen (verspielt) | 0,50 | 4 | 2,00 |
| Nähe | Wunschstandort Mitte | 1,00 | 3 | 3,00 |
| **Summe** | | | **100** | **≈ 83,0 %** |

**Stufe 3:** 83,0 % ist mehr als der Mindestscore von 50 %, Bello ist verfügbar und das Profil
aktiv, also gibt es einen Vorschlag.

**Gegenbeispiel Profil 19** (möchte auch einen Hund): hat eine Katze und nur
Hundeerfahrung 2. Damit sind *Katzenverträglichkeit* und *Tierartspezifische Erfahrung* rot,
das Paar ist ausgeschlossen (Score 0 %) und beide Gründe werden angezeigt.

**Weitere Werte aus den Tests**
- Profil 1 und Bruno (passt fast perfekt, Nähe aus Distanz berechnet): 95,3 %
- Profil 17 und Bello, wenn alle Werte genau auf dem Minimum liegen: 63,3 %
  (geeignet, aber knapp, und genau das soll der Score zeigen)
- Profil 17 und Bello ohne angegebene Charakterwünsche: 81,0 % bei 96 % Datenabdeckung

---

## 8. Views, Prozeduren und Trigger

### Views (Sichten = gespeicherte Abfragen)

| View | Zweck | Wichtige Spalten |
|---|---|---|
| `matching_entscheidung` | Stufe 1 für alle Paare | eignung, ausschlussgruende, offene_pruefungen |
| `matching_kriterien` | Teilpassung je Paar und Kategorie (11 Zeilen pro Paar) | kriterium, passung |
| `matching_score` | Stufe 2: Score je Paar | match_prozent, datenabdeckung_prozent, gewichtung_vollstaendig |
| `matching_vorschlaege` | Stufe 3: alle Vorschläge | tier, interessent, standort, entfernung_km, match_prozent, begruendung |
| `matching_vorschlaege_alle` | Basis von `matching_vorschlaege` ohne Mindestscore-Grenze (für eine Vorschau mit einem anderen Schwellenwert) | wie `matching_vorschlaege`, ohne `mindestscore` |
| `bezirk_auswahl` | Dropdown der wählbaren Bezirke | bezirk_id, bezirk, ort, bundesland |
| `bezirk_suchbegriff` | alle Schreibweisen je Bezirk für die Erkennung | bezirk_id, suchbegriff |

### Gespeicherte Prozeduren

| Prozedur | Aufruf | Ergebnis |
|---|---|---|
| `sp_vorschlaege_fuer_interessent` | `CALL sp_vorschlaege_fuer_interessent(17);` | passende Tiere, bester Score zuerst |
| `sp_vorschlaege_fuer_tier` | `CALL sp_vorschlaege_fuer_tier(16);` | passende Menschen für ein Tier |
| `sp_reservieren` | `CALL sp_reservieren(bewerbung_id, mitarbeiter_id);` | Tier für genau diese Bewerbung reservieren, offene Bewerbung wird `in_pruefung` |
| `sp_reservierung_aufheben` | `CALL sp_reservierung_aufheben(tier_id, mitarbeiter_id);` | Tier wieder freigeben |
| `sp_vermitteln` | `CALL sp_vermitteln(bewerbung_id, mitarbeiter_id);` | schließt eine Vermittlung sicher ab (bestätigter Termin nötig), legt die Nachkontrolle an |
| `sp_vermittlung_beenden` | `CALL sp_vermittlung_beenden(vermittlung_id, mitarbeiter_id, 'rueckgabe', 'Notiz');` | Vermittlung beenden (`rueckgabe`, `verstorben`, `sonstiges`); bei Rückgabe wird das Tier wieder verfügbar |
| `sp_interessent_loeschen` | `CALL sp_interessent_loeschen(id, @ergebnis);` | `geloescht` oder `anonymisiert` |
| `sp_tier_loeschen` | `CALL sp_tier_loeschen(tier_id, mitarbeiter_id, ist_admin, @ergebnis);` | `geloescht` (ohne Historie) oder `archiviert` (Status `geloescht`, mit Historie) |
| `sp_tier_endgueltig_loeschen` | `CALL sp_tier_endgueltig_loeschen(tier_id, mitarbeiter_id, ist_admin, @ergebnis);` | löscht ein Tier unwiderruflich, auch mit vorhandener Historie (Benachrichtigungen, Termine, Vermittlungen und Bewerbungen werden mitgelöscht); Gegenstück zu `sp_tier_loeschen`, das bei Historie nur archiviert |
| `sp_termin_status_setzen` | `CALL sp_termin_status_setzen(termin_id, 'bestaetigt', mitarbeiter_id, NULL);` | Terminstatus ändern; genau einer von Mitarbeiter/Interessent wird übergeben |
| `sp_tier_foto_setzen` | `CALL sp_tier_foto_setzen(tier_id, schluessel, content_type, bytes, ist_ki, mitarbeiter_id, ist_admin, @alter_schluessel);` | Foto setzen oder ersetzen, liefert den alten Schlüssel zum Löschen der Datei |
| `sp_tier_foto_loeschen` | `CALL sp_tier_foto_loeschen(tier_id, mitarbeiter_id, ist_admin, @alter_schluessel);` | Foto entfernen (ohne Foto kein Fehler) |

Zusätzlich gibt es zwei **Testhilfen** in `07_tests/00_testdaten_infrastruktur.sql`:
`sp_testdaten_generieren` und `sp_testdaten_aufraeumen` erzeugen bzw. entfernen synthetische Last-
und Testdaten ab ID 900001, ohne die Demodaten anzufassen. Sie gehören nicht zur Fachlogik.

Die Foto-Prozeduren führen die Standortprüfung nicht selbst aus. Sie liegt ausschließlich in den
Triggern auf `tier_bild`, die Prozeduren sind nur der vorgesehene, race-sichere Weg. Der Aufrufer
lädt die neue Datei zuerst hoch und löscht die alte erst nach dem erfolgreichen Commit (zwei Phasen).

Die Vorschlagsprozeduren geben verständliche Fehlermeldungen aus, z. B. „Interessentenprofil
nicht gefunden“, „Tier ist aktuell nicht für neue Vorschläge verfügbar“ oder „Jede
Matching-Kategorie braucht ein Gewicht und zusammen müssen sie 100 ergeben“.

### Gespeicherte Funktionen

| Funktion | Beispiel | Ergebnis |
|---|---|---|
| `fn_text_normalisieren` | `fn_text_normalisieren('Neukölln')` | `neukoelln` |
| `fn_levenshtein` | `fn_levenshtein('spandau', 'spandua')` | `2` (Anzahl Tippfehler) |
| `fn_entfernung_km` | `fn_entfernung_km(lat1, lon1, lat2, lon2)` | Luftlinie in km (Kugelmodell), `NULL` bei fehlender Koordinate; Grundlage für Umkreis und Kategorie „Nähe“ |
| `fn_bezirk_id` | `fn_bezirk_id('Prenzlauer Berg', NULL)` | `3` (Pankow) oder `NULL` |
| `fn_bezirk_id_pflicht` | `fn_bezirk_id_pflicht('Atlantis')` | Fehler „Bezirk nicht erkannt …“ |

### Trigger (automatische Prüfungen)

| Trigger | Wann | Prüfung |
|---|---|---|
| `trg_bewerbung_pruefen` | vor neuer Bewerbung | Tier verfügbar, Profil aktiv |
| `trg_bewerbung_benachrichtigen` | nach Änderung einer Bewerbung | Statuswechsel auf `in_pruefung`/`angenommen`/`abgelehnt` erzeugt eine Benachrichtigung |
| `trg_vermittlung_pruefen` | vor neuer Vermittlung | nur über `sp_vermitteln` möglich |
| `trg_tier_reservierung` | vor Änderung eines Tieres | Reservierung nur mit laufender Bewerbung für dieses Tier |
| `trg_tier_standort_pruefen_insert` / `_update` | vor Einfügen/Ändern eines Tieres | nur Mitarbeitende des Standorts oder Administration (fail-closed) |
| `trg_vermittlung_beenden_pruefen` | vor Änderung einer Vermittlung | Beenden nur über `sp_vermittlung_beenden`, kein Wiederöffnen |
| `trg_termin_pruefen` | vor neuem Termin | Mitarbeiter arbeitet am Standort des Tieres |
| `trg_termin_benachrichtigen` | nach neuem Termin | Benachrichtigung für den Interessenten (auch bei der automatischen Nachkontrolle) |
| `trg_tier_bild_standort_pruefen_insert` / `_update` / `_delete` | vor Einfügen/Ändern/Löschen eines Tierfotos | nur Mitarbeitende des Standorts oder Administration |
| `trg_tier_gewicht_alter_pruefen_insert` / `_update` | vor Einfügen/Ändern eines Tieres | Gewicht und (aus dem Geburtsdatum berechnetes) Alter innerhalb der tierartspezifischen Grenzen aus `tierart_grenzwert`; Geburtsdatum nicht in der Zukunft |
| `trg_bezirk_suchname_neu` / `_aendern` | vor Einfügen/Ändern eines Bezirks | Suchname automatisch vereinheitlichen |
| `trg_bezirk_alias_suchname_neu` / `_aendern` | vor Einfügen/Ändern eines Ortsteils | Suchname automatisch vereinheitlichen |
| `trg_bewerbung_termine_stornieren` | nach Änderung einer Bewerbung | Bewerbung wird `abgelehnt`/`zurueckgezogen`: noch offene Termine dieser Bewerbung automatisch `storniert` |
| `trg_vermittlung_beendet_termine_stornieren` | nach Änderung einer Vermittlung | Vermittlung wird beendet: noch offene Termine der zugehörigen Bewerbung automatisch `storniert` |
| `trg_tier_inaktiv_termine_stornieren` | nach Änderung eines Tieres | Tier wird `verstorben`/`nicht_vermittelbar`/`geloescht`: noch offene Termine aller Bewerbungen dieses Tieres automatisch `storniert` |

### Beispielausgabe

`06_ausgabe/01_matching_ausgabe.sql` zeigt für Profil 17 alle Tiere mit Status:
„Als Vorschlag anzeigen“, „Kein Vorschlag: Ausschlusskriterium“, „… Angaben prüfen“,
„… Tier nicht verfügbar“, „… Profil inaktiv“, „… Gewichtung unvollständig“ oder
„… Mindestscore nicht erreicht“, jeweils mit Begründung.

---

## 9. Datenqualität, Datenschutz und Löschkonzept

**Datenqualität (CHECK-Constraints):** Ungültige Werte werden gar nicht erst gespeichert.
- Wertebereiche: Aktivität 1 bis 5, Erfahrung 0 bis 5, Stunden 0 bis 24, Flächen und Kosten
  nicht negativ, Kapazität größer 0
- Ja/Nein-Felder nur 0 oder 1
- E-Mail-Adressen im Format `x@y.z`
- Betreuungszeit plus Alleinzeit höchstens 24 Stunden (bei Tier und Mensch)
- gewünschtes Mindestalter nicht über dem Höchstalter, gesicherter Balkon nur mit Balkon
- die Rasse muss zur Tierart passen
- Gewicht und (aus dem Geburtsdatum berechnetes) Alter dürfen die tierartspezifische Obergrenze aus
  `tierart_grenzwert` nicht überschreiten (Trigger, da ein CHECK keine andere Tabelle lesen kann);
  das Geburtsdatum darf außerdem nie in der Zukunft liegen
- Bezirke nur aus der Auswahlliste (Berlin und die vorbereiteten Brandenburger Gemeinden). Derselbe Bezirk kann nicht ein
  zweites Mal in anderer Schreibweise angelegt werden (z. B. „Neukoelln“ neben „Neukölln“)

**Datenschutz**
- Interessenten tauchen nur mit Pseudonym auf, nicht mit ihrem echten Namen.
- Tiere, Interessenten und Mitarbeitende sind ausgedachte Demodaten (E-Mail-Adressen mit `example.org`). Organisations- und Standortdaten sind recherchierte öffentliche Angaben und als `zu_pruefen` markiert.
- Die Tierfotos der Demodaten sind KI-generiert und als solche gekennzeichnet (`ist_ki_generiert`); es wurden keine fremden Fotos oder Tierbeschreibungen kopiert.
- Anmeldekonten für Mitarbeitende und Administration speichern nur bcrypt-Hashes, keine Klartext-Passwörter. Die Demo-Passwörter gelten ausschließlich für den lokalen Betrieb.
- Die Oberfläche beendet eine Sitzung nach 20 Minuten Inaktivität automatisch. Ein Limit für falsche Anmeldeversuche gibt es noch nicht, das ist als offene Entscheidung dokumentiert (siehe Abschnitt 12).

**Löschkonzept**

| Fall | Verhalten |
|---|---|
| Interessent ohne Bewerbungen | wird gelöscht, mit Wünschen, Merkliste usw. (Cascade) |
| Interessent mit Bewerbungen | wird anonymisiert: Name und E-Mail ersetzt, Profildaten geleert, offene Bewerbungen zurückgezogen. Die Historie bleibt für das Tierheim erhalten |
| Tier ohne Vorgeschichte | wird hart gelöscht (`sp_tier_loeschen` meldet `geloescht`), Charakter/Bedürfnisse/Merkliste werden mitgelöscht |
| Tier mit Bewerbungen/Vermittlungen | wird archiviert (`sp_tier_loeschen` meldet `archiviert`): der Datensatz bleibt mit Status `geloescht` stehen, damit Bewerbung und Vermittlung ihre Fremdschlüssel behalten. Eine vorhandene Reservierung wird dabei freigegeben. Ein direktes `DELETE` auf ein Tier mit Historie wird weiter vom Fremdschlüssel verhindert. |
| Tier mit Historie, **bewusst endgültig** gelöscht | `sp_tier_endgueltig_loeschen` durchbricht den Historienschutz gezielt: löscht Benachrichtigungen, Termine, Vermittlungen und Bewerbungen des Tieres und danach das Tier selbst (Charakter/Bedürfnisse/Gesundheit/Merkliste/Foto per Cascade). Gegenstück zu `sp_tier_loeschen`, das bei Historie nur archiviert - hier entscheidet der Aufrufer ausdrücklich für den vollständigen, unwiderruflichen Verlust der Historie. |

---

## 10. Demodaten und Ergebnisse

Die Organisationsstammdaten enthalten 39 recherchierte Organisationen; 33 davon haben im Seed
einen zugeordneten Standort. Dazu gehören Tierheime, Auffangstationen und Berliner
Vermittlungsvereine. Organisationen ohne belegten eigenständigen Standort erhalten keinen
erfundenen Standortdatensatz.
Sie sind als Recherche-Stichprobe gekennzeichnet und müssen vor einer externen Nutzung
gegen die jeweilige Primärquelle verifiziert werden. Nicht veröffentlichte Kapazitäten bleiben NULL.
Die ersten 20 Tiere und 20 Interessenten (Profile 1-20) sind die ursprüngliche, komplett
ausgedachte Grunddemo (Tiere auf den ersten fünf Standorten in Mitte, Pankow, Spandau,
Neukölln und Lichtenberg; Interessenten in Berlin), darunter Hunde, Katzen, Kaninchen,
Meerschweinchen und Vögel. Nach dem Meeting-Feedback kamen 80 weitere, ebenso ausgedachte Tiere
dazu (IDs 21-100, 20 je Tierart), verteilt auf deutlich mehr der oben recherchierten Standorte in
Berlin und Brandenburg (nicht mehr nur die ersten fünf), inklusive Rassen aus dem
`tier_rasse`-Katalog. Zuletzt wurden 16 Reptilien und Fische ergänzt (IDs 101-116, je 8). Damit
gibt es 116 Tiere: je 20 Hunde, Katzen, Kaninchen, Meerschweinchen und Vögel sowie je 8 Reptilien
und Fische; alle haben den Status `verfuegbar`. 58 davon haben ein KI-generiertes Foto. Außerdem
enthält die Demo 5 offene Bewerbungen, 5 Termine und noch keine Vermittlung. Wir haben absichtlich
passende und unpassende Fälle eingebaut, damit man jede Regel einmal sieht. Die Bezirke sind wie
bei einem Import unterschiedlich geschrieben (z. B. „neukolln“, „Berlin-Mitte“, „Prenzlauer Berg“,
„Spandua“) und werden automatisch zugeordnet.

**Ergebnis über alle Paare**

Mit 116 Tieren x 20 Interessenten sind das 2.320 Paare. An der laufenden Datenbank gemessen
(2026-11-30):

| Eignung | Paare | Anteil |
|---|---|---|
| geeignet (Vorschlag möglich) | 286 | 12,3 % |
| Prüfung offen | 72 | 3,1 % |
| ausgeschlossen | 1.962 | 84,6 % |
| **Summe** | **2.320** | |

Die Zahl der Vorschläge (`matching_vorschlaege`) ist ebenfalls 286: alle geeigneten Paare haben
ein verfügbares Tier, ein aktives Profil und erreichen den Mindestscore von 50 %. Dass die meisten Paare herausfallen, bleibt so gewollt: Schon der Tierartwunsch sortiert das meiste aus
(wer eine Katze sucht, bekommt keinen Hund).

**Absichtlich eingebaute Fälle**

| Profil / Tier | Ergebnis | Warum |
|---|---|---|
| 17 / Bello | geeignet, 83,0 % | Rechenbeispiel aus Abschnitt 7 |
| 4 / Pino | geeignet | braucht Training, Profil 4 ist bereit |
| 9 / Pino | ausgeschlossen | Profil 9 lehnt Training ab |
| 7 / Mila | ausgeschlossen | Balkon nicht gesichert |
| 16 / Minka | ausgeschlossen | Kleintiere im Haushalt, Katze nicht kleintierverträglich |
| 19 / Bello | ausgeschlossen | Katze im Haushalt und zu wenig Hundeerfahrung |
| 20 / Nussi | ausgeschlossen | 10 h allein, Pflegeaufwand zu hoch |
| 6 / Bruno | Prüfung offen | Bedürfnis „Medikamentengabe“ noch nicht bestätigt |
| 13 / Flocke | Prüfung offen | Kaninchen-Erfahrung nicht angegeben |
| 1 / Rex (21) | geeignet, sehr gutes Match (~97 %) | Phase-5-Demonstrationsfall: kaum Anforderungen, passender Charakter |
| 16 / Mira (37) | geeignet, mittleres Match (~67 %) | Phase-5-Demonstrationsfall: ältere Katze mit Allergie, teilweise passender Charakter |
| 18 / Keks (69) | geeignet, Grenzfall genau an der Schwelle | Phase-5-Demonstrationsfall: Alleinzeit exakt gleich `max_allein` |
| 18 / Kruemel (70) | ausgeschlossen, Grenzfall knapp dahinter | Phase-5-Demonstrationsfall: `max_allein` 0,5 h unter der Alleinzeit |
| 20 / Hoppel (53) | ausgeschlossen, nachvollziehbarer harter Ausschluss | Phase-5-Demonstrationsfall: verlangt mehr Kaninchen-Erfahrung als vorhanden |

**Vorschläge für Profil 17** (`CALL sp_vorschlaege_fuer_interessent(17)`, an der laufenden
Datenbank gemessen am 2026-11-30): 14 Vorschläge, nach Score sortiert. Profil 17 schränkt per
`max_suchzone_id` auf Berlin ein, deshalb kommen nur Berliner Standorte in Frage.

| Rang | Tier (ID) | Score |
|---|---|---|
| 1 | Teddy2 (29) | 85,4 % |
| 2 | Balu2 (22) | 85,0 % |
| 3 | Rex (21) | 84,4 % |
| 4 | Fluse (54) | 84,4 % |
| 5 | Benny2 (62) | 84,2 % |
| 6 | Rocky (28) | 83,5 % |
| 7 | Balu (6) | 83,2 % |
| 8 | Oskar (11) | 83,2 % |
| 9 | Bello (16) | 83,0 % |
| 10 | Nero (30) | 82,0 % |
| 11 | Muemmel (60) | 81,6 % |
| 12 | Peter2 (61) | 78,5 % |
| 13 | Lasse (23) | 78,4 % |
| 14 | Buddy (26) | 77,9 % |

Bello (Rang 9) bleibt das durchgerechnete Beispiel aus Abschnitt 7. Die Rangfolge steht auch als
Testerwartung in `03_prozedur_tests.sql`: ändert man Demodaten oder Gewichte, muss man sie dort
nachziehen.

---

## 11. Tests

Vier SQL-Testskripte (`01` bis `04`) und eine pytest-Suite für die Oberfläche prüfen alles
automatisch. Jedes SQL-Skript schreibt am Ende eine Zusammenfassung (`ALLE … TESTS BESTANDEN`).
Die Demodaten bleiben dabei gleich: `01` und `02` verändern nichts bzw. rollen ihre Änderungen
zurück, `03` legt eigene Testdaten ab ID 9001 an und löscht sie wieder, `04` arbeitet mit eigenen
Testdaten ab ID 900001 (Rollback bzw. Aufräumen mit Null-Rest-Prüfung am Ende). `03` kontrolliert
zusätzlich über eine Prüfsumme, dass die Demodaten nach dem Lauf unverändert sind. Die
Testdaten-Infrastruktur dafür steht in `07_tests/00_testdaten_infrastruktur.sql`
(`sp_testdaten_generieren`, `sp_testdaten_aufraeumen`).

ID-Lücken nach gelöschten Testzeilen oder manuellem Ausprobieren (z. B. `tier`-IDs 117–121
fehlen nach dem Löschen eines Testdatensatzes) sind normal und werden nicht aufgefüllt —
`AUTO_INCREMENT` zeigt danach einfach auf `MAX(id)+1`. Vor Abgabe/Demo einmal
`scripts/reset_demo.sh` ausführen, um Testreste und AUTO_INCREMENT-Drift zu beseitigen.

**Stand (Testbericht, 2026-11-29, gegen MySQL 8.4.13 real ausgeführt; Testzahlen seither durch
die QA-Vollverifikation vom 2026-11-30 auf 413/141 aktualisiert, siehe `team/tasks.md` Phase 11):**
413 SQL-Tests und 141 pytest-Tests, zusammen **554, alle bestanden, 0 Fehlschläge**. Die
Einzelwerte und die Ausführungsbefehle stehen im [Testbericht](docs/testbericht-extremfaelle.md)
(Zahlen dort teilweise auf dem Stand vom 2026-11-29, vor den AP7-Ergänzungen).

### SQL-Tests


| Datei | Bereich | Beispiele | Anzahl |
|---|---|---|---|
| 01_orts_tests | Hilfsfunktionen | Vereinheitlichung, Levenshtein-Distanz | 3 |
| 01_orts_tests | Stammdaten | 16 Länder, 42 Bezirke/Gemeinden, Auswahlliste, Zonen/Koordinaten, Entfernungsfunktion, Herkunft/Prüfdatum und Organisationszuordnung der Standorte, jeder Bezirk/Ortsteil eindeutig erkennbar | 11 |
| 01_orts_tests | Freitext | 34 Schreibweisen mit Umlauten, Tippfehlern, Ortsteilen (inkl. „OT“), Unbekanntem; Suche nur in einem Ort | 35 |
| 01_orts_tests | Demodaten | alle Bezirke richtig zugeordnet | 2 |
| 01_orts_tests | Erweiterung | Ort abschalten, Hamburg ergänzen, „Mitte“ in zwei Städten | 4 |
| 01_orts_tests | Datenqualität | doppelte Schreibweise, Profil ohne Bezirk, unbekannter Bezirk, ungültiger Gemeindeschlüssel, Importfehler | 7 |
| 02_matching_tests | Struktur | 11 Kategorien mit Gewichtssumme 100, alle Tier-x-Interessent-Paare bewertet (2.320 bei 116 Tieren x 20 Interessenten), Werte zwischen 0 und 1 | 8 |
| 02_matching_tests | Entscheidungen | 11 bekannte Paare mit erwarteter Eignung und Begründung | 11 |
| 02_matching_tests | Scores und Geofilter | 95,3 / 83,0 / 0 %, inklusive Zone/Umkreis | 6 |
| 02_matching_tests | Abgestufter Score | weniger Wohnfläche senkt, mehr Budget erhöht den Score, Minimum = 63,3 % | 3 |
| 02_matching_tests | Fehlende Daten | ohne Charakterwünsche 81,0 % und 96 % Abdeckung | 1 |
| 02_matching_tests | Gesundheit | unbelastende Merkmale, fehlende Bereitschaft, halbe Bereitschaft, unbestätigter Verdacht | 4 |
| 02_matching_tests | Alltagsrhythmus | lange Alleinzeit, kurze Alleinzeit, mehr Anwesenheit, kein Arbeitsmodell | 4 |
| 02_matching_tests | Mindestscore | Wert steht in der Tabelle, höherer Wert filtert, fehlender Wert = keine Vorschläge | 3 |
| 02_matching_tests | Gewichtung | Summe 105 oder fehlendes Gewicht: kein Score | 2 |
| 02_matching_tests | Datenqualität | ungültige Werte werden abgelehnt, inkl. Umkreis nur in 5-km-Schritten, max. 250 km, und eine gehärtete E-Mail-Regel (kein doppeltes @, kein Leerzeichen, Punkt im Domainteil) | 14 |
| 03_prozedur_tests | Vorschläge und Fehlerfälle | Rangfolge für Profil 17, Vorschläge für Tier 16, beide Prozeduren lesen dieselbe View, inaktive/nicht verfügbare Tiere, falsche Gewichte, fehlender Mindestscore | |
| 03_prozedur_tests | Standort-Trigger (fail-closed) | roher Insert/Update auf `tier` ohne gesetzte Session-Variablen wird blockiert | |
| 03_prozedur_tests | Reservierung | reservieren, doppelt reservieren, von Hand reservieren, aufheben, genau eine Benachrichtigung je Ereignis | |
| 03_prozedur_tests | Termine | Terminstatus bestätigt/abgesagt | |
| 03_prozedur_tests | Vermittlung | falscher Mitarbeiter, Rollback, Trigger, Erfolg, andere Bewerbungen abgelehnt, genau eine Nachkontrolle mit korrektem Datum | |
| 03_prozedur_tests | Vermittlung beenden | Rückgabe, erneute Vermittlung, verstorben (eigener Status, Zusatzmeldung, aus Vorschlägen heraus), von Hand beenden, Wiederöffnen | |
| 03_prozedur_tests | Löschen | Interessent anonymisieren/löschen, Stale-Reservierung wird freigegeben, Cascade, Historie geschützt | |
| 03_prozedur_tests | `sp_tier_loeschen` | hart löschen ohne Historie, archivieren mit Historie (auch bei reserviertem Tier), Standort-/Admin-Prüfung | |
| 03_prozedur_tests | Unverändert | Demodaten nach den Tests gleich (Prüfsumme) | |
| 03_prozedur_tests | **Summe der Datei** | | **114** |
| 04_extrem_tests | Phase 1: Constraint-Grenzfälle | jede Grenze beidseitig: Stunden, Erfahrung, Aktivität, Umkreis, Koordinaten, E-Mail, PLZ, UNIQUE, Fremdschlüssel, Feldlängen | 46 |
| 04_extrem_tests | Phase 2: Trigger | Positiv- und Negativfall je Trigger, Massen-`UPDATE` über 1.000 Bewerbungen | 36 |
| 04_extrem_tests | Phase 3: Prozeduren und Funktionen | Vorbedingungen, Idempotenz, Rollback, `ck_vermittlung_zeitraum`, `fn_bezirk_id` mit Tippfehlern und mehrdeutigen Treffern | 14 |
| 04_extrem_tests | Phase 4: Matching-Score | Extremfälle der Teilpassungen, Gewichtung, Randwerte | 34 |
| 04_extrem_tests | Phase 7: Robustheit | leere/NULL-Felder, Umlaut-Roundtrip, Zeitzonen/Schaltjahr, NULL-Exzesse, `datenstatus` | 32 |
| 04_extrem_tests | AP7-Nachtrag (Branch `fix/ids-rassen-plausibilitaet`, 2026-11-30): tierartspezifische Gewichts-/Altersgrenzen (Fisch, Hund) an der Grenze, Geburtsdatum = morgen je Tierart, NULL bleibt zulässig, Rasse/Tierart-Mismatch | 19 |
| 04_extrem_tests | **Summe der Datei** | | **181** |
| | **Summe SQL** | 62 + 56 + 114 + 181 | **413** |

Die Phasen 5 (Last und Skalierung) und 6 (Nebenläufigkeit) liefern keine Zeilen für die SQL-Datei,
sondern Messwerte bzw. pytest-Szenarien (siehe unten und Abschnitt 12).

### Tests der Oberfläche (pytest)

`pytest ui/tests -q` läuft gegen die laufende Datenbank, legt eigene Daten an und räumt sie wieder
weg (die Demodaten bleiben unverändert). Ohne laufende Datenbank oder ohne Demodaten überspringen
sich die Tests selbst. Die 141 Tests decken ab:

| Bereich | Prüft |
|---|---|
| Lesen | Prozedur und View liefern dasselbe, Score = Summe der gewichteten Teilpassungen, Begründungen werden nicht abgeschnitten |
| Schreiben | Profil anlegen/ändern/löschen, CHECK-Constraints, doppelte E-Mail, Bewerbung auf nicht verfügbares Tier, idempotentes Tier-Anlegen per Token |
| Prozess | reservieren, vermitteln, beenden, fremder Standort wird abgelehnt, Vermittlung von Hand blockiert, Benachrichtigungen |
| Rollen und Seiten | Zugriffsmatrix aller Rollen, Anmeldung, jede Seite läuft fehlerfrei, fremde Rollen werden abgewiesen, Klickpfade |
| Admin | Gewichte und Mindestscore ändern und wiederherstellen |
| Bildverwaltung | Foto setzen/ersetzen/löschen, gemeinsam genutzte Bilddatei, lokaler Bildspeicher |
| Umlaute | Katalogtexte und Fehlermeldungen ohne ASCII-Umlaut-Reste |
| Nebenläufigkeit (Phase 6) | 6 Szenarien mit echten parallelen Verbindungen: konkurrierende Reservierung, Bewerbung, Vermittlung, Deadlock, Mehrfachklick |
| Robustheit (Phase 7) | Session-Timeout, bcrypt, Sonderzeichen |
| Fehlermeldungen (AP7-Nachtrag, reiner Unit-Test ohne DB) | `fk_tier_rasse`-Verletzung bekommt in `db.verstaendlicher_fehler()` den spezifischen deutschen Text statt des generischen Fremdschlüsseltexts |

### Extrem- und Lasttests (Ergebnisse)

Der [Testbericht](docs/testbericht-extremfaelle.md) fasst die Kampagne aus
[context/Testfälle.md](context/Testfälle.md) zusammen. Wichtigste Ergebnisse:
- Keine der 554 Tests ist fehlgeschlagen, und unter Nebenläufigkeit wurde keine Dateninkonsistenz
  gefunden (keine doppelten Schreibvorgänge, InnoDB löst den konstruierten Deadlock sauber auf).
- **Performance:** Die Matching-Views bilden pro Abfrage ein ungefiltertes `CROSS JOIN` aus Tieren
  und Interessenten, bevor nach Interessent oder Tier gefiltert wird. Bei der Demo (116 x 20)
  spielt das keine Rolle. Ab etwa 300 bis 1.000 Tieren/Interessenten mit realistischer Trefferquote
  steigen die Antwortzeiten auf Sekunden bis Minuten (gemessen: 173,9 s für
  `sp_vorschlaege_fuer_interessent` bei 1.000 x 1.000 mit 34 Treffern). Für einen Live-Betrieb mit
  wachsendem Bestand wäre ein Vorfilter oder eine Materialisierung nötig; die Entscheidung dazu
  liegt beim Product Owner (siehe `team/decisions.md`).
- Die Vorschlagsprozeduren haben kein `LIMIT` und keine Seitenaufteilung.
- `datenstatus = 'zu_pruefen'` wird in keiner Matching-View gefiltert, das entspricht der
  Dokumentation, wirkt sich aber aus, weil alle 33 Standorte der Demo diesen Status haben.

---

## 12. Designentscheidungen, Grenzen und Ausblick

**Warum zwei Stufen (Ausschluss und Score)?**
Mit nur einem Score könnte ein unpassendes Paar durch viele gute Werte „schöngerechnet“
werden (z. B. viel Budget gleicht den fehlenden Garten aus). Die harten Kriterien verhindern das.

**Warum „Prüfung offen“ statt raten?**
Fehlende Angaben sollen nicht zu falschen Vorschlägen führen. So sehen die Mitarbeitenden
genau, was noch geklärt werden muss.

**Warum 0,5 für „Minimum erfüllt“?**
Damit sieht man, ob ein Paar nur knapp oder gut passt. Den Wert haben wir festgelegt, man
könnte ihn aber auch anders wählen.

**Warum stehen die Gewichte in einer Tabelle?**
Das Tierheim kann seine Prioritäten ändern (z. B. Nähe wichtiger machen), ohne dass jemand
am Code etwas ändern muss.

**Warum Bezirke als Liste und nicht als Freitext?**
Mit Freitext wären „Neukölln“, „Neukoelln“ und „Neuköln“ drei verschiedene Werte, und die
Kategorie „Nähe“ würde nicht mehr funktionieren. Mit der Liste sind Vergleiche sicher, und
die Erkennungsfunktion übersetzt Freitext aus anderen Quellen in die Liste.

**Grenzen**
- Rasse, Wohnform und Haushaltsgröße werden gespeichert, fließen aber nicht in den Score ein:
  die Rasse beschreibt ein Tier, ohne eine Anforderung zu sein, und Wohnform bzw.
  Haushaltsgröße sind über Wohnfläche, Garten und Kinder schon abgedeckt.
- Garten und Treppen sind nur Ausschlusskriterien und zählen nicht im Score.
- Bei sehr vielen Daten müsste man das Matching vorberechnen, weil im Moment jedes Tier mit
  jedem Menschen verglichen wird. Das ist gemessen (Abschnitt 11): bei der Demo (116 x 20) kein
  Thema, ab etwa 300 bis 1.000 Tieren/Interessenten mit echten Treffern dauern Abfragen Sekunden
  bis Minuten. Ein Vorfilter oder eine Materialisierung wäre dafür der nächste Schritt, die
  Entscheidung liegt beim Product Owner.
- Die Vorschlagsprozeduren geben alle Treffer zurück, ohne `LIMIT` oder Seitenaufteilung.
- Gebietsauswahl und Umkreis sind in Datenbank und Streamlit-Fragebogen vorhanden; der Umkreis wird derzeit als Auswahlfeld und nicht als Schieberegler angeboten.
- Eine Reservierung läuft nicht von selbst ab: nichts gibt ein veraltetes `reserviert` frei.
- Weitere feste Zahlen stehen noch im SQL statt in `matching_einstellung`: die Basis 0,5 der
  Reserve, die Referenz von 8 Stunden beim Alltagsrhythmus und die Levenshtein-Schwellen.
- Alle Standorte der Demo sind `zu_pruefen`. Dieser Status wird im Matching nicht ausgewertet. Für
  einen echten Betrieb müsste man jede Organisation gegen ihre Primärquelle prüfen. Die amtlichen
  Gemeindeschlüssel (AGS) der Brandenburger Orte fehlen noch und sind bewusst nicht erfunden.
  Viele Standortkoordinaten sind `NULL`; bei strengem Umkreis ergibt das korrekt „Prüfung offen“.
- Bezirks- und Gemeindemittelpunkte sind Näherungswerte.
- Getestet ist nur MySQL 8.4.13, die Kompatibilität mit 8.0.16 bis 8.3 ist nicht geprüft.
- Anmeldung: Es gibt keine Sperre nach falschen Passwörtern. Fünf falsche Eingaben verhalten sich
  wie eine. Für die lokale Demo ist das als Demo-Limit vorgesehen, für einen öffentlichen Betrieb
  nicht (offene Entscheidung in `team/decisions.md`). Von den sechs Maßnahmen, die
  [docs/architecture-review.md](docs/architecture-review.md) vor einer Veröffentlichung nennt,
  sind inzwischen fünf umgesetzt (siehe [Abschnitt 13.7](#137-hostingserver)); diese
  Anmeldesperre ist die einzige noch offene.

**Ausblick**
- echte Tier- und Interessentendaten aus einer externen Quelle anbinden
  (die Bezirkserkennung ist dafür schon vorbereitet)
- Erweiterung auf weitere Bundesländer mit amtlichen Gemeindeschlüsseln und Geokoordinaten
- weitere Stellschrauben in `matching_einstellung` statt im Code
- Ausbau der Weboberfläche für Interessenten, Mitarbeitende und Administration – siehe
  [Abschnitt 16](#16-benutzungsoberfläche)

---

## 13. Gliederung für die Präsentation

Dieser Abschnitt bündelt alles, was für die Präsentation gebraucht wird: eine Gliederung mit
Fundstellen (13.1) und das Material zu den Punkten, die sonst nirgends in diesem Dokument
stehen (13.2 bis 13.17). Alle Zahlen stammen aus dem Code bzw. aus der laufenden Datenbank
(Stand 2026-11-30), nicht aus Schätzungen.

### 13.1 Gliederung und Fundstellen

| Nr. | Punkt | Kernaussage für die Folie | Fundstelle |
|---|---|---|---|
| 1 | Projektvorstellung | Tierheim-Matching in MySQL, nachvollziehbar und mit Begründung | Abschnitt 1 und 2 |
| 2 | Motivation | Fehlvermittlungen vermeiden | [13.2](#132-motivation-und-use-cases) |
| 3 | Use Cases | vier Rollen, vier Ziele | [13.2](#132-motivation-und-use-cases) |
| 4 | Weg zum Ziel | von der ersten Matching-Abfrage zur Plattform in gut zehn Tagen | [13.3](#133-weg-zum-ziel) |
| 5 | Blueprints | Pläne und Entwürfe vor der Umsetzung | [13.4](#134-blueprints-und-gesamtkomplexität) |
| 6 | Gesamtkomplexität | 41 Tabellen, 21 Trigger, 554 Tests | [13.4](#134-blueprints-und-gesamtkomplexität) |
| 7 | ER-Modell | alle 41 Tabellen, Attribute, Schlüssel und Kardinalitäten (1:1/1:n/n:m) in einem Diagramm, Vergleich mit dem ersten Entwurf | Abschnitt 4.1 bis 4.9 |
| 8 | Sequenzdiagramm | vom Profil bis zur Nachkontrolle | [13.5](#135-sequenzdiagramm) |
| 9 | SQL | was SQL hier leistet, über reines Abfragen hinaus | [13.8](#138-sql-technische-umsetzung-und-datenbankintegration) |
| 10 | Code-Beispiele | View, Formel, Trigger, generierte Spalte, Python-Anbindung | [13.9](#139-code-beispiele) |
| 11 | Architektur | dünne Oberfläche, alle Regeln in SQL | [13.6](#136-architektur) |
| 12 | Hosting/Server | lokal heute, Azure-Deployment als IaC/CI-CD vorbereitet, noch nicht live ausgerollt | [13.7](#137-hostingserver) |
| 13 | technische Umsetzung | Stack, Installation, Konventionen | [13.8](#138-sql-technische-umsetzung-und-datenbankintegration) |
| 14 | Datenbankintegration | Pool, Prozeduraufrufe, Fehlerübersetzung | [13.8](#138-sql-technische-umsetzung-und-datenbankintegration) |
| 15 | Matching-Algorithmus | drei Stufen: Türsteher, Benotung, Empfehlung | Abschnitt 6 und 7 |
| 16 | Matching-Gewichtungen | 11 Kategorien, Summe 100, per Tabelle änderbar | [13.10](#1310-matching-gewichtungen) |
| 17 | Beispielabfrage | Abfragen mit echten Ergebnissen | [13.11](#1311-beispielabfragen) |
| 18 | Matching-Algorithmus bei Testfällen | Verhalten an Demo- und Extremfällen | [13.12](#1312-matching-verhalten-bei-testfällen) |
| 19 | Testfälle allgemein | 554 Tests, acht Phasen der Testkampagne (plus gezielte AP7-Ergänzungen danach) | [13.13](#1313-testfälle-allgemein) |
| 20 | Probleme | was schiefging und wie es gelöst wurde | [13.14](#1314-probleme) |
| 21 | Nice-to-haves | was bewusst offen blieb | [13.15](#1315-nice-to-haves) |
| 22 | Lessons Learned | was wir mitnehmen | [13.16](#1316-lessons-learned-und-kritische-reflexion) |
| 23 | kritische Reflexion | Grenzen, die man ehrlich benennen sollte | [13.16](#1316-lessons-learned-und-kritische-reflexion) |
| 24 | Live-Demo | Ablauf mit echten Konten und Erwartungswerten | [13.17](#1317-live-demo) |

### 13.2 Motivation und Use Cases

**Motivation:** Viele Tiere kommen zurück ins Tierheim, weil die Vermittlung nicht gepasst hat
(zu wenig Zeit, falsche Wohnung, Ärger mit anderen Tieren im Haushalt, siehe Abschnitt 1).
Mit einem nachvollziehbaren Matching können Mitarbeitende gezielt die richtigen Menschen
ansprechen. Drei Prinzipien tragen das Projekt: jede Ablehnung hat einen Grund, fehlende
Angaben werden nicht geraten („Prüfung offen“), und alle Regeln liegen in SQL.

**Use Cases:**

| Rolle | Ziel | Beispiel im System |
|---|---|---|
| Besucher | stöbern, ohne sich zu registrieren | Galerie mit Fotos, Tierdetail |
| Interessent | ein passendes Tier finden und verstehen, warum | Fragebogen, „Meine Matches“ mit „Warum passt das?“, Bewerbung, Terminbestätigung, Benachrichtigungen |
| Mitarbeitende | Tiere pflegen und Vermittlungen sicher abwickeln | Tiere verwalten, Fotos, Termine, Reservieren, Vermitteln, Rückgabe |
| Administration | Prioritäten des Tierheims steuern | Gewichte und Mindestscore ändern, Vorschau, Auswertung, Konten |
| Datenimport (später) | Freitext aus fremden Quellen übernehmen | Bezirkserkennung `fn_bezirk_id` mit Tippfehlertoleranz |

### 13.3 Weg zum Ziel

Das Projekt entstand in Etappen (108 Commits bis zum 2026-12-01):

| Datum | Meilenstein |
|---|---|
| 18.11. | Start: erste MySQL-Datenbank mit funktionierendem Algorithmus, Begründungen, Demo-Profile, erste Matching-Tests |
| 19.11. | Profile erweitert (Rasse, Größe, Pflegeaufwand, Gesundheit, Wohnsituation), harte Kriterien zentral in `matching_entscheidung`, Score und Vorschlagsprozeduren darauf umgestellt |
| 20.11. | SQL-Struktur bereinigt, einheitliche Ausführungsreihenfolge, Ordner `paws_and_match` |
| 22.11. | Basisschema nach einem Fehler wiederhergestellt, Score ohne künstliche Basis neu gebaut, Bezirke als Auswahlliste mit Texterkennung |
| 25.11. | Streamlit-Oberfläche |
| 26.11. | Reservierungsstatus, 11 Score-Kategorien, 100 Demotiere, Workflow in Reservieren, Vermitteln und Beenden aufgeteilt |
| 28.11. | Termine mit Status, Nachkontrolle, Benachrichtigungen, Tierstatus `verstorben`, Reptilien und Fische |
| 29.11. | neue Oberfläche, Architektur- und Hosting-Review, Tierfotos und Bildverwaltung, Extrem- und Lasttestkampagne |
| 30.11. | Dokumentation vereinheitlicht |
| 01.12. | Azure-Deployment-Infrastruktur (CI/CD-Pipeline, Container App), Least-Privilege-Datenbankbenutzer und entschärfte Installation, automatische Terminstornierung und endgültiges Löschen von Tieren, Rassen-/Plausibilitätsgrenzen-Korrekturen, Demozugangsdaten abgesichert |

Wie stark sich dabei das Datenmodell verändert hat, zeigt der Vergleich in [Abschnitt 4.9](#49-entwicklung-des-er-modells-erster-entwurf-und-aktueller-stand).

Die Arbeit lief in zehn Phasen (Bestandsaufnahme, risikoarme Verbesserungen, Abschlussprüfung,
zwei Runden Meeting-Feedback, Erweiterungen, Redesign, Review, Bildverwaltung, Testkampagne),
dokumentiert in `team/tasks.md`.

### 13.4 Blueprints und Gesamtkomplexität

**Blueprints** (Entwürfe, die vor der Umsetzung standen):
- ER-Modell, Prozess- und Statusdiagramme: Abschnitt 4.1 und 5
- Matching-Pipeline: Abschnitt 6.1
- [Architektur-Review mit Hosting-Konzept](docs/architecture-review.md)
- [Plan der Bildverwaltung](docs/image-management-plan.md) (vor der Umsetzung freigegeben)
- [Testplan der Extremtestkampagne](context/Testfälle.md)
- Roadmap und Entscheidungsprotokoll: `team/roadmap.md`, `team/decisions.md`

**Gesamtkomplexität** (gemessen am 2026-11-30):

| Bereich | Umfang |
|---|---|
| Datenmodell | 41 Tabellen mit 285 Spalten, 56 Fremdschlüsseln, 79 CHECK- und 30 UNIQUE-Constraints |
| Datenbanklogik | 7 Views, 14 Prozeduren (12 fachliche), 5 Funktionen, 21 Trigger |
| Matching | 19 harte Kriterien, 11 gewichtete Kategorien, 2.320 bewertete Paare in der Demo |
| SQL-Code | 31 Dateien (nummerierte Installationsreihenfolge), rund 7.050 Zeilen (davon rund 3.300 Testcode) |
| Oberfläche | 16 Seiten, rund 6.080 Zeilen Python, vier Rollen |
| Tests | 413 SQL- und 141 pytest-Tests, alle bestanden |
| Daten | 116 Tiere, 20 Interessenten, 39 Organisationen, 33 Standorte, 73 Rassen, 58 Fotos |

### 13.5 Sequenzdiagramm

Der Weg vom Profil bis zur Vermittlung. Jeder Pfeil in die Datenbank ist eine View-Abfrage,
ein Prozeduraufruf oder ein `INSERT`, bei dem Trigger die Regeln durchsetzen.

```mermaid
sequenceDiagram
    actor I as Interessent
    participant UI as Streamlit-Oberfläche
    participant DB as MySQL mit Views, Prozeduren und Triggern
    actor M as Mitarbeitende

    I->>UI: Profil ausfüllen, E-Mail genügt
    UI->>DB: INSERT interessent mit Wünschen
    I->>UI: Meine Matches öffnen
    UI->>DB: CALL sp_vorschlaege_fuer_interessent
    Note over DB: matching_vorschlaege liest matching_score, matching_kriterien und matching_entscheidung
    DB-->>UI: Tiere mit Score und Begründung
    I->>UI: Auf ein Tier bewerben
    UI->>DB: INSERT bewerbung
    Note over DB: trg_bewerbung_pruefen verlangt verfügbares Tier und aktives Profil
    M->>UI: Termin vorschlagen
    UI->>DB: INSERT termin mit Status vorgeschlagen
    Note over DB: trg_termin_pruefen und trg_termin_benachrichtigen
    I->>UI: Termin bestätigen
    UI->>DB: CALL sp_termin_status_setzen
    M->>UI: Tier reservieren, optional
    UI->>DB: CALL sp_reservieren
    M->>UI: Vermitteln
    UI->>DB: CALL sp_vermitteln
    Note over DB: eine Transaktion mit Status, Vermittlung, Absage der Mitbewerber, Nachkontrolle und Benachrichtigung
    DB-->>UI: Erfolg oder Fehlermeldung aus SIGNAL
```

### 13.6 Architektur

```mermaid
flowchart TD
    B["Browser: Besucher, Interessent, Mitarbeitende, Administration"] --> S["Streamlit-App ui/: Seiten, Rollenprüfung, Anzeige"]
    S --> Q["queries.py und db.py: alle SQL-Anweisungen, Verbindungspool, Fehlerübersetzung"]
    S --> BS["bildspeicher.py"]
    BS --> F["Bilddateien: lokal oder Azure Blob Storage"]
    Q --> V
    Q --> P
    subgraph MySQL["MySQL 8.4, Datenbank paws_match"]
        V["Views: Entscheidung, Kriterien, Score, Vorschläge, Bezirksauswahl"]
        P["Prozeduren: Vorschläge, Reservieren, Vermitteln, Termine, Löschen, Fotos"]
        T["Trigger, CHECK und Fremdschlüssel: Schutzregeln"]
        D[("41 Tabellen")]
    end
    V --> D
    P --> D
    T --- D
```

**Leitprinzip: Single Source of Truth in SQL.** Matching- und Vermittlungsregeln stehen
ausschließlich in Views, Prozeduren und Triggern. Die Oberfläche liest und ruft auf, rechnet
aber nichts nach. Das Beispiel: die Regeln für Vorschläge stehen nur in `matching_vorschlaege`,
Prozeduren, Ausgabe, Tests und Oberfläche lesen alle daraus.

**Bewusste Entscheidungen:** keine ORMs, keine eigene Backend-API, keine Trennung in
`frontend/` und `backend/`. Der [Architektur-Review](docs/architecture-review.md) hat das aus
vier Blickwinkeln (Datenbank/Matching, Prozeduren/Trigger, Oberfläche, Tests) geprüft und
bestätigt. Wer nur die Oberfläche ersetzt, behält alle Regeln.

### 13.7 Hosting/Server

**Heute:** Im normalen Projektbetrieb läuft alles lokal. Datenbank: portables MySQL 8.4.13
(Port 3399), Oberfläche: `streamlit run ui/app.py` auf Port 8501. Ein öffentliches Hosting ist
mittlerweile als Code vollständig vorbereitet (siehe unten), aber noch **nicht tatsächlich
ausgerollt**: Die Azure-Ressourcen müssen von einem Menschen mit eigenem Azure-Zugang einmalig
angelegt werden ([docs/deployment.md](docs/deployment.md)) - das darf kein Agent automatisch
auslösen (`CLAUDE.md`: "automatische Deployments" bleiben ausgeschlossen).

**Empfehlung des Reviews, inzwischen als Infrastruktur-als-Code umgesetzt:** Azure Container
Apps für die Streamlit-App plus Azure Database for MySQL Flexible Server (Azure for Students),
provisioniert über [infra/main.bicep](infra/main.bicep). Gründe: einzige geprüfte Option mit
offiziell bestätigter MySQL-8.4-Kompatibilität für Prozeduren, Trigger und
`utf8mb4_0900_ai_ci`, und WebSocket-Unterstützung für Streamlit.

| Option | Einschätzung |
|---|---|
| Azure Container Apps + MySQL Flexible Server | umgesetzt (IaC + CI/CD), Studentenguthaben, Betriebsaufwand mittel |
| Railway | gültige Rückfalloption, niedriger Aufwand, ca. 5 US-Dollar im Monat |
| Render | scheidet aus, kein verwaltetes MySQL |
| Hetzner VPS | größte Kontrolle, aber höchster Betriebsaufwand |

**Die sechs P0-Maßnahmen vor einer öffentlichen Bereitstellung sind inzwischen alle umgesetzt:**
ein eigener eingeschränkter DB-Benutzer statt `root` (`08_oberflaeche/03_anwendungsbenutzer_anlegen.sql`),
eine TLS-Verbindung zur Azure-MySQL-Instanz, der Admin-Demozugang bleibt auf einer öffentlichen
Instanz bewusst aus (Schritt 31 wird dort nicht ausgeführt, siehe Abschnitt 3), das
Installationsskript ist nicht mehr destruktiv (`CREATE DATABASE IF NOT EXISTS` statt `DROP`),
die CI bricht ab, wenn pytest-Tests übersprungen werden statt zu laufen (P0-5-Prüfschritt in
`.github/workflows/ci-cd.yml`), und ein Transparenzhinweis zur vereinfachten Anmeldung steht auf
der Startseite.

**CI/CD-Pipeline (`.github/workflows/ci-cd.yml`):** dreistufig, wie geplant - `test` (SQL- und
pytest-Suite gegen eine frische MySQL-Instanz, bricht bei übersprungenen Tests ab), `build`
(Docker-Image bauen und in die Azure Container Registry pushen, nur auf `main`) und `deploy`
(Container App auf das neue Image aktualisieren, über ein GitHub Environment `production` mit
manueller Freigabe). Die Infrastruktur selbst (Container Apps Environment, MySQL Flexible
Server, Container Registry, Storage Account für Tierfotos) liegt vollständig in
`infra/main.bicep`. Weil noch keine Azure-Ressourcen tatsächlich angelegt wurden, ist der
`deploy`-Schritt der Pipeline und der Blob-Storage-Pfad für Tierfotos (`BILDSPEICHER_BACKEND=azure`)
bislang nur gegen die Infrastruktur-Definition geprüft, nicht gegen eine echte Azure-Instanz
getestet.

### 13.8 SQL, technische Umsetzung und Datenbankintegration

**Was SQL hier leistet (über Abfragen hinaus):**
- **Views als Pipeline:** drei aufeinander aufbauende Stufen, jede Regel genau einmal.
- **Constraints:** 79 CHECK-Regeln, 56 Fremdschlüssel; ungültige Werte werden gar nicht erst
  gespeichert.
- **Trigger:** 21 Trigger setzen Geschäftsregeln durch, auch gegen direkte Schreibzugriffe
  (z. B. Standortberechtigung, fail-closed; automatisches Stornieren veralteter Termine).
- **Generierte Spalte + UNIQUE:** `vermittlung.aktives_tier` stellt sicher, dass ein Tier nur eine
  aktive Vermittlung hat, ohne dass Code etwas prüfen muss.
- **Transaktionen und Sperren:** `START TRANSACTION`, `SELECT ... FOR UPDATE` in fester
  Reihenfolge (erst Tier, dann Bewerbung) und `EXIT HANDLER` mit Rollback in den schreibenden
  Prozeduren.
- **Fehlermeldungen aus der Datenbank:** `SIGNAL SQLSTATE '45000'` liefert Sätze, die die
  Oberfläche unverändert anzeigt.
- **Funktionen:** Texterkennung (`fn_text_normalisieren`, `fn_levenshtein`, `fn_bezirk_id`) und
  Luftlinie per `ST_Distance_Sphere` (`fn_entfernung_km`).

**Technische Umsetzung:**

| Bereich | Technik |
|---|---|
| Datenbank | MySQL 8.4.13 (Mindestversion 8.0.16), InnoDB, `utf8mb4_0900_ai_ci` |
| Oberfläche | Python mit Streamlit, `mysql-connector-python`, `bcrypt`, `pandas`, `altair` |
| Bilder | `Pillow` zur Inhaltsprüfung, Speicher lokal oder Azure Blob Storage |
| Tests | SQL-Skripte mit `test_ergebnis`-Tabelle, `pytest` |
| Installation | 29 nummerierte Skripte, beliebig oft wiederholbar (Schritt 1 legt die Datenbank neu an) |
| Konvention | Bezeichner, Kommentare und Meldungen in SQL ohne Umlaute (`ae/oe/ue/ss`), Umlaute nur in der Oberfläche |

**Datenbankintegration:** `ui/db.py` hält einen Verbindungspool (5 Verbindungen, UTF-8,
Zeitzone UTC) und bietet drei Wege: `abfrage` für Lesen, `prozedur` für `CALL` mit allen
Ergebnismengen und `transaktion` für mehrere Schreibschritte als Einheit. Alle SQL-Anweisungen
der Oberfläche stehen zentral in `ui/queries.py`. Fehler der Datenbank werden in
verständliche Sätze übersetzt (`verstaendlicher_fehler`), Meldungen aus `SIGNAL` bleiben
unverändert. Für die Standortberechtigung setzt die Oberfläche kurz die Sitzungsvariablen
`@pm_mitarbeiter_id` und `@pm_ist_admin`, die die Trigger auswerten, und löscht sie danach
wieder.

### 13.9 Code-Beispiele

**1. Eine Stelle für alle Vorschlagsregeln** (`04_matching/03_matching_vorschlaege.sql`):

```sql
CREATE OR REPLACE VIEW matching_vorschlaege_alle AS
SELECT s.tier_id, s.interessent_id, s.tiername, s.match_prozent, s.datenabdeckung_prozent, ...
FROM matching_score s
JOIN tier t ON t.id = s.tier_id
...
WHERE s.eignung = 'geeignet'
  AND s.tierstatus = 'verfuegbar'
  AND s.interessent_aktiv = 1
  AND s.gewichtung_vollstaendig = 1;

CREATE OR REPLACE VIEW matching_vorschlaege AS
WITH einstellung AS (
    SELECT MAX(CASE WHEN schluessel = 'mindestscore' THEN wert END) AS mindestscore
    FROM matching_einstellung
)
SELECT v.*, e.mindestscore
FROM matching_vorschlaege_alle v
CROSS JOIN einstellung e
WHERE v.match_prozent >= e.mindestscore;
```

**2. Die Reserve-Formel** (`04_matching/02_matching_score.sql`): genau am Minimum 0,5, bei
doppeltem Angebot 1,0, fehlende Angaben bleiben `NULL`.

```sql
CASE WHEN b.min_wohnflaeche = 0 THEN 1
     WHEN b.wohnflaeche IS NULL OR b.min_wohnflaeche IS NULL THEN NULL
     WHEN b.wohnflaeche < b.min_wohnflaeche THEN 0
     ELSE LEAST(1, 0.5 + 0.5 * (b.wohnflaeche - b.min_wohnflaeche) / b.min_wohnflaeche)
END AS wohn_passung
```

**3. Schutzregel als Trigger** (`01_grundlage/03_tabellen_anlegen.sql`): Reservieren geht nur
mit einer laufenden Bewerbung für genau dieses Tier.

```sql
CREATE TRIGGER trg_tier_reservierung
BEFORE UPDATE ON tier
FOR EACH ROW
BEGIN
    IF NEW.reserviert_fuer_bewerbung_id IS NOT NULL THEN
        IF NOT EXISTS (
            SELECT 1 FROM bewerbung b
            WHERE b.id = NEW.reserviert_fuer_bewerbung_id
              AND b.tier_id = NEW.id
              AND b.status IN ('offen', 'in_pruefung', 'angenommen')
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Reservierung braucht eine laufende Bewerbung fuer dieses Tier.';
        END IF;
    END IF;
END
```

**4. Regel ohne Code: generierte Spalte** (`vermittlung`): höchstens eine aktive Vermittlung
je Tier, nach dem Beenden ist die Spalte `NULL` und das Tier kann erneut vermittelt werden.

```sql
aktives_tier INT GENERATED ALWAYS AS (CASE WHEN beendet_am IS NULL THEN tier_id ELSE NULL END) STORED,
CONSTRAINT uq_vermittlung_aktives_tier UNIQUE (aktives_tier)
```

**5. Vorbedingung in einer Prozedur** (`05_prozeduren/05_vermitteln.sql`):

```sql
IF NOT EXISTS (
    SELECT 1 FROM termin
    WHERE bewerbung_id = p_bewerbung
      AND art IN ('gespraech', 'kennenlernen')
      AND status = 'bestaetigt'
) THEN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Vermittlung braucht vorher einen bestaetigten Gespraechs- oder Kennenlerntermin.';
END IF;
```

**6. Anbindung in Python** (`ui/db.py`): die Oberfläche ruft nur auf und übersetzt Fehler.

```python
def prozedur(name, parameter=()):
    with verbindung() as conn:
        cursor = conn.cursor(dictionary=True)
        try:
            cursor.callproc(name, tuple(parameter))
            return [list(ergebnis.fetchall()) for ergebnis in cursor.stored_results()]
        except mysql.connector.Error as fehler:
            raise DatenbankFehler(verstaendlicher_fehler(fehler), fehler) from fehler
        finally:
            cursor.close()
```

### 13.10 Matching-Gewichtungen

```mermaid
pie showData
    title Matching-Gewichtung in Prozent, Summe 100
    "Tierart" : 20
    "Aktivität" : 13
    "Zeit" : 13
    "Wohnsituation" : 13
    "Erfahrung" : 9
    "Verträglichkeit" : 9
    "Gesundheit" : 7
    "Alltagsrhythmus" : 5
    "Budget" : 4
    "Charakter" : 4
    "Nähe" : 3
```

Die Gewichte stehen in `matching_gewichtung` und lassen sich ohne Eingriff in die SQL-Logik
ändern, auch über die Administrationsseite der Oberfläche. Eine Summe ungleich 100 wird
abgelehnt: ohne gültige Gewichtung gibt es weder Score noch Vorschläge. Die Basis 0,5 der
Reserve-Formel ist eine Setzung (Abschnitt 12), keine kalibrierte Größe.

### 13.11 Beispielabfragen

Alle Ergebnisse stammen aus der Demodatenbank (2026-11-30).

**Wie verteilen sich die 2.320 Paare?**

```sql
SELECT eignung, COUNT(*) AS paare
FROM matching_entscheidung
GROUP BY eignung ORDER BY paare DESC;
```

| eignung | paare |
|---|---|
| ausgeschlossen | 1962 |
| geeignet | 286 |
| pruefung_offen | 72 |

**Die besten drei Tiere für Profil 17:**

```sql
SELECT tier_id, tiername, standort, ROUND(match_prozent,1) AS match_prozent,
       ROUND(datenabdeckung_prozent,0) AS abdeckung
FROM matching_vorschlaege
WHERE interessent_id = 17
ORDER BY match_prozent DESC LIMIT 3;
```

| tier_id | tiername | standort | match_prozent | abdeckung |
|---|---|---|---|---|
| 29 | Teddy2 | Auxilium Animalis | 85,4 | 100 |
| 22 | Balu2 | Hundehoffnung Berlin | 85,0 | 100 |
| 21 | Rex | Tierheim Berlin | 84,4 | 100 |

**Vorschläge je Tierart:**

```sql
SELECT tierart, COUNT(*) AS vorschlaege, ROUND(AVG(match_prozent),1) AS durchschnitt
FROM matching_vorschlaege
GROUP BY tierart ORDER BY vorschlaege DESC;
```

| tierart | vorschlaege | durchschnitt |
|---|---|---|
| Hund | 68 | 82,5 |
| Katze | 65 | 82,8 |
| Vogel | 57 | 83,9 |
| Meerschweinchen | 49 | 85,9 |
| Kaninchen | 47 | 86,4 |

**Warum wird ein Paar ausgeschlossen?**

```sql
SELECT tiername, eignung, ausschlussgruende
FROM matching_score WHERE interessent_id = 19 AND tier_id = 16;
```

Ergebnis: Bello, ausgeschlossen, „Katzenvertraeglichkeit: Anforderung nicht erfuellt |
Tierartspezifische Erfahrung: Anforderung nicht erfuellt“.

**Aus welchen Bausteinen besteht ein Score?**

```sql
SELECT kriterium, ROUND(passung,3) AS passung
FROM matching_kriterien WHERE interessent_id = 17 AND tier_id = 16;
```

Ergebnis für Profil 17 und Bello: Tierart 1,000, Alltagsrhythmus 1,000, Gesundheit 1,000, Nähe
1,000, Zeit 0,813, Aktivität 0,750, Erfahrung 0,750, Verträglichkeit 0,750, Budget 0,714,
Wohnsituation 0,714, Charakter 0,500. Gewichtet ergibt das 83,0 % (Rechnung in Abschnitt 7).

### 13.12 Matching-Verhalten bei Testfällen

**Absichtlich gebaute Demofälle** (an der Datenbank gemessen, siehe auch Abschnitt 10):

| Fall | Erwartung | Ergebnis |
|---|---|---|
| Profil 17 und Bello | geeignet, Rechenbeispiel | 83,0 %, Abdeckung 100 % |
| Profil 1 und Bruno | fast perfekt | 95,3 % |
| Profil 1 und Rex | sehr gutes Match | 96,9 % |
| Profil 4 und Pino | geeignet, Training bestätigt | 94,6 % |
| Profil 16 und Mira | mittleres Match | 67,2 % |
| Profil 18 und Keks | Grenzfall: Alleinzeit exakt gleich `max_allein` | geeignet, 82,9 % |
| Profil 18 und Kruemel | Grenzfall: `max_allein` 0,5 h darunter | ausgeschlossen, Score 0 % |
| Profil 9 und Pino | Profil lehnt Training ab | ausgeschlossen |
| Profil 19 und Bello | Katze im Haushalt, zu wenig Erfahrung | ausgeschlossen, zwei Gründe |
| Profil 20 und Hoppel | verlangt mehr Kaninchen-Erfahrung | ausgeschlossen |
| Profil 6 und Bruno | Bedürfnis nicht bestätigt | Prüfung offen, kein Score |
| Profil 13 und Flocke | Kaninchen-Erfahrung fehlt | Prüfung offen, kein Score |

Die beiden Grenzfälle zeigen das Verhalten an der Schwelle: ein Paar mit exakt passender
Alleinzeit ist geeignet, 0,5 Stunden darunter ist es hart ausgeschlossen. Es gibt kein
„ein bisschen geeignet“, das ist die Stärke der ersten Stufe.

**Extremfälle** (Phase 4 der Testkampagne, 34 Tests, alle bestanden):

| Fall | Verhalten |
|---|---|
| leeres Interessentenprofil, Tier ohne Geburtsdatum | kein Fehler, `match_prozent` ist `NULL`, Abdeckung nie unter 20 % |
| Budget genau gleich, 1,99-fach, 2,0-fach, minimal darunter | 0,5, 0,995, 1,0, 0 |
| `min_zeit`, `max_allein`, `min_wohnflaeche`, `monatskosten` gleich 0 | definierte Werte statt Division durch 0 |
| Gewichtssumme 99 oder 101 | `match_prozent` ist `NULL`, keine Vorschläge |
| fehlende Kategorie in `matching_gewichtung` | `gewichtung_vollstaendig = 0` |
| Mindestscore 0 und 100 | exakt die erwarteten Teilmengen |
| Entfernung ±0,1 km um die Umkreisgrenze, keine Koordinate | innen/außen korrekt, ohne Koordinate „Prüfung offen“ |
| Verträglichkeit, alle vier Kombinationen | 1, 0,5, 0 und `NULL` wie in der Formel |
| Vergleich Prozedur und View für alle 20 Interessenten | 0 Abweichungen, 286 Zeilen beiderseits identisch |

### 13.13 Testfälle allgemein

Der Testplan [context/Testfälle.md](context/Testfälle.md) hat acht Phasen. Der
[Testbericht](docs/testbericht-extremfaelle.md) fasst sie zusammen (Stand 2026-11-29, gegen
MySQL 8.4.13 real ausgeführt).

| Phase | Gegenstand | Ergebnis |
|---|---|---|
| 0 | Testdaten-Infrastruktur (`sp_testdaten_generieren`, `sp_testdaten_aufraeumen`) | funktioniert, wiederholbar, ohne Reste |
| 1 | Constraint-Grenzfälle, jede Grenze beidseitig | 46 Tests bestanden |
| 2 | Trigger, Positiv- und Negativfall | 36 Tests bestanden |
| 3 | Prozeduren und Funktionen | 14 Tests bestanden |
| 4 | Matching-Extremfälle | 34 Tests bestanden |
| 5 | Last und Skalierung | gemessen, mit Grenzen (siehe unten) |
| 6 | Nebenläufigkeit mit echten parallelen Verbindungen | 6 Szenarien bestanden |
| 7 | Robustheit und Sonderfälle | 32 SQL- und 7 Python-Tests bestanden |
| 8 | Abschlussbericht | liegt vor |
| – | AP7-Nachtrag (Branch `fix/ids-rassen-plausibilitaet`, 2026-11-30): tierartspezifische Plausibilitätsgrenzen, Rasse/Tierart-Mismatch | 19 SQL- und 4 Python-Tests bestanden |

Insgesamt: **413 SQL-Tests und 141 pytest-Tests, 554 von 554 bestanden.** Die Aufschlüsselung
nach Dateien steht in Abschnitt 11. Gezielte Fälle: Umlaute und Sonderzeichen überstehen den
Roundtrip, Schaltjahr und Jahreswechsel stimmen, Massen-Updates über 1.000 Bewerbungen erzeugen
exakt die erwarteten Benachrichtigungen, und unter Nebenläufigkeit (Reservierung, Bewerbung,
Vermittlung, Deadlock, Mehrfachklick) entstand keine Dateninkonsistenz.

**Skalierung (Phase 5):**

| Datenmenge Tiere x Interessenten | Laufzeit voller Score | Bemerkung |
|---|---|---|
| 100 x 100 | 4,1 s | gemessen |
| 300 x 300 | 28,1 s | gemessen |
| 1.000 x 1.000 | 202,8 s | gemessen; Vorschlagsprozedur: 173,9 s mit 34 Treffern, 0,4 bis 0,7 s ohne Treffer |
| 10.000 x 10.000 | abgebrochen nach über 196 s | Hochrechnung rund 5 Stunden, nicht gemessen |
| 100.000 x 100.000 | nicht ausgeführt | Hochrechnung rund 20 Tage, nur `EXPLAIN` |

Ursache: Die Views bilden pro Abfrage ein ungefiltertes `CROSS JOIN` aus Tieren und
Interessenten, bevor gefiltert wird. Für die Demo (116 x 20) ist das unkritisch. Die
empfohlene Betriebsgrenze steht im Testbericht, Abschnitt 7.

### 13.14 Probleme

Die wichtigsten Probleme und ihre Lösung (vollständige Liste: `context/ENTWICKLUNG.md`,
Abschnitt 8):

| Problem | Lösung |
|---|---|
| Ein Commit hatte alle Basistabellen entfernt, die Installation brach bei Skript 2 ab | Tabellen und Trigger wiederhergestellt |
| Demodaten ließen neue Profilfelder leer, jedes Paar war „Prüfung offen“, **null Vorschläge** | Demodaten mit gewollten positiven und negativen Fällen vervollständigt |
| Der Score hatte eine künstliche Basis (`70 + Punkte`) | entfernt, Score ist die gewichtete Summe |
| Sechs von neun Kategorien waren nur Kopien von „geeignet“ | abgestufte Formeln je Kategorie |
| Vorschlagsregeln waren in zwei Prozeduren, Ausgabe und Tests doppelt | eine View `matching_vorschlaege` als einzige Quelle |
| Bezirke als Freitext: „Neukölln“, „Neukoelln“, „Neuköln“ wären drei Werte | Auswahllisten und Erkennungsfunktionen mit Tippfehlertoleranz |
| Kollation der Datenbank kollidierte mit dem Client-Standard (Fehler 1267) | `utf8mb4_0900_ai_ci` einheitlich |
| MySQL verweigerte `NOT NULL` auf einer Spalte im zusammengesetzten Fremdschlüssel (Fehler 1832) | Fremdschlüssel kurz entfernen, ändern, neu anlegen |
| Nach einem Merge zeigten 16 Tiere auf Rassen eines älteren Katalogs (Fehler 1452) | Zeilen auf den richtigen Katalog umgestellt |
| Testerwartungen mit festen Listen veralteten nach der Demodatenerweiterung | Listen aus einem echten Lauf neu übernommen |
| Matching-Abfragen sind bei großen Datenmengen sehr langsam und ungleichmäßig | gemessen und dokumentiert, Entscheidung beim Product Owner offen |
| keine Sperre nach falschen Passwörtern | als Sicherheitsbefund dokumentiert, Entscheidung offen |
| Dokumentierte Zahlen veralteten laufend (z. B. 36 statt 40 Tabellen) | Zahlen aus der Datenbank abgeleitet und in der Doku nachgezogen |

### 13.15 Nice-to-haves

Bewusst nicht umgesetzt (Details: `team/roadmap.md` und Abschnitt 12):
- **Performance:** Vorfilter oder Materialisierung vor dem `CROSS JOIN`, `LIMIT` und Seitenaufteilung
  bei den Vorschlagsprozeduren
- **Hosting:** Azure-Bereitstellung tatsächlich ausrollen (IaC und Pipeline sind fertig, siehe
  Abschnitt 13.7), dazu ein Backup-Konzept
- **Sicherheit:** Sperre nach falschen Anmeldeversuchen
- **Matching:** weitere Festwerte (Basis 0,5, 8-Stunden-Referenz, Levenshtein-Schwellen) in
  `matching_einstellung`, Rasse und Wohnform als Score-Kriterium prüfen
- **Betrieb:** automatisch ablaufende Reservierungen
- **Oberfläche:** Umkreis als Schieberegler, mehrere Fotos je Tier, besserer Farbkontrast der
  Score-Badges
- **Daten:** echte Tier- und Interessentendaten, bundesweite Orte mit amtlichen
  Gemeindeschlüsseln, Prüfung aller Organisationen gegen ihre Primärquelle

### 13.16 Lessons Learned und kritische Reflexion

**Was wir mitnehmen:**
1. **Eine Quelle der Wahrheit.** Als dieselben Vorschlagsregeln an vier Stellen standen, liefen
   sie auseinander. Seit es eine View gibt, ist das Problem weg.
2. **Regeln gehören in die Datenbank.** Trigger und Constraints schützen auch gegen Wege, an die
   die Oberfläche nicht gedacht hat.
3. **Nicht raten.** „Prüfung offen“ statt eines erfundenen Werts macht sichtbar, was noch
   geklärt werden muss.
4. **Demodaten gehören zur Qualitätssicherung.** Mit leeren Feldern gab es null Vorschläge, mit
   gezielten Grenzfällen sieht man jede Regel einmal arbeiten.
5. **Früh messen.** Die Skalierungsgrenze fiel erst in der Testkampagne auf, nicht beim Entwurf.
6. **Kennzahlen aus der Quelle ableiten.** Handgepflegte Zahlen in der Doku veralten schneller
   als der Code.
7. **Wiederholbare Installation.** Eine feste Reihenfolge und ein Schritt, der alles neu aufbaut,
   haben viele Fehler früh sichtbar gemacht.

**Kritische Reflexion (ehrlich benennen):**
- **Daten sind fiktiv und klein.** 116 Tiere und 20 Interessenten, 5 offene Bewerbungen, keine
  Vermittlung. Das Matching wurde nicht an echten Vermittlungsergebnissen überprüft.
- **Gewichte und Basis 0,5 sind Setzungen.** Sie sind nachvollziehbar und änderbar, aber nicht
  empirisch kalibriert.
- **Skalierung:** Für den Live-Betrieb mit wachsendem Bestand ist die jetzige View-Struktur zu
  langsam, das ist gemessen und nicht behoben.
- **Datenqualität der Organisationen:** alle 33 Standorte sind `zu_pruefen`, viele Koordinaten
  fehlen, `datenstatus` wird im Matching nicht ausgewertet.
- **Sicherheit:** Interessenten melden sich nur mit E-Mail an, Mitarbeitende ohne Sperre bei
  falschen Passwörtern, lokal läuft die Datenbank mit `root`. Für die Demo vertretbar, für einen
  öffentlichen Betrieb nicht.
- **Eigene Tests:** 554 bestandene Tests belegen Konsistenz, nicht fachliche Richtigkeit; die
  Fachlichkeit (Gewichte, Schwellen) liegt in Entscheidungen, die wir getroffen haben.

### 13.17 Live-Demo

**Vorbereitung (Checkliste):**
1. MySQL läuft, Datenbank frisch installiert: Schritte 1 bis 29 aus Abschnitt 3. Nur so stimmen
   die genannten Zahlen.
2. `ui/.env` ist gesetzt, Demofotos sind bereitgestellt (`scripts/bilder_seed.py`).
3. Oberfläche starten: `.venv/Scripts/python.exe -m streamlit run ui/app.py`, dann
   <http://localhost:8501>.
4. MySQL Workbench mit `USE paws_match;` bereithalten.

**Teil A: Oberfläche (die Demo verändert Demodaten, siehe Abschluss):**

| Schritt | Aktion | Erwartung |
|---|---|---|
| 1 | als Besucher die Galerie öffnen | Tiere mit Fotos, kein Score |
| 2 | „Profil anlegen“, „Profil laden“ mit `profil17@example.org`, dann „Meine Matches“ | 14 Vorschläge, Teddy2 mit 85,4 % an der Spitze |
| 3 | bei Bello „Warum passt das?“ öffnen | 83,0 %, elf Balken mit Gewichten und Datenabdeckung |
| 4 | abmelden, `profil19@example.org` laden, Reiter „Alle Tiere“, Bello ansehen | ausgeschlossen, Katzenverträglichkeit und Erfahrung als Gründe |
| 5 | Interessent `profil4@example.org`: „Meine Bewerbungen“, Termin für Pino bestätigen | Terminstatus wird `bestaetigt`, Benachrichtigung erscheint |
| 6 | als `team4@example.org` (Zugangsdaten siehe Abschnitt 16) „Bewerbungen & Vermittlung“: Pino reservieren, dann vermitteln | Vermittlung abgeschlossen, Nachkontrolle in 365 Tagen vorgeschlagen |
| 7 | optional: Vermittlung als Rückgabe beenden | Pino ist wieder verfügbar, die Historie bleibt |
| 8 | als `admin@example.org` die Seite „Matching-Einstellungen“ öffnen, Mindestscore verschieben | Vorschau zeigt sofort die neue Zahl der Vorschläge, Gewichtssumme ungleich 100 wird abgelehnt |

Die Bewerbung 4 (Profil 4 auf Pino) und der zugehörige Termin sind in den Demodaten bereits
angelegt, es muss nichts von Hand vorbereitet werden. Ein Fehlerfall zum Zeigen: Ohne
bestätigten Termin ist der Knopf „Vermitteln“ gesperrt, und ein direkter `CALL` meldet
„Vermittlung braucht vorher einen bestaetigten Gespraechs- oder Kennenlerntermin.“

**Teil B: SQL in MySQL Workbench:**

```sql
USE paws_match;
CALL sp_vorschlaege_fuer_interessent(17);   -- Tiere für Profil 17, 14 Zeilen
CALL sp_vorschlaege_fuer_tier(16);          -- Menschen für Bello
SELECT tiername, eignung, ausschlussgruende
FROM matching_score WHERE interessent_id = 19 AND tier_id = 16;      -- Begründung eines Ausschlusses
SELECT kriterium, passung
FROM matching_kriterien WHERE interessent_id = 17 AND tier_id = 16; -- Score-Bausteine
SELECT * FROM bezirk_auswahl ORDER BY bezirk_id;                     -- Dropdown
SELECT fn_bezirk_id('Neuköln', NULL), fn_bezirk_id('Prenzlauer Berg', NULL); -- 8 und 3
```

Dazu die Abfragen aus 13.11 (Verteilung, Spitzenreiter, Vorschläge je Tierart).

**Abschluss:** Teil A ändert Demodaten (Termin, Reservierung, Vermittlung) und damit die
Kennzahlen. Danach die Datenbank mit den Schritten 1 bis 29 neu installieren, damit alle
dokumentierten Zahlen wieder stimmen. Die Bilddateien bleiben erhalten.

---

## 14. Glossar

| Begriff | Erklärung |
|---|---|
| Tabelle | speichert Daten in Zeilen und Spalten |
| Primärschlüssel (PK) | eindeutige Nummer einer Zeile |
| Fremdschlüssel (FK) | Verweis auf eine Zeile einer anderen Tabelle |
| n:m-Beziehung | „viele zu viele“, z. B. ein Tier hat mehrere Charakterzüge und ein Charakterzug passt zu vielen Tieren; gelöst über Zuordnungstabellen |
| View (Sicht) | gespeicherte Abfrage, die wie eine Tabelle gelesen wird und immer aktuell ist |
| Gespeicherte Prozedur | in der Datenbank gespeichertes Programm, aufgerufen mit `CALL` |
| Trigger | läuft automatisch vor/nach einer Änderung und kann sie verhindern |
| Transaktion | mehrere Schritte, die ganz oder gar nicht ausgeführt werden |
| CHECK-Constraint | Regel, die ungültige Werte abweist |
| Cascade | beim Löschen werden abhängige Einträge automatisch mitgelöscht |
| Eignung | Ergebnis der harten Kriterien: geeignet / Prüfung offen / ausgeschlossen |
| Teilpassung | Bewertung einer Kategorie zwischen 0 und 1 |
| Match-Prozent (Score) | gewichtete Summe der Teilpassungen, 0–100 % |
| Datenabdeckung | Anteil der Gewichte, für die Daten vorliegen |
| Reserve | wie weit ein Angebot über der Mindestanforderung liegt |
| Gespeicherte Funktion | wie eine Prozedur, liefert aber einen Wert und kann in Abfragen verwendet werden |
| Normalisierung (Text) | Vereinheitlichen einer Schreibweise, z. B. „Neukölln“ → `neukoelln` |
| Levenshtein-Distanz | Anzahl der Tippfehler (Buchstaben einfügen, löschen, ersetzen) zwischen zwei Wörtern |
| Alias | alternativer Name, z. B. ein Ortsteil, der zu einem Bezirk gehört |
| AGS | Amtlicher Gemeindeschlüssel, eindeutige Nummer jeder Gemeinde in Deutschland |
| Archivieren | Ein Tier mit Historie wird nicht gelöscht, sondern bekommt den Status `geloescht`; Bewerbungen und Vermittlungen behalten ihren Bezug |
| Nachkontrolle | Termin, der nach einer Vermittlung automatisch vorgeschlagen wird (Standard: 365 Tage danach) |
| Benachrichtigung | Meldung an einen Interessenten, die Trigger und Prozeduren automatisch in `benachrichtigung` schreiben |
| Fail-closed | Sicherheitsprinzip: Fehlt eine nötige Angabe, wird blockiert statt durchgelassen |

---

## 15. Quellen

Abrufstand der Webrecherche: 25.11.2026. Namen, Kontaktdaten und Adressen wurden aus
öffentlichen Verzeichnissen übernommen; Fotos und Tierbeschreibungen wurden nicht kopiert.
Kapazitäten ohne veröffentlichte Angabe bleiben NULL. Seiten mit Suchtreffern sind
Verzeichnisse und keine freie Datenbanklizenz.

### Tierheime und Tierschutzorganisationen

| Quelle | Verwendung / Ergebnis |
|---|---|
| [Deutscher Tierschutzbund: Berlin](https://www.tierschutzbund.de/tierheime-deutschland/berlin/) | Tierheim Berlin; 3 Einträge, mehrere davon gleiche Adresse/Organisation |
| [Deutscher Tierschutzbund: Brandenburg](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/) | Verzeichnis mit 44 Einrichtungen, geprüft für Organisationen und Kontaktdaten |
| [Brandenburg Seite 2](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/seite-2/) | Tierheime und Auffangstationen, darunter Perleberg, Pritzwalk, Rüdersdorf und Luckenwalde |
| [Brandenburg Seite 3](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/seite-3/) | Tierheime, u. a. Ladeburg, Märkisch Buchholz, Rathenow, Tornow, Cottbus und Falkensee |
| [Brandenburg Seite 4](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/seite-4/) | Vereine und Einrichtungen in Frankfurt (Oder), Fürstenwalde, Lübben, Luckenwalde und Oberhavel |
| [Brandenburg Seite 5](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/seite-5/) | Vereine und Einrichtungen u. a. in Potsdam, Perleberg, Pritzwalk, Rathenow, Seelow und Wittstock |
| [Tierheim Falkensee](https://www.tierheim-falkensee.de/) | Primärwebsite aus dem Verzeichnis; Adresse im Verzeichnis ist Dallgower Straße 104, nicht der nicht passenden Nominatim-Treffer |
| [Tierheim Ladeburg](https://www.tierheim-ladeburg.de/) | Primärwebsite des Tierheims |
| [Tierheim Märkisch Buchholz](https://www.tierheim-kw.de/) | Primärwebsite des Tierheims/TSV Königs Wusterhausen |
| [Tierschutzverein Strausberg/Rüdersdorf](https://meintierschutzverein.de/) | Primärwebsite und Abgleich zur Tierauffangstation |
| [Tierheim Cottbus](https://www.tierheim-cottbus.de/) | Primärwebsite des Tierheims |
| [Tierheim Fürstenwalde](https://www.tsv-fuewa.de/) | Primärwebsite des Tierheims |
| [Tierheim Rathenow](https://www.tierheim-rathenow.jimdo.com/) | Primärwebsite aus dem Verzeichnis |
| [Tierheim Tornow/Tierschutzverein Oberhavel](https://www.tierschutzverein-ohv.de/) | Primärwebsite aus dem Verzeichnis |
| [Tierschutzverein Bad Belzig](https://www.tierschutzverein-belzig.de/) | Primärwebsite zum Standort Verlorenwasser |
| [Tierheim Brandenburg an der Havel](https://www.tierheim-brandenburg.de/) | Primärwebsite aus dem Verzeichnis |
| [Tierheim Finsterwalde](https://www.tierschutzverein-finsterwalde.de/) | Primärwebsite des Vereins/Tierheims |
| [Nordische in Not](https://www.nordische-in-not.de/) | Primärwebsite der Tierauffangstation |
| [Tierschutzverein Ostprignitz-Ruppin](https://www.tiere-opr.de/) | Primärwebsite; Tierheimstatus/Standort noch zu prüfen |
| [Tierschutzverein Potsdam](https://www.tierschutzverein-potsdam.de/) | Primärwebsite; konkrete Tierheim-/Pflegestellenstruktur noch zu prüfen |
| [Tierschutzverein Prignitz](https://www.tierschutzverein-prignitz.de/) | Primärwebsite und Abgleich zur Tierauffangstation Perleberg |
| [Tierschutzverein Wittstock](https://www.tierschutzverein-wittstock.de/) | Primärwebsite des Vereins |
| [Katzenhilfe Prignitz](https://www.katzenhilfe-prignitz.de/) | Primärwebsite für Tierhilfe Pritzwalk; Adresse/Einrichtung noch zu prüfen |
| [Tierfreunde im Fläming](https://www.tierfreunde-flaeming.de/) | Primärwebsite; Vermittlungs- und Standortangaben noch zu prüfen |
| [Tierschutzverein Jüterbog/Niedergörsdorf](https://www.nw-tierschutz.de/) | Primärwebsite; Vermittlungs-/Pflegestellenstruktur noch zu prüfen |
| [Bad Belzig](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/bad-belzig/) | Zwei Einträge, geprüft als Verlorenwasser und Tierfreunde im Fläming; Dublettenprüfung offen |
| [Bernau bei Berlin](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/bernau-bei-berlin/) | Ladeburg/Niederbarnim, gleiche Anschrift; Dublette im Verzeichnis zusammengeführt |
| [Brandenburg an der Havel](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/brandenburg-an-der-havel/) | Tierheim-/Vereinsnamen, gleiche Caasmannstraße; Dublettenprüfung offen |
| [Brieselang](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/brieselang/) | Tierschutzverein Falkensee-Osthavelland, Bezug zum Tierheim Falkensee |
| [Cottbus](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/cottbus-chosebuz/) | Tierheim- und Vereinsname, gleiche Adresse; Dublette im Verzeichnis zusammengeführt |
| [Dallgow-Döberitz](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/dallgow-doeberitz/) | Tierheim Falkensee, gleiche Adresse; Dublette im Verzeichnis zusammengeführt |
| [Frankfurt (Oder)](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/frankfurt-oder/) | Katzenhaus des TSV Frankfurt (Oder) |
| [Fürstenberg/Havel](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/fuerstenberg-havel/) | Tierheim Tornow/Tierschutzverein Oberhavel, gleiche Adresse; Dublette im Verzeichnis zusammengeführt |
| [Fürstenwalde/Spree](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/fuerstenwalde-spree/) | Tierheim und Vereinseintrag, gleiche Adresse; Dublette im Verzeichnis zusammengeführt |
| [Groß Pankow (Prignitz)](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/gross-pankow-prignitz/) | Tierauffangstation Pritzwalk, OT Strigleben |
| [Halbe](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/halbe/) | Tierheim Märkisch Buchholz/TSV Königs Wusterhausen, gleiche Adresse; Dublette zusammengeführt |
| [Jüterbog](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/jueterbog/) | Netzwerk Tierschutz Jüterbog/Niedergörsdorf; Vermittlungstätigkeit am Standort noch zu prüfen |
| [Kleinmachnow](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/kleinmachnow/) | Eichhörnchen-Notruf (aus dem Haustier-Matching ausgeschlossen) |
| [Kremmen](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/kremmen/) | Tierauffangstation Nordische in Not und Vereins-Eintrag, gleiche Anschrift |
| [Lübben (Spreewald)](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/luebben-spreewald-lubin-blota/) | Tierschutzverein Lübben; Vermittlung/Standort noch zu prüfen |
| [Luckenwalde](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/luckenwalde/) | Tierheim Am Bürgerhof / Vereinseintrag, gleiche Anschrift; Dublette zusammengeführt |
| [Neu Zauche](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/neu-zauche-nowa-niwa/) | Schutzengel der Tiere; Vermittlung von Haustieren noch zu prüfen |
| [Neuruppin](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/neuruppin/) | Tierschutzverein Ostprignitz-Ruppin; Vereinsverzeichnis, Tierheimstatus zu prüfen |
| [Perleberg](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/perleberg/) | Tierauffangstation/Tierschutzverein Prignitz, gleiche Anschrift; Dublette zusammengeführt |
| [Potsdam](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/potsdam/) | Tierschutzverein Potsdam u. U. e.V. |
| [Prenzlau](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/prenzlau/) | Erika-Kliemann-Tierheim und Prenzlauer Tierschutzverein; Adressen unterschiedlich |
| [Pritzwalk](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/pritzwalk/) | Tierauffangstation/Verein; Anschrift der Auffangstation noch nicht zuverlässig geokodiert |
| [Rathenow](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/rathenow/) | Tierheim/Verein, gleiche Anschrift; Dublette zusammengeführt |
| [Rüdersdorf bei Berlin](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/ruedersdorf-bei-berlin/) | Tierauffangstation und Verein, gleiche Anschrift; Dublette zusammengeführt |
| [Schipkau](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/schipkau/) | Südbrandenburger Tierfreunde; Vermittlung/Standort noch zu prüfen |
| [Schönborn](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/schoenborn/) | Tierschutzverein Finsterwalde e.V.; Standortangabe im Verzeichnis |
| [Seelow](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/seelow/) | Tierschutzverein Seelow u. U. e.V.; Adresse im Verzeichnis ist Vereinskontakt |
| [Strausberg](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/strausberg/) | Tierschutzverein Strausberg/Rüdersdorf; separate Vereinsadresse, Auffangstation in Rüdersdorf |
| [Templin](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/templin/) | Templiner Tierschutzverein; Vermittlungsstandort noch zu prüfen |
| [Wittstock/Dosse](https://www.tierschutzbund.de/tierheime-deutschland/brandenburg/wittstock-dosse/) | Tierschutzverein Wittstock u. U. e.V.; Vereinskontakt, keine Privatanschrift übernommen |
| [Tierheim Berlin: Vermittlung](https://tierschutz-berlin.de/tierheim/tiervermittlung/) | Vermittlungsabläufe und Formulare; keine Tierdaten in die Demodaten übernommen |
| [Tierheim Berlin: Tiere](https://tierschutz-berlin.de/tiere/) | aktuelle Tiervermittlungsliste; nur geprüft, keine Tierprofile übernommen |
| [Tierheim Berlin: Impressum](https://tierschutz-berlin.de/impressum/) | Träger- und Kontaktangaben |
| [Berlin.de: anerkannte Tierschutzorganisationen](https://www.berlin.de/sen/verbraucherschutz/aufgaben/tierschutz/tierschutzverbandsklagegesetz/anerkannte-tierschutzorganisationen/) | amtliche Liste; Exportabfrage ergab 7 Organisationen, nicht alle vermitteln Haustiere |
| [Berlin.de Exportabfrage, 50 Treffer pro Seite](https://www.berlin.de/sen/verbraucherschutz/aufgaben/tierschutz/tierschutzverbandsklagegesetz/anerkannte-tierschutzorganisationen/index.php/index.html?q=&ipp=50) | Tabellenexport geprüft; vorwiegend Anerkennung nach Verbandsklagerecht, nicht Vermittlungsverzeichnis |
| [Tierheimstern: Berlin](https://tierheimstern.de/tierheim/berlin/berlin) | Sekundärverzeichnis für Berliner Haustier-Vermittlungsvereine; Vereine gegen Originalseiten plausibilisiert |
| [Samtpfoten Neukölln e.V.](https://tierheimstern.de/tierheim/samtpfoten-neukoelln-e-v-berlin) | Vermittlung von Katzen; zugehörige Vereinsseite in deren Profil verlinkt |
| [Samtpfoten Neukölln: Vermittlungsablauf](https://www.samtpfoten-neukoelln.com/ablauf-von-vermittlung-aufnahme/) | offizielle Vereinsseite, Vermittlungsablauf und Kontaktverweis |
| [Samtpfoten Neukölln: Startseite](https://www.samtpfoten-neukoelln.com/) | Primärwebsite; Abruf zeigte nur Consent-Screen |
| [Samtpfoten Neukölln: Impressum](https://www.samtpfoten-neukoelln.com/impressum/) | Primärquelle für Betreiberangaben |
| [Ein Freund fürs Leben e.V.](https://tierheimstern.de/tierheim/ein-freund-fuers-leben-e-v-berlin) | Hunde- und Katzenvermittlung, laut Profil über Pflegestellen |
| [Ein Freund fürs Leben: Hunde](https://www.ein-freund-fuers-leben.org/hunde) | offizielle Tiervermittlungsseite |
| [Ein Freund fürs Leben: Katzen](https://www.ein-freund-fuers-leben.org/katzen) | offizielle Tiervermittlungsseite |
| [Ein Freund fürs Leben: Kontakt](https://www.ein-freund-fuers-leben.org/kontakt) | allgemeine Kontaktadresse und Berliner Anschrift; Vereinsdaten geprüft |
| [Ein Freund fürs Leben: Impressum](https://www.ein-freund-fuers-leben.org/impressum) | rechtlicher Betreiber des Vereins |
| [Katzenhilfe Berlin e.V.](https://tierheimstern.de/tierheim/katzenhilfe-berlin-e-v-katzen-wg-nicht-oeffentlich-berlin) | Katzenvermittlung über nicht öffentliche Pflege-WG; keine private Adresse gespeichert |
| [Katzenhilfe Berlin: Vermittlung](https://www.katzen-hilfe-berlin.de/katzenvermittlung) | offizielle Vermittlungsseite |
| [Katzenhilfe Berlin: Impressum](https://www.katzen-hilfe-berlin.de/impressum) | allgemeiner Vereinskontakt und Geschäftsadresse |
| [Katzenhilfe Berlin: Datenschutz](https://www.katzen-hilfe-berlin.de/datenschutzerkl%C3%A4rung) | Vereinsbetreiber und Datenschutzangaben |
| [Katzenhilfe Berlin: Über uns](https://www.katzen-hilfe-berlin.de/) | Vereinszweck, Vermittlungshilfe, allgemeiner Kontakt; Adresse aus Impressum geprüft |
| [Notmeerschweinchen.de: Startseite](https://www.notmeerschweinchen.de/) | Primärwebsite; bestätigt Berliner Pflegestellen und bundesweite Vereinsarbeit |
| [Notmeerschweinchen.de e.V.](https://notmeerschweinchen.de/) | Primärwebsite; bestätigt mehrere Berliner Pflegestellen und bundesweite Vermittlung |
| [Auxilium Animalis e.V.](https://tierheimstern.de/tierheim/auxilium-animalis-e-v-berlin) | Hund- und Katzenvermittlung; Originalseite separat verlinkt |
| [Auxilium Animalis: Über uns](https://auxilium-animalis.de/der-verein/) | Primärseite des Vereins; allgemeiner Kontakt für Vermittlungsfragen |
| [Auxilium Animalis: Tiere](https://auxilium-animalis.de/tiere/) | Primärseite mit Informationen zur Vermittlung; keine Tierprofile übernommen |
| [Auxilium Animalis: Startseite](https://auxilium-animalis.de/) | Primärwebsite des Vereins |
| [Schmargendorfer Katzenhilfe e.V.](https://tierheimstern.de/tierheim/schmargendorfer-katzenhilfe-e-v-berlin) | Katzenhilfe; Bezirk/Standort noch gegen Primärquelle zu prüfen |
| [Tiere suchen Freunde e.V.](https://tierheimstern.de/tierheim/tiere-suchen-freunde-e-v-berlin) | Haustiervermittlung; Organisationseintrag im Verzeichnis |
| [Deutscher Katzenschutzbund gem. e.V.](https://tierheimstern.de/tierheim/deutscher-katzenschutzbund-gem-e-v-berlin) | Katzenhilfe; Vermittlungs- und Zuständigkeitsgebiet vor Nutzung prüfen |
| [Aktion Tier – Menschen für Tiere e.V.](https://tierheimstern.de/tierheim/aktion-tier-menschen-fuer-tiere-e-v-berlin) | Haustierschutz/Einrichtungen; Vermittlungskriterien vor Nutzung prüfen |
| [Hundehoffnung Berlin e.V.](https://tierheimstern.de/tierheim/hundehoffnung-berlin-e-v-gegruendet-von-andrea-lucks-berlin) | Hundevermittlung über Verein/Pflegestellen |
| [Tierschutzverein-Phelan e.V.](https://tierheimstern.de/tierheim/tierschutzverein-phelan-e-v-berlin) | Haustiervermittlung; Originalkontakt/Standort noch zu prüfen |
| [Notmeerschweinchen.de e.V.](https://tierheimstern.de/tierheim/notmeerschweinchen-de-ev-berlin) | Vermittlung von Meerschweinchen; Standort als Berliner Vereinsnetzwerk modelliert |
| [Notmeerschweinchen.de: Pflegestellen](https://notmeerschweinchen.de/verein/pflegestellen) | Verein bestätigt mehrere Pflegestellen in Berlin; bundesweite Netzstruktur |
| [Notmeerschweinchen.de: Beratungsanfrage](https://notmeerschweinchen.de/anfragen/beratungsanfrage) | Vermittlungs-/Kontaktablauf für Nottiere |
| [Aktionsgemeinschaft Tierhilfe e.V.](https://tierheimstern.de/tierheim/aktionsgemeinschaft-tierhilfe-e-v-berlin) | Vermittlung/Haustierhilfe; Leistungsumfang noch zu prüfen |
| [Hund und Katzen Hilfe Spandau und Umgebung e.V.](https://tierheimstern.de/tierheim/tierschutzverein-hund-und-katzen-hilfe-spandau-und-umgebung-e-v-berlin) | Hund- und Katzenhilfe in Spandau; Anschrift nicht übernommen |
| [Katzen in Not Berlin e.V.](https://tierheimstern.de/tierheim/katzen-in-not-berlin-e-v-berlin) | Katzenhilfe; Vermittlungsstandort noch zu prüfen |
| [SOS Hunde-Hilfe e.V.](https://tierheimstern.de/tierheim/sos-hunde-hilfe-e-v-berlin) | Hundevermittlung; Vereinskontakt noch zu prüfen |
| [SOS-Strassentiere e.V.](https://tierheimstern.de/tierheim/sos-strassentiere-e-v-berlin-koepenick) | Katzen-/Straßentierhilfe in Köpenick |
| [Tierfairliebt e.V.](https://tierheimstern.de/tierheim/tierfairliebt-e-v-berlin) | Haustiervermittlung; Primärquelle noch zu prüfen |
| [New Life 4 Spanish Animals e.V.](https://tierheimstern.de/tierheim/new-life-4-spanish-animals-e-v-berlin) | Auslandstierschutz, laut User-Wunsch über Berliner Pflegestellen berücksichtigt |
| [Cats at Andros e.V.](https://tierheimstern.de/tierheim/cats-at-andros-e-v-berlin) | Auslandskatzenvermittlung, Berliner Pflegestellen/Vereinsbezug noch zu prüfen |
| [Hunderettung e.V.](https://tierheimstern.de/tierheim/hunderettung-e-v-berlin) | Hundevermittlung; Berliner Vereinsbezug vor Nutzung prüfen |
| [Fellchenhilfe](https://tierheimstern.de/tierheim/fellchenhilfe-berlin) | Haustiervermittlung; Vereinsform und Berliner Standort noch zu prüfen |
| [Tierschutzvereine.de: Berlin](https://tierschutzvereine.de/verzeichnis/tierschutzvereine-berlin/) | ergänzendes Vereinsverzeichnis; Einträge/Adressen teils doppelt, daher nicht als alleinige Quelle genutzt |
| [Tierheim Berlin (Wikipedia)](https://de.wikipedia.org/wiki/Tierheim_Berlin) | Standort-/Historienkontext; keine Nutzdaten übernommen |
| [Tierheime in Berlin suchen](https://html.duckduckgo.com/html/?q=Tierheim+Berlin+Liste+alle+Tierheime+Tierschutzvereine) | Suchabfrage zum Auffinden von Verzeichnissen, keine Datenquelle |
| [Tierheime in Brandenburg suchen](https://html.duckduckgo.com/html/?q=Tierheime+Brandenburg+Liste+Landkreis+Adresse) | Suchabfrage zum Auffinden von Verzeichnissen, keine Datenquelle |
| [Tierschutzbund Mitglieder-Tierheime](https://www.tierschutzbund.de/ueber-uns/mitgliedsvereine/tierheime-vereine/) | Abfrage ohne auslesbaren Seiteninhalt; nicht als Datenquelle genutzt |
| [Landestierschutzverband Brandenburg](https://www.landestierschutzverband-brandenburg.de/) | Abfrage ohne auslesbaren Seiteninhalt; nicht als Datenquelle genutzt |
| [Tierschutzverband Brandenburg: Landesvereine](https://tierschutzbrandenburg.de/landesvereine-2/) | Suchtreffer zum Abgleich regionaler Vereinsnamen |

### Orte, Gemeindeschlüssel und Geokoordinaten

| Quelle | Verwendung / Ergebnis |
|---|---|
| [Berlin Open Data: Suche Tierheim](https://daten.berlin.de/datensaetze?search=tierheim) | keine Datensätze gefunden |
| [GovData: Suche Tierheim](https://www.govdata.de/suche?q=tierheim) | kein Berliner Datensatz; Treffer war ein POI-Datensatz aus dem Ruhrgebiet |
| [GovData: Amtliches Gemeindeverzeichnis/AGS](https://www.govdata.de/web/guest/suchen/-/details/amtliches-gemeindeverzeichnis-ags) | Eintrag vorhanden, Datenabruf im Recherchezeitraum nicht verfügbar; AGS ist für die vorbereiteten Brandenburg-Orte deshalb noch NULL und muss vor amtlichem Import ergänzt werden |
| [Brandenburg an der Havel: amtlicher Internetauftritt](https://www.stadt-brandenburg.de/) | offizielle Gemeindequelle für AGS-Abgleich; AGS noch nicht in die Seed-Daten übernommen |
| [Berlin: amtlicher Internetauftritt](https://www.berlin.de/) | offizielle Gemeindequelle für Berlin-Stammdaten |
| [LEP Hauptstadtregion Berlin-Brandenburg](https://gl.berlin-brandenburg.de/landesplanung/landesentwicklungsplaene/) | Referenz zur Einordnung von Berlin und Umlandzonen |
| [Nominatim Search API Dokumentation](https://nominatim.org/release-docs/latest/api/Search/) | API-Parameter für Geokodierung; Koordinaten bei Einrichtungen ohne sicheren Treffer bleiben NULL |
| [Nominatim: Tierheim Berlin, Hausvaterweg 39](https://nominatim.openstreetmap.org/search?q=Hausvaterweg%2039%2C%2013057%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Tierheim-Treffer (52.575587, 13.545059) |
| [Nominatim: Berlin-Mitte](https://nominatim.openstreetmap.org/search?q=Mitte%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Friedrichshain-Kreuzberg](https://nominatim.openstreetmap.org/search?q=Friedrichshain-Kreuzberg%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Pankow](https://nominatim.openstreetmap.org/search?q=Pankow%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Charlottenburg-Wilmersdorf](https://nominatim.openstreetmap.org/search?q=Charlottenburg-Wilmersdorf%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Spandau](https://nominatim.openstreetmap.org/search?q=Spandau%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Steglitz-Zehlendorf](https://nominatim.openstreetmap.org/search?q=Steglitz-Zehlendorf%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Tempelhof-Schöneberg](https://nominatim.openstreetmap.org/search?q=Tempelhof-Sch%C3%B6neberg%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Neukölln](https://nominatim.openstreetmap.org/search?q=Neuk%C3%B6lln%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Treptow-Köpenick](https://nominatim.openstreetmap.org/search?q=Treptow-K%C3%B6penick%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Marzahn-Hellersdorf](https://nominatim.openstreetmap.org/search?q=Marzahn-Hellersdorf%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Lichtenberg](https://nominatim.openstreetmap.org/search?q=Lichtenberg%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirk und Tierheim-Lage, Näherungswert |
| [Nominatim: Reinickendorf](https://nominatim.openstreetmap.org/search?q=Reinickendorf%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt, Näherungswert |
| [Nominatim: Friedrichshain-Kreuzberg](https://nominatim.openstreetmap.org/search?q=Friedrichshain-Kreuzberg%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Pankow](https://nominatim.openstreetmap.org/search?q=Pankow%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Charlottenburg-Wilmersdorf](https://nominatim.openstreetmap.org/search?q=Charlottenburg-Wilmersdorf%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Spandau](https://nominatim.openstreetmap.org/search?q=Spandau%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Steglitz-Zehlendorf](https://nominatim.openstreetmap.org/search?q=Steglitz-Zehlendorf%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Tempelhof-Schöneberg](https://nominatim.openstreetmap.org/search?q=Tempelhof-Sch%C3%B6neberg%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Neukölln](https://nominatim.openstreetmap.org/search?q=Neuk%C3%B6lln%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Treptow-Köpenick](https://nominatim.openstreetmap.org/search?q=Treptow-K%C3%B6penick%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Marzahn-Hellersdorf](https://nominatim.openstreetmap.org/search?q=Marzahn-Hellersdorf%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Lichtenberg](https://nominatim.openstreetmap.org/search?q=Lichtenberg%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt und Einrichtungsnähe, Näherungswert |
| [Nominatim: Reinickendorf](https://nominatim.openstreetmap.org/search?q=Reinickendorf%2C%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Bezirksmittelpunkt für den Umkreis, Näherungswert |
| [Nominatim: Falkensee, Dallgower Straße](https://nominatim.openstreetmap.org/search?q=Dallgower%20Strasse%2010%2C%2014624%20Dallgow-Doeberitz%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | kein passgenauer Einrichtungs-Treffer; Adresse nicht zur Geokodierung verwendet |
| [Nominatim: Tierheim Ladeburg, Biesenthaler Weg 23](https://nominatim.openstreetmap.org/search?q=Biesenthaler%20Weg%2023%2C%20Ladeburg%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Tierheim-Treffer (52.714756, 13.588590) |
| [Nominatim: Suchanfrage Tierheim Berlin](https://nominatim.openstreetmap.org/search?q=Tierheim%20Berlin%20Hausvaterweg%2039&format=jsonv2&limit=1) | Anfrage ohne verwertbares Ergebnis |
| [Nominatim: Suchanfrage Tierheim Ladeburg](https://nominatim.openstreetmap.org/search?q=Tierheim%20Ladeburg%20Biesenthaler%20Weg%2023&format=jsonv2&limit=1) | Anfrage ohne verwertbares Ergebnis |
| [Nominatim: Suchanfrage Tierheim Falkensee](https://nominatim.openstreetmap.org/search?q=Tierheim%20Falkensee%20Dallgower%20Strasse%2010%2014624&format=jsonv2&limit=1) | Anfrage lieferte keinen eindeutigen Tierheim-Treffer |
| [Nominatim: fehlerhafte Suchanfrage Berlin](https://nominatim.openstreetmap.org/search?city=Berlin&county=Berlin&format=jsonv2&limit=1) | Ergebnis zeigte Berlin in Bolivien; nicht verwendet |
| [Nominatim: Ortssuche Berlin](https://nominatim.openstreetmap.org/search?q=Tierheim%20Berlin%20Mitte&format=jsonv2&limit=1) | Anfrage ohne verwertbares Ergebnis |
| [Nominatim: Dallgow-Döberitz](https://nominatim.openstreetmap.org/search?q=Dallgow-D%C3%B6beritz%2C%20Brandenburg%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | kein eindeutig verwertbarer Ortsmittelpunkt in der Abfrage; Koordinate bleibt NULL |
| [Nominatim: Bernau bei Berlin](https://nominatim.openstreetmap.org/search?q=Bernau%20bei%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Halbe](https://nominatim.openstreetmap.org/search?q=Halbe%2C%20Brandenburg%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Rüdersdorf bei Berlin](https://nominatim.openstreetmap.org/search?q=R%C3%BCdersdorf%20bei%20Berlin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Fürstenwalde/Spree](https://nominatim.openstreetmap.org/search?q=F%C3%BCrstenwalde%2FSpree%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Luckenwalde](https://nominatim.openstreetmap.org/search?q=Luckenwalde%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Fürstenberg/Havel](https://nominatim.openstreetmap.org/search?q=F%C3%BCrstenberg%2FHavel%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Brandenburg an der Havel](https://nominatim.openstreetmap.org/search?q=Brandenburg%20an%20der%20Havel%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Rathenow](https://nominatim.openstreetmap.org/search?q=Rathenow%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Cottbus](https://nominatim.openstreetmap.org/search?q=Cottbus%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Frankfurt (Oder)](https://nominatim.openstreetmap.org/search?q=Frankfurt%20%28Oder%29%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Prenzlau](https://nominatim.openstreetmap.org/search?q=Prenzlau%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Perleberg](https://nominatim.openstreetmap.org/search?q=Perleberg%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Groß Pankow (Prignitz)](https://nominatim.openstreetmap.org/search?q=Gro%C3%9F%20Pankow%20%28Prignitz%29%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Kremmen](https://nominatim.openstreetmap.org/search?q=Kremmen%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Bad Belzig](https://nominatim.openstreetmap.org/search?q=Bad%20Belzig%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Potsdam](https://nominatim.openstreetmap.org/search?q=Potsdam%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Brieselang](https://nominatim.openstreetmap.org/search?q=Brieselang%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Templin](https://nominatim.openstreetmap.org/search?q=Templin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Neuruppin](https://nominatim.openstreetmap.org/search?q=Neuruppin%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Schönborn](https://nominatim.openstreetmap.org/search?q=Sch%C3%B6nborn%2C%20Brandenburg%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Seelow](https://nominatim.openstreetmap.org/search?q=Seelow%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Lübben (Spreewald)](https://nominatim.openstreetmap.org/search?q=L%C3%BCbben%20%28Spreewald%29%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Wittstock/Dosse](https://nominatim.openstreetmap.org/search?q=Wittstock%2FDosse%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Schipkau](https://nominatim.openstreetmap.org/search?q=Schipkau%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Jüterbog](https://nominatim.openstreetmap.org/search?q=J%C3%BCterbog%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Neu Zauche](https://nominatim.openstreetmap.org/search?q=Neu%20Zauche%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Lieberose](https://nominatim.openstreetmap.org/search?q=Lieberose%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Strausberg](https://nominatim.openstreetmap.org/search?q=Strausberg%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [Nominatim: Kleinmachnow](https://nominatim.openstreetmap.org/search?q=Kleinmachnow%2C%20Germany&format=jsonv2&limit=1&countrycodes=de) | Suchanfrage für Ortsmittelpunkt |
| [OpenStreetMap Urheberrecht und Lizenz](https://www.openstreetmap.org/copyright) | OSM-Daten unter ODbL 1.0; Namensnennung erforderlich |
| [Nominatim Usage Policy](https://operations.osmfoundation.org/policies/nominatim/) | Nutzungsregeln des Geokodierungsdienstes |

Für Kartendarstellungen oder Weitergabe der Geodaten ist „© OpenStreetMap-Mitwirkende“
anzugeben und die [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) zu nennen.

---

## 16. Benutzungsoberfläche

Seit der Erweiterung gibt es zusätzlich zur Datenbank eine Oberfläche: eine Streamlit-Anwendung
im Ordner [ui/](ui/). Die Idee dahinter ist die einer Vermittlungsplattform – wie eine
Dating-Seite, nur dass das Match ein Tier ist, das ein Zuhause für immer sucht.

Wichtig für die Bewertung des Projekts: **Die Oberfläche enthält keine Fachlogik.** Sie liest
aus den vorhandenen Views und ruft die vorhandenen Prozeduren auf. Es gibt keine zweite
Berechnung des Scores und keine zweite Stelle, an der Vermittlungsregeln stehen.

### Aufbau des ui/-Ordners

| Datei | Aufgabe |
|---|---|
| `app.py` | Einstieg, Navigation, Seitenleiste; blendet je Rolle nur die erlaubten Seiten ein |
| `db.py` | Verbindung (Pool), Abfragen, Prozeduraufrufe, Übersetzung der MySQL-Fehler in verständliche Sätze |
| `queries.py` | alle SQL-Anweisungen der Oberfläche an einer Stelle |
| `auth.py` | Anmeldung (bcrypt), Rollenprüfung `darf()` und `require()` |
| `labels.py` | ASCII-Bezeichner der Datenbank → Anzeigetext mit Umlauten |
| `bausteine.py` | Tierkarten, Score-Anzeige, Begründungsbalken, Tabellen, CSS |
| `bildspeicher.py` | Speicherabstraktion für Tierfotos (lokal/Azure Blob Storage), siehe `docs/image-management-plan.md` |
| `formulare.py` | Eingabebausteine; „Keine Angabe“ wird als NULL gespeichert |
| `seiten/` | eine Datei je Seite mit einer Funktion `zeige()` |
| `tests/` | pytest gegen die laufende Datenbank (siehe [Abschnitt 11](#11-tests)) |

**Zwei UI-spezifische Konventionen, die sonst nirgends stehen:** Umlaute gibt es nur in der
Oberfläche (`labels.py` übersetzt die ASCII-Bezeichner aus der Datenbank); die SQL-Dateien
bleiben bei `ae/oe/ue/ss`. Im Tier-Formular (`seiten/mitarbeiter_tiere.py`) steht die
Tierart-Auswahl bewusst außerhalb des `st.form` (das wertet Felder erst beim Absenden aus) –
erst dadurch kann die Rasse-Liste sofort auf die gewählte Tierart gefiltert werden
(`queries.rassen(tierart_id)`), ebenso die Gesundheitsmerkmal-Liste und die angezeigten
Gewichts-/Geburtsdatum-Grenzen (`queries.grenzwerte`, Tabelle `tierart_grenzwert`). Ohne gewählte Tierart bzw. ohne
hinterlegte Grenzwertzeile gelten großzügige Standardwerte als Fallback – verbindlich
geprüft wird in jedem Fall erst in der Datenbank (Trigger/FK).

### Rollen und was sie sehen

| Rolle | Zugang | Bereiche |
|---|---|---|
| Besucher | kein Login nötig | Startseite mit dem Konzept, Tiergalerie, Tierdetail |
| Interessent | nur E-Mail-Adresse (kein Passwort) | zusätzlich: Meine Matches mit Begründung, Mein Profil (Fragebogen), Meine Bewerbungen, Merkliste, Meine Benachrichtigungen |
| Mitarbeitende | E-Mail und Passwort | Übersicht des eigenen Standorts, Tiere verwalten (anlegen, bearbeiten, löschen/archivieren, Fotos, endgültig löschen auch mit Historie), Archiv (archivierte Tiere mit Vorgeschichte einsehen), Bewerbungen und Vermittlung (Termine, Reservieren, Vermitteln, Beenden) |
| Administration | E-Mail und Passwort | alles, dazu Matching-Einstellungen (Gewichte, Mindestscore), Auswertung sowie Konten und Stammdaten |

Interessenten kommen ausdrücklich **nicht** in den internen Bereich, Mitarbeitende **nicht**
in die Adminsicht. Jede geschützte Seite prüft das selbst (`auth.require`), nicht nur das Menü.
Mitarbeitende sehen und ändern nur Tiere ihres eigenen Standorts; das erzwingt zusätzlich die
Datenbank per Trigger (Abschnitt 5), die Oberfläche allein wäre dafür nicht genug.

### Wo das Matching sichtbar wird

- **Meine Matches:** die Vorschläge aus `sp_vorschlaege_fuer_interessent`, jeweils mit
  Score und einem Aufklapper „Warum passt das?“ – darin die elf Teilpassungen aus
  `matching_kriterien` als Balken, zusammen mit dem Gewicht und der Datenabdeckung. Die
  Ergebnisse lassen sich nach Score, Tierart, Gesundheit und Eigenschaften filtern; dieses Filtern
  geschieht nur in der Anzeige und berechnet nichts neu.
- **Alle Tiere:** jedes nicht vorgeschlagene Tier mit Ampel und Klartext – die Ausschlussgründe
  und offenen Prüfungen aus `matching_entscheidung`, also genau die Abfrage aus `06_ausgabe`.
- **Admin:** Gewichte und Mindestscore lassen sich ändern; daneben steht sofort, wie viele
  Vorschläge es mit dem neuen Wert gäbe (aus `matching_vorschlaege_alle`). Eine Gewichtssumme
  ungleich 100 wird abgelehnt, weil die Datenbank dann gar keinen Score berechnet.

### Tierfotos und Benachrichtigungen

- **Tierfotos:** Galerie und Tierdetail zeigen das Foto aus `tier_bild`, bei KI-generierten
  Demobildern mit dem Hinweis „KI-generiertes Bild“. Mitarbeitende können Fotos hochladen,
  ersetzen und löschen; die Oberfläche prüft den Upload und legt die Datei im Bildspeicher ab
  (`ui/bildspeicher.py`: lokal unter `ui/static/tierfotos/` oder Azure Blob Storage, umschaltbar
  über `BILDSPEICHER_BACKEND`). Die Datenbank speichert nur den Verweis. Die Demobilder kommen aus
  `assets/images/animals/` und werden einmalig mit `scripts/bilder_seed.py` in den lokalen
  Bildspeicher kopiert.
- **Benachrichtigungen:** Interessenten haben eine eigene Seite mit allen Meldungen aus der
  Tabelle `benachrichtigung` (Terminvorschlag, Bestätigung, Reservierung, Vermittlung, Nachkontrolle,
  Rückgabe) und können sie als gelesen markieren. Die Meldungen entstehen in der Datenbank, die
  Oberfläche liest nur.

### Anmeldung

Die Datenbank kannte ursprünglich keine Passwörter. Dafür gibt es als Schritt 30 das Skript
`paws_and_match/08_oberflaeche/01_benutzerkonten.sql`: eine Tabelle `benutzerkonto`
(E-Mail, bcrypt-Hash, Rolle `mitarbeiter` oder `admin`, Verweis auf `mitarbeiter`) und je ein
Demokonto pro Mitarbeiter (10). Das Adminkonto liegt seit der Azure-Deployment-Vorbereitung
(P0-3) in einem eigenen, optionalen Schritt 31
(`paws_and_match/08_oberflaeche/02_admin_konto.sql`): lokal/für Präsentationen weiterhin
zusätzlich ausgeführt, auf einer künftigen öffentlich erreichbaren Instanz aber bewusst
ausgelassen, damit dort niemand ungeprüft als Admin Matching-Gewichte/Mindestscore ändern kann
(Mitarbeiter-Demokonten bleiben online nutzbar). Ein CHECK stellt sicher, dass Admins an keinem
Standort hängen und Mitarbeiterkonten immer an einem. Beide Skripte laufen **nach** den
Testskripten, die Schritte 1 bis 29 bleiben also unberührt. Weil Schritt 1 nicht mehr
destruktiv ist, müssen Schritt 30/31 nur nach einem bewusst herbeigeführten kompletten Neuaufbau
erneut ausgeführt werden (Abschnitt 3). Interessenten melden sich nur mit ihrer E-Mail-Adresse
an (Demoprofile `profil1@example.org` bis `profil20@example.org`).

Die Zugangsdaten der Demokonten stehen bewusst nicht öffentlich in diesem Repository (weder hier
noch in der Oberfläche selbst); sie sind in den Seed-Skripten
`paws_and_match/08_oberflaeche/01_benutzerkonten.sql` und `02_admin_konto.sql` angelegt und nur
dem Entwicklungsteam bekannt. Eine Sitzung endet nach 20 Minuten ohne Aktivität. Eine Sperre nach
falschen Passwörtern gibt es noch nicht (Abschnitt 12).

Für eine Produktiv-/Azure-Installation verbindet sich die Oberfläche nicht mehr als `root`,
sondern über einen dedizierten, eingeschränkten Benutzer, den
`paws_and_match/08_oberflaeche/03_anwendungsbenutzer_anlegen.sql` anlegt (siehe Abschnitt 3 und
`docs/architecture-review.md` P0-1) - Details und die vollständige Rechteliste stehen als
Kommentar in diesem Skript.

### Starten

```bash
python -m venv .venv
.venv/Scripts/python.exe -m pip install -r ui/requirements.txt
cp ui/.env.example ui/.env        # Host, Port, Benutzer, Passwort eintragen
.venv/Scripts/python.exe scripts/bilder_seed.py     # Demo-Tierfotos bereitstellen (lokaler Bildspeicher)
.venv/Scripts/python.exe -m streamlit run ui/app.py
```

Zugangsdaten stehen in `ui/.env` (nicht im Repository); die Voreinstellung passt zum
lokalen Testserver auf Port 3399. Die App läuft dann unter <http://localhost:8501>. Das Bild-Seeding
ist nach jedem frischen Checkout und nach Änderungen an `assets/images/animals/` einmal nötig
(idempotent): `ui/static/tierfotos/` ist nur die Laufzeit-Ablage, wird nicht eingecheckt
(siehe `.gitignore`) und muss deshalb jedes Mal neu befüllt werden; bei
`BILDSPEICHER_BACKEND=azure` entfällt dieser Schritt. Aufbau und Konventionen der
Oberfläche stehen weiter oben in diesem Abschnitt.

### Qualitätssicherung

Die pytest-Tests der Oberfläche (`.venv/Scripts/python.exe -m pytest ui/tests -q`, 141 Tests)
stehen in [Abschnitt 11](#11-tests). Sie legen eigene Daten an und räumen sie wieder weg – die
Demodaten und die SQL-Tests bleiben unverändert.
