# ENTWICKLUNG.md – Developer handover

Audience: new contributors working in this repo.
Human-facing documentation: [../README.md](../README.md). Install order: [../README.md, section 3](../README.md#3-aufbau-des-repositories-und-installation).

## 1. What we are building

**Paws & Match** is a university database project (HWR, course "Datenbanken"): a MySQL
database with shelter and rescue-organization locations in Berlin and Brandenburg that matches
fictional demo animals (`tier`) with adopters (`interessent`) and supports adoption processing.

Goals:
- Clean relational model (3NF, junction tables for n:m, FKs, CHECK constraints).
- Explainable matching: hard exclusion rules with reasons + a graded 0-100 score.
- Matching- und Vermittlungsregeln liegen in SQL; Streamlit stellt getrennte Bereiche fuer
  Interessenten, Mitarbeitende und Administration bereit. Die UI greift ueber Views und
  Prozeduren auf die Datenbank zu.
- Reproducible: one install sequence on an empty server, self-checking tests.
- Presentable: the team will build a presentation from `README.md`.

## 2. Hard constraints and conventions

- **Target:** MySQL >= 8.0.16 (CHECK, CTE, JSON_TABLE). Verified on **MySQL 8.4.13** only.
- **Language:** identifiers, comments, messages in German **without umlauts**
  (`ae/oe/ue/ss`), e.g. `beduerfnis`, `groesse`. Keep SQL files ASCII, except
  `01_grundlage/02_orte_anlegen.sql` (official place names), `07_tests/01_orts_tests.sql`
  (umlaut test cases) and `07_tests/04_extrem_tests.sql` (umlaut roundtrip test block only,
  see Phase 7 in `context/Testfälle.md`); those are UTF-8 and must be executed as UTF-8.
- **Collation:** database uses `utf8mb4_0900_ai_ci` (MySQL 8 client default). String literals
  inside routines get the creating session's collation; `COALESCE(fn_x(...), '')` produced
  `utf8mb4_bin/NONE` and error 1267 in `REGEXP_REPLACE` – assign function results to a
  variable first and do not add `COLLATE` clauses.
- **Naming:** tables singular snake_case; constraints `fk_<table>_<ref>`, `ck_<table>_<rule>`,
  `uq_<...>`; procedures `sp_...`; functions `fn_...`; triggers `trg_...`; test helpers `test_...`.
- **Booleans:** `BOOLEAN` + `CHECK (col IN (0, 1))`. Logic compares with `= 1` / `= 0`;
  `NULL` means "unknown" and is handled explicitly.
- **Files** are numbered and executed in the exact order listed in
  `README.md` section 3, in **one session** (Workbench or `mysql` CLI). If you add or
  rename a file, update that list (the verification step parses it).
- **Idempotency:** step 1 runs `CREATE DATABASE IF NOT EXISTS paws_match` (non-destructive
  since P0-4, `docs/architecture-review.md`/ADR-4 – it never drops an existing database).
  Views: `CREATE OR REPLACE VIEW`. Procedures: `DROP PROCEDURE IF EXISTS` first.
  Tables use plain `CREATE TABLE`, which requires a genuinely empty/nonexistent database –
  guaranteed on a true first install (step 1 then creates it), but **not** on a re-run
  against an already-installed database (every `CREATE TABLE` fails loudly with "table
  already exists" instead of silently wiping data, which is the intended fail-safe
  behaviour). For a deliberate full reset/reinstall (local test instance, idempotency
  testing), run `01_grundlage/00_datenbank_zuruecksetzen.sql` (`DROP DATABASE IF EXISTS`)
  by hand first – it is never part of the numbered sequence itself.
  `scripts/reset_demo.sh` does this automatically for the local test instance.
- Procedures/triggers use `DELIMITER $$ ... $$` and end with `DELIMITER ;`.
- Comments: one short line, only for what the code cannot say.
- Do not add a separate application layer, ORMs or non-SQL tooling unless asked.

## 3. Repository layout

```
README.md                         human documentation (tables, algorithm, install order, tests, UI, presentation material)
context/ENTWICKLUNG.md             this file
paws_and_match/01_grundlage/      DB, location model (bundesland/ort/bezirk + zone/distance functions),
                                  base tables, triggers, master data
paws_and_match/02_profil_ergaenzungen/  profile extensions (10 tables + ALTER tier/interessent)
paws_and_match/03_demo_daten/     organization directory + fictional demo data (116 animals, 20 adopters;
                                  100 from the tested Phase 5 batch + 16 reptiles/fish added in P6-1)
paws_and_match/04_matching/       views: matching_entscheidung, matching_kriterien,
                                  matching_score, matching_vorschlaege_alle, matching_vorschlaege
                                  (+ tables matching_kategorie, matching_gewichtung,
                                  matching_einstellung)
paws_and_match/05_prozeduren/     one file per procedure, named after it: 01 sp_vorschlaege_fuer_interessent,
                                  02 sp_vorschlaege_fuer_tier, 03 sp_reservieren, 04 sp_reservierung_aufheben,
                                  05 sp_vermitteln, 06 sp_vermittlung_beenden, 07 sp_interessent_loeschen,
                                  08 sp_tier_loeschen, 09 sp_termin_status_setzen
paws_and_match/06_ausgabe/        demo output for adopter 17 with suggestion status
paws_and_match/07_tests/          self-asserting tests in build order: 01 location (62), 02 matching (56),
                                  03 procedures (114)
```

Database objects after install: **40 tables, 7 views, 11 procedures, 5 functions, 18 triggers**
(2026-11-30, `tierart_grenzwert` table/triggers, see 8g)
(core objects only; the optional `08_oberflaeche/01_benutzerkonten.sql` adds one more table,
`benutzerkonto`, not counted here).

## 4. Matching pipeline (source of truth = SQL files)

1. `matching_entscheidung` ([01_matching_entscheidung.sql](../paws_and_match/04_matching/01_matching_entscheidung.sql)):
  every animal x every adopter (CROSS JOIN). 19 hard criteria, each evaluated to
   `0 = erfuellt`, `1 = pruefung_offen` (data missing/unconfirmed), `2 = ausgeschlossen`.
   Built with `JSON_TABLE` so each criterion is a row; `MAX(ergebnis)` gives `eignung`.
   Reasons are aggregated with `GROUP_CONCAT` (`ausschlussgruende`, `offene_pruefungen`).
   Set `group_concat_max_len = 65535` in sessions that read the reasons.
2. `matching_kriterien` ([02_matching_score.sql](../paws_and_match/04_matching/02_matching_score.sql)):
   11 weighted categories listed in table `matching_kategorie` (Tierart 20, Aktivitaet 13,
   Zeit 13, Wohnsituation 13, Erfahrung 9, Vertraeglichkeit 9, Gesundheit 7, Alltagsrhythmus 5,
   Budget 4, Charakter 4, Naehe 3), each `passung` in [0, 1] or `NULL` (no data). Independent
   of step 1 (computed from base data). Key formula ("reserve"):
   `requirement met exactly = 0.5`, `>= 2x requirement = 1.0`, below requirement = 0.
   `Gesundheit` = 1 when the animal has no confirmed `gesundheitsmerkmal.belastend = 1` row,
   else `(medizin_bereit + tierarzt_bereit) / 2`. `Alltagsrhythmus` =
   `1 - GREATEST(0, 1 - max_allein / 8) * (1 - arbeitsmodell.anwesenheit)`.
3. `matching_score`: `match_prozent = ROUND(SUM(passung * gewicht), 1)` with one weight per
   category and the weights summing to 100; `ausgeschlossen -> 0`, `pruefung_offen -> NULL`,
   invalid weights -> `NULL`.
   Missing categories give 0 points; `datenabdeckung_prozent` = weight share with data.
4. `matching_vorschlaege` ([03_matching_vorschlaege.sql](../paws_and_match/04_matching/03_matching_vorschlaege.sql)):
   **single source** for suggestions: `geeignet` AND tier `verfuegbar` AND adopter `aktiv`
   AND weights valid AND `match_prozent >= matching_einstellung.wert` for key `mindestscore`
   (default 50.00, no longer a constant in the view). Procedures and output read
   only from here – never duplicate these rules elsewhere. Built directly on top of
   `matching_vorschlaege_alle` (same file), which applies every filter above *except* the
   mindestscore comparison – the only view/table that may apply a *different* threshold than
   the stored one (e.g. a "what-if" preview UI) reads from `matching_vorschlaege_alle` and adds
   its own `match_prozent >= <value>`, instead of duplicating the other predicates.

Special need IDs used in logic (`beduerfnis.id`): `1` medication -> medical need,
`2` secured balcony -> balcony check, `4` training -> training check. Every need of an animal
must be confirmed by the adopter (`interessent_beduerfnis.bestaetigt = 1`), otherwise
`pruefung_offen`; `bestaetigt = 0` -> `ausgeschlossen`.

## 4a. Location model and detection ([02_orte_anlegen.sql](../paws_and_match/01_grundlage/02_orte_anlegen.sql))

- `bundesland` (id = official Laenderschluessel) -> `ort` (AGS, `aktiv` flag) -> `bezirk`
  (smallest selectable unit; Berlin: id/schluessel = Bezirksnummer 1-12) + `bezirk_alias`
  (92 rows: Ortsteile not named like their district + former districts Hohenschoenhausen,
  Treptow; together with district names all 96 Ortsteile resolve). `suchname` is filled by triggers via `fn_text_normalisieren`;
  `UNIQUE (ort_id, suchname)` blocks duplicate spellings.
- `standort.ort_id` identifies the municipality; `standort.bezirk_id` may be NULL for
  foster networks; `interessent.bezirk_id` is required while `aktiv = 1` (anonymised profiles: NULL).
  Matching category Naehe uses distance, with an explicit preferred-location bonus.
- Dropdown: view `bezirk_auswahl` (only `ort.aktiv = 1`, currently Berlin and seeded Brandenburg municipalities).
- `suchzone` groups Berlin, Berliner Umland, and further Brandenburg. Active adopter preferences
  `max_suchzone_id` and `max_entfernung_km` are hard matching limits; distances use `fn_entfernung_km`
  and district centroids for the adopter, never their home address.
- Free text: `fn_bezirk_id(text, ort_id_or_NULL)` = normalise (lower, umlauts, strip non
  a-z0-9, leading "bezirk") -> exact match in view `bezirk_suchbegriff` (names, aliases, with
  town name as prefix/suffix) -> Levenshtein fallback (max distance 1 for 4-5 chars, 2 for >= 6,
  best match must be unique) -> else NULL. `fn_bezirk_id_pflicht(text)` raises SQLSTATE 45000.
- Germany later: insert `ort` (+ AGS) and `bezirk` rows, set `aktiv = 1`; towns without
  districts get one `bezirk` named like the town. Pass `ort_id` to avoid ambiguity.

## 5. Business invariants (do not break)

- Placement only via `sp_vermitteln` (trigger `trg_vermittlung_pruefen` blocks direct inserts).
  It locks tier then application (same order as `trg_bewerbung_pruefen`), checks employee
  belongs to the animal's location, adopter active, statuses; sets `vermittelt`, marks
  application `angenommen`, auto-rejects competing open applications with a note. It refuses
  if the animal is reserved for a *different* application. Since P6-5a it additionally requires a
  `termin` for the same application with `art IN ('gespraech', 'kennenlernen')` and
  `status = 'bestaetigt'` (target flow: application -> review -> appointment proposal ->
  conversation/meet-and-greet -> decision -> placement; status changes go through
  `sp_termin_status_setzen`). Since P6-7b it also idempotently inserts exactly one
  `nachkontrolle` appointment (`termin.zeitpunkt` = placement date +
  `einstellung.nachkontrolle_tage`, default 365) and one `benachrichtigung` row for the adopter.
- Applications only for available animals and active adopters (`trg_bewerbung_pruefen`).
- `tier.status = 'reserviert'` requires `reserviert_fuer_bewerbung_id` (CHECK
  `ck_tier_reservierung`) and that application must belong to this animal and still be running
  (`offen`/`in_pruefung`/`angenommen`, trigger `trg_tier_reservierung`). Set it via
  `sp_reservieren(bewerbung, mitarbeiter)` / `sp_reservierung_aufheben(tier, mitarbeiter)`.
  `sp_vermitteln` and `sp_vermittlung_beenden` reserve the animal as an intermediate step so
  their triggers can tell "procedure is running" from "somebody edited the table".
- Ending a placement only via `sp_vermittlung_beenden(vermittlung, mitarbeiter, grund, notiz)`
  (`grund` in `rueckgabe`/`verstorben`/`sonstiges`; `ck_vermittlung_beendigung` ties
  `beendigungsgrund` to `beendet_am`). `rueckgabe` -> animal `verfuegbar` again, otherwise
  `nicht_vermittelbar`. Reopening a finished placement is blocked
  (`trg_vermittlung_beenden_pruefen`).
- At most one *active* placement per animal (generated column `aktives_tier` + UNIQUE); after
  `beendet_am` is set the column goes NULL, so the same animal can be placed again.
- History tables (`bewerbung`, `termin`, `vermittlung`) have **no** cascade; profile/junction
  tables cascade on delete of `tier`/`interessent`.
- Deleting an adopter: `sp_interessent_loeschen(id, @out)` -> `'geloescht'` (no history) or
  `'anonymisiert'` (history kept, personal data nulled, open applications withdrawn).
- Weights: one row per `matching_kategorie` entry (currently 11), each > 0, sum = 100
  (checked in views and procedures). `matching_einstellung` must contain key `mindestscore`.
- `einstellung` (generic `schluessel`/`wert`/`beschreibung`, like `matching_einstellung` but
  `wert INT` and no 0-100 range, since values here are plain counts such as days) must contain
  key `nachkontrolle_tage` (default 365) - read by `sp_vermitteln` for the automatic follow-up
  appointment (see above).
- `benachrichtigung` is an append-only event log for adopters (AP15), not a status mirror: each
  row is one already-worded German sentence (`nachricht`), written once by the triggering
  procedure/trigger (`sp_vermitteln`, `trg_bewerbung_benachrichtigen`,
  `trg_termin_benachrichtigen`, ...), optionally tied to a `bewerbung_id`. Idempotency is the
  writer's responsibility (the surrounding business-rule/state-machine check already prevents a
  second write), not enforced by a schema constraint.

