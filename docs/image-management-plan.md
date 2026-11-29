# Maßnahmenplan: Professionelle, persistente Bildverwaltung

Stand: 2026-11-29. Reiner Planungsauftrag (Product Owner) — **keine Implementierung in dieser
Runde**. Baut auf `docs/architecture-review.md` auf (Hosting-Empfehlung Azure Container Apps +
Azure Database for MySQL Flexible Server) und widerspricht dessen ADR-1/ADR-2 nicht (dazu
Abschnitt 7). Mitwirkende: Database & Matching Specialist, Backend Engineer, Frontend Engineer
(je ein Analyse-Durchlauf), Fork-Agent (Azure-Blob-Storage-Vertiefung).

## Korrektur der Ausgangslage

Die Annahme "~120–130 Bilder, ~120 Tiere" trifft nicht zu. Tatsächlich: **59 KI-generierte
Bilder** (25 bereits in einem vorherigen Auftrag einem Tier zugeordnet und unter
`ui/static/tierfotos/` abgelegt, 34 weiterhin unangetastet in `context/`) und **116
Demo-Tiere** (IDs 1–116, drei `INSERT INTO tier`-Blöcke in
`paws_and_match/03_demo_daten/01_demo_profile.sql`). Vollständige 1:1-Bildabdeckung aller 116
Tiere ist mit den vorhandenen 59 Bildern nicht erreichbar — Details und Optionen in Abschnitt 3.

## 1. Zusammenfassung der Empfehlung

- **Schema:** neue Tabelle `tier_bild` statt der bisherigen Einzelspalte `tier.foto_url`
  (Begründung Abschnitt 2).
- **Speicher:** Azure Blob Storage (Hot-Tier, privater Container, SAS-Token-Auslieferung) als
  Produktionsspeicher, lokales Dateisystem (Streamlit-Static-Serving) als Entwicklungs-/
  Backup-Demo-Fallback, beides hinter einer gemeinsamen `Bildspeicher`-Abstraktion.
- **Verzeichnisstruktur:** `assets/images/animals/<tierart>/<slug>.<ext>` als versionierte
  Repo-Ressourcen (Demobilder), wie vom Product Owner vorgegeben.
- **Demo-Abdeckung:** realistisch 41/116 (35 %) ohne Rassenkatalog-Erweiterung, bis zu 56/116
  (48 %) mit einer moderaten, fachlich vertretbaren Erweiterung (Reptil/Fisch/Vogel/Birma-Katze)
  — **Entscheidung beim Product Owner**, siehe Abschnitt 3.
- **Upload-Funktion:** Mitarbeitende laden Bilder in `ui/seiten/mitarbeiter_tiere.py` hoch
  (ersetzt das bisherige freie URL-Textfeld), mit echter Inhaltsvalidierung (nicht nur
  Dateiendung), serverseitig zweiphasig konsistent mit dem Blob-Speicher gehalten.
- **Kein Widerspruch zur bestehenden Architektur:** keine neue Backend-API, DB bleibt
  autoritativ für Berechtigungen, UI spricht weiterhin direkt mit DB + jetzt zusätzlich mit
  Blob Storage.

## 2. Schema-Entscheidung: `tier_bild`-Tabelle statt `tier.foto_url`

**Empfehlung (Database & Matching Specialist, von Backend Engineer bestätigt):** neue Tabelle.

```sql
CREATE TABLE tier_bild (
    id                  INT AUTO_INCREMENT PRIMARY KEY,
    tier_id             INT NOT NULL,
    speicher_schluessel VARCHAR(255) NOT NULL,   -- Blob-Key/lokaler Pfad, NICHT die volle URL
    content_type        VARCHAR(100) NOT NULL,
    groesse_bytes        INT NOT NULL,
    ist_ki_generiert    BOOLEAN NOT NULL DEFAULT 0,
    hochgeladen_von     INT NULL,                -- mitarbeiter.id, NULL bei Demo-Seed
    hochgeladen_am      DATETIME NOT NULL,
    CONSTRAINT uq_tier_bild_tier UNIQUE (tier_id),  -- aktueller Scope: genau 1 Bild/Tier
    CONSTRAINT fk_tier_bild_tier FOREIGN KEY (tier_id) REFERENCES tier(id) ON DELETE CASCADE,
    CONSTRAINT fk_tier_bild_mitarbeiter FOREIGN KEY (hochgeladen_von) REFERENCES mitarbeiter(id)
);
```

