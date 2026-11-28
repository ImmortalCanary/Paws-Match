# Claude Code Arbeitsauftrag: UI/UX, Demodaten und durchgängige Fachprozesse

## 1. Zweck und Verbindlichkeit

Diese Datei ist die **einzige fachliche Arbeitsgrundlage** für die folgende Claude-Code-Phase.

Claude Code soll sich ausschließlich an den hier beschriebenen Anforderungen orientieren. Aus früheren Prompts, Chatverläufen, Meeting-Zusammenfassungen, README-Dateien oder eigenen Verbesserungsideen dürfen **keine zusätzlichen Anforderungen** abgeleitet werden.

Bestehende Dokumentation kann veraltet sein. Vor jeder Änderung ist deshalb der tatsächliche aktuelle Stand in Code, Datenbank, Migrationen, Seeds und Tests zu prüfen.

### Verbindliche Arbeitsregel

1. Aktuellen Stand analysieren.
2. Anforderung reproduzieren beziehungsweise vorhandene Funktion prüfen.
3. Wenn bereits korrekt umgesetzt: **nicht neu implementieren und nicht refactoren**.
4. Nur die kleinste notwendige, robuste Änderung durchführen.
5. Bestehende fachliche Logik nicht duplizieren.
6. Nach jeder zusammengehörigen Änderung gezielte Tests ausführen.
7. Wenn eine Anforderung ohne riskante Architekturänderung nicht sicher umsetzbar ist: als `BLOCKED` oder `DEFERRED` dokumentieren, nicht improvisieren.

---

## 2. Projektziel

Die Anwendung soll als moderne, professionelle und vertrauenswürdige Tiervermittlungsplattform wirken. Sie soll Interessenten emotional ansprechen und zur Adoption motivieren, ohne verspielt, überladen oder wie eine generische KI-Oberfläche auszusehen.

Gleichzeitig müssen die fachlichen Abläufe zwischen Interessenten, Mitarbeitenden und Administratoren konsistent funktionieren. Änderungen am Design dürfen Datenintegrität, Matching, Rollen/Berechtigungen, Persistenz oder bestehende End-to-End-Prozesse nicht destabilisieren.

### Prioritätsreihenfolge innerhalb dieser Phase

1. Fachliche Konsistenz und Datenintegrität
2. Rollenübergreifende Prozesslogik und Persistenz
3. Demodaten
4. Verständliche UI/UX
5. Visuelles Design und Polishing

---

## 3. Scope-Grenzen

### In Scope

- modernes UI/UX und neue visuelle Gestaltung (Wirtschaftspsychologie)
- deutschsprachige Oberfläche
- Entfernung unnötiger Filter und Emojis
- Anpassung des Interessentenprofils
- konsistente Tier- und Interessentenanforderungen
- Gesundheitsattribute und tierartspezifische Fragen
- Demodaten für alle Standorte und Tierarten
- Rassen und realistische Alterswerte
- fortlaufende IDs
- Session-Persistenz
- Kalender, Termine und Nachkontrollen
- Benachrichtigungen
- konsistentes Zusammenspiel von Interessenten und Mitarbeitenden
- Sichtbarkeit verstorbener Tiere

### Nicht eigenständig umsetzen

- kompletter Frontend-Rewrite
- Umbenennung bestehender Projekt-, Datei- oder Modulnamen, insbesondere `paws_and_match`
- neue Authentifizierungsarchitektur
- neue Benutzerrollen
- neue Matching-Logik, sofern die bestehende Logik die Anforderungen bereits korrekt unterstützt
- pauschale Lockerung des Matchings zur Erzeugung besserer Demo-Ergebnisse
- neue Features außerhalb dieser Datei
- unnötige neue Tabellen, wenn vorhandene Strukturen ausreichen
- große Refactorings ohne konkrete Notwendigkeit für eine Anforderung dieser Datei

---

# 4. Arbeitspakete

## AP 1: Modernes, professionelles UI/UX

### Ziel

Die aktuelle Oberfläche wirkt zu monoton und wenig einladend. Sie soll moderner, dynamischer, lebhafter und professioneller werden und Interessenten emotional zur Adoption motivieren.

### Anforderungen

