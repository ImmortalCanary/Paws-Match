# Deployment nach Azure

Dieses Dokument ist die konkrete Schritt-für-Schritt-Anleitung zur Umsetzung des in
[docs/architecture-review.md](architecture-review.md) (Abschnitt 5/6, ADR-3) beschriebenen
Deployment-Konzepts: **Azure Container Apps** (Streamlit-Oberfläche) + **Azure Database for
MySQL Flexible Server**, gebaut/ausgerollt über **GitHub Actions**
([.github/workflows/ci-cd.yml](../.github/workflows/ci-cd.yml)), Infrastruktur als Code über
[infra/main.bicep](../infra/main.bicep).

**Wichtig:** Diese Schritte müssen von einem Menschen mit Zugriff auf die eigene
Azure-Subscription und das eigene GitHub-Repository ausgeführt werden (Azure-CLI-Login,
Secrets, Kosten). Kein Agent kann das automatisch für dich auslösen — das deckt sich mit
`CLAUDE.md` ("Weiterhin ausgeschlossen bleiben: ... automatische Deployments").

## 0. Voraussetzungen

- Azure-for-Students-Zugang über den GitHub Student Developer Pack aktiviert (bei euch
  bereits erledigt, $100-Guthaben).
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) lokal installiert,
  `az login` ausgeführt.
- Docker Desktop (nur nötig, wenn du den lokalen Parity-Test in Abschnitt 6 ausprobieren
  willst — für das eigentliche Azure-Deployment baut GitHub Actions das Image, nicht du
  selbst).
- Schreibzugriff auf das GitHub-Repository (Settings → Secrets/Variables/Environments).

## 1. Resource Group anlegen

```bash
az group create --name rg-paws-match --location westeurope
```

Region ggf. anpassen (z. B. `germanywestcentral`) — vorher im Portal prüfen, ob MySQL
Flexible Server **8.4** dort wählbar ist (laut Architecture-Review verifiziert, kann sich
aber je Region/Zeitpunkt unterscheiden). Falls nicht wählbar: Parameter `mysqlVersion=8.0`
beim Deployment unten verwenden statt des Defaults.

## 2. Infrastruktur per Bicep deployen

```bash
az deployment group create \
  --resource-group rg-paws-match \
  --template-file infra/main.bicep \
  --parameters \
      mysqlAdminPassword='<starkes-Passwort-A>' \
      appDbPassword='<starkes-Passwort-B>'
```

Beide Passwörter selbst generieren (z. B. `openssl rand -base64 24`) und sicher
aufbewahren (Passwort-Manager) — sie stehen **nicht** im Code. `appDbPassword` muss exakt
zu dem Passwort passen, das du in Schritt 4 beim Ausführen des
Anwendungsbenutzer-Skripts verwendest.

Die wichtigsten Ausgaben danach merken (auch jederzeit erneut abrufbar mit
`az deployment group show --resource-group rg-paws-match --name main --query properties.outputs`):

- `containerRegistryLoginServer` → `<acrName>.azurecr.io`
- `mysqlServerName` → Name des MySQL-Servers (für az-CLI-Befehle wie in Schritt 3)
- `mysqlServerFqdn` → Hostname des MySQL-Servers (für Verbindungen aus der App/per `mysql`-Client)
- `storageAccountName` → Storage Account für die Tierfotos
- `containerAppUrl` → öffentliche URL der App (ab Schritt 5 erreichbar)
- `containerAppName` → Name der Container App

## 3. Temporär eigene IP für die Erstinstallation freigeben

Der Server erlaubt standardmäßig nur Azure-eigene Dienste (siehe Bicep-Ressource
`firewallAllowAzureServices`, Regelname `AllowAllAzureServicesAndResourcesWithinAzureIps`).
Für die einmalige Erstinstallation von deinem eigenen Rechner aus zusätzlich kurz deine IP
freischalten:

```bash
az mysql flexible-server firewall-rule create \
  --resource-group rg-paws-match \
  --name <mysqlServerName-aus-Schritt-2> \
  --rule-name AllowMyIpTemporarily \
  --start-ip-address <deine-oeffentliche-IP> \
  --end-ip-address <deine-oeffentliche-IP>
```

Nach Schritt 4 wieder löschen (`az mysql flexible-server firewall-rule delete ...`) — die
App selbst braucht diese Regel nicht, sie läuft über die Azure-Dienste-Regel.

## 4. Datenbank einmalig installieren

