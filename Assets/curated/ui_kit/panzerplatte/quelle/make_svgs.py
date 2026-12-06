"""Erzeugt die 9-Slice-SVGs der Panzerplatte (UI-Baukasten, Variante A).
Ausgabe: Assets/curated/ui_kit/panzerplatte/*.svg im angegebenen Projektordner.
Kein Filter (Godots SVG-Rasterer), Leuchten als halbtransparente Flaeche dahinter.
"""
import sys, os

OUT = os.path.join(sys.argv[1], "Assets", "curated", "ui_kit", "panzerplatte")
os.makedirs(OUT, exist_ok=True)

DK = "#0a0f11"
HL = "#e8daba"   # Fasenlicht (mit Deckkraft)
SCR = "#111a1d"  # Bildschirm
CY = "#55dbdc"
OK = "#e9a43c"

GRAD = {
    "metal": [("0", "#4a585e"), ("0.06", "#36434a"), ("0.5", "#2b363b"), ("1", "#20292d")],
    "btn": [("0", "#435259"), ("1", "#2a353a")],
    "btnH": [("0", "#53646c"), ("1", "#35434a")],
    "btnP": [("0", "#171e21"), ("1", "#2a3438")],
    "ocker": [("0", "#f5bd62"), ("1", "#c98a2e")],
    "ockerH": [("0", "#ffd38a"), ("1", "#dc9c3e")],
    "ockerP": [("0", "#b97a24"), ("1", "#d99a40")],
    "screw": None,
}


def grad(gid, stops):
    s = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
    return f'<linearGradient id="{gid}" x1="0" y1="0" x2="0" y2="1">{s}</linearGradient>'


def svg(w, h, body, grads=()):
    defs = "".join(grad(g, GRAD[g]) for g in grads)
    defs += '<radialGradient id="screw" cx=".35" cy=".3" r=".8"><stop offset="0" stop-color="#9aa6a8"/><stop offset=".6" stop-color="#55636a"/><stop offset="1" stop-color="#1d2629"/></radialGradient>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs>{defs}</defs>{body}</svg>'


def cut(x, y, w, h, tl=0, tr=0, br=0, bl=0):
    p = [(x + tl, y), (x + w - tr, y), (x + w, y + tr), (x + w, y + h - br), (x + w - br, y + h), (x + bl, y + h), (x, y + h - bl), (x, y + tl)]
    return " ".join(f"{a:g},{b:g}" for a, b in p)


def screw(x, y, r=2.6):
    return (f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#screw)" stroke="{DK}" stroke-width=".8"/>'
            f'<line x1="{x - r * .6:g}" y1="{y + r * .3:g}" x2="{x + r * .6:g}" y2="{y - r * .3:g}" stroke="#11181b" stroke-width="1.1"/>')


def write(name, text):
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
        f.write(text)


# ---------- Fensterrahmen: 160 x 160, Kopfband 54, Seiten 10, unten 12 ----------
W = H = 160
BT, BB, HH, C = 10, 12, 54, 16
b = []
b.append(f'<polygon points="{cut(0, 0, W, H, C, C, C, C)}" fill="url(#metal)" stroke="{DK}" stroke-width="1.2"/>')
b.append(f'<polyline points="1.6,{H - C - 1} 1.6,{C + .6} {C + .6},1.6 {W - C - .6},1.6" fill="none" stroke="{HL}" stroke-opacity=".38" stroke-width="1.2"/>')
b.append(f'<polyline points="{W - 1.6},{C + 1} {W - 1.6},{H - C - .6} {W - C - .6},{H - 1.6} {C + 1},{H - 1.6}" fill="none" stroke="#000" stroke-opacity=".5" stroke-width="1.2"/>')
# Bildschirm-Vertiefung
b.append(f'<polygon points="{cut(BT, HH, W - 2 * BT, H - HH - BB, 6, 6, 6, 6)}" fill="{SCR}"/>')
b.append(f'<polyline points="{BT},{H - BB - 6} {BT},{HH + 6} {BT + 6},{HH} {W - BT - 6},{HH}" fill="none" stroke="#05080a" stroke-width="2.4"/>')
b.append(f'<polyline points="{W - BT + .5},{HH + 6} {W - BT + .5},{H - BB - 6} {W - BT - 6},{H - BB + .5} {BT + 6},{H - BB + .5}" fill="none" stroke="{HL}" stroke-opacity=".2" stroke-width="1"/>')
# Eckplatten mit Schrauben
for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
    x0 = 0 if sx > 0 else W
    y0 = 0 if sy > 0 else H
    pts = [(3, C + 3), (C + 3, 3), (30, 3), (30, 9), (9, 30), (3, 30)]
    pts = " ".join(f"{x0 + sx * a:g},{y0 + sy * c:g}" for a, c in pts)
    b.append(f'<polygon points="{pts}" fill="#263035" stroke="#000" stroke-opacity=".6" stroke-width="1"/>')
    b.append(screw(x0 + sx * 14, y0 + sy * 14))