- Die gesamte sichtbare Benutzeroberfläche systematisch prüfen.
- Ein konsistentes visuelles System für Farben, Typografie, Abstände, Karten, Formulare, Tabellen, Buttons, Navigation und Statusdarstellungen verwenden.
- Die Gestaltung soll Vertrauen, Sicherheit, Wärme, Fürsorge und Sympathie vermitteln.
- Ein harmonisches, zurückhaltendes Farbsystem verwenden, beispielsweise warme Grün-/Salbeitöne, Creme-/Beigetöne und wenige Akzentfarben.
- Ausreichenden Kontrast und gute Lesbarkeit sicherstellen.
- Farben dürfen nie die einzige Information für einen Status sein.
- Die Oberfläche darf nicht überladen, aggressiv, stark gesättigt oder wie eine generische KI-Landingpage wirken.
- Bestehende funktionierende Komponenten bevorzugt anpassen statt ersetzen.
- Alle Emojis aus der Benutzeroberfläche entfernen und durch konsistente klassische Icons beziehungsweise Symbole ersetzen.
- Tote Links, leere Verlinkungen, Dummy-Elemente und klickbar wirkende Komponenten ohne Funktion entfernen. Keine neuen Funktionen nur zur Rechtfertigung solcher Elemente erfinden.

### Startseite

Die Startseite ist gezielt neu zu gestalten:

- Tiervermittlung muss unmittelbar erkennbar sein.
- klare visuelle Hierarchie
- eindeutiger Einstieg in die zentralen Funktionen
- professioneller und emotional freundlicher Eindruck
- keine unnötigen dekorativen Komponenten
- keine Behinderung des eigentlichen Demo- und Matching-Flows

### Abnahmekriterien

- Keine Emojis mehr in produktiven UI-Bereichen.
- Primäre und sekundäre Aktionen sind visuell eindeutig.
- Startseite und zentrale Demo-Seiten wirken konsistent.
- Keine toten oder funktionslosen Links/Icons.
- Bestehende End-to-End-Funktionen laufen nach dem Design-Update weiterhin.

---

## AP 2: Vollständig deutsche Oberfläche

### Ziel

Die gesamte Anwendung muss vollständig auf Deutsch erscheinen. **Kein sichtbarer englischer Text ist zulässig.**

### Anforderungen

Systematisch suchen nach:

- englischen Überschriften
- Buttons und Aktionsbezeichnungen
- Dropdown-Standardtexten
- Platzhaltern
- Formularhinweisen
- Validierungs- und Fehlermeldungen
- Erfolgsmeldungen
- Tabellenüberschriften
- Statusnamen
- Kalendertexten
- Texten externer UI-Komponenten, beispielsweise `No Results`, `Select all` oder `Press Enter to Submit`
- gemischten deutsch-englischen Begriffen
- Umlaut- und Sonderzeichenfehlern

Technische Bezeichner in Code, Datenbank oder APIs müssen nicht übersetzt werden, solange sie nicht in der Benutzeroberfläche sichtbar sind.

### Abnahmekriterien

- In allen Benutzerrollen ist kein sichtbarer englischer UI-Text vorhanden.
- Umlaute und Sonderzeichen werden korrekt dargestellt.
- Für denselben fachlichen Zustand wird überall dieselbe deutsche Bezeichnung verwendet.

---

## AP 3: Tiere-entdecken-Seite vereinfachen

### Ziel

Die Filteroptionen `Bezirk` und `Standort` sollen auf der Seite zum Entdecken von Tieren nicht angeboten werden.

### Anforderungen

- Filter `Bezirk` entfernen.
- Filter `Standort` entfernen.
- Vorhandene Standortinformationen auf Tierkarten oder Tierdetailseiten nicht automatisch löschen. Es geht nur um die genannten Filteroptionen.
- Andere funktionierende Filter nicht verändern, sofern dies für diese Anforderung nicht notwendig ist.
- Keine Ersatzfilter erfinden.

### Abnahmekriterien

- Auf der Tiere-entdecken-Seite gibt es weder einen Bezirk- noch einen Standortfilter.
- Tierlisten und übrige Filter funktionieren weiterhin.

---

## AP 4: Interessentenprofil fachlich bereinigen

### 4.1 Bereich „Besondere Bedürfnisse“ entfernen

Der Punkt beziehungsweise Abschnitt `Besondere Bedürfnisse` ist auf der Interessentenseite vollständig zu entfernen.

Dabei sicherstellen:

- keine verwaisten Labels oder leeren Container
- keine weiterhin verpflichtende Validierung für entfernte Felder
- keine fehlerhaften Requests durch entfernte Eingaben
- keine unnötige Löschung entsprechender Tierattribute, da tierbezogene besondere Bedürfnisse weiterhin fachlich relevant sein können

### 4.2 „Wozu wären Sie bereit?“ erweitern

Folgende drei Auswahlmöglichkeiten müssen enthalten sein:

- Spezialfutter
- regelmäßige Pflege
- täglicher Auslauf

Vorhandene Datenstrukturen und Matching-Zuordnungen prüfen. Keine parallelen oder redundanten Felder anlegen, wenn passende Attribute bereits existieren.

### Abnahmekriterien

