# SpritCheck – Spritpreise ohne Werbung und Tracking (iOS)

## Woher kommen die Daten?

* **Preise:** OpenStreetMap enthält **keine** Spritpreise. In Deutschland müssen alle
  Tankstellen jede Preisänderung an die **Markttransparenzstelle für Kraftstoffe (MTS-K)**
  des Bundeskartellamts melden. Daraus speisen sich *alle* Tankstellen-Apps.
  SpritCheck holt die Preise direkt über die freie **Tankerkönig-API** (CC BY 4.0) –
  ohne Zwischenserver eines App-Anbieters.
* **Karte:** OpenStreetMap-Kacheln (`tile.openstreetmap.org`).
* **Ortssuche:** Nominatim (OpenStreetMap), nur wenn du einen Ort eintippst.

## Datenschutz

* Keine Werbung, kein Tracking, keine Analyse- oder Fremd-SDKs, kein Konto.
* Der Standort wird **nur** beim Tippen auf den Standort-Knopf abgefragt und nicht gespeichert.
* Option „Standort runden“ (Standard: an): An Tankerkönig geht nur eine ca. 1 km genaue
  Position. Die Entfernungen berechnet die App lokal.
* Netzwerkanfragen laufen ohne Cookies und ohne Cache (nur die Kartenkacheln werden gecacht).
* Der API-Schlüssel liegt im iOS-Schlüsselbund.

Was die Dienste trotzdem sehen: Tankerkönig sieht deine IP-Adresse und die (gerundete)
Position, der OSM-Kachelserver die IP und den Kartenausschnitt.

## Einrichtung

1. **API-Schlüssel holen:** https://onboarding.tankerkoenig.de, kostenlos, nur E-Mail nötig.
2. **Mac mit Xcode** (15 oder neuer) installieren.
3. Projekt erzeugen – entweder
   * mit XcodeGen: `brew install xcodegen`, dann im Ordner `xcodegen` ausführen und
     `SpritCheck.xcodeproj` öffnen, **oder**
   * von Hand: In Xcode *File › New › Project › iOS App* (SwiftUI, Name „SpritCheck“)
     anlegen, die erzeugte `ContentView.swift` und `…App.swift` löschen und alle Dateien
     aus `SpritCheck/` ins Projekt ziehen. Unter *Target › Info* den Schlüssel
     `Privacy – Location When In Use Usage Description` mit einem kurzen Text hinzufügen.
     Mindestversion: iOS 17.
4. Unter *Signing & Capabilities* dein Team wählen (eine kostenlose Apple-ID reicht,
   die App läuft dann 7 Tage und muss danach neu aufgespielt werden; mit dem
   Entwicklerprogramm für 99 €/Jahr ein Jahr).
5. iPhone per Kabel anschließen, als Ziel wählen, ▶︎ drücken. Auf dem iPhone ggf.
   *Einstellungen › Datenschutz › Entwicklermodus* aktivieren und dem Entwickler
   unter *Allgemein › VPN & Geräteverwaltung* vertrauen.
6. In der App den API-Schlüssel eintragen – fertig.

## Dateien

| Datei | Inhalt |
|---|---|
| `SpritCheckApp.swift` | Einstiegspunkt |
| `Models.swift` | Tankstelle, Spritsorten, Preisformat (1,73⁹) |
| `Networking.swift` | Tankerkönig-Client, Nominatim-Suche, Standort, Schlüsselbund |
| `StationsViewModel.swift` | Logik: Suche, Sortierung, Rundung, 2-Min-Cache |
| `ContentView.swift` | Liste, Suche, Sortenwahl |
| `OSMMapView.swift` | Karte mit OSM-Kacheln und Preis-Markern |
| `SettingsView.swift` | Schlüssel, Umkreis, Datenschutz, Lizenzen |

Hinweis: Tankerkönig bittet darum, nicht öfter als nötig abzufragen. Die App fragt nur
auf Knopfdruck bzw. beim Herunterziehen der Liste ab und hält identische Anfragen
2 Minuten im Cache.