## 6. Tests and their expectations

- [01_orts_tests.sql](../paws_and_match/07_tests/01_orts_tests.sql) (62 tests),
  [02_matching_tests.sql](../paws_and_match/07_tests/02_matching_tests.sql) (56 tests) and
  [03_prozedur_tests.sql](../paws_and_match/07_tests/03_prozedur_tests.sql) (114 tests, up from 88
  after P6-5/P6-7: reservation/placement flow changes, `sp_termin_status_setzen`,
  `sp_vermitteln`'s new appointment precondition, automatic follow-up appointment and
  notifications).
- Pattern: results go into a `TEMPORARY ... ENGINE = MEMORY` table (survives `ROLLBACK`);
  scenario changes run in `START TRANSACTION ... ROLLBACK`; expected errors are captured by
  helper `test_erwarte_fehler(name, sql, message_substring)` via `PREPARE/EXECUTE` and a
  `CONTINUE HANDLER`. Fixtures use IDs `>= 9001` and are removed; a fingerprint asserts the
  demo data is unchanged. Final row: `ALLE ... TESTS BESTANDEN`.
- `sp_reservieren`, `sp_reservierung_aufheben`, `sp_vermitteln`, `sp_vermittlung_beenden` and
  `sp_interessent_loeschen` COMMIT internally – never call them inside a
  test transaction you want to roll back; use fixtures instead.