- `Besondere Bedürfnisse` erscheint nicht mehr im Interessentenprofil.
- Die drei Bereitschaftsoptionen sind sichtbar, speicherbar und nach erneutem Laden weiterhin vorhanden.
- Die Angaben können fachlich mit den entsprechenden Anforderungen eines Tieres abgeglichen werden.

---

## AP 5: Konsistente fachliche und technische Anforderungen

### Ziel

Die Anforderungen müssen über alle drei Perspektiven fachlich und technisch zusammenpassen:

1. Aufnahme eines neuen Tieres
2. bereits vorhandenes Tier beziehungsweise gespeichertes Tierprofil
3. Profil und Möglichkeiten eines Interessenten

Es darf kein Kriterium matchingrelevant sein, das auf der jeweils anderen Seite nicht sinnvoll erfasst oder zugeordnet werden kann.

### Vorgehen

Vor Änderungen eine Matrix erstellen mit mindestens diesen Spalten:

| Fachliches Kriterium | Tieraufnahme | Bestehendes Tier | Interessentenprofil | Datenbankfeld/Katalog | Matching-Relevanz | Problem/Änderung |
|---|---|---|---|---|---|---|

Prüfen unter anderem:

- Tierart
- Rasse
- Alter
- Größe
- Aktivitätsniveau
- Pflegeaufwand
- Spezialfutter
- regelmäßige Pflege
- täglicher Auslauf
- mögliche Alleinzeit
- Wohnanforderungen
- Erfahrung
- Gesundheitszustand
- Medikamentengabe
- Mobilität/Gelenkprobleme
- sonstige bereits vorhandene besondere Anforderungen

### Regeln

- Vorhandene Attribute wiederverwenden.
- Keine doppelten semantisch identischen Felder erzeugen.
- Keine Matching-Logik ins Frontend kopieren.
- Fachlogik, Zuordnung und Validierung gehören in Backend/Datenbankschicht.
- Bestehende korrekt funktionierende Matching-Begründungen nicht neu bauen.
- Inkonsistenzen gezielt beheben und dokumentieren.

### Abnahmekriterien

- Jedes matchingrelevante Tierkriterium besitzt ein fachlich passendes Gegenstück oder eine nachvollziehbare Behandlungsregel im Interessentenprofil.
- Neue und bestehende Tiere verwenden dasselbe fachliche Modell.
- Frontend, Backend, Datenbank und Matching verwenden dieselben Bedeutungen und Wertebereiche.

---

## AP 6: Tierartspezifische Gesundheitsfragen

### Ziel

Bei der Aufnahme und Bearbeitung eines Tieres müssen mehr sinnvolle Gesundheitsinformationen erfasst werden können. Fragen sollen abhängig von der Tierart fachlich passen.

### Vorgehen

Zuerst analysieren:

- vorhandene Gesundheitsattribute
- bestehende Kataloge und Tabellen
- aktuelle Formulare für Aufnahme und Bearbeitung
- Verwendung der Attribute im Matching
- Sichtbarkeit für Interessenten und Mitarbeitende
- Redundanzen und Widersprüche

### Anforderungen

- Tierartspezifisch nur relevante Fragen anzeigen.
- Bestehende Datenstrukturen bevorzugt nutzen.
- Keine unkontrollierte Sammlung medizinischer Freitextfelder erstellen.
- Gesundheitsangaben müssen bei Aufnahme und späterer Bearbeitung konsistent sein.
- Matchingrelevante Gesundheitsinformationen müssen mit den Fähigkeiten/Bereitschaften des Interessenten zusammenpassen.
- Keine neuen Gesundheitsfelder ohne nachgewiesene fachliche Lücke hinzufügen.

### Abnahmekriterien

- Für jede im System vorhandene Tierart werden passende Gesundheitsfragen angezeigt.
- Irrelevante Fragen werden nicht erzwungen.
- Gespeicherte Angaben sind beim erneuten Öffnen korrekt vorhanden.
- Bestehende Tiere lassen sich ohne Datenverlust bearbeiten.
- Matching und Darstellung verwenden die Gesundheitsinformationen konsistent.

---

## AP 7: Rassen und realistische Alterswerte

### Rasse

- Jedes Tier muss einer fachlich sinnvollen Rasse, Unterart oder einer geeigneten Kategorie wie `Mischling` beziehungsweise `unbekannt` zugeordnet werden können.
- Bei der Aufnahme eines Tieres ist die Rasse verpflichtend auszuwählen oder fachlich korrekt anzugeben.
- Für alle vorhandenen Tierarten geeignete Werte bereitstellen, einschließlich Fischen und Reptilien.
- Bestehendes Datenmodell prüfen und unnötig komplexe Taxonomien vermeiden.
- Freitext nur verwenden, wenn das bestehende Modell beziehungsweise die Tierart dies fachlich erfordert.