# Ockermarke im linken Seitenband auf Kopfhoehe (frei von der Titelschrift), Lueftungsschlitze unten in den Seitenbaendern
b.append(f'<rect x="3.5" y="34" width="3" height="16" rx="1" fill="{OK}"/>')
for i in range(3):
    b.append(f'<rect x="2.5" y="{H - 34 - i * 9 - 4}" width="5" height="4" rx="1" fill="#0b1113"/>')
    b.append(f'<rect x="{W - 7.5}" y="{H - 34 - i * 9 - 4}" width="5" height="4" rx="1" fill="#0b1113"/>')
write("fenster.svg", svg(W, H, "".join(b), ("metal",)))

# ---------- Karten: 48 x 48, Schnitt unten rechts 8 ----------
write("karte.svg", svg(48, 48, f'<polygon points="{cut(0, 0, 48, 48, br=8)}" fill="#182226" stroke="{DK}"/>'
                       f'<line x1="1" y1="1.5" x2="47" y2="1.5" stroke="{HL}" stroke-opacity=".12"/>'))
write("karte_waehlbar.svg", svg(48, 48, f'<polygon points="{cut(.5, .5, 47, 47, br=8)}" fill="#1b262a" stroke="#3a4a50"/>'
                                 f'<line x1="1" y1="1.5" x2="47" y2="1.5" stroke="{HL}" stroke-opacity=".22"/>'))
write("karte_gewaehlt.svg", svg(48, 48, f'<polygon points="{cut(.75, .75, 46.5, 46.5, br=8)}" fill="#1d2a2f" stroke="{OK}" stroke-width="1.5"/>'
                                 f'<rect x="31" y="7" width="11" height="6" rx="2" fill="{OK}" fill-opacity=".35"/>'
                                 f'<rect x="32" y="8.5" width="9" height="3" rx="1" fill="{OK}"/>'))

# ---------- Spalte ueber der Sternkarte: 48 x 48, durchscheinend (Sterne bleiben sichtbar), Stahlkante, zwei Schrauben ----------
write("spalte.svg", svg(48, 48, f'<polygon points="{cut(.75, .75, 46.5, 46.5, br=8)}" fill="#0e1416" fill-opacity=".6" stroke="#3a4a50" stroke-width="1.5"/>'
                            f'<polyline points="1.5,40 1.5,1.5 46.5,1.5" fill="none" stroke="{HL}" stroke-opacity=".22"/>'
                            + screw(6, 6, 2) + screw(42, 6, 2)))

# ---------- Tafel: 48 x 48, deckend (Polisa-Menue und -Laden), Stahlkante, zwei Schrauben ----------
write("tafel.svg", svg(48, 48, f'<polygon points="{cut(.75, .75, 46.5, 46.5, br=8)}" fill="#162024" stroke="#3a4a50" stroke-width="1.5"/>'
                           f'<polyline points="1.5,40 1.5,1.5 46.5,1.5" fill="none" stroke="{HL}" stroke-opacity=".22"/>'
                           + screw(6, 6, 2) + screw(42, 6, 2)))

# ---------- Gewaehlte Baumzeile: 48 x 32, Ockerkante, Marke im linken Band (rechts bleibt Platz fuer Zeichen) ----------
write("zeile_gewaehlt.svg", svg(48, 32, f'<polygon points="{cut(.75, .75, 46.5, 30.5, br=6)}" fill="#1d2a2f" fill-opacity=".85" stroke="{OK}" stroke-width="1.5"/>'
                                    f'<rect x="3" y="8" width="3" height="16" rx="1" fill="{OK}"/>'))