Mit dem **Server-Admin**-Login aus Schritt 2 (`mysqlAdminLogin`/`mysqlAdminPassword`),
TLS ist Pflicht (`--ssl-mode=REQUIRED`). Gegen einen frischen Server legt Schritt 1
(`CREATE DATABASE IF NOT EXISTS`) das Schema an — `00_datenbank_zuruecksetzen.sql` wird
hier **nicht** gebraucht und darf gegen diese Instanz auch nie automatisiert laufen,
sobald echte Demo-/Präsentationsdaten drin sind (siehe Warnhinweis in der Datei selbst).

```bash
MYSQL_HOST=<mysqlServerFqdn-aus-Schritt-2>
MYSQL_ARGS=(-h"$MYSQL_HOST" -u pawsmatch_serveradmin -p --ssl-mode=REQUIRED --default-character-set=utf8mb4)

for ordner in 01_grundlage 02_profil_ergaenzungen 03_demo_daten 04_matching 05_prozeduren 06_ausgabe; do
  for datei in paws_and_match/"$ordner"/*.sql; do
    echo "== $datei =="
    mysql "${MYSQL_ARGS[@]}" < "$datei"
  done
done

# Schritt 29: Mitarbeiter-Demokonten (fuer eine oeffentliche Instanz ausreichend).
mysql "${MYSQL_ARGS[@]}" < paws_and_match/08_oberflaeche/01_benutzerkonten.sql

# Schritt 30, NUR fuer eine rein lokale Praesentationskopie: zusaetzlich das
# Admin-Demokonto anlegen. Fuer eine oeffentliche Instanz bewusst NICHT ausfuehren
# (siehe team/decisions.md 2026-11-29/P0-3) - Admin-Demozugang soll dort nicht existieren.
# mysql "${MYSQL_ARGS[@]}" < paws_and_match/08_oberflaeche/02_admin_konto.sql
```

**Danach den Least-Privilege-Anwendungsbenutzer anlegen**
(`paws_and_match/08_oberflaeche/03_anwendungsbenutzer_anlegen.sql`, legt den Benutzer
`paws_app` mit genau den Rechten an, die `ui/queries.py`/`ui/auth.py` tatsächlich
brauchen — Details siehe Kommentare im Skript):

```bash
mysql "${MYSQL_ARGS[@]}" < paws_and_match/08_oberflaeche/03_anwendungsbenutzer_anlegen.sql
```

Vor dem Ausführen das Platzhalter-Passwort im Skript durch das exakte `appDbPassword`
aus Schritt 2 ersetzen (Benutzername `paws_app` passt zum Bicep-Default `appDbUser`,
siehe [infra/main.bicep](../infra/main.bicep)).

**Wichtig:** Das zerstörende Reset-Skript
(`paws_and_match/01_grundlage/00_datenbank_zuruecksetzen.sql`, `DROP DATABASE`, siehe
P0-4) darf **niemals** gegen diese Instanz laufen, sobald echte Demo-/Präsentationsdaten
drin sind — es ist bewusst nicht Teil dieser Anleitung. Ein erneuter Lauf der obigen
Installationsreihenfolge gegen eine bereits installierte Instanz schlägt seit P0-4
absichtlich mit Fehler 1050 ("table already exists") fehl, statt die Daten still zu
überschreiben.

## 5. Tierfotos in den Storage Account hochladen (einmalig)

`scripts/bilder_seed.py` befüllt nur den **lokalen** Bildspeicher. Für Azure Blob Storage
einmalig von Hand hochladen:

```bash
az storage blob upload-batch \
  --account-name <storageAccountName-aus-Schritt-2> \
  --auth-mode login \
  --destination tierfotos \
  --source assets/images/animals
```

Das befüllt den Container mit denselben Dateien, aber unter den ursprünglichen
Ordner-/Dateinamen aus `assets/images/animals/` — nicht unter den von `tier_bild` erwarteten
`speicher_schluessel`-Pfaden (die entstehen erst beim Hochladen über die Oberfläche selbst,
siehe `ui/bildspeicher.py`). Für eine Erstbefüllung mit sofort sichtbaren Fotos stattdessen
über die Mitarbeiter-Oberfläche (`sp_tier_foto_setzen`) hochladen, oder vorerst ohne Fotos
starten (Platzhalter-Bilder, siehe `ui/bausteine.py`) und das später nachholen — beides ist
funktional unkritisch für den Deployment-Smoke-Test unten.

## 6. GitHub Actions: OIDC-Föderation statt gespeichertem Secret

Eine App-Registrierung mit Federated Credential, die nur für Push auf `main` gilt:

