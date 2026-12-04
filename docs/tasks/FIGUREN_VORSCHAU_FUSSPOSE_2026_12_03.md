# Fußhaltung in der Figuren-Vorschau

## Befund und Ziel

In der echten Personal-/Ausrüstungsvorschau kippen die Tripo-Stiefel bei mehreren Rüstungen, obwohl die A-Pose eine stehende Figur zeigen soll. Sichtreferenz ist die native Seitensicht mit vier Rüstungen in `E:/sb-verification-20261203/sb_figur_rig_20261203/preview/tafel.png`. Die Fußhaltung soll der importierten Sohlenlage entsprechen und in Körperrichtung zeigen.

## Umfang und Vertrag

Nur die A-Pose der Tripo-Soldaten in `personnel_body_preview.gd` und ihre Prüfungen ändern. Der gewählte Figurenkörper, der bestehende Rüstungs- und Waffensocket-Pfad sowie der Kenney-Rückfall bleiben erhalten. Einsatzanimationen und importierte Skeleton-/Skin-Dateien bekommen keine Korrektur aus einer statischen UI-Pose. Grundlage sind `docs/dev/graphics_reference_revision_contract.md`, `docs/dev/unit_facing_visual_contract.md` und der Stilguide.

## Akzeptanz und Prüfung

Im tatsächlichen Vorschauaufbau über alle vier Rüstungen beide Füße mit und ohne Waffen prüfen. Der Foot/Toes-Abschnitt zeigt vorwärts. Die flächengewichtete Unterseite der geskinnten Sohle liegt innerhalb von 5° zur Horizontalen. Front-, Seiten- und Schrägansicht bei gleicher Godot-Kamera und Beleuchtung vergleichen. Die verbleibende natürliche Modellform und Einsatzbewegung getrennt beurteilen.

## Ursache und Änderung

Die bisherige kürzeste Drehung richtete den Knochenvektor von der Ferse zu den Zehen aus und übernahm dabei die Restverdrehung aus dem neu gerichteten Schienbein. Die konstante Neigung der Knochenachse betrug −17,46°. Ein Gegenversuch mit reiner Bone-Ruheorientierung zeigte im nativen Bild noch stärker angehobene Sohlen. Die importierte Knochenrichtung beschreibt die sichtbare Sohlenfläche nicht zuverlässig.

Der Vorschaupfad verwendet je Stiefel eine im importierten Skelettraum kalibrierte Sohlenrichtung. Er richtet erst die vollständige Orientierung am Boden aus und dreht danach in Blickrichtung. Das Ergebnis wird relativ zum bereits gerichteten Schienbein gesetzt. Die Kalibrierung berücksichtigt die Einflüsse der Skin-Gewichte von Fuß-, Zehen- und Schienbeinknochen. Für jede Seite gehen 24–46 nach unten gerichtete Dreiecke aus dem Sohlenbereich in die flächengewichtete Messung ein. Eine spätere Änderung des importierten Körpermodells erfordert eine erneute Messung.

## Ergebnis

- Godot 4.6.2: 63 bestandene und 21 fehlgeschlagene Prüfungen am alten Code, **84/0** am Kandidaten. Der Test rekonstruiert die Skin-Positionen aus den importierten Mesh-/Bind-Daten und prüft standardmäßig 4 Rüstungen × 3 Ausrüstungszustände. Gemessene Neigung der acht Sohlen bisher 4,3–15,1°, mit Korrektur 0,5–4,3°. Logs `E:/sb-verification-20261203/sb_preview_feet_red_4e7eef92b06a461b8178e67ebcceb000/{geometry_red,geometry_green_final}.log`.
- Native Galerie aus dem echten `PersonnelBodyPreview` mit D3D12/Forward+, RTX 4070 Ti SUPER und gleichem Licht, Modell, Kamerawinkel und 1280 × 720 Fenster. Begutachtet wurden Front, erhöhte Ansicht und die Seitenreihe. Die Stiefel stehen flacher, insbesondere die schwere Rüstung. Sie zeigen weiterhin Formdetails und kleine Asymmetrien ihres Meshs. Bildtafeln unter `E:/sb-verification-20261203/sb_preview_feet_native_9e3f3f7b92d94f449cb7a8598798c387/{before_real,candidate}/tafel.png`. SHA-256 vorher `84806227f6ccbc5aa37ec5e54268f4895b78d23cdb8bc54d4f130858a64292f4`, Kandidat `c0f7e73683ccf609fd691a3d8f2e4a75038849211f53c73c8cae56528305732b`.
- Modellkatalog 209/0, Einsatzanimationsfälle 48/0. Alle finalen Nachläufe Exit 0 ohne Engine-/Skriptfehler oder Ressourcenreste. Logs `E:/sb-verification-20261203/sb_preview_feet_neighbors_cc7cef83df0c422b99b62fab44cb27c6/{catalog,combat}.log`. Für den Leselauf verifizierte bestehende Importdaten eingebunden und die benötigten generierten Remaps der identischen Modellquellen lokal vorbereitet.
- Die Waffenhaltung in der statischen A-Pose und die visuelle Güte der Lauf-, Hock- und Zielbewegungen im Einsatz bleiben gesonderte Befunde. Die Messprobe oben deckt die stehende Vorschau ab.
