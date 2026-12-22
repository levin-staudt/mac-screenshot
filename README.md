<div align="center">
  <img src="docs/images/icon.png" width="100" alt="">
  <h1>Mac Screenshot</h1>
  <p>Bildschirm aufnehmen, Details markieren und das Ergebnis direkt kopieren.<br>In der macOS-Menüleiste, ohne Umweg über eine Datei.</p>
  <a href="https://github.com/levin-staudt/mac-screenshot/releases/latest/download/Mac-Screenshot.zip"><img src="docs/images/download.svg" width="284" height="46" alt="Mac Screenshot für macOS herunterladen (ZIP)"></a>
  <p>macOS 15 oder neuer · Apple Silicon und Intel · Deutsch<br>
    <a href="https://github.com/levin-staudt/mac-screenshot/releases/latest">Release und Prüfsumme</a> ·
    <a href="#installation">Installation</a> ·
    <a href="https://github.com/levin-staudt/mac-screenshot/issues">Feedback</a>
  </p>
</div>

![Der Editor von Mac Screenshot zeigt eine Beispielstatistik mit gelb markierter Wochenstrecke. Ein roter Pfeil und eine Beschriftung weisen auf die längste Radtour hin.](docs/images/editor.png)

## Von der Aufnahme zum fertigen Bild

1. Drücke **⌃⌥1** und ziehe einen Bereich auf. Mit **⌃⌥2** wählst du ein Fenster, mit **⌃⌥3** nimmst du den Bildschirm unter dem Mauszeiger auf.
2. Für das ganze Bild drücke bei sichtbarer Vorschau **⌘C** zum Kopieren oder **⌘S** zum Speichern als PNG in **Downloads**. Die Vorschau schließt sich nach erfolgreichem Export.
3. Zum Bearbeiten klicke auf die Vorschau unten rechts. Im Editor kannst du etwa mit **A** einen Pfeil ziehen, mit **T** eine Notiz schreiben oder mit **B** private Angaben schwärzen.
4. Kopiere das fertige Bild mit **⌘C** oder speichere es mit **⌘S** als PNG.

Klicke in der Menüleiste auf die **vier Ecken**. Oben wählst du den Aufnahmebereich. Unten kannst du die letzte Aufnahme bearbeiten oder ein vorhandenes **Bild öffnen …**. Zum Öffnen einer Datei brauchst du keine Berechtigung zur Bildschirmaufnahme.

<p align="center">
  <img src="docs/images/menu-light.png" width="46%" alt="Das helle Menü mit den drei Aufnahmearten und Bild öffnen">
  <img src="docs/images/menu-dark.png" width="46%" alt="Das dunkle Menü mit der letzten Aufnahme und ihren Pixelmaßen">
</p>

## Installation

