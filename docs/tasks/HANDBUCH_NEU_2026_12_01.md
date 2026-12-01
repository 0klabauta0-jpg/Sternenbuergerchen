# Neues Handbuch mit Bildplaetzen (01.12.2026)

## Ziel / Problem
Es gibt drei Handbuecher, keines beschreibt den aktuellen Stand vollstaendig:
- `docs/User-Handbuch.md` (Mai 2026): Textnachschlagewerk, veraltet (FOB-Ablauf, alte Befehle).
- `docs/handbook/spiel_handbuch.html` (Juli 2026): Projektvorstellung, veraltet.
- `docs/player_guide/index.html` (Stand 24.11.2026): oeffentliche Spielanleitung fuer den Windows-Playtest, bewusst knapp, ohne Technikteil.

Gewuenscht (User, 01.12.2026): ein neues Handbuch, das in dieser Reihenfolge erklaert
1. worum es im Spiel geht und was es kann,
2. wie man es spielt und welche Moeglichkeiten es gibt, mit konkreten Werten,
3. die Technik dahinter.
Es soll fuer Screenshots vorbereitet sein. Die Aufnahmen selbst werden zurueckgestellt und spaeter bei Durchgaengen gemacht.

## Umfang
- Neue Seite `docs/handbook/handbuch.html` (eine Datei, laeuft per `file://` ohne Server und ohne externe Abhaengigkeiten).
- Jede Bildstelle ist ein `<figure data-shot="<id>">` mit Motiv und Weg dorthin. Fehlt `docs/handbook/shots/<id>.png`, zeigt die Seite einen beschrifteten Platzhalter.
- Bildliste `docs/handbook/SCREENSHOTS.md`: ID, Motiv, Weg im Spiel, Status. Grundlage fuer den spaeteren Aufnahmedurchgang.
- Inhalte werden gegen den aktuellen Code geprueft (Code gewinnt gegen Vertraege). Werte mit Quelldatei.

## Nicht-Ziele
- Keine Screenshots in diesem Task.
- Keine Code-, Daten- oder Spielaenderung.
- Die drei alten Handbuecher bleiben unveraendert liegen. Ob sie entfernt oder verlinkt werden, entscheidet der User.
- Keine Workbench nach `html_report_workbench_contract.md`: das Handbuch ist kein Report unter `docs/reports/`.

## Relevante Dokumente
`docs/PROJECT_BRIEF.md`, `docs/ARCHITECTURE.md`, `docs/GLOSSARY.md`, `docs/player_guide/` (inkl. `SOURCE_NOTES.md`), Vertraege unter `docs/dev/`, neueste Eintraege in `docs/IMPLEMENTATION_STATUS.md`.

## Akzeptanzkriterien
- Drei Teile in der gewuenschten Reihenfolge: Ueberblick, Spielen (mit Werten), Technik.
- Jede genannte Zahl ist im Code/Daten belegt; Unbelegtes ist als offen markiert.
- Jede Bildstelle hat eine eindeutige `data-shot`-ID und steht in `SCREENSHOTS.md`.
- Seite oeffnet per `file://` ohne Konsolenfehler; Platzhalter sichtbar; lesbar bei 375 px und 1920 px Breite.

## Betroffene Dateien
- `docs/handbook/handbuch.html` (neu)
- `docs/handbook/SCREENSHOTS.md` (neu)
- `docs/handbook/shots/` (spaeter, Aufnahmen)
- `docs/tasks/HANDBUCH_NEU_2026_12_01.md` (diese Datei)
- `docs/IMPLEMENTATION_STATUS.md` (Eintrag)

## Lokale Pruefung
Seite im Browser per `file://` oeffnen, Konsole pruefen, Breiten 375/1920, Stichproben der Werte gegen den Code.

## Risiken / offene Punkte
- Das Projekt aendert sich schnell; Werte veralten. Die Seite nennt ihren Codestand (Commit).
- Arbeitsbasis: Branch vom aktuellen `main`, nicht von `integration/core-foundation` (dieser ist 1352 Commits hinter `main`).
- Aufnahmedurchgang (Folge): Bilder unter `docs/handbook/shots/<id>.png` ablegen, Status in `SCREENSHOTS.md` pflegen.
