#!/usr/bin/env bash
# Wird von der offiziellen mysql-Imageentrypoint automatisch beim allerersten Start
# ausgefuehrt (docker-entrypoint-initdb.d, siehe docker-compose.yml). Spielt die
# nummerierte SQL-Installationsreihenfolge aus README.md Abschnitt 3 ein - identische
# Ordnerliste wie in scripts/reset_demo.sh, damit beide Wege nicht auseinanderlaufen.
# 07_tests wird bewusst ausgelassen (Testkampagne, nicht Teil der Demo-Installation).
set -euo pipefail

SQL_WURZEL="/docker-entrypoint-initdb.d/sql"
MYSQL=(mysql -uroot -p"${MYSQL_ROOT_PASSWORD}")

ORDNER=(
  "01_grundlage"
  "02_profil_ergaenzungen"
  "03_demo_daten"
  "04_matching"
  "05_prozeduren"
  "06_ausgabe"
)

for ordner in "${ORDNER[@]}"; do
  for datei in "$SQL_WURZEL"/"$ordner"/*.sql; do
    [ -e "$datei" ] || continue
    # 00_datenbank_zuruecksetzen.sql (DROP DATABASE) ist bewusst nie Teil einer
    # automatischen Installation, auch hier nicht (Konsistenz mit der im Code
    # dokumentierten Invariante), obwohl das Datenverzeichnis beim allerersten
    # Compose-Start ohnehin leer ist.
    [ "$(basename "$datei")" = "00_datenbank_zuruecksetzen.sql" ] && continue
    echo "== $datei =="
    "${MYSQL[@]}" < "$datei"
  done
done

# Nur die normale, automatisch geseedete Oberflaechen-Installation (Mitarbeiterkonten +
# lokales Admin-Demokonto, wie bei der lokalen/Praesentations-Installation, siehe README.md
# Abschnitt 3) - NICHT per Ordner-Glob, weil 08_oberflaeche seit P0-1/P0-3
# (docs/architecture-review.md) auch 03_anwendungsbenutzer_anlegen.sql enthaelt: legt einen
# MySQL-Benutzer auf Serverebene an und ist ausdruecklich nie Teil einer automatischen
# Installation (gleiches Muster wie .github/workflows/ci-cd.yml).
for datei in "$SQL_WURZEL"/08_oberflaeche/0[12]_*.sql; do
  [ -e "$datei" ] || continue
  echo "== $datei =="
  "${MYSQL[@]}" < "$datei"
done
