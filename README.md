# Tanken-App (SpritCheck)

Spritpreise in der Umgebung, ohne Werbung, Tracking oder Datensammelei.

* **Preise:** Markttransparenzstelle für Kraftstoffe (Bundeskartellamt) über die freie
  [Tankerkönig-API](https://creativecommons.tankerkoenig.de) (CC BY 4.0).
  Dafür ist ein kostenloser Schlüssel nötig: https://onboarding.tankerkoenig.de
* **Karte & Ortssuche:** © OpenStreetMap-Mitwirkende (Kacheln + Nominatim)

| Ordner | Inhalt |
|---|---|
| `docs/` | **Fertige Web-App** – wird über GitHub Pages ausgeliefert |
| `web/` | Quelltext der Web-App (`src/app.html`) und Build-Skript |
| `ios/` | Native iOS-App in SwiftUI (braucht einen Mac mit Xcode) |

## Web-App aufs iPhone bringen

1. Im Repository **Settings › Pages** öffnen.
2. *Source:* **Deploy from a branch**, Branch **main**, Ordner **/docs**, **Save**.
3. Nach 1–2 Minuten ist die App unter `https://<benutzername>.github.io/<repository>/` erreichbar.
4. Diese Adresse auf dem iPhone in **Safari** öffnen → Teilen → **Zum Home-Bildschirm**.
5. App starten, Tankerkönig-Schlüssel eintragen.

Der Schlüssel wird nur im Browser deines iPhones gespeichert, nicht im Code. Das
Repository kann deshalb öffentlich sein.

## Datenschutz
* Keine Werbung, keine Analyse, keine Cookies, keine nachgeladenen Fremd-Skripte.
* Standort nur auf Knopfdruck, nicht gespeichert, vor dem Senden auf ca. 1 km gerundet.
* Kontakt nur zu Tankerkönig, tile.openstreetmap.org und (bei Ortssuche) nominatim.openstreetmap.org.

## Web-App ändern
`web/src/app.html` bearbeiten, dann bauen (bettet Leaflet ein und schreibt nach `docs/`):

```
npm pack leaflet@1.9.4 && tar xzf leaflet-1.9.4.tgz
python web/build.py package/dist
```