**Begründung:**
- Eine einzelne `VARCHAR`-Spalte kann die geforderten Metadaten (Content-Type, Größe,
  KI-Kennzeichnung, Hochlader, Zeitpunkt) nicht normalisiert abbilden.
- Verwaiste Blob-Objekte lassen sich nur mit Lebenszyklus-Tracking (eigene Zeile mit
  `ON DELETE CASCADE`) zuverlässig vermeiden.
- Löst den bereits dokumentierten gespeicherten-XSS-Befund (`team/roadmap.md:169-178`,
  freies Text-URL-Feld in `mitarbeiter_tiere.py`) strukturell: Mitarbeitende tippen keine URL
  mehr ein, sondern laden eine Datei hoch, der Speicherschlüssel wird serverseitig erzeugt.
- `UNIQUE(tier_id)` erzwingt "höchstens ein Bild pro Tier" (aktueller Scope: keine Galerie)
  strukturell, ohne eigenen Trigger — bei einer späteren Mehrfachbild-Anforderung wäre das die
  einzige Stelle, die sich ändern müsste (Tabelle existiert dann bereits).
- **Trade-off (Backend Engineer):** Der bestehende Standortschutz-Trigger
  (`trg_tier_standort_pruefen_insert/_update` auf `tier`) deckt eine neue Tabelle nicht
  automatisch ab — ein neuer, analoger Trigger `trg_tier_bild_standort_pruefen` (JOIN auf
  `tier`, gleiche `@pm_ist_admin`/`@pm_mitarbeiter_id`-Prüfung) wird gebraucht. Akzeptierter
  Mehraufwand für bessere Normalform.

**Migration:** `tier.foto_url` wird abgelöst (nicht parallel weitergeführt, um keine zwei
Wahrheitsquellen zu haben). Die 25 bereits gesetzten Werte aus P8-2 werden nach `tier_bild`
überführt (`ist_ki_generiert = 1`, `hochgeladen_von = NULL`), `tier.foto_url` per
`ALTER TABLE ... DROP COLUMN` entfernt, sobald die Migration abgeschlossen ist.

**Offene Entscheidung:** siehe Abschnitt 8, Frage A.

## 3. Demo-Daten: Bildabdeckung

Methodik und genaue Zahlen vom Database & Matching Specialist verifiziert (alle drei
Tier-INSERT-Blöcke gelesen, Rassenkatalog gegengerechnet).

| Stufe | Zusätzliche Tiere mit Bild | Kumulierte Abdeckung | Aufwand/Risiko |
|---|---|---|---|
| Ist-Zustand (P8-2/P8-3) | — | 25/116 (22 %) | — |
| + Gruppe A+B (7+9 Bilder, bestehende/unbenutzte Katalograssen + Mischling-Freitext) | +16 | 41/116 (35 %) | Gering — keine Katalogänderung, nur Rasse-/Foto-/Beschreibungs-Updates an austauschbaren Füll-Tieren |
| + Gruppe C (15 Bilder: Reptil/Fisch/Vogel-Arten, Birma-Katze) | +15 | 56/116 (48 %) | Mittel — **braucht eine moderate Rassenkatalog-Erweiterung**, fachliche Entscheidung |
| 3 unklare Bilder (Mischling.webp, Ziegensittich.webp, Roter von Rio.webp) | +0 bis +3 | bis 59/116 (51 %) | Braucht visuelle Prüfung des Bildinhalts vor Zuordnung |

Die verbleibenden ~57–60 Tiere sind generische "Fiktives Tierprofil."-Füllzeilen ohne
unterscheidendes Merkmal — **echte 100 %-Abdeckung ist mit dem vorhandenen 59er-Bildkontingent
nicht erreichbar**, ohne entweder (a) weitere KI-Bilder jenseits des bestehenden Kontingents zu
beschaffen, oder (b) zu akzeptieren, dass ein Teil der Demo-Tiere den bestehenden
Pfotenabdruck-Platzhalter zeigt (das UI unterstützt das bereits unverändert).

