# R14: Kamera-Fenster fuer spaetere Gefechtsmessung

## Ziel und Ursache
Die vorbereitete reale Gefechtsprofilsonde vergleicht nur Kamera-Endpunkte. Ein zwischenzeitlicher Schwenk zurueck zum Ausgangspunkt bleibt dadurch unbemerkt. Ein solcher Lauf darf nicht als Messreihe mit fester Kamera gelten.

## Umfang und Nichtziele
Im opt-in Testverifier die Kameraidentitaet und relevanten Projektions-/Posewerte waehrend jedes beobachteten Process-Frames protokollieren und eine Abweichung oder fehlende Kamera fuer das Profilfenster ablehnen. Keine Spiel-/Kamera-/Actorwerte manipulieren, keine Produktionslogik aendern. Das ist eine frameweise Beobachtung, kein Nachweis fuer Render-Subframes oder GPU-Dauer; Instrumentierungsaufwand ist separat auszuweisen.

## Akzeptanz
Ein kleiner Test prueft konstante, zwischenzeitlich geaenderte und zurueckgesetzte sowie verlorene/ersetzte Kamera; keine Zwischenaenderung darf durch gleiche Endpunkte verdeckt werden. Bestehende echte Gefechts-/Profilprobe bleibt funktional; parallel ausgefuehrte Tests sind keine Leistungswerte. 24/96 reale Figuren, genug lange Kampfdauer, native GPU und drei isolierte Wiederholungen bleiben eigene offene Kriterien.

## Dateien und Risiken
Test-only `scripts/tests/review_r14_real_combat_probe.gd`, eigener Kamerabeobachter-/Verifier unter `scripts/tests` und diese Taskdatei. Pro-Frame-Abfragen sind Messaufwand; Kamera-Samples koennen Aenderungen zwischen Process-Frames nicht ausschliessen. Nicht aus einem Profilgate eine Produkt- oder Performancefreigabe ableiten.

## Vorbereitungsstand 03.12.2026
Die opt-in Kamera-Sonde erfasst Identitaet, Transform, Projektion, Bildausschnitt und aktive Kamera an jedem beobachteten Process-Frame. `review_r14_camera_observer_verifier.gd`: 5/0 unter paralleler Last; konstante Kamera, zwischenzeitliches Hin- und Zurueckbewegen, Projektionsaenderung, geloeschte und ersetzte Kamera. `review_r14_real_combat_probe.gd --check-only` geparst. Keine Leistungsmessung. Ein erster echter Profillauf wurde durch eine waehrenddessen vorgenommene Testquellaenderung nicht als quellfester Beleg gewertet; finaler quellfester Funktionslauf folgt. Rohprofil ist kein GPU-Nachweis.

## Quellfester echter Pfad, Funktionsprobe
Teststand `bb1f45029`, eigenes Profil `%TEMP%/sb_r14_camera_real_pinned_20261203`, Log `%TEMP%/sb_r14_camera_real_pinned_20261203.log`, Evidenz `Godot/app_userdata/Sternenbuergerchen/r14_real_combat_probe.json` im genannten Profil. Normales GM01/Early: Bewegung, 21 Kontakte, 21 Feuereintraege und 8 Schadenssignale mit Trefferzuordnung bestanden. Nach 54 statt verlangten 120 Nachtrefferframes endete die Mission; die Endpunktpruefung und die neue Pro-Frame-Pruefung lehnten den Profilstand ab (16 bestanden/3 erwartete Gate-Fehler, Exit 1). 439 Beobachtungen, erste Aenderung an `transform` und `size`; zwei UID-Fallbacks. Kein Leistungs- oder GPU-Ergebnis, vier Spieler- plus acht Gegnerfiguren statt 24/96. Die beobachteten Process-Frames decken keine Zwischenzeit innerhalb eines Frames ab.

