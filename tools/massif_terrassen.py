"""Paket A4: Terrassen-Massive in Kartenfelder schreiben (gemeinsam fuer tools/schaukasten_karte_bauen.py und tools/massive_setzen_a4.py).

Nicht direkt aufrufen. Regeln (Entwurf A + Bjoern 29.11. 13:35: Hauptplateau 9, Terrasse 6, Terrasse 4, Sockel 1, dann Halde zum Boden):

Eingabe: `stufen` = {Feld: neue Stufe} fuer alle Felder des Massivs (>= 1), `felder` = {Feld: Kartenfeld-Dict} (wird veraendert).
 - Sockel (Stufe 1): bleibt begehbar (flache Stufe zum Boden), keine Sperre.
 - Terrasse (Stufe L >= 2) = zusammenhaengende Felder gleicher Stufe. Ring je Feld, von der tieferen Seite gezaehlt:
     Nachbar ist Boden (nicht im Massiv): Ring 1 beginnt dort (Halde 2 Ringe + Krone + Randfeld + Oberseite);
     Nachbar ist tiefere Terrasse oder Sockel: die Wand steht direkt, Ring 3 beginnt dort (Krone + Randfeld + Oberseite).
   Ring 1 Halde aussen (Stufe max(1, rund(0,15 L)), gesperrt, sichtsperrend), Ring 2 Halde innen (rund(0,35 L)), Ring 3 Wandkrone (L - 1,
   gesperrt, sichtsperrend), Ring 4 Randfeld (L, begehbar, sichtsperrend, Deckung 25), ab Ring 5 Oberseite (L, begehbar, offen).
   Terrassen ohne Ring 4 (zu schmal) sind Kulisse: alles ab Ring 3 gesperrt auf Stufe L.
 - Objekte auf gesperrten Feldern werden entfernt, auf begehbaren bleiben sie. Rampen im Massiv entfallen (ramp_direction -1).
"""
import math
from collections import deque

DIRS = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]
HALDE_AUSSEN = 0.15
HALDE_INNEN = 0.35
RANDFELD_DECKUNG = 25
SPERR_DECKUNG = 55

# Abbildung der heutigen Stufen der Satelliten-Karte auf die neuen Terrassenstufen (EINE Stelle; Bjoern 29.11. 13:35):
# 8 -> 9 (Hauptplateau), 6 -> 6, 4 -> 4, 2 -> 1 (Sockel); Zwischenstufen 1 -> 1, 3 -> 4, 5 -> 6.
STUFEN_ABBILDUNG = {0: 0, 1: 1, 2: 1, 3: 4, 4: 4, 5: 6, 6: 6, 8: 9}


def neue_stufe(alt):
    return STUFEN_ABBILDUNG[alt]


def runde(x):
    return int(math.floor(x + 0.5))


def halde_stufe(t, ring):
    return max(1, runde((HALDE_AUSSEN if ring <= 1 else HALDE_INNEN) * t))


def objekt_entfernen(f):
    for k in ("object_type_id", "object_height", "object_rotation_degrees", "object_scale"):
        f.pop(k, None)


def feld_setzen(f, stufe, begehbar, sicht, deckung):
    f.update({"height_level": stufe, "walkable": begehbar, "blocks_los": sicht, "cover_value": deckung,
              "ramp_direction": -1, "surface_type": "rock"})
    if f.get("edge_type") == "slope":
        f["edge_type"] = "cliff"