**Testkritische Grenzen (verifiziert, nicht verhandelbar ohne Testanpassung):** Tier-IDs
`1, 5, 6, 8, 11, 16, 17, 19–23, 26, 28–30, 37, 53, 54, 60–62, 69, 70` sowie
Interessenten-IDs `1, 16–18, 20` sind in SQL-/pytest-Tests hart verdrahtet (Rangfolgen,
Ausschlussfälle, Grenzfälle) — Name/Rasse/Attribute dieser Zeilen dürfen für die
Bildzuordnung nicht verändert werden. Alle übrigen Tier-IDs sind austauschbare Füll-Datensätze.

**Offene Entscheidung:** siehe Abschnitt 8, Fragen B und C.

## 4. Backend: Zwei-Phasen-Konsistenz für Upload/Ersetzen/Löschen

(Backend Engineer, Prozeduren-/Trigger-Schicht)

Grundprinzip: **neue Datei immer vor der DB-Referenz schreiben, alte Datei immer erst nach
dem DB-Commit löschen** — macht die Fehlklasse "DB zeigt auf nie gespeicherte/bereits
gelöschte Datei" strukturell unmöglich; die verbleibende Fehlklasse (verwaistes Blob-Objekt bei
einem fehlgeschlagenen Aufräumschritt) ist nur verschwendeter Speicher, kein
Korrektheitsproblem, und später per Sweep-Job einsammelbar.

- **Setzen:** Upload zu Blob Storage (neuer, nie wiederverwendeter Key) → erst danach
  `sp_tier_foto_setzen(tier_id, blob_schluessel, mitarbeiter_id)`.
- **Ersetzen:** neue Datei unter neuem Key hochladen (alte bleibt unangetastet) →
  `sp_tier_foto_setzen(..., OUT alter_schluessel)` sperrt die Zeile (`FOR UPDATE`), liest alten
  Wert, setzt neuen, committed → **danach erst** alte Datei löschen.
- **Entfernen:** analog, `tier_bild`-Zeile wird gelöscht, danach erst die Datei.
- Neue, schmale Prozeduren `sp_tier_foto_setzen`/`sp_tier_foto_loeschen` sind **kein**
  zusätzlicher Berechtigungsschutz (der bestehende Standort-Trigger reicht dafür bereits aus,
  bzw. der neue `trg_tier_bild_standort_pruefen` übernimmt das für die neue Tabelle), sondern
  ein Race-Safety-/Komfort-Wrapper: atomares Lesen-und-Ersetzen der alten Referenz unter Sperre,
  ein fail-closed geprüfter Eintrittspunkt für Leer-/Nonsens-Werte, und ein zentraler Ort für
  künftige Schemaänderungen.
- Standortschutz: identisch zu bestehenden Tier-Änderungen (eigener Standort oder Admin) — keine
  neue Berechtigungsklasse.

## 5. Frontend: UI-Integration, Upload-Validierung, Speicher-Abstraktion

(Frontend Engineer)

**Integrationspunkte (Anzeige):** zentral bereits über `bausteine.tier_kopf()` — genutzt in
`galerie.py`, `tierdetail.py`, `matches.py`, `mitarbeiter_tiere.py`. Kein Änderungsbedarf an
`admin_matching.py` (zeigt keine Einzeltierfotos). Optionaler, niedrig priorisierter
Folgepunkt: kleines Thumbnail in `mitarbeiter_prozess.py` (zeigt aktuell nur Tiernamen als
Text).

**Upload-Ablauf** (`mitarbeiter_tiere.py`, ersetzt das bisherige freie Text-URL-Feld):
- `st.file_uploader`, Berechtigung wie bestehend (`auth.require(auth.MITARBEITER)` +
  serverseitige Standortdurchsetzung).