### Alter

- Demo- und Bestandsdaten auf biologisch unrealistische Alterswerte prüfen.
- Alterswerte tierartspezifisch realistisch gestalten.
- Keine globalen Altersgrenzen verwenden, die für alle Tierarten identisch sind.
- Validierung darf plausible ältere Tiere nicht ohne fachliche Grundlage ausschließen.

### Abnahmekriterien

- Kein Tier ohne fachlich interpretierbare Rassen-/Unterartangabe.
- Tieraufnahme kann ohne Rassenangabe nicht unbemerkt abgeschlossen werden.
- Demo-Alterswerte liegen in plausiblen tierartspezifischen Bereichen.

---

## AP 8: Demodaten ausbauen

### Ziel

Für jeden im System geführten Standort sollen ungefähr **20 Demotiere** vorhanden sein. Die Tierarten sollen über den gesamten Datensatz möglichst ausgewogen verteilt werden.

Die Zahl 20 pro Standort ist eine verbindliche Zielgröße. Falls technische oder fachliche Gründe eine exakte Umsetzung verhindern, ist die Abweichung mit Zahlen zu dokumentieren.

### Anforderungen

- Alle relevanten Standorte berücksichtigen.
- Ungefähr 20 aktive Demotiere pro Standort erzeugen.
- Tierarten über den Gesamtdatensatz möglichst gleichmäßig verteilen.
- Fehlende beziehungsweise unterrepräsentierte Tierarten ergänzen, insbesondere:
  - Fische
  - Reptilien
- Zusätzlich bestehende Arten wie Hunde, Katzen und Kleintiere angemessen vertreten.
- Individuelle Tiernamen verwenden.
- Namen dürfen aus verschiedenen Sprachen stammen.
- Offensichtliche Wiederholungsmuster wie `Tier 1`, `Tier 2`, `Hund 3` vermeiden.
- Plausible Kombinationen von Tierart, Rasse, Alter, Gesundheit, Größe, Pflegeaufwand, Standort und Anforderungen erzeugen.
- Datensatz so gestalten, dass sehr gute Matches, mittlere Matches, Grenzfälle und nachvollziehbare Ausschlüsse möglich sind.
- Seeds müssen reproduzierbar und möglichst idempotent sein. Wiederholtes Seed-Ausführen darf nicht unkontrolliert Duplikate erzeugen.
- Keine realen Tierbestände vortäuschen. Die Daten bleiben synthetische Demodaten.

### Vor dem Generieren berichten

- Anzahl Standorte
- Tiere pro Standort im Ist-Zustand
- Verteilung je Tierart
- fehlende Kombinationen
- erwartete Gesamtzahl nach Erweiterung

### Abnahmekriterien

- Zielwert von ungefähr 20 Demotieren pro Standort erreicht beziehungsweise Abweichungen dokumentiert.
- Fische und Reptilien sind vorhanden.
- Tierarten sind über den Gesamtbestand plausibel und möglichst gleichmäßig verteilt.
- Tiernamen sind individuell.
- Seed-Lauf ist reproduzierbar.
- Mindestens 3 bis 5 unterschiedliche Interessentenprofile führen zu nachvollziehbar unterschiedlichen Matching-Ergebnissen.

---

## AP 9: Fortlaufende und eindeutige IDs

### Ziel

Alle relevanten IDs müssen automatisch, eindeutig und fortlaufend vergeben werden. Dies betrifft insbesondere:

- Tiere
- Interessenten-/Benutzerprofile, soweit im System numerisch geführt
- Bewerbungen
- Reservierungen
- Vermittlungen
- Termine/Nachkontrollen
- weitere fachliche Entitäten mit sichtbaren numerischen IDs

### Vorgehen

Zuerst prüfen:

- Primary Keys
- Sequences/Identity/Auto-Increment
- Seed-Daten und reservierte Nummernbereiche
- Migrationen und Fixtures
- gelöschte oder archivierte Datensätze
- manuell gesetzte IDs
- fachliche Anzeigenummer versus technischer Primärschlüssel

### Regeln

- Eine hohe Zahl oder eine Lücke ist nicht automatisch ein Fehler.
- Keine produktiven IDs neu nummerieren, wenn Foreign Keys, Historie oder Referenzen gefährdet werden.
- IDs dürfen nicht wiederverwendet werden.
- Parallel erzeugte Datensätze dürfen keine Kollision verursachen.
- Wenn lückenlose sichtbare Nummern fachlich gewünscht sind, diese gegebenenfalls als separate Anzeigenummer modellieren, ohne bestehende Primärschlüssel riskant umzuschreiben.

### Abnahmekriterien

