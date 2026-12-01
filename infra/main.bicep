// Azure-Infrastruktur fuer Paws & Match: Container Apps (Streamlit-Oberflaeche) + Azure
// Database for MySQL Flexible Server + Azure Container Registry + Storage Account
// (Tierfotos, BILDSPEICHER_BACKEND=azure). Siehe docs/deployment.md fuer den
// Gesamtablauf und docs/architecture-review.md Abschnitt 5/6 fuer die Begruendung.
//
// Bewusst NICHT enthalten (siehe Architecture-Review, als P2/optional eingestuft):
// VNet-Integration, Azure Key Vault (Secrets liegen direkt als Container-Apps-Secrets).
//
// Deployment (Resource-Group muss bereits existieren):
//   az deployment group create --resource-group <rg> --template-file infra/main.bicep \
//     --parameters mysqlAdminPassword=<...> appDbPassword=<...>

targetScope = 'resourceGroup'

@description('Kurzes Namenspraefix fuer alle Ressourcen (nur Kleinbuchstaben/Ziffern, max. 10 Zeichen, z. B. "pawsmatch").')
@minLength(3)
@maxLength(10)
param namePrefix string = 'pawsmatch'

@description('Azure-Region fuer ACR/Storage/Log Analytics/Container Apps. Vor dem Deployment pruefen, ob MySQL Flexible Server 8.4 dort waehlbar ist (sonst mysqlVersion auf 8.0 lassen, siehe docs/deployment.md).')
param location string = resourceGroup().location

@description('Eigene Region fuer den MySQL Flexible Server. Manche Subscriptions (z. B. Azure for Students) erlauben MySQL Flexible Server nur in einer Teilmenge der sonst erlaubten Regionen - Standard ist dieselbe Region wie der Rest, bei Bedarf unabhaengig ueberschreibbar, ohne die bereits erfolgreich angelegten Ressourcen in "location" neu deployen zu muessen.')
param mysqlLocation string = location

@description('MySQL-Serverversion. Architecture-Review hat 8.4 als verfuegbar verifiziert; 8.0 ist die sichere Rueckfalloption, falls 8.4 in der gewaehlten Region/zum Zeitpunkt des Deployments nicht waehlbar ist.')
@allowed([
  '8.0'
  '8.4'
])
param mysqlVersion string = '8.0'

@description('SKU des MySQL Flexible Server. Standard_B1MS ist im ersten Jahr fuer Azure-for-Students-Konten laut Hosting-Recherche kostenlos.')
param mysqlSkuName string = 'Standard_B1MS'

@description('Admin-Benutzername des MySQL-Servers (Server-Admin, NICHT der Anwendungsbenutzer aus 08_oberflaeche/03_anwendungsbenutzer_anlegen.sql).')
param mysqlAdminLogin string = 'pawsmatch_serveradmin'

@secure()
@description('Passwort des MySQL-Server-Admins. Wird nicht in der IaC gespeichert, beim Deployment uebergeben.')
param mysqlAdminPassword string

@secure()
@description('Passwort des eingeschraenkten Anwendungsbenutzers (muss zum Passwort passen, das beim manuellen Ausfuehren von 08_oberflaeche/03_anwendungsbenutzer_anlegen.sql gesetzt wird). Wird als Container-Apps-Secret hinterlegt, nicht in der IaC gespeichert.')
param appDbPassword string

@description('Name des MySQL-Anwendungsbenutzers (muss zum GRANT-Skript paws_and_match/08_oberflaeche/03_anwendungsbenutzer_anlegen.sql passen).')
param appDbUser string = 'paws_app'

@description('Name der MySQL-Datenbank.')
param databaseName string = 'paws_match'

@description('Container-Image beim allerersten Deployment, bevor das GitHub-Actions-Build-Stage ein eigenes Image gebaut hat (Platzhalter, wird danach von der CI/CD-Pipeline per "az containerapp update" ersetzt).')
param initialContainerImage string = 'mcr.microsoft.com/k8se/quickstart:latest'

@description('Minimale Anzahl laufender Replicas. 0 erlaubt Skalierung auf null (spart Guthaben, kostet einen Kaltstart); 1 fuer eine immer erreichbare Praesentations-/Pruefungsinstanz.')
@allowed([0, 1])
param containerAppMinReplicas int = 0

var acrName = toLower('${namePrefix}acr${uniqueString(resourceGroup().id)}')
var storageAccountName = take(toLower('${namePrefix}st${uniqueString(resourceGroup().id)}'), 24)
var logAnalyticsName = '${namePrefix}-logs'
var containerAppEnvName = '${namePrefix}-env'
var containerAppName = '${namePrefix}-app'
var mysqlServerName = '${namePrefix}-mysql'
var blobContainerName = 'tierfotos'

resource acr 'Microsoft.ContainerRegistry/registries@2023-11-01-preview' = {
  name: acrName
  location: location
  sku: {
    name: 'Basic'
  }
  properties: {
    // Admin-Benutzer aktiviert: die hier verfuegbare "Express"-Container-Apps-Umgebung
    // unterstuetzt keine Managed-Identity-basierte Registry-Authentifizierung
    // (ExpressRegistrySystemIdentityNotSupported, siehe https://aka.ms/aca/express) - die
    // Container App authentifiziert sich deshalb per Benutzername/Passwort (als
    // Container-Apps-Secret, nie im Klartext im Template). GitHub Actions (Build-Stufe)
    // nutzt weiterhin OIDC-Foederation + AcrPush-Rollenzuweisung, siehe docs/deployment.md.
    adminUserEnabled: true
  }
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storage
  name: 'default'
}