- Validierung **nicht nur über Dateiendung**: Größenlimit vor dem Dekodieren, dann
  `PIL.Image.open(...).verify()` + erneutes Öffnen zur Format-/Maßprüfung, Format-Whitelist
  (empfohlen: nur JPEG/PNG/WEBP — enger als die bisherige demo-only
  `BILD_ENDUNGEN`-Liste, die auch SVG/GIF/BMP/AVIF erlaubte; SVG insbesondere kann aktives
  Markup enthalten), Dekompressionsbomben-Schutz (`Image.MAX_IMAGE_PIXELS`).
- **Neue Abhängigkeit:** `Pillow` (aktuell nicht in `ui/requirements.txt`).
- Optionale Optimierung (Resize/Re-Encode) nur wenn nötig, bereits passende Bilder unverändert
  durchreichen.
- Löschen mit Bestätigungsschritt; Reihenfolge erst DB auf „kein Bild“ setzen, dann Datei
  löschen (konsistent mit Abschnitt 4).

**Speicher-Abstraktion** (`bildspeicher.py`, neu):
```python
def hochladen(tierart: str, tier_id: int, inhalt: bytes, content_type: str) -> str: ...  # -> Referenz
def loeschen(referenz: str) -> None: ...                                                   # idempotent
def url_fuer(referenz: str | None) -> str | None: ...                                       # Passthrough lokal, SAS bei Azure
```
Zwei Implementierungen, ausgewählt über Umgebungsvariable (z. B. `BILDSPEICHER_BACKEND=lokal|azure`,
analog `ui/.env.example`): lokal (Dateisystem unter `assets/images/animals/`, Streamlit-Static-
Serving — für Entwicklung und die lokale Backup-Demo ohne Azure-Abhängigkeit) und Azure Blob
Storage (Produktion). `tier_bild.speicher_schluessel` bleibt speicher-agnostisch, `url_fuer()`
übersetzt erst beim Rendern.

**Fallback bei nicht erreichbarem Bild:** client-seitig über `onerror`-Attribut am `<img>`-Tag,
Umschalten auf den bestehenden Pfotenabdruck-Platzhalter — kein serverseitiger
Erreichbarkeits-Check pro Seitenaufruf (würde bei Azure-Latenz jede Seite verlangsamen).

**Migration der 25 bestehenden Fotos:** Reihenfolge-Empfehlung, um nie eine Phase mit
unsichtbaren Bildern zu haben: (1) neues Schema + Abstraktion mit **Dual-Support** für altes
und neues Pfadpräfix einführen, (2) Daten (`tier_bild`-Zeilen) + Dateien nach
`assets/images/animals/<tierart>/` migrieren, (3) erst danach das alte
`/app/static/tierfotos/`-Präfix aus der Validierung entfernen.

## 6. Speicherarchitektur: Azure Blob Storage + lokaler Fallback

(Vertiefte Recherche, baut auf `docs/architecture-review.md` auf)

- **Konfiguration:** Standard General-Purpose v2, LRS, **Hot-Tier** (Cool/Cold hätten
  Mindest-Haltefristen, die dem Ersetzen/Löschen-Workflow widersprechen).
- **Zugriff:** privater Container (kein öffentlicher Blob-Zugriff), Auslieferung über
  serverseitig erzeugte, kurzlebige, lese-only, HTTPS-only **SAS-Token** statt offenem Bucket.
- **Auth aus der App:** pragmatisch (für den Termin) Connection String als Container-Apps-Secret
  — dieselbe Mechanik, die für die MySQL-Zugangsdaten bereits in `docs/architecture-review.md`
  vorgesehen ist, kein zweites Secret-Handling-Muster. Gehärtete P2-Variante:
  `DefaultAzureCredential` + Managed Identity mit „Storage Blob Data Contributor“-Rolle,
  beschränkt auf den einen Container.
- **Kosten:** vernachlässigbar (~150 kleine WebP-Bilder, wenige MB gesamt — Centbeträge gegen
  das Studenten-Guthaben).
- **Seed-/Importmechanismus:** wiederholbares, idempotentes Skript (z. B.
  `scripts/bilder_importieren.py`), das ein Manifest (lokaler Pfad unter
  `assets/images/animals/` → Ziel-Schlüssel → Tier-ID) abarbeitet und `Bildspeicher.hochladen()`
  je Eintrag aufruft (überschreibt per Schlüssel, kein Duplizieren bei Wiederholung).
