# Paws & Match: Benutzungsoberfläche

Eine Streamlit-Anwendung auf der Datenbank `paws_match`. Sie ist bewusst eine **dünne
Schicht**: Das Matching, der Vermittlungsprozess und alle Prüfungen bleiben in der Datenbank
(Views, Prozeduren, Trigger, CHECK-Constraints). Die Oberfläche liest aus den Views, ruft die
Prozeduren auf und zeigt deren Meldungen an.

## Starten

```bash
# einmalig: Umgebung anlegen und Pakete installieren
python -m venv .venv
.venv/Scripts/python.exe -m pip install -r ui/requirements.txt

# einmalig: Zugangsdaten eintragen
cp ui/.env.example ui/.env        # Host, Port, Benutzer, Passwort anpassen

# einmalig (und nach jeder Aenderung an assets/images/animals/): Demo-Tierfotos bereitstellen
.venv/Scripts/python.exe scripts/bilder_seed.py

# starten (aus dem Projektordner)
.venv/Scripts/python.exe -m streamlit run ui/app.py
```

Die App öffnet sich unter <http://localhost:8501>.

**Voraussetzung:** Die Datenbank ist installiert (die Skripte 1 bis 27 aus
[../README.md, Abschnitt 3](../README.md#3-aufbau-des-repositories-und-installation)) **und**
danach einmal `../paws_and_match/08_oberflaeche/01_benutzerkonten.sql` (Schritt 28, legt die
Anmeldekonten an). Skript 1 löscht die Datenbank komplett – nach jeder Neuinstallation muss
Schritt 28 deshalb erneut laufen.

**Tierfotos (P9, Bildverwaltung):** `assets/images/animals/<tierart>/<slug>.<endung>`
(Repo-Root) ist die dauerhaft versionierte Quelle der Demobilder. `ui/static/tierfotos/` ist
nur die Laufzeit-Ablage, aus der Streamlit tatsächlich ausliefert (`enableStaticServing`,
siehe `.streamlit/config.toml`) – sie wird **nicht** eingecheckt (siehe `.gitignore`) und muss
deshalb nach jedem frischen Checkout bzw. jeder Änderung an `assets/images/animals/` einmal
per `scripts/bilder_seed.py` neu befüllt werden (idempotent, überschreibt vorhandene
gleichnamige Dateien). Das gilt nur für den lokalen Bildspeicher
(`BILDSPEICHER_BACKEND=lokal`, Standard); bei `BILDSPEICHER_BACKEND=azure` entfällt dieser
Schritt, siehe `ui/bildspeicher.py` und `ui/.env.example`.

## Rollen

| Rolle | Zugang | Sieht |
|---|---|---|
| Besucher | kein Login | Startseite, Tiergalerie |
| Interessent | E-Mail-Adresse, kein Passwort | zusätzlich Profil, Matches mit Begründung, Merkliste, eigene Bewerbungen, Benachrichtigungen |
| Mitarbeitende | E-Mail + Passwort | interne Übersicht, Tiere verwalten, Bewerbungen und Vermittlung – **keine** Adminsicht |
| Administration | E-Mail + Passwort | alles, zusätzlich Gewichte, Mindestscore, Auswertung, Konten |

Demokonten (nur lokal): `team1@example.org` … `team10@example.org` und `admin@example.org`,
Passwort jeweils `paws2026`. Interessentenprofile aus den Demodaten findet man über
`profil1@example.org` … `profil20@example.org`.

## Aufbau

| Datei | Aufgabe |
|---|---|
| `app.py` | Einstieg, Navigation, Seitenleiste; blendet je Rolle nur die erlaubten Seiten ein |
| `db.py` | Verbindung (Pool), Abfragen, Prozeduraufrufe, Übersetzung der MySQL-Fehler in verständliche Sätze |
| `queries.py` | **alle** SQL-Anweisungen der Oberfläche an einer Stelle |
| `auth.py` | Anmeldung (bcrypt), Rollenprüfung `darf()` und `require()` |
| `labels.py` | ASCII-Bezeichner der Datenbank → Anzeigetext mit Umlauten |
| `bausteine.py` | Tierkarten, Score-Anzeige, Begründungsbalken, Tabellen, CSS |
| `bildspeicher.py` | Speicherabstraktion für Tierfotos (lokal/Azure Blob Storage), siehe `docs/image-management-plan.md` |
| `formulare.py` | Eingabebausteine; „Keine Angabe“ wird als NULL gespeichert |
| `seiten/` | eine Datei je Seite mit einer Funktion `zeige()` |
| `tests/` | pytest gegen die laufende Datenbank |

## Grundsätze

- **Keine Logik doppelt.** Vorschläge kommen aus `matching_vorschlaege` bzw.
  `sp_vorschlaege_fuer_interessent` / `sp_vorschlaege_fuer_tier`. Statuswechsel laufen
  ausschließlich über `sp_reservieren`, `sp_reservierung_aufheben`, `sp_vermitteln`,
  `sp_vermittlung_beenden`, `sp_termin_status_setzen`, `sp_interessent_loeschen`,
  `sp_tier_loeschen` sowie `sp_tier_foto_setzen`/`sp_tier_foto_loeschen`.
- **Fehlende Angaben bleiben NULL.** Nur so kann die Datenbank „Prüfung offen“ von
  „ausgeschlossen“ unterscheiden. Alle Ja/Nein-Felder haben deshalb eine dritte Möglichkeit.
- **Fehlermeldungen kommen aus der Datenbank.** Was eine Prozedur per `SIGNAL` meldet, wird
  unverändert angezeigt; CHECK- und Schlüsselverletzungen werden in einen Satz übersetzt
  (`db.verstaendlicher_fehler`).
- **Umlaute nur in der Oberfläche.** Die SQL-Dateien bleiben bei der Konvention `ae/oe/ue/ss`.
- **Tierart zuerst, live.** Im Tier-Formular (`seiten/mitarbeiter_tiere.py`) steht die
  Tierart-Auswahl bewusst außerhalb des `st.form` (Formulare werten Felder erst beim Absenden
  aus) – erst dadurch kann die Rasse-Liste sofort auf die gewählte Tierart gefiltert werden
  (`queries.rassen(tierart_id)`), ebenso die Gesundheitsmerkmal-Liste sowie die angezeigten
  Gewichts-/Geburtsdatum-Grenzen (`queries.grenzwerte`, Tabelle `tierart_grenzwert`). Ohne
  gewählte Tierart bzw. ohne hinterlegte Grenzwertzeile gelten großzügige Standardwerte als
  Fallback – verbindlich geprüft wird in jedem Fall erst in der Datenbank (Trigger/FK).

## Tests

```bash
.venv/Scripts/python.exe -m pytest ui/tests -q
```

| Datei | Prüft |
|---|---|
| `test_lesen.py` | Prozedur und View liefern dasselbe, Score = Summe der gewichteten Teilpassungen, Begründungen werden nicht abgeschnitten |
| `test_schreiben.py` | Profil anlegen/ändern/löschen, CHECK-Constraints, doppelte E-Mail, Bewerbung auf nicht verfügbares Tier |
| `test_prozess.py` | reservieren → vermitteln → beenden, fremder Standort wird abgelehnt, Vermittlung von Hand blockiert |
| `test_rollen.py` | Zugriffsmatrix aller Rollen, Anmeldung mit/ohne richtiges Passwort |
| `test_seiten.py` | jede Seite läuft fehlerfrei; fremde Rollen werden abgewiesen |
| `test_ablauf.py` | Klickpfade: Anmeldung, Galerie-Filter, Weg zum Fragebogen |
| `test_admin.py` | Admin-Funktionen (Gewichte, Mindestscore) ändern und wiederherstellen |
| `test_p0_meeting.py` | idempotentes Tier-Anlegen per Token, serverseitige Standortberechtigung |
| `test_bildverwaltung.py` | Foto setzen/ersetzen/löschen, gemeinsam genutzte Bilddatei, lokaler Bildspeicher |
| `test_bausteine.py` | reine Unit-Tests für `bausteine.py` ohne Datenbank |
| `test_umlaute.py` | Katalogtexte und Fehlermeldungen ohne ASCII-Umlaut-Reste |
| `test_nebenlaeufigkeit_phase6.py` | 6 Szenarien mit echten parallelen Verbindungen (Reservierung, Bewerbung, Vermittlung, Deadlock) |
| `test_robustheit_phase7.py` | Session-Timeout, bcrypt, Sonderzeichen |

Die Tests legen eigene Daten ab ID 9001 an und räumen sie wieder weg; die Demodaten bleiben
unverändert. Ohne laufende Datenbank oder ohne Demodaten überspringen sie sich selbst.