# ---------- Knoepfe: 64 x 38 ----------
def plate(w, h, fill, hl=HL, hl_op=".38", c=5):
    return (f'<polygon points="{cut(.5, .5, w - 1, h - 1, tl=c, br=c)}" fill="url(#{fill})" stroke="{DK}"/>'
            f'<polyline points="1.5,{h - c - 1} 1.5,{c + 1} {c + 1},1.5 {w - 2},1.5" fill="none" stroke="{hl}" stroke-opacity="{hl_op}"/>')


def led_v(x, h, color, on=True):
    if not on:
        return f'<rect x="{x}" y="{h / 2 - 8}" width="4" height="16" rx="1" fill="#30393c"/>'
    return (f'<rect x="{x - 2}" y="{h / 2 - 10}" width="8" height="20" rx="3" fill="{color}" fill-opacity=".3"/>'
            f'<rect x="{x}" y="{h / 2 - 8}" width="4" height="16" rx="1" fill="{color}"/>')


BW, BH = 64, 38
write("knopf_normal.svg", svg(BW, BH, plate(BW, BH, "btn"), ("btn",)))
write("knopf_hover.svg", svg(BW, BH, plate(BW, BH, "btnH", "#f0e4cd", ".6") +
                             f'<polygon points="{cut(.5, .5, BW - 1, BH - 1, tl=5, br=5)}" fill="none" stroke="{HL}" stroke-opacity=".35"/>', ("btnH",)))
write("knopf_gedrueckt.svg", svg(BW, BH, plate(BW, BH, "btnP", "#000", ".6"), ("btnP",)))
write("knopf_aktiv.svg", svg(BW, BH, plate(BW, BH, "btn") + led_v(7, BH, CY), ("btn",)))
write("knopf_aktiv_hover.svg", svg(BW, BH, plate(BW, BH, "btnH", "#f0e4cd", ".6") + led_v(7, BH, CY), ("btnH",)))
write("knopf_gesperrt.svg", svg(BW, BH, f'<polygon points="{cut(.5, .5, BW - 1, BH - 1, tl=5, br=5)}" fill="#1d2427" stroke="#11171a"/>'))
write("knopf_haupt.svg", svg(BW, BH, plate(BW, BH, "ocker", "#fff0c8", ".8"), ("ocker",)))
write("knopf_haupt_hover.svg", svg(BW, BH, plate(BW, BH, "ockerH", "#fff8e1", ".9"), ("ockerH",)))
write("knopf_haupt_gedrueckt.svg", svg(BW, BH, plate(BW, BH, "ockerP", "#000", ".4"), ("ockerP",)))
write("knopf_haupt_gesperrt.svg", svg(BW, BH, f'<polygon points="{cut(.5, .5, BW - 1, BH - 1, tl=5, br=5)}" fill="#3a3326" stroke="#11171a"/>'))
write("fokus.svg", svg(48, 48, f'<polygon points="{cut(1, 1, 46, 46, tl=8, br=8)}" fill="none" stroke="{CY}" stroke-width="2"/>'))

# ---------- Reiter: 48 x 34, Schnitt oben ----------
write("reiter.svg", svg(48, 34, f'<polygon points="{cut(0, 0, 48, 34, tl=6, tr=6)}" fill="#1a2326"/>'))
write("reiter_hover.svg", svg(48, 34, f'<polygon points="{cut(0, 0, 48, 34, tl=6, tr=6)}" fill="#26323a"/>'))
write("reiter_gewaehlt.svg", svg(48, 34, f'<polygon points="{cut(0, 0, 48, 34, tl=6, tr=6)}" fill="url(#btn)"/>'
                                  f'<polyline points="1,34 1,6 6,1 42,1" fill="none" stroke="{HL}" stroke-opacity=".38"/>'
                                  f'<circle cx="39" cy="9" r="4.5" fill="{CY}" fill-opacity=".3"/><circle cx="39" cy="9" r="2.4" fill="{CY}"/>', ("btn",)))

# ---------- Eingabefeld: 48 x 38, vertieft ----------
field = (f'<rect width="48" height="38" fill="#0a1012"/><rect width="48" height="2" fill="#030506"/>'
         f'<rect y="37" width="48" height="1" fill="{HL}" fill-opacity=".2"/>')
write("feld.svg", svg(48, 38, field))
write("feld_fokus.svg", svg(48, 38, field + f'<rect x=".5" y=".5" width="47" height="37" fill="none" stroke="{CY}"/>'
                              f'<rect y="34" width="48" height="4" fill="{CY}" fill-opacity=".3"/><rect y="36" width="48" height="2" fill="{CY}"/>'))