1. [Mac-Screenshot.zip herunterladen](https://github.com/levin-staudt/mac-screenshot/releases/latest/download/Mac-Screenshot.zip), entpacken und **Mac Screenshot** in den Ordner **Programme** ziehen.
2. Öffne die App und entscheide, ob sie bei jeder Anmeldung starten soll. Unter **… → Einstellungen → Allgemein** kannst du deine Wahl jederzeit ändern. Die App hat kein Dock-Symbol.
3. Bei der ersten Aufnahme fragt macOS nach deiner Erlaubnis. Du findest die Freigabe unter **Systemeinstellungen → Datenschutz & Sicherheit → Bildschirm- & Systemaudioaufnahme**. Starte die App neu, wenn macOS dazu auffordert.

> [!IMPORTANT]
> Die App ist lokal signiert und nicht von Apple notarisiert. macOS kann den ersten Start blockieren. Lies in diesem Fall [Apples Hinweise zum sicheren Öffnen von Apps](https://support.apple.com/de-de/102445). Alternativ kannst du Mac Screenshot [aus dem Quellcode bauen](#selbst-bauen).

## Einstellungen

Klicke im Menü auf **… → Einstellungen** oder drücke **⌘,** bei aktiver App. Im selben Menü findest du die manuelle Update-Suche und **Mac Screenshot beenden**.

- **Tastenkürzel** lassen sich für Bereich, Fenster und Bildschirm einzeln ändern. Klicke auf ein Kürzel und drücke die gewünschte Kombination mit ⌃, ⌥ oder ⌘. F-Tasten funktionieren auch allein. Esc bricht die Eingabe ab, ⌫ deaktiviert das Kürzel und der Pfeil daneben stellt den Standard wieder her.
- **Nach der Aufnahme** bleibt die Vorschau standardmäßig acht Sekunden sichtbar. Solange der Zeiger darüber liegt, bleibt sie offen. Du kannst die Dauer ändern oder Aufnahmen direkt im Editor öffnen. Das automatische Kopieren des unbearbeiteten Originals ist anfangs ausgeschaltet.
- Unter **Updates** ist die automatische Suche voreingestellt. Mac Screenshot prüft alle 24 Stunden, ob auf GitHub eine neue stabile Version verfügbar ist. Du kannst die tägliche Suche ausschalten oder **Nach Updates suchen …** wählen. Die Installation beginnt erst auf deinen Wunsch.

## Updates installieren

Ab Version **1.3.0** kannst du neue Versionen unter **Einstellungen → Updates → Installieren und neu starten** direkt übernehmen. Die App lädt das ZIP und die zugehörige Signatur von GitHub, prüft sie vor dem Entpacken und ersetzt die bisherige App. Falls die neue Version nicht startet, versucht der Updater, die vorherige Version wiederherzustellen. Die Einstellungen bleiben erhalten.

Die Installation benötigt Schreibzugriff auf den Ordner der App. Wenn du noch eine ältere Version verwendest, beende sie und ersetze sie einmalig durch den aktuellen Download in „Programme“. Eine Deinstallation ist nicht nötig. macOS kann erneut nach Berechtigungen fragen.

Speichere deine Änderungen und schließe die Editorfenster vor dem Update. Ist noch eine Aufnahme im Arbeitsspeicher, fragt Mac Screenshot vor dem Neustart nach. Über **Aufnahme öffnen** kannst du sie sichern.

## Kürzel in der Vorschau

Solange die schwebende Vorschau sichtbar ist, gelten **⌘C** und **⌘S** für die Aufnahme, auch wenn gerade eine andere App aktiv ist. Du musst die Vorschau dafür nicht anklicken. Die Datei enthält die volle Auflösung. Bei gleichem Dateinamen hängt Mac Screenshot eine Nummer an. Wenn macOS nach dem Zugriff auf „Downloads“ fragt, erlaube ihn zum direkten Speichern.

Über das Speichersymbol kannst du einen anderen Zielordner wählen. Im Editor öffnet **⌘S** weiterhin den Speicherdialog. Nach dem Schließen der Vorschau sind die Kürzel wieder frei.

## Werkzeuge und Tastenkürzel

| Taste | Aktion |
| --- | --- |
| V | Auswählen und verschieben, mit ⌫ löschen, Text per Doppelklick ändern |
| P / H | Freihandstift oder Textmarker |
| A / R / O | Pfeil, Rechteck oder Ellipse zeichnen. Mit ⇧ gelingen feste Winkel, Quadrate und Kreise. |
| T / N | Text oder fortlaufende Nummer einfügen |
| B / C | Schwärzen oder zuschneiden |
| ⌘Z / ⇧⌘Z | Rückgängig oder wiederholen |
| ⌘+ / ⌘− / ⌘0 | Zoom ändern oder Bild einpassen |
| Esc | Aufnahme abbrechen, Auswahl aufheben oder Editor schließen |

## Wo bleiben meine Bilder?

Mac Screenshot nimmt nur auf Anforderung auf. Bilder bleiben auf deinem Mac und werden nicht hochgeladen. Die Update-Suche fragt ausschließlich die Versionsinformationen auf GitHub ab.

**Letzte Aufnahme** öffnet das zuletzt aufgenommene oder importierte Bild einschließlich Bearbeitungen. Ein neues Bild ersetzt diesen Eintrag. Geöffnete Editorfenster bleiben erhalten. Speichere wichtige Bilder vor dem Beenden, denn die App legt sie nicht automatisch auf der Festplatte ab.

## Selbst bauen

Das Swift-Package verwendet SwiftUI, AppKit, ScreenCaptureKit, Core Graphics und ImageIO ohne externe Abhängigkeiten. Führe im Projektverzeichnis mit Xcode 26 oder neuer Folgendes aus.

```sh
swift test
./script/build_and_run.sh --verify
```

Der zweite Befehl baut, signiert und startet `dist/Mac Screenshot.app`. Bei einem geänderten Build kann macOS erneut nach der Bildschirmfreigabe fragen. Mit `./script/package.sh` erstellst du ein universelles ZIP für Apple Silicon und Intel.

<details>
<summary><strong>Signierte Updates veröffentlichen</strong></summary>

1. Erhöhe die Versions- und Buildnummer in <code>Resources/Info.plist</code>. Führe <code>swift test</code> aus.
2. Erzeuge auf dem Signier-Mac mit <code>./script/package.sh --signed</code> das ZIP, die Ed25519-Signatur und die Prüfsumme.
3. Veröffentliche <code>Mac-Screenshot.zip</code>, <code>Mac-Screenshot.zip.sig</code> und <code>Mac-Screenshot.zip.sha256</code> unverändert im selben stabilen GitHub-Release. Der Tag entspricht der Version mit vorangestelltem <code>v</code>.

Der private Schlüssel bleibt im Schlüsselbund. Für einen eigenen Fork die Repository-Adressen in <code>UpdateRelease.swift</code> sowie den Schlüsselbund-Dienst in <code>script/sign-update.swift</code> ändern. Vor dem ersten Build mit <code>swift script/sign-update.swift --setup</code> einen Schlüssel erzeugen und die öffentliche Ausgabe in <code>Resources/UpdatePublicKey.txt</code> übernehmen. Bereits installierte Apps akzeptieren nur ihren bisherigen Prüfschlüssel. Die Update-Signatur ersetzt keine Apple-Notarisierung.

</details>