- Tests assert concrete demo results. **If you change demo data or formulas, update tests:**
  - scores: adopter 1/animal 1 = 95.3, adopter 17/animal 16 = 83.0, adopter 17/animal 8 is excluded,
    boundary scenario = 63.3, without character wishes = 81.0 (coverage 96.0)
  - category spot checks: Gesundheit animal 16/adopter 17 = 1, animal 1/adopter 20 = 0,
    animal 1/adopter 16 = 0.5; Alltagsrhythmus animal 17/adopter 20 = 1, animal 20/adopter 20 = 0.625
  - suggestions adopter 17 in rank order = `6,11,16`; animal 16 -> `17`; with animal 16
    reserved, adopter 17 gets `6,11`. **Stale since the Phase 5 demo-data expansion (see 8c):**
    several of the 80 new animals also pass adopter 17's hard criteria (adopter 17 is
    Berlin-only via `max_suchzone_id`); the two `03_prozedur_tests.sql` lines asserting this
    exact list need to be recomputed against a real install before they can pass again. `animal
    16 -> 17` stays valid (no new adopters were added).
  - Geographic preferences are active for demo adopters 17 and 18; matching test assertions
    cover the zone and radius boundaries.
  - age-based sub-score uses `CURDATE()`; demo age wishes are wide so results stay stable.
  - demo districts are given in varied spellings and must resolve: profiles 7/9/13/16/19 ->
    Pankow/Neukoelln/Spandau/Mitte/Neukoelln; 12 Berlin districts, 16 Bundeslaender.