- Neue Entitäten erhalten automatisch eine eindeutige nächste ID beziehungsweise Anzeigenummer.
- Keine Kollisionen bei parallelen Inserts.
- Keine manuellen ID-Eingaben im normalen UI-Flow.
- Alle Änderungen sind migrationssicher.

---

## AP 10: Session-Persistenz

### Ziel

Ein normaler Browser-Refresh darf die Sitzung nicht beenden. Eine automatische Abmeldung soll erst nach **20 Minuten Inaktivität** erfolgen.

### Anforderungen

- Session bleibt bei Refresh und Navigation erhalten.
- Inaktivitätszeit beträgt 20 Minuten.
- Relevante Benutzeraktivität setzt den Inaktivitätstimer zurück.
- Nach Ablauf erfolgt eine kontrollierte Abmeldung mit verständlicher deutscher Meldung.
- Rollen- und Berechtigungsdaten dürfen nach Refresh nicht verloren gehen.
- Keine rein clientseitige Schein-Session, wenn dadurch serverseitige Berechtigungen umgangen werden können.
- Session-Verhalten für Interessent, Mitarbeiter und Admin testen.

### Abnahmekriterien

- Refresh innerhalb der aktiven Session führt nicht zum Logout.
- Nach weniger als 20 Minuten Inaktivität bleibt die Session gültig.
- Nach 20 Minuten Inaktivität wird die Session sicher beendet.
- Erneute Requests nach Ablauf werden serverseitig abgelehnt beziehungsweise zum Login geführt.

---

## AP 11: Kalender und besseres Terminsystem

### Ziel

Mitarbeitende benötigen eine verständliche Kalenderansicht und einen konsistenten Workflow für Termine.

### Terminarten

- Kennenlerntermin
- Vermittlungstermin
- Nachkontrolltermin

### Anforderungen

- Kalenderansicht in der Mitarbeiter-Sidebar beziehungsweise als klar erreichbarer eigener Bereich.
- Auch der Bereich `Nächste Termine` soll eine sinnvolle Kalender- oder Terminübersicht bieten.
- Terminarten visuell unterscheidbar darstellen.
- Jede Farbe zusätzlich durch Text, Icon oder Terminart kennzeichnen.
- Ein Termin muss eindeutig zuordenbar sein zu:
  - Tier
  - Tierart
  - Tier-ID
  - Interessent/Bewerbung
  - Standort
  - Terminart
  - Datum und Uhrzeit
  - Status
- Gleichnamige Tiere dürfen nicht verwechselt werden.
- Kennenlerntermine müssen fachlich vor der endgültigen Vermittlung liegen.
- Terminvorschläge müssen zwischen Mitarbeiter und Interessent nachvollziehbar abgestimmt werden können.
- Abgelehnte, stornierte oder hinfällige Termine dürfen nicht als aktive Termine erscheinen.
- Terminänderungen müssen persistent sein und nach Refresh beziehungsweise erneutem Login erhalten bleiben.

### Abnahmekriterien

- Alle drei Terminarten sind im Mitarbeiterkalender sichtbar und eindeutig unterscheidbar.
- Kalender und Detail-/Listenansicht zeigen konsistente Daten.
- Terminvorschlag, Bestätigung, Änderung und Absage funktionieren konsistent.
- Keine verwaisten Termine nach abgelehnter Bewerbung oder beendetem Prozess.

---

## AP 12: Automatische Nachkontrollen

### Ziel

Nach einer erfolgreichen Vermittlung soll eine Nachkontrolle automatisch erzeugt und in der Mitarbeiteransicht sowie im Kalender sichtbar werden.

### Anforderungen

- In der Mitarbeiteransicht bei Bewerbungen/Vermittlungen einen klaren Tab oder Filter für Nachkontrollen bereitstellen.
- Nach erfolgreicher Vermittlung automatisch eine Nachkontrolle erzeugen.
- Den vorhandenen fachlichen Zeitraum beziehungsweise vorhandene Konfiguration verwenden. Falls kein Zeitraum definiert ist, keinen beliebigen Wert fest codieren, sondern als `BLOCKED` dokumentieren und eine zentrale Konfigurationsstelle vorschlagen.
- Automatisch erzeugten Termin im Kalender anzeigen.
- Nachkontrolle eindeutig mit Vermittlung, Tier, Interessent und Standort verknüpfen.
- Bei Rücknahme, Korrektur oder Statusänderung entsprechende Konsistenz sicherstellen.
- Keine doppelte Nachkontrolle bei wiederholtem Request oder Refresh erzeugen.

### Abnahmekriterien

