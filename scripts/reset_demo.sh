#!/usr/bin/env bash
# Komplette Demo-Neuinstallation vor Abgabe/Demo, um Testreste und AUTO_INCREMENT-Drift zu beseitigen.
set -euo pipefail

REPO_WURZEL="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_WURZEL"

# Verbindungsdaten wie ui/.env (nicht hartkodieren) - per Env-Variable ueberschreibbar.
ENV_DATEI="$REPO_WURZEL/ui/.env"
if [ -f "$ENV_DATEI" ]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_DATEI"
  set +a
fi

PAWS_DB_HOST="${PAWS_DB_HOST:-127.0.0.1}"
PAWS_DB_PORT="${PAWS_DB_PORT:-3399}"
PAWS_DB_USER="${PAWS_DB_USER:-root}"
PAWS_DB_PASSWORD="${PAWS_DB_PASSWORD:-}"
PAWS_DB_NAME="${PAWS_DB_NAME:-paws_match}"

# mysql-Client finden: Env-Override, PATH, oder die portable Testinstanz aus context/ENTWICKLUNG.md Abschnitt 7.
if [ -n "${MYSQL_BIN:-}" ]; then
  MYSQL="$MYSQL_BIN"
elif command -v mysql >/dev/null 2>&1; then
  MYSQL="$(command -v mysql)"
elif [ -n "${LOCALAPPDATA:-}" ] && [ -x "$LOCALAPPDATA/paws_mysql_test/mysql-8.4.13-winx64/bin/mysql.exe" ]; then
  MYSQL="$LOCALAPPDATA/paws_mysql_test/mysql-8.4.13-winx64/bin/mysql.exe"
else
  echo "Kein mysql-Client gefunden (MYSQL_BIN setzen, auf PATH legen, oder portable Testinstanz installieren)." >&2
  exit 1
fi

MYSQL_ARGS=(-u"$PAWS_DB_USER" -h"$PAWS_DB_HOST" -P"$PAWS_DB_PORT" --default-character-set=utf8mb4)
if [ -n "$PAWS_DB_PASSWORD" ]; then
  MYSQL_ARGS+=(-p"$PAWS_DB_PASSWORD")
fi

# Die SQL-Skripte legen das Schema selbst per "CREATE DATABASE paws_match"/"USE paws_match" an
# (hartkodiert, nicht Teil dieses Skripts) - bei abweichendem PAWS_DB_NAME nur warnen.
if [ "$PAWS_DB_NAME" != "paws_match" ]; then
  echo "Hinweis: PAWS_DB_NAME=$PAWS_DB_NAME, aber die SQL-Skripte legen immer das Schema 'paws_match' an." >&2
fi

# Installationsordner in der Reihenfolge aus README.md Abschnitt 3, Dateien je Ordner dynamisch
# per Glob ermittelt (nicht hartkodiert) - 07_tests wird bewusst ausgelassen (Testkampagne,
# nicht Teil der Demo-Reinstallation). Der Glob auf 01_grundlage/*.sql erfasst dabei bewusst
# auch 00_datenbank_zuruecksetzen.sql (alphabetisch vor 01_...) - das uebernimmt hier gezielt
# die Rolle des frueheren "DROP DATABASE" aus Schritt 1 (P0-4, siehe README.md Abschnitt 3);
# dieses Skript ist der bewusste, manuelle Aufrufer dieses sonst nie automatisch
# eingebundenen Reset-Skripts.
ORDNER=(
  "01_grundlage"
  "02_profil_ergaenzungen"
  "03_demo_daten"
  "04_matching"
  "05_prozeduren"
  "06_ausgabe"
)

for ordner in "${ORDNER[@]}"; do
  for datei in "$REPO_WURZEL"/paws_and_match/"$ordner"/*.sql; do
    [ -e "$datei" ] || continue
    echo "== $datei =="
    "$MYSQL" "${MYSQL_ARGS[@]}" < "$datei"
  done
done

# Lokale Demo-Reinstallation: bewusst beide Benutzerkonten-Skripte (Mitarbeiterkonten +
# Adminkonto) ausfuehren, in dieser Reihenfolge - anders als ein kuenftiger oeffentlicher
# Azure-Installationspfad, der nur 01_benutzerkonten.sql ausfuehrt (P0-3, README.md
# Abschnitt 3, docs/architecture-review.md ADR-5).
for datei in "01_benutzerkonten.sql" "02_admin_konto.sql"; do
  BENUTZERKONTEN_DATEI="$REPO_WURZEL/paws_and_match/08_oberflaeche/$datei"
  if [ -f "$BENUTZERKONTEN_DATEI" ]; then
    echo "== $BENUTZERKONTEN_DATEI =="
    "$MYSQL" "${MYSQL_ARGS[@]}" < "$BENUTZERKONTEN_DATEI"
  fi
done

PYTHON="$REPO_WURZEL/.venv/Scripts/python.exe"
if [ ! -x "$PYTHON" ]; then
  PYTHON="python"
fi
echo "== scripts/bilder_seed.py =="
"$PYTHON" "$REPO_WURZEL/scripts/bilder_seed.py"

echo "Demo-Reinstallation abgeschlossen (Schema: $PAWS_DB_NAME, $PAWS_DB_HOST:$PAWS_DB_PORT)."