Unabhaengige Wiederholung auf integriertem Stand `462ba9f8d`: Kamerabeobachter 5/0, Exit 0, ohne Fehler-/Warnzeilen; `%TEMP%/sb_r14_camera_independent_cc71d52137a6455684764b6bcfc18de5/camera.log`. Keine neue Leistungsmessung.

## Folge: unverfaelschte Zielvariante und Lebensdauerdiagnose
Die Vorbereitungsprobe kann testweise den bereits authored Patrouillenmarker statt des Verteidigungsmarkers ueber denselben regulaeren TAKE-/GO-Weg ansteuern. Karte, Gegner, HP, Positionen, Zeit und Spielregeln bleiben unberuehrt; beide Routen sind verschiedene Spielsituationen und keine direkt vergleichbare Performance-Messreihe. Das Artefakt erfasst zusaetzlich den Process-Frame des ersten zugeordneten Treffers und den vom echten Meta-Owner bereits publizierten Missionsergebnisstand, falls vorhanden. Die Kamera wird weiterhin nicht festgesetzt; die Messung lehnt fehlende Stabilitaet und zu kurze Nachtrefferzeit ab.

## Natuerlicher Patrouillen-Zielweg 03.12.2026
Auf Teststand `6fdbadb24` ueber normale GM01/Early-Kartenauswahl, regulären Drop und TAKE/GO zum authored `spawn_enemy_patrol`: echte Bewegung, bei 1073 Process-Frame-Samples unveraenderte aktive Kamera. Kein Kontakt, kein Schuss, kein Treffer; der echte Meta-Owner meldete `victory` / `objective_capture`, die Mission wurde regulaer beendet. Das Profilgate lehnte das fehlende Trefferfenster und den nicht verfuegbaren Kamera-Endpunkt ab: 13/6, Exit 1. Keine Spielwerte erzwungen und kein Gefechts- oder Leistungsbeleg. Log `%TEMP%/sb_r14_patrol_natural_20261203.log`, strukturiertes Artefakt im gleichnamigen Temp-Profil unter `Godot/app_userdata/Sternenbuergerchen/r14_real_combat_probe.json`. Andere Route als der Verteidigungsmarker; keine vergleichbare Leistungsmessung.

Ein weiterer test-only Zielparameter nutzt die authored `spawn_alpha`-Position als normales TAKE-/GO-Ziel ausserhalb des Objective-Kreises. Dies kann einen laengeren normalen Kontakt ermoeglichen, garantiert ihn aber nicht; keinerlei erzwungene Gegner, Treffer, Stoppuhr oder Kamera. Ein solcher abweichender Einsatzweg ist ein Funktionsversuch, kein direkter Performancevergleich mit anderen Zielen.

Die unveraenderte `spawn_alpha`-Zielvariante auf `c5a78ecdc` ergab Bewegung und 19234 beobachtete Process-Frames mit stabiler Kamera, jedoch keinen Contact/Schuss/Treffer; der reguläre 180-s-Beobachtungstimeout endete mit 14/5, Exit 1. Zwei UID-Fallbacks. `%TEMP%/sb_r14_origin_natural_20261203.log` und strukturiertes Artefakt im zugehörigen Temp-Profil. Kein Kampf-/Leistungsbeleg.

Ein weiterer test-only Versuch gibt ueber den normalen TAKE-/GO-Handler eine selbst gewaehlte Flankenposition `objective_point + (-128,40)` ausserhalb des authored Capture-Radius 96 vor. Das ist eine normale Bewegungsentscheidung, keine Versetzung einer Figur; Pfad, Kontakt, Schaden, Missionsende und Kamera verbleiben beim Spiel. Andere Zielposition bedeutet andere Spielsituation und keinen direkten Zeitvergleich.