- Genau eine Nachkontrolle pro dafür vorgesehener Vermittlung.
- Nachkontrolle erscheint automatisch in Tab/Filter und Kalender.
- Persistenz nach Refresh und erneutem Login.
- Keine Duplikate bei wiederholter Verarbeitung.

---

## AP 13: Rollenübergreifendes Zusammenspiel

### Ziel

Interessenten- und Mitarbeiteransicht müssen denselben fachlichen Prozess und Status konsistent abbilden.

### Zu prüfender Prozess

1. Interessent erstellt beziehungsweise besitzt ein Profil.
2. Matching liefert Tiere.
3. Tier wird betrachtet beziehungsweise gemerkt.
4. Bewerbung wird erstellt.
5. Mitarbeiter prüft die Bewerbung.
6. Kennenlerntermin wird vorgeschlagen und abgestimmt.
7. Tier wird ggf. reserviert.
8. Vermittlung wird abgeschlossen.
9. Nachkontrolle wird geplant.
10. Spätere Änderungen werden beiden Rollen korrekt angezeigt.

### Anforderungen

- Einheitliches Statusmodell als Source of Truth im Backend beziehungsweise in der Datenbank.
- Keine widersprüchlichen Statusanzeigen zwischen Rollen.
- Jede Mutation muss persistent sein.
- Sichtbare deutsche Statusbezeichnungen konsistent verwenden.
- Reservierungs- und Vermittlungsinformationen eindeutig einem Tier und einer Bewerbung zuordnen.
- Nicht berechtigte Rollen dürfen interne Daten oder Aktionen nicht sehen.
- Interessenten sollen nur die für sie notwendigen personenbezogenen beziehungsweise internen Informationen sehen.

### Abnahmekriterien

- Der vollständige Prozess funktioniert ohne manuelle Datenbankkorrektur.
- Statusänderungen erscheinen nach Refresh/erneutem Login korrekt.
- Keine widersprüchlichen oder doppelt wirkenden Einträge.
- Rollen sehen nur vorgesehene Informationen und Aktionen.

---

## AP 14: Eigener Bereich „Merkliste“

### Ziel

Die Merkliste erhält einen eigenen, direkt erreichbaren Bereich und darf nicht am Ende einer immer länger werdenden Profilseite versteckt sein.

### Anforderungen

- Eigener Navigationspunkt beziehungsweise klar abgegrenzter Bereich `Merkliste`.
- Gemerkte Tiere anzeigen.
- Direkte Navigation zum jeweiligen Tierprofil beibehalten.
- Entfernen aus der Merkliste ermöglichen, falls bereits vorhanden.
- Keine bestehende, funktionierende Merkliste neu implementieren. Nur Navigation/Platzierung verbessern und Regression testen.

### Abnahmekriterien

- Merkliste ist direkt erreichbar.
- Gemerkte Tiere bleiben nach Refresh vorhanden.
- Tierprofil kann aus der Merkliste geöffnet werden.

---

## AP 15: Bereich „Meine Benachrichtigungen“

### Ziel

Interessenten benötigen einen eigenen Bereich für relevante Status- und Terminänderungen.

### Mindestereignisse

- neuer Terminvorschlag
- Termin bestätigt, geändert oder abgesagt
- Bewerbung geprüft, angenommen oder abgelehnt
- Reservierungsstatus geändert
- Vermittlungsstatus geändert
- Vermittlung nachträglich zurückgezogen/beendet
- Tier nach Vermittlung als verstorben gemeldet

### Anforderungen

- Eigener Bereich `Meine Benachrichtigungen`.
- Benachrichtigungen müssen dem richtigen Nutzer zugeordnet sein.
- Erstellungszeitpunkt und verständliche deutsche Nachricht anzeigen.
- Gelesen/Ungelesen nur ergänzen, wenn die bestehende Architektur dies ohne unnötige neue Komplexität unterstützt.
- Keine vertraulichen internen Mitarbeiterinformationen offenlegen.
- Ereignisse idempotent verarbeiten, damit keine Duplikate entstehen.

### Abnahmekriterien

- Relevante Statusereignisse erzeugen genau eine verständliche Benachrichtigung.
- Benachrichtigung bleibt nach Refresh vorhanden.
- Falsche Nutzer erhalten keine Benachrichtigung.

---

## AP 16: Verstorbene Tiere und zurückgezogene Vermittlung

### Ziel

Wenn ein bereits vermitteltes Tier verstirbt beziehungsweise eine Vermittlung aus diesem Grund nachträglich beendet oder zurückgezogen wird, muss der betroffene Interessent informiert werden. Das Tier darf anschließend nicht mehr regulär für Interessenten entdeckt oder als verfügbar dargestellt werden.

### Anforderungen