```bash
az ad app create --display-name "paws-match-github-actions" \
  --query appId -o tsv   # -> AZURE_CLIENT_ID

az ad sp create-for-rbac --name "paws-match-github-actions" --skip-assignment  # falls noch kein Service Principal existiert

az ad app federated-credential create --id <AZURE_CLIENT_ID> --parameters '{
  "name": "github-main-branch",
  "issuer": "https://token.actions.githubusercontent.com",
  "subject": "repo:<dein-github-benutzer>/Paws-Match:ref:refs/heads/main",
  "audiences": ["api://AzureADTokenExchange"]
}'

# Rechte: AcrPush auf die Registry, Contributor auf die Resource Group (deckt
# "az containerapp update" ab; ggf. spaeter auf die praezisere Rolle
# "Container Apps Contributor" verengen).
az role assignment create --assignee <AZURE_CLIENT_ID> --role AcrPush \
  --scope $(az acr show --name <acrName> --query id -o tsv)
az role assignment create --assignee <AZURE_CLIENT_ID> --role Contributor \
  --scope $(az group show --name rg-paws-match --query id -o tsv)
```

In GitHub (Repository → Settings):

- **Secrets** (Settings → Secrets and variables → Actions → Secrets):
  `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` (`az account show --query tenantId -o tsv`),
  `AZURE_SUBSCRIPTION_ID` (`az account show --query id -o tsv`).
- **Variables** (… → Variables): `ACR_NAME` (ohne `.azurecr.io`),
  `CONTAINER_APP_NAME`, `AZURE_RESOURCE_GROUP` (`rg-paws-match`).
- **Environment** `production` anlegen (Settings → Environments → New environment) mit
  "Required reviewers" = Product Owner — das ist das manuelle Freigabe-Gate aus
  [.github/workflows/ci-cd.yml](../.github/workflows/ci-cd.yml), vor jedem echten
  `az containerapp update`.

## 7. Erstes Deployment auslösen

Push/Merge nach `main` löst automatisch Stufe *test* und *build* aus. Stufe *deploy*
wartet danach auf die manuelle Freigabe im GitHub Environment `production`
(Pull Requests → Environments, oder E-Mail-Benachrichtigung als Reviewer).

## 8. Smoke-Test nach dem Deployment (nur lesend, siehe architecture-review.md Abschnitt 5)

- `containerAppUrl` aufrufen → HTTP 200, Startseite lädt.
- Tiergalerie zeigt die Demo-Tiere.
- Sidebar-DB-Status zeigt „verbunden".
- Anmeldung mit einem Mitarbeiter-Demokonto öffnet die (nur lesende) Matches-Übersicht.
- **Bewusst nicht gegen die öffentliche Instanz testen:** Reservierung, Vermittlung,
  Admin-Einstellungen — das bleibt Aufgabe der bestehenden pytest-Suite gegen die isolierte
  lokale Testinstanz (QA-Rolle), nicht der öffentlichen Demo-DB.

## 9. Lokaler Parity-Test (optional, vor dem ersten echten Azure-Deployment)

```bash
docker compose up --build
```

Startet App + Wegwerf-MySQL-Container lokal (siehe
[docker-compose.yml](../docker-compose.yml)). App danach unter
<http://localhost:8501>. Rein additiv, ersetzt nicht den bestehenden QA-Workflow gegen die
portable Windows-Testinstanz — dieser docker-compose-Stack wurde in dieser Umgebung nicht
mit echtem Docker getestet (hier stand kein Docker zur Verfügung), bitte vor Verlass darauf
einmal selbst ausprobieren.

## 10. Kosten im Blick behalten

- Container App: `containerAppMinReplicas=0` (Standardwert) skaliert bei Inaktivität auf
  null herunter (Kaltstart beim nächsten Aufruf), spart Guthaben. Für den Prüfungstermin
  selbst vorher auf `1` hochsetzen (`az containerapp update --min-replicas 1`), damit keine
  Kaltstart-Verzögerung live vor Prüfer:innen auftritt.
- MySQL Flexible Server `Standard_B1MS`: laut Hosting-Recherche im ersten Jahr für
  Azure-for-Students-Konten kostenlos — Kontingent/Laufzeit im Portal unter
  "Cost Management" im Auge behalten.
- Nach der Prüfung, falls nicht weiter gebraucht:
  `az group delete --name rg-paws-match` (löscht alle hier angelegten Ressourcen
  unwiderruflich — nur ausführen, wenn die Demo wirklich nicht mehr gebraucht wird).

## Referenzen

- [docs/architecture-review.md](architecture-review.md) — vollständige Analyse, Befunde
  F1-F16, Maßnahmenplan P0-P2, ADRs.
- [infra/main.bicep](../infra/main.bicep) — Infrastructure as Code.
- [.github/workflows/ci-cd.yml](../.github/workflows/ci-cd.yml) — CI/CD-Pipeline.
- [Dockerfile](../Dockerfile), [docker-compose.yml](../docker-compose.yml) — Container-Image
  und lokaler Parity-Test.