resource tierfotosContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: blobContainerName
  properties: {
    // Privater Container: Auslieferung ausschliesslich ueber kurzlebige SAS-URLs aus
    // ui/bildspeicher.py (AzureBlobSpeicher.url_fuer), kein oeffentlicher Blob-Zugriff.
    publicAccess: 'None'
  }
}

resource mysqlServer 'Microsoft.DBforMySQL/flexibleServers@2023-12-30' = {
  name: mysqlServerName
  location: mysqlLocation
  sku: {
    name: mysqlSkuName
    tier: 'Burstable'
  }
  properties: {
    version: mysqlVersion
    administratorLogin: mysqlAdminLogin
    administratorLoginPassword: mysqlAdminPassword
    storage: {
      storageSizeGB: 20
    }
    backup: {
      backupRetentionDays: 7
      geoRedundantBackup: 'Disabled'
    }
    network: {
      // Oeffentlicher Zugriff + Firewall statt VNet-Integration (siehe Architecture-Review
      // F15: Netzwerkmodus ist bei Servererstellung dauerhaft fix, VNet bleibt P2).
      publicNetworkAccess: 'Enabled'
    }
    highAvailability: {
      mode: 'Disabled'
    }
  }
}

// Erlaubt ausschliesslich Azure-eigenen Diensten (u. a. Container Apps ohne VNet-Integration,
// die keine statische ausgehende IP haben) den Zugriff - siehe Architecture-Review F15.
// Kein allgemeines "0.0.0.0/0"-Firewallloch: der Server bleibt zusaetzlich durch
// TLS-Pflicht + Zugangsdaten des Least-Privilege-Benutzers abgesichert (P0-1/P0-2).
resource firewallAllowAzureServices 'Microsoft.DBforMySQL/flexibleServers/firewallRules@2023-12-30' = {
  parent: mysqlServer
  name: 'AllowAllAzureServicesAndResourcesWithinAzureIps'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: logAnalyticsName
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource containerAppEnv 'Microsoft.App/managedEnvironments@2024-03-01' = {
  name: containerAppEnvName
  location: location
  properties: {
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsConfiguration: {
        customerId: logAnalytics.properties.customerId
        sharedKey: logAnalytics.listKeys().primarySharedKey
      }
    }
  }
}

resource containerApp 'Microsoft.App/containerApps@2024-03-01' = {
  name: containerAppName
  location: location
  properties: {
    managedEnvironmentId: containerAppEnv.id
    configuration: {
      ingress: {
        external: true
        targetPort: 8501
        transport: 'auto'
      }
      registries: [
        {
          server: acr.properties.loginServer
          username: acr.listCredentials().username
          passwordSecretRef: 'acr-password'
        }
      ]
      secrets: [
        {
          name: 'acr-password'
          value: acr.listCredentials().passwords[0].value
        }
        {
          name: 'db-password'
          value: appDbPassword
        }
        {
          name: 'storage-connection-string'
          value: 'DefaultEndpointsProtocol=https;AccountName=${storage.name};AccountKey=${storage.listKeys().keys[0].value};EndpointSuffix=${environment().suffixes.storage}'
        }
      ]
    }
    template: {
      containers: [
        {
          name: 'paws-match-ui'
          image: initialContainerImage
          resources: {
            cpu: json('0.5')
            memory: '1Gi'
          }
          env: [
            { name: 'PAWS_DB_HOST', value: mysqlServer.properties.fullyQualifiedDomainName }
            { name: 'PAWS_DB_PORT', value: '3306' }
            { name: 'PAWS_DB_USER', value: appDbUser }
            { name: 'PAWS_DB_PASSWORD', secretRef: 'db-password' }
            { name: 'PAWS_DB_NAME', value: databaseName }
            { name: 'PAWS_DB_SSL_MODE', value: 'REQUIRED' }
            { name: 'BILDSPEICHER_BACKEND', value: 'azure' }
            { name: 'PAWS_AZURE_STORAGE_CONNECTION_STRING', secretRef: 'storage-connection-string' }
          ]
        }
      ]
      scale: {
        minReplicas: containerAppMinReplicas
        maxReplicas: 1
      }
    }
  }
}

// GitHub Actions braucht AcrPush (Build-Stufe) - wird NICHT hier, sondern in
// docs/deployment.md per az-CLI zugewiesen, weil die App-Registrierung/Service-Principal-ID
// fuer GitHub Actions ausserhalb dieser IaC liegt (wird erst beim Einrichten der
// OIDC-Foederation angelegt). Die Container App selbst zieht das Image ueber die
// ACR-Admin-Zugangsdaten (siehe acr-password-Secret oben), keine eigene Rollenzuweisung
// noetig.

output containerRegistryLoginServer string = acr.properties.loginServer
output mysqlServerName string = mysqlServer.name
output mysqlServerFqdn string = mysqlServer.properties.fullyQualifiedDomainName
output storageAccountName string = storage.name
output containerAppUrl string = 'https://${containerApp.properties.configuration.ingress.fqdn}'
output containerAppName string = containerApp.name