# ---------- Fortschritt: 48 x 14 ----------
write("balken_grund.svg", svg(48, 14, '<rect width="48" height="14" fill="#0a1012"/><rect width="48" height="2" fill="#030506"/>'
                                      f'<rect y="13" width="48" height="1" fill="{HL}" fill-opacity=".2"/>'))
write("balken_fuellung.svg", svg(48, 14, f'<rect x="0" y="2" width="48" height="11" fill="{CY}" fill-opacity=".35"/>'
                                         f'<rect x="1" y="4" width="46" height="7" fill="{CY}"/>'))

# ---------- Tooltip: 48 x 48 Metallplatte mit Bildschirm ----------
write("tooltip.svg", svg(48, 48, f'<polygon points="{cut(0, 0, 48, 48, tl=6, br=6)}" fill="url(#metal)" stroke="{DK}"/>'
                                 f'<rect x="5" y="5" width="38" height="38" fill="{SCR}"/>' + screw(41, 41, 1.8), ("metal",)))

# ---------- Trennlinie: 32 x 4 Rille ----------
write("trennlinie.svg", svg(32, 4, '<rect y="1" width="32" height="1.5" fill="#05080a"/>'
                                   f'<rect y="2.5" width="32" height="1" fill="{HL}" fill-opacity=".16"/>'))

# ---------- Einsatz-HUD (Stufe 2): Truppkarten, gewaehlte Kachel, Band ----------
# Truppkarte 64 x 64: Metallrand 6 px mit Fasenlicht, Schnitt oben links und unten rechts 10, vertiefte Innenflaeche.
def hud_card(extra=""):
    return (f'<polygon points="{cut(.5, .5, 63, 63, tl=10, br=10)}" fill="url(#metal)" stroke="{DK}"/>'
            f'<polyline points="1.5,52 1.5,10.5 10.5,1.5 62,1.5" fill="none" stroke="{HL}" stroke-opacity=".38"/>'
            f'<polyline points="62.5,12 62.5,53.5 53.5,62.5 2,62.5" fill="none" stroke="#000" stroke-opacity=".45"/>'
            f'<polygon points="{cut(6, 6, 52, 52, tl=6, br=6)}" fill="#172024"/>'
            f'<polyline points="6,52 6,12 12,6 58,6" fill="none" stroke="#05080a" stroke-width="1.6"/>' + extra)
write("hud_karte.svg", svg(64, 64, hud_card(), ("metal",)))
# Keine gewaehlte Kartenfassung: Die Auswahl zeigen die Amber-Eckwinkel (O10 Runde 5).
# Gewaehlte Kachel/Reihe: Metallplatte mit Ockerrand (ohne LED, damit Kachelzeichen frei bleiben).
write("knopf_gewaehlt.svg", svg(BW, BH, plate(BW, BH, "btnH", "#f0e4cd", ".5") +
                                f'<polygon points="{cut(1.5, 1.5, BW - 3, BH - 3, tl=4.5, br=4.5)}" fill="none" stroke="{OK}" stroke-width="2"/>', ("btnH",)))
# Band unten 96 x 96: dunkle Flaeche, oben und rechts 10 px Metallkante (kraeftig gegen die Karte), Schnitt oben rechts 14,
# Schrauben in der Kante.
band = (f'<polygon points="0,0 82,0 96,14 96,96 0,96" fill="url(#metal)"/>'
        f'<rect x="0" y="10" width="86" height="86" fill="#111719"/>'
        f'<line x1="0" y1="1" x2="82.5" y2="1" stroke="{HL}" stroke-opacity=".6"/>'
        f'<line x1="0" y1="10.5" x2="86" y2="10.5" stroke="#000" stroke-opacity=".7"/>'
        f'<line x1="85.5" y1="10" x2="85.5" y2="96" stroke="#000" stroke-opacity=".7"/>'
        f'<line x1="95.5" y1="14" x2="95.5" y2="96" stroke="{HL}" stroke-opacity=".3"/>'
        + screw(12, 5, 2) + screw(74, 5, 2) + screw(91, 26, 2))
write("band.svg", svg(96, 96, band, ("metal",)))
print("ok", len(os.listdir(OUT)))