- Fachlichen Status beziehungsweise vorhandenen Beendigungsgrund `verstorben` korrekt verwenden.
- Betroffenen Interessenten benachrichtigen.
- Status der Bewerbung/Vermittlung in der Interessentenansicht aktualisieren.
- Tier aus öffentlich sichtbaren Such-, Entdecken- und Matching-Ergebnissen entfernen.
- Tier nicht physisch löschen, wenn historische Vermittlungs-, Bewerbungs- oder Nachkontrolldaten bestehen.
- Admins und autorisierte Mitarbeitende müssen historische Daten weiterhin nachvollziehen können.
- Andere Beendigungsgründe nicht automatisch als `verstorben` behandeln.
- Caches beziehungsweise vorberechnete Matching-Ergebnisse berücksichtigen, sodass das Tier nicht weiterhin angeboten wird.

### Abnahmekriterien

- Verstorbenes Tier ist für normale Interessenten nicht mehr auffindbar oder als verfügbar dargestellt.
- Betroffener Interessent erhält eine deutsche Benachrichtigung.
- Bewerbung und Vermittlung zeigen den korrekten aktuellen Zustand.
- Historie bleibt für berechtigte Rollen erhalten.

---

# 5. Technische Leitplanken

## Architektur

- Frontend: Darstellung, Eingabe, Navigation und Benutzerfeedback.
- Backend: Fachlogik, Validierung, Statusübergänge, Rechteprüfung und Orchestrierung.
- Datenbank: persistente Daten, Beziehungen, Constraints, Kataloge und transaktionale Konsistenz.
- Keine zweite Fach- oder Matching-Logik im Frontend.
- Bestehende Dateinamen und Projektstruktur nur ändern, wenn technisch zwingend und in diesem Bericht begründet.

## Datenintegrität

- Foreign Keys und Constraints respektieren.
- Keine blinden Cascade Deletes.
- Statusänderungen transaktional ausführen, wenn mehrere zusammengehörige Datensätze betroffen sind.
- Automatische Vorgänge wie Benachrichtigungen und Nachkontrollen idempotent gestalten.
- Seeds mehrfach ausführbar machen, ohne unkontrollierte Duplikate.

## Rollen und Berechtigungen

- Berechtigungen serverseitig prüfen.
- Interessenten sehen nur eigene Bewerbungen, Termine und Benachrichtigungen.
- Mitarbeitende verwalten nur fachlich vorgesehene Daten ihres Standorts, sofern das bestehende Rollenmodell dies verlangt.
- Admins behalten die vorgesehene Gesamtübersicht.

## Benutzerfeedback

Für alle relevanten Mutationen sichtbares deutsches Feedback bereitstellen:

- gespeichert
- erstellt
- geändert
- gelöscht/archiviert
- fehlgeschlagen

Mehrfachklicks dürfen nicht unbeabsichtigt doppelte Datensätze, Termine, Nachkontrollen oder Benachrichtigungen erzeugen.

---

# 6. Verbindliche Tests

## 6.1 Regressionstests

Nach Änderungen mindestens prüfen:

- Login und Session je Rolle
- Profil laden und speichern
- Tiere entdecken
- Matching
- Tierdetailseite
- Merkliste
- Bewerbung
- Mitarbeiteransicht
- Terminverwaltung
- Reservierung
- Vermittlung
- Nachkontrolle
- Benachrichtigungen
- Adminsicht auf historische Daten

## 6.2 End-to-End-Hauptfall

1. Interessent anmelden.
2. Profil mit konsistenten Bereitschaften ausfüllen.
3. Matching ausführen.
4. Tier öffnen.
5. Tier merken und über Merkliste erneut öffnen.
6. Bewerbung absenden.
7. Als Mitarbeiter Bewerbung prüfen.
8. Kennenlerntermin vorschlagen.
9. Als Interessent Termin bestätigen.
10. Als Mitarbeiter reservieren.
11. Vermittlung abschließen.
12. Automatisch erzeugte Nachkontrolle in Tab und Kalender prüfen.
13. Status und Benachrichtigungen als Interessent prüfen.
14. Refresh und erneuten Login in beiden Rollen durchführen.

## 6.3 Verstorbene-Tier-Fall

1. Bereits vermittelte Bewerbung auswählen.
2. Vermittlung mit Grund `verstorben` beenden/zurückziehen.
3. Benachrichtigung des betroffenen Interessenten prüfen.
4. Status in Interessentenansicht prüfen.
5. Sicherstellen, dass das Tier nicht mehr in Entdecken, Suche oder Matching erscheint.
6. Historie in Mitarbeiter-/Adminansicht prüfen.

## 6.4 Demodaten-Tests