- **Architektur-Konsistenz bestätigt:** kein Widerspruch zu ADR-1/ADR-2 aus
  `docs/architecture-review.md` — Blob Storage ist ein zusätzlicher Speicherdienst, keine neue
  Anwendungsschicht; die UI spricht weiterhin direkt mit DB und zusätzlich direkt mit Blob
  Storage, kein vermittelnder API-Dienst.

## 7. Verzeichnisstruktur

```
assets/images/animals/
  hund/<slug>.webp
  katze/<slug>.webp
  kaninchen/<slug>.webp
  meerschwein/<slug>.webp
  vogel/<slug>.webp
  reptil/<slug>.webp
  fisch/<slug>.webp
```
Wie vom Product Owner vorgegeben — versionierte Repo-Ressourcen (Demobilder bleiben im Repo,
auch wenn Azure Blob Storage für die Auslieferung in Produktion genutzt wird; der lokale
Ordner ist zugleich die Quelle für den Seed-Mechanismus und den lokalen Entwicklungs-/
Backup-Fallback).

## 8. Offene Entscheidungen für den Product Owner

Diese vier Punkte ändern den Umsetzungsumfang spürbar — bitte vor Beginn der Umsetzung
festlegen (siehe separate Rückfrage im Chat):

- **A — Schema:** `tier_bild`-Tabelle (empfohlen) umsetzen und `tier.foto_url` vollständig
  ablösen, oder `tier.foto_url` vorerst parallel weiterführen?
- **B — Demo-Abdeckung:** bei 41/116 (ohne Katalogänderung) bleiben, oder den
  Rassenkatalog für Gruppe C (Reptil/Fisch/Vogel/Birma-Katze, +15 Bilder, bis 56/116)
  erweitern?
- **C — 3 unklare Bilder** (Mischling.webp, Ziegensittich.webp, Roter von Rio.webp): visuell
  prüfen und zuordnen lassen, oder unverwendet lassen?
- **D — Upload-Validierung:** `Pillow` als neue Abhängigkeit + enge Format-Whitelist
  (nur JPEG/PNG/WEBP) wie vorgeschlagen, oder andere Vorgabe?

## 9. Vorgeschlagener Rollout (nach Freigabe)

1. **Schema + Migration:** `tier_bild` anlegen, Trigger `trg_tier_bild_standort_pruefen`,
   `sp_tier_foto_setzen`/`sp_tier_foto_loeschen`, 25 bestehende P8-2-Werte migrieren,
   `tier.foto_url` entfernen (abhängig von Entscheidung A).
   Bilder nach `assets/images/animals/<tierart>/` verschieben/umbenennen (inkl. der 34
   übrigen, soweit laut Entscheidung B/C zugeordnet).
2. **Speicher-Abstraktion:** `bildspeicher.py` (lokal + Azure-Implementierung), Seed-Skript,
   Azure-Blob-Storage-Account anlegen (hängt an der noch ausstehenden generellen
   Azure-Bestätigung aus `docs/architecture-review.md`).
3. **UI:** Upload-/Ersetzen/Löschen-Ablauf in `mitarbeiter_tiere.py`, Fallback-Rendering in
   `tier_kopf()`, KI-Badge auf `tier_bild.ist_ki_generiert` umstellen (statt pauschal).
4. **Tests:** Validierung (gültige/ungültige Dateien, Dekompressionsbombe), Upload/Anzeige/
   Ersetzen/Löschen, Berechtigungsgrenzen, fehlgeschlagene Speicheroperationen, Persistenz nach
   Neustart, Fallback-Rendering — Testfallliste vom Frontend Engineer bereits vorgeschlagen,
   Umsetzung durch QA.
5. **Dokumentation:** `context/ENTWICKLUNG.md`, `README.md`, `team/decisions.md` nachziehen
   (P8-2/P8-3 als abgelöst/erweitert kennzeichnen, nicht als Fehler).

Reihenfolge wahrt durchgehend referenzielle Integrität und die testkritischen IDs aus
Abschnitt 3; kein Schritt setzt einen späteren voraus, der noch nicht freigegeben ist.