def terrassen_schreiben(felder, stufen):
    """Schreibt die Terrassen. Gibt {'ringe': {Feld: Ring}, 'terrassen': [{stufe, felder, kulisse}]} zurueck."""
    ringe = {}
    terrassen = []
    gesehen = set()
    for start in sorted(stufen):
        if start in gesehen:
            continue
        stufe = stufen[start]
        comp = {start}
        schlange = deque([start])
        while schlange:
            c = schlange.popleft()
            for d in DIRS:
                n = (c[0] + d[0], c[1] + d[1])
                if n not in comp and stufen.get(n) == stufe:
                    comp.add(n)
                    schlange.append(n)
        gesehen |= comp
        if stufe <= 1:
            for c in comp:
                f = felder[c]
                f.update({"height_level": 1, "ramp_direction": -1})
                if f.get("edge_type") == "slope":
                    f["edge_type"] = "cliff"
            terrassen.append({"stufe": stufe, "felder": len(comp), "kulisse": False, "sockel": True})
            continue
        ring = {}
        schlange = deque()
        untergrenze = {}                  # Felder an einer tieferen Terrasse/Sockel: mindestens Ring 3 (Krone), nie Halde
        for c in sorted(comp):
            r0 = None
            terrasse_unten = False
            for d in DIRS:
                n = (c[0] + d[0], c[1] + d[1])
                ns = stufen.get(n, 0)
                if n not in felder:
                    continue              # ausserhalb der Karte: das Gelaende laeuft im Kartenring weiter (landscape L4), keine Halde am Rand
                if n not in stufen:
                    r = 1                 # Boden
                elif ns < stufe:
                    r = 3                 # tiefere Terrasse / Sockel: Wand direkt
                    terrasse_unten = True
                else:
                    continue
                r0 = r if r0 is None else min(r0, r)
            if terrasse_unten:
                untergrenze[c] = 3
                r0 = max(r0, 3)
            if r0 is not None:
                ring[c] = r0
                schlange.append(c)
        # Breitensuche mit kleinstem Ring (mehrere Startwerte): sortiert nach Startring abarbeiten
        schlange = deque(sorted(schlange, key=lambda c: (ring[c], c)))
        while schlange:
            c = schlange.popleft()
            for d in DIRS:
                n = (c[0] + d[0], c[1] + d[1])
                if n not in comp:
                    continue
                neu = max(ring[c] + 1, untergrenze.get(n, 0))
                if n not in ring or ring[n] > neu:
                    ring[n] = neu
                    schlange.append(n)
        if not ring:
            # Terrasse ohne tiefere Nachbarn (Senke in einem hoeheren Massiv): begehbar, offen.
            for c in comp:
                feld_setzen(felder[c], stufe, True, False, 0)
            terrassen.append({"stufe": stufe, "felder": len(comp), "kulisse": False, "sockel": False})
            continue
        kulisse = max(ring.values()) < 4
        for c, k in ring.items():
            f = felder[c]
            if k == 1:
                feld_setzen(f, halde_stufe(stufe, 1), False, True, SPERR_DECKUNG)
                objekt_entfernen(f)
            elif k == 2:
                feld_setzen(f, halde_stufe(stufe, 2), False, True, SPERR_DECKUNG)
                objekt_entfernen(f)
            elif k == 3 and not kulisse:
                feld_setzen(f, stufe - 1, False, True, SPERR_DECKUNG)
                objekt_entfernen(f)
            elif kulisse:
                feld_setzen(f, stufe, False, True, SPERR_DECKUNG)
                objekt_entfernen(f)
            elif f.get("object_type_id"):
                # Objekt auf begehbarer Terrasse (Fels, Container ...): behaelt seine eigenen Regeln, nur die Stufe wird gesetzt
                f.update({"height_level": stufe, "ramp_direction": -1})
            elif k == 4:
                feld_setzen(f, stufe, True, True, RANDFELD_DECKUNG)
            else:
                feld_setzen(f, stufe, True, False, 0)
        ringe.update(ring)
        terrassen.append({"stufe": stufe, "felder": len(comp), "kulisse": kulisse, "sockel": False})
    return {"ringe": ringe, "terrassen": terrassen}


def stufen_nach_abstand(zellen, hauptstufe, sockel_breite=2, band_breite=3, stufen=(4, 6)):
    """Stufen fuer ein Massiv ohne Vorlage: von aussen Sockel (1), dann Terrassen 4 und 6 (je band_breite Felder), innen hauptstufe.
    Abstand = Hexabstand zum Aussen (1 = Randfeld des Massivs)."""
    ring = {}
    schlange = deque()
    for c in zellen:
        if any((c[0] + d[0], c[1] + d[1]) not in zellen for d in DIRS):
            ring[c] = 1
            schlange.append(c)
    while schlange:
        c = schlange.popleft()
        for d in DIRS:
            n = (c[0] + d[0], c[1] + d[1])
            if n in zellen and n not in ring:
                ring[n] = ring[c] + 1
                schlange.append(n)
    out = {}
    for c, k in ring.items():
        if k <= sockel_breite:
            out[c] = 1
            continue
        k -= sockel_breite
        stufe = hauptstufe
        for i, s in enumerate(stufen):
            if k <= band_breite * (i + 1) and s < hauptstufe:
                stufe = s
                break
        out[c] = stufe
    return out
