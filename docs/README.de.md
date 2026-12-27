<p align="right"><a href="../README.md">English</a> | Deutsch</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../images/icon-dark.png">
    <img src="../images/icon-light.png" width="128" alt="Yummy-Symbol">
  </picture>
</p>

<h1 align="center">Yummy</h1>

<p align="center">
  Text kopieren, den man nicht markieren kann.<br>
  Eine native Mac-App für Text in Bildern, Videos, gescannten PDFs, Fehlermeldungen, Bildschirmfreigaben und Handschrift.
</p>

<p align="center">
  <a href="https://github.com/zzuuuiii/Yummy/releases/latest/download/Yummy.dmg"><b>Yummy laden</b></a> (DMG, ab macOS 14, Apple Silicon und Intel)
</p>

<p align="center">
  <img src="../images/demo.gif" width="720" alt="Yummy: Rahmen um den Text in einem Foto ziehen, in TextEdit einsetzen">
</p>

<kbd>⇧</kbd><kbd>⌘</kbd><kbd>2</kbd> drücken, einen Rahmen um Text auf dem Bildschirm ziehen, einsetzen. Yummy läuft komplett auf deinem Mac, nichts wird hochgeladen.

**Fühlt sich an wie ein Teil von macOS.** Yummy nutzt die Bereichsauswahl des Systems, es geht also genau wie ein Bildschirmfoto. Die Einstellungen sehen aus wie die Systemeinstellungen mit Liquid Glass, Yummy folgt Hell und Dunkel und der Systemsprache und hat kein Konto, keine Werbung und kein Fenster, das im Weg ist. Gebaut nur mit Apples eigenen Frameworks (AppKit, SwiftUI, Vision und dem Apple-Intelligence-Modell auf dem Gerät).

## Was es kann

- **Auswahl wie beim Bildschirmfoto:** die Bereichsauswahl des Systems. Die Leertaste wählt ein Fenster, Esc bricht ab.
- **Gedruckter Text** mit Apples Vision. **Handschrift, Formeln, Sonderzeichen und Emoji** liest Apples Sprachmodell auf dem Gerät, wenn es verfügbar ist (macOS 27 auf Apple Silicon mit Apple Intelligence).
- **Behält den Aufbau:** Absätze, Listen und getrennte Wörter bleiben erhalten, Tabellen landen als Spalten in Numbers oder Excel.
- **QR-Codes:** werden gelesen, Links darin öffnen sich gleich im Standardbrowser (abschaltbar).
- **Auch Bilder:** aus der Zwischenablage oder aus Dateien über „Öffnen mit“ im Finder.
- **Stört nicht:** läuft im Hintergrund ohne Symbol in der Menüleiste und startet bei der Anmeldung. Öffnest du die App, erscheinen ihre Einstellungen.
- Beliebiger Tastaturkurzbefehl, mehrere kurze Töne (und ein tiefer, wenn kein Text da ist), auf Wunsch ein Vorschaubild wie nach einem Bildschirmfoto.
- **Kurzbefehle, Spotlight und Siri:** die Aktion „Text vom Bildschirm kopieren“.
- `yummy://capture` und `yummy://clipboard` für Kurzbefehle, Raycast oder Alfred.

Yummy erfindet keinen Text: Kann es etwas nicht sicher lesen, kopiert es nichts und spielt den tiefen Ton.

## Installieren

1. `Yummy.dmg` laden und Yummy in den Ordner „Programme“ ziehen.
2. Yummy öffnen. Weil es nicht von Apple notarisiert ist, blockiert macOS den ersten Start. Dann unter Systemeinstellungen > Datenschutz & Sicherheit auf „Trotzdem öffnen“ klicken.
3. Beim ersten Aufnehmen Yummy die Bildschirmaufnahme erlauben.

Yummy spricht Deutsch und Englisch und folgt der Systemsprache. Updates von GitHub installiert es selbst im Hintergrund, auch wenn du es gerade nicht benutzt, und die Freigabe für die Bildschirmaufnahme bleibt erhalten. Abschalten lässt sich das in den Einstellungen.

## Datenschutz

Den Bildschirm liest Yummy nur, wenn du einen Bereich auswählst. Die Erkennung läuft auf deinem Mac, der Verlauf der letzten Texte liegt nur im Arbeitsspeicher. Ins Internet geht nur die Suche nach Updates bei GitHub.

## Selbst bauen

```sh
./build.sh                # bauen und in /Applications installieren
./build.sh --no-install   # nur bauen, erzeugt auch Yummy.dmg
```

Braucht Xcode 26 oder neuer. Ohne Zertifikat wird die App ad hoc signiert. Veröffentlichte Versionen werden auf GitHub gebaut und signiert (`.github/workflows/release.yml`). Die Töne erzeugt `scripts/sounds.py`.

## Lizenz

GPL-3.0

Foto in der Demo: National Park Service, gemeinfrei.