- ID gaps after deleted rows (test leftovers or manual trying-out) are expected and not
  backfilled; `AUTO_INCREMENT` just ends up at `MAX(id)+1`. Run `scripts/reset_demo.sh`
  once before a deployment/demo to clear test leftovers and AUTO_INCREMENT drift.

## 7. Running locally (Windows, as used in this project)

A portable MySQL 8.4.13 lives in `%LOCALAPPDATA%\paws_mysql_test` (not in the repo):
`my.ini` = port 3399, bind 127.0.0.1, root without password (local test only).

```powershell
# start server (keep running in its own terminal)
& "$env:LOCALAPPDATA\paws_mysql_test\mysql-8.4.13-winx64\bin\mysqld.exe" --defaults-file="$env:LOCALAPPDATA\paws_mysql_test\my.ini" --console
# run one script (cmd redirect avoids PowerShell quoting/encoding problems)
$m = "$env:LOCALAPPDATA\paws_mysql_test\mysql-8.4.13-winx64\bin\mysql.exe"
cmd /c "`"$m`" -uroot -h127.0.0.1 -P3399 --default-character-set=utf8mb4 --table < `"paws_and_match\07_tests\02_matching_tests.sql`""
```

Gotchas: PowerShell execution policy blocks `.ps1` files (define functions inline, do not
bypass the policy); `mysql -e "..."` gets mangled by PowerShell 5.1 quoting – use files.
If the folder is missing: download the MySQL 8.4 ZIP from dev.mysql.com, verify MD5,
`mysqld --initialize-insecure`, start as above.

Full verification = run all 21 files in README order on the server, twice in a row
(idempotency), then the three test files again (re-run safety). Expect zero `ERROR` lines.

## 8. Change log (2026-11-22)

Starting point: `e5aa3a3` (= `origin/MatchingErweiterungen`). The old monolithic script
`context/Paws and Match.sql` from `93e2c84` was replaced by the numbered files in
`paws_and_match/`. The changes below were committed on top of `e5aa3a3` and `main` was
fast-forwarded to it; `origin/MatchingErweiterungen` still points to `e5aa3a3`.

Analysis found (all fixed and verified on MySQL 8.4.13):

| # | Problem | Fix |
|---|---|---|
| 1 | Commit `4621909` deleted all 17 base tables from `02_tabellen_anlegen.sql` (plus `DELIMITER $$` and `trg_bewerbung_pruefen`) – install failed at script 2 | Restored tables + trigger + delimiter |
| 2 | `sp_vermitteln` left competing applications open, no employee/location or active check, unused variable | Rewritten (checks, lock order, auto-reject with note) |
| 3 | View `matching_zusatzpruefung` duplicated logic and was unused | Removed; `kleintiere_ok` moved to `02_profil_ergaenzungen/01_tierprofile_ergaenzen.sql` |
| 4 | Training criterion returned `pruefung_offen` even when adopter was willing | Fixed CASE |
| 5 | 6 of 9 score categories were just copies of "geeignet" (binary) | Graded per-category formulas |
| 6 | Score used artificial base `70 + points` (min ~41 %) | Removed; score = weighted sum |
| 7 | Coverage only measured presence; implausible values possible | CHECKs for booleans, e-mail, 24-h rule; missing data = 0 points |
| 8 | Scripts not repeatable (duplicate keys) | `DROP DATABASE` in step 1, `CREATE OR REPLACE VIEW` |
| 9 | Demo data left all new profile fields empty -> every pair `pruefung_offen`, **zero suggestions** | Demo data completed with deliberate positive/negative cases |
| 10 | Suggestion rules duplicated in 2 procedures + output + tests | New view `matching_vorschlaege` as single source; procedures simplified (no session-variable juggling) |
| 11 | Tests were manual (no assertions, error cases commented out) | Self-asserting tests incl. negative cases, fixtures, fingerprint |
| 12 | No deletion strategy | Cascades on dependent tables, history protected, `sp_interessent_loeschen` |
| 13 | Weight sum not validated | Must be exactly 100 (views + procedures) |
| 14 | `06_ausgabe` could truncate reasons (GROUP_CONCAT 1024) | Sets `group_concat_max_len` |

File moves: `04_matching/02_matching_entscheidung.sql -> 01_...`, `03_matching_score.sql -> 02_...`,
`07_tests/02_vorschlagsprozeduren_tests.sql -> 02_prozedur_tests.sql`; deleted
`04_matching/01_matching_voraussetzungen.sql`; new `04_matching/03_matching_vorschlaege.sql`,
`05_prozeduren/03_interessent_loeschen.sql`.

Follow-up (location model, requested to prepare real data imports):

| # | Problem | Fix |
|---|---|---|
| 15 | `bezirk` was free text: spelling variants (umlaut vs `oe`, typos like "Neukoeln") break Naehe and imports | Lookup tables `bundesland`/`ort`/`bezirk`/`bezirk_alias`, FKs from `standort`/`interessent`, dropdown view |
| 16 | No way to map external free text to districts | `fn_text_normalisieren`, `fn_levenshtein`, `fn_bezirk_id`, `fn_bezirk_id_pflicht`; demo data uses varied spellings |
| 17 | DB collation `utf8mb4_unicode_ci` clashed with client default in function comparisons | DB collation `utf8mb4_0900_ai_ci` |

File moves: `01_grundlage/02_tabellen_anlegen.sql -> 03_...`, `03_stammdaten_anlegen.sql -> 04_...`;
new `01_grundlage/02_orte_anlegen.sql`, `07_tests/03_orts_tests.sql`.

Cleanup (numbering follows build order, comments/docs reworded in plain language):
- `sp_vermitteln` moved from `01_grundlage/03_tabellen_anlegen.sql` to `05_prozeduren/03_vermitteln.sql`
- `05_prozeduren`: `01_tier_vorschlaege -> 01_vorschlaege_fuer_interessent`,
  `02_interessenten_vorschlaege -> 02_vorschlaege_fuer_tier`, `03_interessent_loeschen -> 04_...`
- `07_tests`: `03_orts_tests -> 01_...`, `01_matching_tests -> 02_...`, `02_prozedur_tests -> 03_...`
- every SQL file starts with a one-line description comment; README files have no emojis

## 8a. Change log (2026-11-25): four gaps from section 9 closed

| # | Gap | Implementation |
|---|---|---|
| 18 | Minimum score 50 was a constant in `matching_vorschlaege` | New table `matching_einstellung` (key/value + `ck_matching_einstellung_wert` 0-100), seeded with `mindestscore = 50.00`. View and both suggestion procedures read it; `06_ausgabe` prints the configured value. |
| 19 | Status `reserviert` was not linked to an application | New column `tier.reserviert_fuer_bewerbung_id` + `fk_tier_reservierung` (added by `ALTER TABLE` after `bewerbung` exists, because the FKs are circular), `ck_tier_reservierung`, trigger `trg_tier_reservierung`, procedures `sp_reservieren` / `sp_reservierung_aufheben`. `trg_vermittlung_pruefen` now also demands the reservation matches the application. |
| 20 | No flow for ending a placement | `vermittlung.beendigungsgrund` ENUM + `ck_vermittlung_beendigung`, procedure `sp_vermittlung_beenden`, trigger `trg_vermittlung_beenden_pruefen`. `rueckgabe` returns the animal to `verfuegbar` and frees `aktives_tier`, so it can be placed again. |
| 21 | `tier_gesundheit` and `arbeitsmodell_id` were stored but unused | New score categories `Gesundheit` (7) and `Alltagsrhythmus` (5); `gesundheitsmerkmal.belastend` and `arbeitsmodell.anwesenheit` added so the data says what it means. All weights rebalanced to keep the sum at 100, every expected score recomputed. |

Also added: table `matching_kategorie` as the catalogue of score categories, so neither views
nor procedures contain the number of categories as a literal. Demo data got 7 `tier_gesundheit`
rows (one deliberately unconfirmed, on animal 19, to prove unconfirmed findings do not count).
`05_prozeduren` was renumbered to build order (03/04 reservation, 05 placement, 06 ending,
07 deletion); `paws_and_match/README.md` now lists 21 files.

Deliberately **not** added to the score: `tier_rasse` (describes an animal, it is not a
requirement), `wohnform` and `haushaltsgroesse` (already covered by `wohnflaeche`, `garten`
and `kinder`).

## 8b. Change log (2026-11-25): organization directory and geographic matching

- Seeded a sourced, deduplicated directory of Berlin/Brandenburg shelter and rescue-organization
  records. Public organization email/website and listing source/date/status are kept separately;
  private foster addresses and individual contact emails are omitted. Animal and adopter profiles
  remain fictional. Facility capacities are illustrative demo values.
- Added `suchzone`, `ort.suchzone_id`, municipality `standort.ort_id`, facility types, address and
  coordinate fields, and source/status fields. Brandenburg AGS values are NULL until verified from
  the official register; source page links are listed in root README.
- Added district centroids and `fn_entfernung_km`. Optional adopter filters `max_suchzone_id` and
  `max_entfernung_km` are hard matching criteria; unknown distance is `pruefung_offen`. `Naehe`
  uses distance, while explicit preferred locations retain the full bonus.
- Added a README source register for all accessed webpages and Nominatim queries, including failed
  or misdirected lookups. Nominatim/OSM coordinates are attributed under ODbL 1.0.
- Updated location/matching tests and the output views to show distance and geographic exclusions.

## 8c. Change log (2026-11-26): Phase 5 breed catalogue and demo-data expansion

- `tier_rasse` was architecturally correct but empty (no `INSERT` anywhere). Seeded 50 rows across
  the five animal types in active use (dog/cat/rabbit/guinea pig/bird), one `Mischling` entry per
  type plus 8-11 common breeds/species each. Still deliberately not used by matching (see 8a/9);
  an animal whose real breed is not in the catalogue keeps using the existing free-text
  `tier.beschreibung` field (no new column added - decision, not an oversight).
- `charakter`/`beduerfnis`/`gesundheitsmerkmal` catalogues were checked against the broader animal
  mix and found sufficient (7/8/7 entries); not extended, to avoid an unneeded taxonomy.
- `03_demo_daten/01_demo_profile.sql` grew from 20 to 100 animals (20 per animal type, IDs 21-100,
  continuing past the original 20 - QA's fixture range starting at 9001 is untouched), spread
  across most of the 33 seeded locations instead of only the first five. Five more
  `mitarbeiter` demo accounts (IDs 6-10, pattern `Demo-Team N`) were added so the newly used
  locations are also reachable as "own location" for the location-authorization trigger
  (P0.2), not only via the admin bypass. No existing row (IDs 1-20, adopters, catalogues) was
  changed.
- Four of the new animals (21, 37, 53, 69/70) are deliberately constructed demonstration pairs for
  the four outcome classes (very good match, medium match, boundary case, explainable hard
  exclusion); see `team/tasks.md` P5.3 for the exact adopter/animal pairs and expected results.
- **Known consequence, not a bug:** adopter 17 is Berlin-only (`max_suchzone_id`) and several of
  the new dogs/rabbits placed in Berlin also pass adopter 17's hard criteria. The two
  `03_prozedur_tests.sql` assertions hard-coding adopter 17's suggestion list as `6,11,16` (and the
  post-reservation `6,11`) will need to be recomputed against a real install; this is an expected
  result of a larger, more realistic dataset, not a matching regression (see section 6).

## 8d. Change log (2026-11-28): breed-catalogue merge fix, reptiles/fish, appointment flow, follow-ups, notifications

Follows the new, separate brief `context/CLAUDE_CODE_PRIORITAETEN.md herunterladen.md` (AP1-16);
see that file and `team/tasks.md` phase "P6" for the full scope. DB-relevant changes only:

- `tier_rasse` extended with reptile/fish entries (IDs 51-54/55-58, after the existing 50-row
  catalogue from 8c) - `tierart` now has two previously-unused types (`Reptil`/`Fisch`) with demo
  animals. `tier.rasse_id` is now `NOT NULL` (was nullable); every animal, including IDs 1-20, has
  a catalogue-matching breed.
- `gesundheitsmerkmal` gained `gilt_fuer_tierart_id` (nullable FK to `tierart`; NULL = shown for
  every type, as before) plus two reptile/fish-only entries (`Haeutungsprobleme`,
  `Wasserqualitaet-Empfindlichkeit`) - display-only grouping for the UI, no matching-relevance
  change (`belastend` from 8a/earlier is unaffected).
- `tier.status` gained `'verstorben'`, distinct from `'nicht_vermittelbar'` (pre-placement hold) and
  `'geloescht'` (administrative archive): `sp_vermittlung_beenden` sets it on `beendigungsgrund =
  'verstorben'`. `matching_vorschlaege`'s existing `status = 'verfuegbar'` filter excludes it from
  matching/discovery automatically, no view change needed.
- `03_demo_daten/01_demo_profile.sql` grew from 100 to 116 animals (IDs 101-116: 8 reptiles, 8
  fish, spread across existing locations). **Merge-fix:** after merging this phase with the
  already-tested `feature/sql-tests-update` branch, 16 of the original 20 "Bestand" animals (IDs
  2-20, those using a generic/"Mischling" breed) still pointed at breed IDs from an earlier,
  smaller 27-row catalogue draft and no longer matched their own `tierart_id` under the merged
  58-row catalogue, which `fk_tier_rasse` (a composite FK) silently allowed to slip through this
  specific session's edits until a real install caught it (`ERROR 1452`). Fixed by repointing
  those 16 rows at the correct species-specific catalogue entries - a data-only fix, not a
  schema/formula change. A related install-only issue was hit while making the *new* IDs 21-100
  batch (from the merged branch, which fills `rasse_id` via `UPDATE` *after* the `INSERT`) compatible
  with the now-`NOT NULL` column: MySQL refuses a plain `MODIFY COLUMN` that changes nullability
  on a column covered by a composite FK (`ERROR 1832`) regardless of `ALGORITHM`; worked around
  with `DROP FOREIGN KEY` / `MODIFY COLUMN` / `ADD CONSTRAINT` bracketing just that one block.
- `termin` gained `status ENUM('vorgeschlagen', 'bestaetigt', 'abgesagt', 'storniert')` (default
  `vorgeschlagen`) and a new procedure `sp_termin_status_setzen` (09) drives its transitions.
  `sp_vermitteln` now additionally requires a `bestaetigt` `gespraech`/`kennenlernen` appointment
  for the same application before it will place the animal (see section 5).
- New table `einstellung` (generic key/value settings, modelled on `matching_einstellung` but
  `wert INT` and no 0-100 range) with `nachkontrolle_tage = 365`; `sp_vermitteln` reads it to
  create exactly one `nachkontrolle` appointment per placement.
- New table `benachrichtigung` (append-only adopter notification log, not a status mirror) written
  by `sp_vermitteln` and the new triggers `trg_bewerbung_benachrichtigen` /
  `trg_termin_benachrichtigen`; see section 5 for the schema and idempotency note.
- `tier.reserviert_fuer_bewerbung_id` (+ `ck_tier_reservierung`) is new: `sp_reservieren`/
  `sp_reservierung_aufheben` (03/04, replacing the old combined `sp_vermitteln`-only reservation
  behaviour) and `trg_tier_reservierung` enforce that `reserviert` always names the application
  holding it.
- Object counts and `03_prozedur_tests.sql`'s test count were updated in sections 3 and 6
  accordingly (38 tables / 9 procedures / 13 triggers; 114 procedure tests).

## 8e. Change log (2026-11-29): demo animal photos (P6-1 point 3, now implemented)

- `tier.foto_url` (previously `NULL` on all 116 demo animals) is now populated for 25 of them,
  using the AI-generated sample images delivered for this project (`context/*.webp`). Breed
  catalogue (`tier_rasse`) and/or `tier.beschreibung` were matched against each image name;
  only unambiguous, defensible matches were used (strict 1:1, no animal gets two photos). The
  remaining 34 images had no matching catalogue breed/description (several catalogue breeds -
  e.g. Jack Russell Terrier, Europaeisch Kurzhaar, Perserkatze, Hermelin, Sheltie, Texel,
  Zebrafink, Agapornis - turned out to be unused by any of the 116 demo animals) and were left
  unassigned rather than forced onto a loosely related animal; see `team/tasks.md` P8-2 for the
  full assignment/non-assignment table. Added via appended `UPDATE` statements at the end of
  `03_demo_daten/01_demo_profile.sql`, not by rewriting the existing `INSERT` tuples.
- New local URL scheme for these images: `/app/static/tierfotos/<slug>.webp`, served by
  Streamlit's own static-file serving (`server.enableStaticServing = true` in
  `.streamlit/config.toml`, files under `ui/static/tierfotos/`), not an external hotlink.
  `ui/bausteine.py`'s `foto_url_gueltig()` was extended to accept this one fixed local prefix in
  addition to `http(s)://` URLs (still anchored, still requires a known image extension, no `..`
  or extra `/` in the filename - closes the stored-XSS gap on `foto_url` noted in
  `team/roadmap.md` without weakening it for this new case).
- Since every currently stored photo is AI-generated, `tier_kopf()` shows a fixed "KI-generiertes
  Bild" badge next to any displayed photo (not a new DB column/flag - would need one only if a
  real, non-AI photo were ever added).

## 8f. Change log (2026-11-29): `tier_bild` table replaces `tier.foto_url`, photo coverage 25 -> 58/116

Supersedes/extends 8e (not a correction of it - the 8e state was deliberately incremental, see
`docs/image-management-plan.md`, Product Owner approval 2026-11-29).

- New table `tier_bild` (`01_grundlage/03_tabellen_anlegen.sql`) replaces the single
  `tier.foto_url` column, which is dropped (`ALTER TABLE tier DROP COLUMN foto_url`, end of
  `03_demo_daten/01_demo_profile.sql`, after the data migration below). Columns:
  `speicher_schluessel` (storage key, not a full URL - format `<tierart-folder>/<slug>.<ext>`,
  folders `hund/katze/kaninchen/meerschwein/vogel/reptil/fisch`), `content_type`,
  `groesse_bytes`, `ist_ki_generiert`, `hochgeladen_von` (nullable FK to `mitarbeiter`, `NULL`
  for seed data), `hochgeladen_am`. `tier_id` stays `UNIQUE` (still at most one photo per
  animal), but unlike 8e's strict 1:1 photo rule, the same image file (`speicher_schluessel`)
  may now be reused across several animals of the same breed/species - no uniqueness
  constraint on that column. **Consequence for the storage layer (Frontend Engineer,
  `bildspeicher.py`):** because several `tier_bild` rows can point at the same physical file,
  deleting/replacing one animal's photo must not blindly delete that file from storage - check
  first whether another `tier_bild` row still references the same `speicher_schluessel`
  (`SELECT EXISTS(SELECT 1 FROM tier_bild WHERE speicher_schluessel = ...)`) before the physical
  delete. Already implemented this way in `ui/bildspeicher.py` (P9-3). New triggers
  `trg_tier_bild_standort_pruefen_insert/_update/_delete`
  (Backend Engineer) mirror the existing `trg_tier_standort_pruefen_*` location-permission
  pattern for the new table.
- Breed catalogue (`tier_rasse`) extended from 58 to 73 rows (ids 59-73,
  `02_profil_ergaenzungen/01_tierprofile_ergaenzen.sql`): 6 reptile breeds (Gruener Leguan,
  Kornnatter, Koenigspython, Regenbogenboa, Kronengecko, Jemenchamaeleon), 6 fish species
  (Neonsalmler, Panzerwels, Platy, Zebra-Harnischwels, Skalar/Segelflossler, Zwergbuntbarsch),
  Birma-Katze, and 2 bird species (Katharinasittich, Bourkesittich) - a moderate, Product
  Owner-approved extension specifically to make previously unused demo photos assignable.
- Photo coverage rose from 25/116 (8e) to 58/116 (50%): the 25 existing P8-2 assignments were
  migrated into `tier_bild` unchanged, plus 33 of the 34 remaining images in `context/*.webp`
  were newly assigned (only `Kornnatter.webp` stays unassigned, for lack of a 9th reptile demo
  animal). Reached by (a) the now-allowed image reuse above, (b) the catalogue extension, and
  (c) re-pointing some filler animals' `rasse_id` to match an available photo (and adjusting
  `beschreibung` where that changes the depicted breed - visible traits only, e.g. breed/
  species/coat colour; character, health and experience fields are untouched, not inferable
  from a photo). None of the test-critical animal IDs (`team/decisions.md`/`team/tasks.md`,
  photo-coverage task) had their `rasse_id`/name/attributes changed; the 6 of them that already
  had an 8e photo (16, 21, 26, 37, 60, 61) were migrated as-is.
- `ui/bausteine.py`'s `foto_url_gueltig()`/local-prefix validation and the "KI-generiertes Bild"
  badge (8e) are superseded by the Frontend Engineer's `bildspeicher.py` abstraction and
  `tier_bild.ist_ki_generiert`-driven badge (see `docs/image-management-plan.md` Abschnitt 5).

## 8g. Change log (2026-11-30): tierart-specific weight/age plausibility check

Follows `docs/bericht-ids-rassen-plausibilitaet.md` section 4 (Product Owner-approved analysis,
branch `fix/ids-rassen-plausibilitaet`). Before this, `tier.gewicht_kg` only had
`ck_tier_gewicht CHECK (gewicht_kg > 0)` (no upper bound) and `tier.geburtsdatum` had no
constraint at all - a 200 kg fish or a 90-year-old bird would not have been rejected.

- New table `tierart_grenzwert(tierart_id INT PRIMARY KEY REFERENCES tierart(id),
  max_gewicht_kg DECIMAL(6,2), max_alter_jahre INT)`, with two new `CHECK`s
  (`ck_tierart_grenzwert_gewicht`/`_alter`, both `> 0`)
  (`02_profil_ergaenzungen/03_tierart_grenzwerte_anlegen.sql`, new step, after the two existing
  profile-extension files and before `03_demo_daten` - placed here rather than in
  `01_grundlage/03_tabellen_anlegen.sql` because `01_grundlage` runs before `02_profil_ergaenzungen`
  and the trigger below needs `tierart_grenzwert` to already exist). CHECK constraints cannot read
  another table, so a belated upper bound on `gewicht_kg` alone would not have been enough for a
  per-species limit - this needed a trigger either way, same reasoning as
  `trg_tier_standort_pruefen_insert`/`_update`.
- New trigger pair `trg_tier_gewicht_alter_pruefen_insert`/`_update` on `tier` (same file): checks
  `gewicht_kg`/`geburtsdatum` only when set (both stay optional, not made `NOT NULL`) against the
  row in `tierart_grenzwert` for `tierart_id`; `geburtsdatum` in the future is rejected regardless
  of species. Exactly at the limit is valid, one unit above is rejected (`>`, not `>=`). If a
  `tierart_id` has no row in `tierart_grenzwert` (not currently possible, all 7 types are seeded),
  the trigger fails open for that one check rather than blocking the insert/update - a deliberate
  difference from the fail-closed location trigger, because this is a plausibility check, not an
  authorization check.
- Seed values (provisional, team confirmation pending - see `team/decisions.md`): Hund 100 kg/30 J.,
  Katze 15/30, Kaninchen 12/15, Meerschweinchen 5/12, Vogel 5/90, Reptil 60/100, Fisch 25/50.
  Meerschweinchen was raised from the originally proposed 3 kg to 5 kg after a live test run
  found three "Bestand" demo animals (IDs 4/9/14) using a generic `gewicht_kg=5` placeholder
  shared across all five species in that batch - per the task's own rule, a demo-data/limit
  conflict is resolved by adjusting the limit, not the demo data, so the limit was raised and
  `03_demo_daten/01_demo_profile.sql` stayed untouched. All 116 demo animals pass comfortably
  against the limits above.
- Out of scope for this change (handed to other roles/Product Owner per the same report): the UI's
  flat 200 kg / since-1990 bounds (Frontend Engineer, needs a per-tierart query), the breed-dropdown
  form-filtering bug and the AUTO_INCREMENT test-fixture drift (both unrelated findings from the
  same analysis).

## 9. Known gaps / ideas (not implemented, ask before doing)

- Stored but not used by matching: `tier_rasse` (73 catalogue rows since 8c/8d/8f, seeded on
  all 116 demo animals, purely descriptive), `interessent.erfahrung` (general experience),
  `wohnform_id`, `haushaltsgroesse`, `gewicht_kg`. For `tier_rasse`/`wohnform`/
  `haushaltsgroesse` this is a decision, not an oversight (see 8a).
- `tier_bild` is likewise not matching-relevant (purely descriptive, same as above) but is no
  longer unused: since 8f, 58 of 116 demo animals have a row in it, pointing at an AI-generated
  demo photo (see 8f). `tier.foto_url` (8e) no longer exists, dropped in favour of this table.
- Garden and stairs are only hard criteria (no score contribution).
- `matching_einstellung` holds only `mindestscore`; other magic numbers (the 0.5 reserve base,
  the 8 h reference in `Alltagsrhythmus`, the Levenshtein thresholds) are still in the SQL.
- `sp_reservieren` does not expire reservations; nothing releases a stale `reserviert`.
- Compatibility with MySQL 8.0.16-8.3 not tested (only 8.4.13).
- Performance: views CROSS JOIN all animals x adopters – fine for demo size, not for large data.
- The Berlin/Brandenburg organization directory remains a research snapshot marked `zu_pruefen`;
  verify entries against each primary organization website before any operational use. Official
  AGS values are still missing for Brandenburg places and are not fabricated.
- District and municipality centroids are approximate, and many facility-specific coordinates
  remain NULL. For strict radius filters those records correctly produce `pruefung_offen`.
- The zone selector and distance limit are available in the Streamlit questionnaire; distance
  is currently an optional select box rather than a slider.
- `ort.aktiv` controls dropdown and detection but is not enforced on FKs; fuzzy detection scans
  all active candidates (pass `ort_id` once many towns are loaded).

## 10. Rules for contributors

1. Read the relevant SQL file before editing; the SQL is the source of truth, docs follow.
2. Keep the matching pipeline layering (decision -> criteria -> score -> suggestions).
3. After any change: full reinstall + all four test files (`07_tests/01`-`04`) must end with
   `... BESTANDEN`.
4. Update `README.md` (human) and this file when behaviour, tables or numbers change.
5. Never commit, push, rewrite history or drop non-test databases without user approval.
