# Review: kleine Rechtecke beim Hinweispfeil

## Ziel und Ursache
Der Kampagnenhinweispfeil darf bei kleinen Ziel- und Ausweichflaechen keine Enginefehler erzeugen. Das Schrumpfen um einen Pixel erzeugt bei Dimensionen unter zwei Pixeln negative Innenflaechen, die `Rect2.intersects` nicht akzeptiert.

## Umfang und Nichtziele
Nur die Kollisionspruefung des Hinweispfeils behandeln. Leere Innenflaechen besitzen keine Flaeche fuer die Ueberlappungspruefung; die Pfeilplatzierung fuer normal grosse Ziele und Hindernisse bleibt unveraendert. Keine Aenderung an Tutorial-Reihenfolge oder Spielzustand.

## Grundlagen
Review-Arbeitsplan 02.12.2026 Paket 8; `docs/ARCHITECTURE.md`; `scripts/tests/campaign_hint_arrow_component_verifier.gd`; `scripts/tests/campaign_hint_arrows_flow_verifier.gd`.

## Akzeptanz
0/1/2 Pixel Breite oder Hoehe bei Zielen und Ausweichflaechen verursachen keine Enginefehler. Normal grosse Elternflaechen und Nachbarn werden unveraendert zugeordnet, blockierende Nachbarn bleiben blockierend. Der betroffene Kampagnenpfad wird mit isoliertem Profil geprueft; Assertions, Enginefehler und Ressourcenreste getrennt berichten.

## Dateien und Pruefung
`scripts/ui/campaign_hint_arrow.gd`, `scripts/tests/campaign_hint_arrow_component_verifier.gd`, diese Task-Datei. Komponentenpruefung vor/nach Fix, danach Kampagnenpfad im Wegwerfprofil.

## Risiken und offene Punkte
Ein 0 bis 2 Pixel grosses Hindernis hat nach dem bestehenden Ein-Pixel-Innenabstand keine nutzbare Innenflaeche. Diese Flaeche wird deshalb bei der Pfeilkollision ignoriert; das aendert keine Regel fuer normal grosse Flaechen.

## Ergebnis
- Komponentenpruefung vor dem Fix: 77 bestanden, 12 fehlgeschlagen und negative Rect2-Enginefehler. Nachher: **89/0**, keine Fehler-/Leakzeilen.
- `world_pause_meta_verifier` im Wegwerfprofil: **23/0**, null Meldungen `Rect2 size is negative`; der vor dem Fix auf demselben Pfad beobachtete Fehler trat nicht auf. Zwei UID-Fallback-Warnungen und ObjectDB-/ein Ressourcenrest beim Beenden bleiben. Keine Aussage ueber den vollstaendigen Schiffsverlustpruefer.