Der folgende Messvorbereitungsversuch trennt Kameraeinstellung vor Kontakt vom eigentlichen Nachtrefferfenster: Die vollstaendige Route wird weiterhin beobachtet und ihr erster Wechsel berichtet; als Profil-Gate gelten unveraenderte aktive Kamera ueber die erste korrelierte Trefferbeobachtung und alle 120 anschliessenden Beobachtungen. Die Rohsamples vor dem ausgewiesenen ersten vollstaendig beobachteten Process-Frame duerfen nicht in die Messreihe einfliessen. Gleiche Engine, Seed, Akteure, Renderer, Bildausschnitt und mindestens drei isolierte Durchlaeufe bleiben Pflicht; Process-Frame-Abtastung ist kein GPU- oder Subframe-Nachweis.

Die vorherige Flankenprobe (`72537b63d`) zeigte echten Kampf und 120 Nachtrefferframes, aber eine weitere Kamerabewegung sieben Frames nach dem ersten Treffer; 17/1, Exit 1. `%TEMP%/sb_r14_flank_hitwindow_20261203.log` (anschliessender Teststand `e7263e0ce`).

Der folgende Test-only Suchlauf beobachtet ohne Kamerabefehle weiter und sucht innerhalb des begrenzten realen Gefechts ein Fenster mit 120 lueckenlos aufeinanderfolgenden abgeschlossenen Process-Frame-Samples, einer an allen 121 Framegrenzen unveraenderten aktiven Kamera und mindestens einem darin vom Combatowner korrelierten Schadensereignis. Vorherige Kamerawechsel werden samt Zaehlung getrennt dokumentiert, nicht als stabil ausgegeben; nur das durch inclusive Framegrenzen markierte Fenster ist fuer eine spaetere Auswertung vorgesehen. Kein Ereignis, keine Frameabfolge oder Spielzeit wird erzwungen. Fehlender Treffer, lueckenhafte Samples, Kameraverlust oder Timeout schlagen das Gate fehl. Auch ein positiver Funktionstest unter Fremdlast ist keine Leistungs- oder GPUfreigabe.

Der Test-only Fensterhelper prueft mit 7/0 explizit fehlende, doppelte und zu kurze Frames sowie zu fruehen und falsch zugeordneten Schaden (`%TEMP%/sb_r14_frame_window_20261203.log`). Das ist ein funktionaler Gate-Test unter Last, keine Performancebewertung.

## Natuerliches stabiles Kampffenster, Funktionsbeleg
Quellstand `58cba3b54`, normaler GM01/Early-Flankenweg, Profil `%TEMP%/sb_r14_flank_rolling_20261203` und Log `%TEMP%/sb_r14_flank_rolling_20261203.log`: echte Bewegung, 23 Contacts, 23 Feuereintraege, sechs korrelierte Schadenssignale; Test 18/0, Exit 0. Die Kamera aenderte sich vor dem akzeptierten Fenster dreimal; im ausgewaehlten Bereich 2957–3076 sind exakt 120 zusammenhaengende Process-Frame-Samples und vier echte zugeordnete Schadensereignisse enthalten, die Kamera wurde an 121 Grenzen als unveraendert beobachtet. Seit dem ersten Treffer vergingen 136 Frames. Zwei UID-Fallbacks. Headless bei paralleler Last, vier Alpha-/acht Bravo-Figuren, Instrumentierungs- und Abtastgrenzen: nur Funktions-/Machbarkeitsnachweis, keine Leistungsbewertung, kein GPU-/24-/96-Figurennachweis. Fuer eine Leistungsaussage muessen Fenster, Anzahl und Kamera auf unveraendertem Stand reproduzierbar bleiben und mindestens drei isolierte native Durchlaeufe erfolgen.

Unabhaengige Integrationspruefung auf `5da428dbd`: Fensterpruefer 7/0 und Kamerabeobachter 7/0, je Exit 0, ohne Fehler-/Warnzeilen; `%TEMP%/sb_r14_window_independent_b3f6bc7834e0466a9e702ac647943750/`. Dies ist keine neue Leistungs- oder GPU-Messung.
