# Session: Hostverlust ohne Reentranz beim Peer-Abbau

## Ziel und Ursache
Ein entfernter Hostverlust soll die Client-Session einmalig in den Lobbyzustand zurückführen. In drei getrennten Godot-Prozessen stürzten beide Clients unmittelbar nach dem Disconnect-Signal mit Signal 11 ab. Der Session-Owner ersetzte den ENet-Peer synchron innerhalb des Multiplayer-Signals, das während `SceneMultiplayer.poll()` ausgelöst wird. Der verzögerte Abbau ist eine eng begrenzte Korrektur dieser Reentranz; ein nativer Stack als endgültiger Ursachennachweis liegt nicht vor.

## Umfang, Zustandsbesitz und Grenzen
`MultiplayerSession` bleibt Besitzer von Verbindung und Peer. Nur entfernt ausgelöster Disconnect wird bis zum nächsten Deferred-Aufruf verschoben. Die beobachteten API- und Peer-Instanzen müssen noch aktuell sein, damit ein alter oder mehrfacher Callback keine neu aufgebaute Verbindung entfernt. Lokales geordnetes Schließen bleibt synchron. Keine Änderungen an Teamheimat, Weltzustand oder Save-Format.

## Akzeptanz und Prüfung
- Drei isolierte Prozesse: Hostverlust, zwei Client-Prozesse bleiben am Leben, je ein Disconnect und Idle.
- Alter und doppelter Callback dürfen einen neuen Peer nicht entfernen.
- Beide Clients beenden sich geordnet vor dem Host; bestehende Sessionprüfungen bleiben funktionsfähig.
- Jedes Prozessprofil liegt unter einem separat überprüften Temp-Pfad; echte Spielstände bleiben unberührt.

Rot: `%TEMP%/sb_h1_multiproc_hostfirst_5b3d8fcae1864db48d7aa65d7937c404`, zwei Client-Signal-11 direkt nach Host-Disconnect, Host Exit 0. Ohne Netfox ebenfalls reproduziert (`%TEMP%/sb_h1_multiproc_no_netfox_c12c3fcefcb84196a5f910c36eecc56b`); keine Heimatszenen beteiligt. Vorheriger Clients-first-Vergleich `%TEMP%/sb_h1_multiproc_ordered_28045e1964cd46b5be7a25429e8279d8` Exit 0, mit ObjectDB-/Resource-Warnungen beim Beenden.

Erste grüne Hostverlustprobe `%TEMP%/sb_h1_multiproc_fix_565f6ee5d25f4bd99d6467151be8cdd3`: 3/0 je Client, 1/0 Host, alle Exit 0. Wiederholung `%TEMP%/sb_h1_multiproc_verify_e0b6f0a05e7547ff80bc52fe71f1f29a`: 7/0 je Client einschließlich neuer Peerinstanz und zwei alter Callbacks, 1/0 Host, alle Exit 0. Diese beiden Läufe nutzten die funktional identische Session-only-Variante des H1-Testskripts; eigenständiger Verifier und weitere Nachläufe folgen.

## Dateien und offene Punkte
`scripts/multiplayer/multiplayer_session.gd`, `scripts/tests/review_h1_session_disconnect_multiprocess.gd`. Der blockierende Start zweier realer Teamheimaten und die produktive Integration sind unabhängig offen. Die oben beschriebenen Prüfungen sind keine Mehrspieler-Spielabnahme.

Eigenständiger Session-Verifier `%TEMP%/sb_h1_multiproc_standalone_d8fca3db96c24451932ca7e739253e5b`: Hostverlust 1/0 Host und 7/0 je Client, alle Exit 0, ohne Fehler-/Warnzeilen; geordnete Abmeldung 3/0 Host und 2/0 je Client, alle Exit 0, beide Clients mit bestehender ObjectDB-Warnung und Resource-ERROR beim Prozessende. Vorhandene Sessionprüfungen `%TEMP%/sb_h1_session_regress_cd8623025d5e48238a6557782f4e27a3`: Session 22/0 und Versus 20/0 ohne Fehler-/Warnzeilen. H1-Autoritätsprobe mit versionierter Legacy-Testfixture `%TEMP%/sb_h1_authority_fixture_e5ace241586143e5ab78ac014b66f737`: 110/0, Exit 0; zwei UID-Warnungen, erwartete Fremdstand-Warnung sowie ObjectDB-Warnung und ein Resource-ERROR beim Beenden. Erster Lauf ohne erforderliche Fixture war 99/1 und wurde nicht als bestanden gewertet. Die Autoritätsprobe verwendet weitere H1-Kandidaten im Worktree; sie belegt keine Freigabe auf Integrationsbasis.
