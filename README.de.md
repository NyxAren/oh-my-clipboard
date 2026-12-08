<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="oh-my-clipboard-Symbol">
</p>

<h1 align="center">oh-my-clipboard</h1>

<p align="center">
  Ein schlanker, kostenloser Open-Source-Zwischenablage-Manager für macOS.<br>
  <a href="README.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <b>Deutsch</b>
</p>

> Diese Übersetzung wurde maschinell erstellt. Wenn dir etwas seltsam oder falsch vorkommt, sag uns bitte in einem Issue oder Pull Request Bescheid.

---

Drücke ⇧⌘V, um unten auf dem Bildschirm alles anzuzeigen, was du kopiert hast, und wähle eine Karte, um sie in die App einzusetzen, die du gerade benutzt hast. Dein Verlauf bleibt auf deinem Mac.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/shots/shelf-en-dark.jpg">
    <img src="docs/shots/shelf-en-light.jpg" width="860" alt="Die Kartenleiste am unteren Bildschirmrand">
  </picture>
</p>

[Website](https://nyxaren.github.io/oh-my-clipboard/)

## Weniger ist mehr

oh-my-clipboard macht genau eine Sache: Es merkt sich, was du kopierst, und lässt dich es erneut einsetzen. Es hat gerade genug Funktionen für den täglichen Gebrauch und nichts, was du nie anfassen wirst.

- **Kostenlos und Open Source**: kein Konto, kein Abo, keine Werbung
- **Winzig**: Download von etwa 3 MB, mit Apples eigenen Frameworks gebaut; die einzige Drittkomponente ist Sparkle, das die Updates übernimmt
- **Privat**: keine Cloud-Synchronisierung, keine Analysedaten; dein Verlauf verlässt nie deinen Mac

## Funktionen

- **Kartenleiste** unten auf dem Bildschirm, farblich passend zur App, aus der du kopiert hast
- **Eigener Kurzbefehl**: standardmäßig ⇧⌘V; nimm in den Einstellungen jede andere Kombination auf
- **Zurück einsetzen** mit ↩, als reinen Text mit ⇧↩ oder die ersten neun Karten mit ⌘1–⌘9
- **Suche** beim Tippen, mit Filtern wie `app:safari`, `type:image` (`text`, `rich`, `link`, `image`, `file`) und `date:today` (`yesterday`, `7d`, `30d`, `2026-05`)
- **Vorschau** mit der Leertaste; kopieren ohne Einsetzen mit ⌘C; löschen mit ⌫ und widerrufen mit ⌘Z
- **Datenschutz zuerst**: ignoriert Passwortmanager und als vertraulich markierte Inhalte, lässt dich beliebige Apps ausschließen und löscht Einträge automatisch nach der gewählten Aufbewahrungsdauer
- **Töne**, wenn ein Kopiervorgang klappt und wenn du aus der Leiste einsetzt (abschaltbar)
- **Automatische Updates**: zeigt die Neuerungen und lädt und installiert mit einem Klick; auf Wunsch auch Vorabversionen
- **Acht Sprachen**: English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français und Deutsch. Standardmäßig wird die Sprache deines Macs verwendet; eine andere wählst du unter **Einstellungen › Allgemein › Sprache**

## Voraussetzungen

- macOS 26 oder neuer
- Zum Bauen aus dem Quellcode: Command Line Tools (`xcode-select --install`); das vollständige Xcode ist nicht nötig

## Installation

Wähle **eine** Methode pro Mac (siehe [Installationsmethoden nicht mischen](#mixing)).

### A. Eine veröffentlichte Version laden

1. Lade die neueste `.dmg` von [Releases](https://github.com/NyxAren/oh-my-clipboard/releases) und ziehe oh-my-clipboard in den Ordner „Programme“.
2. Die App ist noch nicht von Apple notarisiert, daher blockiert Gatekeeper sie beim ersten Öffnen. Öffne **Systemeinstellungen › Datenschutz & Sicherheit**, scrolle nach unten und klicke auf **Dennoch öffnen**.

### B. Aus dem Quellcode bauen

```zsh
scripts/make-cert.sh   # lokales Signaturzertifikat erstellen (einmal pro Mac)
scripts/bundle.sh      # bauen, nach ~/Applications installieren und starten; nach neuen Änderungen erneut ausführen
```

### Nach der Installation

Aktiviere oh-my-clipboard unter **Systemeinstellungen › Datenschutz & Sicherheit › Bedienungshilfen**. Ohne diese Berechtigung kann eine gewählte Karte nicht in die App eingesetzt werden, die du benutzt hast.

## Updates

Einmal täglich prüft die App, ob es eine neuere Version gibt. Wenn ja, zeigt ein Fenster die Neuerungen; klicke auf **Update installieren**, und die App lädt das Update, ersetzt sich selbst und startet neu. Verlauf und Einstellungen bleiben erhalten. Außerdem kannst du jederzeit **Nach Updates suchen …** im Menü der Menüleiste wählen.

Um Vorabversionen auszuprobieren, aktiviere **Vorabversionen einbeziehen** unter **Einstellungen › Über**.

Updates werden mit [Sparkle](https://sparkle-project.org) verteilt und vor der Installation anhand einer Signatur geprüft. Die Prüfung lädt die Update-Liste von `nyxaren.github.io` und das Update selbst von GitHub und sendet nichts außer App-Name und Version. Weder Inhalte der Zwischenablage noch persönliche Daten verlassen deinen Mac. **Automatisch nach Updates suchen** kannst du an derselben Stelle ausschalten.

<a id="mixing"></a>
## Installationsmethoden nicht mischen

- Die Berechtigung für Bedienungshilfen hängt am **Signaturzertifikat** der App, nicht an ihrem Namen. Veröffentlichte Versionen und deine eigenen Builds sind mit unterschiedlichen Zertifikaten signiert.
- Wechselst du von einer veröffentlichten Version zu einem eigenen Build (oder umgekehrt), behandelt macOS sie als andere App: Der Schalter in den Bedienungshilfen wirkt eingeschaltet, aber das Einsetzen funktioniert nicht.
- `bundle.sh` installiert nach `~/Applications`, die `.dmg` dagegen nach `/Applications`. Gibt es beide, startet beim Anmelden womöglich die ältere Kopie.
- Wenn du wechselst: **entferne** oh-my-clipboard aus den Bedienungshilfen, füge es erneut hinzu und lösche die App am anderen Ort.

## Verlauf und Einstellungen auf einen anderen Mac übertragen

1. Beende oh-my-clipboard auf beiden Macs über die Menüleiste.
2. Verlauf: Kopiere den gesamten Ordner `~/Library/Application Support/OhMyClipboard/` (`clips.sqlite`, `clips.sqlite-wal` und `clips.sqlite-shm` müssen zusammen übertragen werden).
3. Einstellungen:

   ```zsh
   defaults export com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # auf dem alten Mac
   defaults import com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # auf dem neuen Mac
   ```

Dein Verlauf kann Passwörter enthalten. Übertrage ihn per AirDrop oder USB-Stick statt über einen Cloud-Speicher und lösche die Zwischendateien danach.

## Mitwirken

Fehlerberichte und Ideen sind in den [Issues](https://github.com/NyxAren/oh-my-clipboard/issues) willkommen. Bevor du einen Pull Request öffnest:

- Öffne bei allem, was über eine kleine Korrektur hinausgeht, zuerst ein Issue, damit wir uns auf den Ansatz einigen können.
- Ergänze oder aktualisiere Tests für das Verhalten, das du änderst, und stelle sicher, dass `scripts/test.sh` durchläuft.
- Beschränke jeden Pull Request auf eine Änderung und beschreibe, was sie tut und wie du sie geprüft hast.
- Füge bei Änderungen an der Oberfläche Vorher-nachher-Screenshots im hellen und dunklen Modus bei (`scripts/shelf-snapshot.sh` erzeugt sie in allen Sprachen).
- Übersetzungen außer Englisch und traditionellem Chinesisch, in der App und in den READMEs, wurden maschinell erstellt. Korrekturen von Muttersprachlern sind sehr willkommen.

## Entwicklung

```zsh
scripts/test.sh                        # Unit-Tests (mit --filter <Name> nur einen Teil ausführen)
scripts/e2e-capture.sh                 # End-to-End-Test mit privater Zwischenablage und temporärer Datenbank
scripts/shelf-snapshot.sh <Ordner>     # Leiste und Einstellungsfenster mit Beispieldaten in allen Sprachen rendern
```

Oberflächentexte stehen auf Englisch im Code; die Übersetzungen liegen in `Sources/ClipMac/Resources/<Sprache>.lproj/`. Wenn du einen Text hinzufügst oder änderst, aktualisiere auch `Localizable.strings` in jedem Sprachordner; die Tests prüfen, dass jeder Text in jede Sprache übersetzt ist. Wenn du einen Text nicht übersetzen kannst, öffne den Pull Request trotzdem und weise darauf hin, dann ergänzen wir ihn.

Wird das Programm mit `--watch-pasteboard` gestartet, verweigert es den Start, sofern du nicht auch eine temporäre `--db` angibst. So schreiben Tests nie in deinen echten Verlauf.

## Lizenz

[MIT](LICENSE). Für Updates wird [Sparkle](https://sparkle-project.org) verwendet, ebenfalls unter MIT-Lizenz.