- Standortanzahl und Tiere je Standort ausgeben.
- Verteilung je Tierart ausgeben.
- Fische und Reptilien explizit prüfen.
- doppelte Tiernamen innerhalb kritischer Kontexte prüfen; gleiche Namen sind erlaubt, müssen aber über ID/Tierart/Standort eindeutig bleiben.
- realistische Altersbereiche prüfen.
- fehlende Rasse/Unterart prüfen.
- Seed zweimal ausführen und auf unbeabsichtigte Duplikate prüfen.

## 6.5 ID-Tests

- parallele Inserts
- nächste IDs/Anzeigenummern
- keine Kollisionen
- keine Wiederverwendung gelöschter IDs
- intakte Foreign Keys nach Migration

## 6.6 Session-Tests

- Refresh direkt nach Login
- Refresh nach Aktivität
- Inaktivität unter 20 Minuten
- Inaktivität von 20 Minuten
- Request nach Session-Ablauf
- jede Benutzerrolle

---

# 7. Definition of Done

Diese Phase ist erst abgeschlossen, wenn:

- [ ] Startseite und zentrale UI modern, professionell und konsistent wirken.
- [ ] alle Emojis entfernt beziehungsweise durch klassische Icons ersetzt sind.
- [ ] kein sichtbarer englischer UI-Text vorhanden ist.
- [ ] Bezirk und Standort keine Filteroptionen auf der Tiere-entdecken-Seite sind.
- [ ] `Besondere Bedürfnisse` aus dem Interessentenprofil entfernt ist.
- [ ] Spezialfutter, regelmäßige Pflege und täglicher Auslauf unter `Wozu wären Sie bereit?` verfügbar und persistent sind.
- [ ] Tieraufnahme, bestehende Tierdaten und Interessentenprofil fachlich konsistent zugeordnet sind.
- [ ] tierartspezifische Gesundheitsfragen funktionieren.
- [ ] jedes Tier eine fachlich sinnvolle Rassen-/Unterartangabe besitzt.
- [ ] Demo-Alterswerte realistisch sind.
- [ ] ungefähr 20 Demotiere pro Standort vorhanden sind.
- [ ] Tierarten einschließlich Fischen und Reptilien angemessen vertreten sind.
- [ ] individuelle, auch mehrsprachige Tiernamen verwendet werden.
- [ ] alle relevanten IDs automatisch eindeutig und fortlaufend vergeben werden.
- [ ] Refresh die Session nicht beendet.
- [ ] automatische Abmeldung nach 20 Minuten Inaktivität funktioniert.
- [ ] Mitarbeiterkalender Kennenlern-, Vermittlungs- und Nachkontrolltermine unterscheidbar zeigt.
- [ ] Nachkontrollen nach erfolgreicher Vermittlung automatisch und ohne Duplikate erzeugt werden.
- [ ] Interessenten- und Mitarbeiterstatus konsistent sind.
- [ ] Merkliste einen eigenen Bereich besitzt.
- [ ] `Meine Benachrichtigungen` relevante Ereignisse korrekt anzeigt.
- [ ] bei verstorbenen vermittelten Tieren der betroffene Interessent informiert wird.
- [ ] verstorbene Tiere nicht mehr für Interessenten angeboten werden.
- [ ] alle definierten Tests erfolgreich sind oder verbleibende Punkte nachvollziehbar als `BLOCKED`/`DEFERRED` dokumentiert sind.

---

# 8. Erwarteter Abschlussbericht von Claude Code

Nach Abschluss **keine weiteren Features oder Optimierungen beginnen**.

Nur folgenden Bericht ausgeben:

## DONE

- bereits korrekt vorgefundene Punkte
- umgesetzte Änderungen
- betroffene Dateien
- Datenbankmigrationen/Seed-Änderungen
- erfolgreich ausgeführte Tests

## BLOCKED

Für jeden blockierten Punkt:

- konkrete Anforderung
- technische/fachliche Ursache
- benötigte Entscheidung oder fehlende Information
- kleinstmöglicher nächster Schritt

## DEFERRED

Nur Punkte, deren Umsetzung das bestehende System vor der Demo unverhältnismäßig gefährden würde, jeweils mit Begründung.

## Kennzahlen

- Anzahl Standorte
- Gesamtzahl Demotiere
- Tiere pro Standort
- Verteilung je Tierart
- Anzahl Fische
- Anzahl Reptilien
- Anzahl geprüfter E2E-Szenarien
- Testergebnisse

## Demo-Checkliste

Kurze reproduzierbare Schritte für:

1. Interessenten-Flow
2. Mitarbeiter-Flow
3. Kalender/Nachkontrolle
4. Benachrichtigung bei verstorbenem Tier
5. Admin-/Historienkontrolle

Danach: **STOP. Keine zusätzlichen Änderungen ohne neue ausdrückliche Anforderung.**
