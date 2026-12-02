#!/usr/bin/env python3
"""Галерея товаров: по 3 иллюстрации на каждый товар + фон склада для экрана входа.

Запуск: python tools/generate_gallery.py
Нужен cairosvg (pip install cairosvg) и Pillow.
Результат:
  supabase/storage/product-images/gallery/<SKU>-1.jpg  студийный вид
  supabase/storage/product-images/gallery/<SKU>-2.jpg  крупный план
  supabase/storage/product-images/gallery/<SKU>-3.jpg  на складе рядом с коробкой
  assets/images/warehouse_scene.jpg                      фон экрана входа
  tools/gallery_manifest.json                            SKU → вид, палитра (для seed)
"""
import io
import json
import math
import random
import sys
from collections import defaultdict
from pathlib import Path

import cairosvg
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from art_lib import (DETAIL, KINDS, circ, defs, ell, g, kind_laptop_daw, line, path, rect,  # noqa: E402
                     shade, shipping_box, text)
from seed_catalog import CATEGORIES, PRODUCTS  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "supabase" / "storage" / "product-images" / "gallery"
SIZE = 720

C = {  # палитры корпуса
    "burst": ("#f0a838", "#2a0f04"), "cherryburst": ("#e0453a", "#3a0806"), "natural": ("#f1cf98", "#b07a3e"),
    "openpore": ("#c7965a", "#6a4320"), "black": ("#454955", "#0d0e12"), "red": ("#ee4a42", "#7a1210"),
    "white": ("#fbfaf7", "#cfcac0"), "blue": ("#5aa0f0", "#143a74"), "quilt": ("#5a7cf0", "#1a1f6e"),
    "butterscotch": ("#f2c66d", "#b77a26"), "silver": ("#e6e9ef", "#8c92a0"), "navy": ("#3f4d6e", "#151b2b"),
    "gray": ("#8a8f9c", "#3a3e48"), "orange": ("#ffa53a", "#d35a00"), "brown": ("#9a6235", "#4a2a12"),
    "darkred": ("#a8262f", "#4a0a10"), "mahogany": ("#8a3a22", "#2a0c05"), "graphite": ("#5a5e69", "#1c1e24"),
}

# индекс товара → (вид, палитра, фурнитура, подпись, доп. параметры)
SPEC = [
    ("acoustic", "natural", "chrome", "F310", {}), ("classical", "natural", "gold", "C40", {}),
    ("acoustic", "burst", "chrome", "CD-60S", {}), ("acoustic", "openpore", "chrome", "AD810", {}),
    ("strat", "burst", "chrome", "Strat", {"burst": True}), ("lespaul", "cherryburst", "gold", "Les Paul", {"burst": True}),
    ("super", "quilt", "chrome", "GRX70QA", {"burst": True}), ("tele", "butterscotch", "chrome", "Tele", {"guard_black": True}),
    ("bass_p", "red", "chrome", "PJ", {"guard": "#f5f2ea"}), ("bass_h", "black", "chrome", "GSR200", {}),
    ("bass_h", "darkred", "chrome", "TRBX174", {"burst": True}), ("acoustic", "natural", "chrome", "Earth 70", {}),
    ("super", "mahogany", "black", "RG421", {"burst": True}), ("strat", "blue", "chrome", "Mustang", {"guard": "#3a1f12"}),
    ("arranger", "black", "chrome", "PSR-E383", {}), ("arranger", "graphite", "chrome", "CT-S300", {}),
    ("dpiano", "white", "chrome", "FP-30X", {}), ("dpiano", "black", "chrome", "P-145", {}),
    ("minisynth", "silver", "chrome", "microKORG", {}), ("midikb", "white", "chrome", "MiniLab", {}),
    ("midikb", "black", "chrome", "Launchkey", {}), ("midikb", "graphite", "chrome", "MPK Mini", {}),
    ("stage", "red", "chrome", "Electro 6D", {}), ("dpiano", "black", "chrome", "CDP-S110", {}),
    ("edrum", "black", "chrome", "TD-07", {}), ("drumkit", "natural", "chrome", "Birch", {}),
    ("drumkit", "darkred", "chrome", "Imperialstar", {}), ("cymbal", "natural", "chrome", "Crash", {}),
    ("hihat", "natural", "chrome", "Hi-Hat", {}), ("sticks", "natural", "chrome", "5A", {}),
    ("sticks", "natural", "chrome", "7A", {}), ("drumhead", "white", "chrome", "Coated 14\"", {}),
    ("cajon", "natural", "chrome", "HCAJ1", {}), ("shaker", "red", "chrome", "SH12", {}),
    ("bdpedal", "black", "chrome", "Iron Cobra", {}),
    ("mixer", "gray", "chrome", "Q802USB", {}), ("mixer2", "navy", "chrome", "MG10XU", {}),
    ("mixer2", "graphite", "chrome", "ZEDi-10FX", {}), ("mic", "black", "chrome", "SM58", {}),
    ("mic", "graphite", "chrome", "SM57", {}), ("condenser", "black", "chrome", "AT2020", {"dark_body": True}),
    ("condenser", "silver", "chrome", "NT1", {}), ("interface", "red", "chrome", "2i2", {}),
    ("interface", "graphite", "chrome", "UMC22", {}), ("pa", "black", "chrome", "EON712", {}),
    ("pa", "black", "chrome", "DBR10", {}), ("amp", "black", "chrome", "10G", {"panel": "#c9ccd4", "knob": "#111"}),
    ("amp", "black", "chrome", "Katana", {"panel": "#202127", "knob": "#2c2d33"}),
    ("bassamp", "black", "chrome", "BA-108", {"panel": "#c9ccd4"}),
    ("headphones", "black", "chrome", "M50x", {}), ("headphones", "black", "chrome", "7506", {"cup_accent": True}),
    ("headphones", "gray", "chrome", "DT 770", {}), ("headphones", "black", "gold", "K240", {"cup_accent": True}),
    ("headphones", "black", "chrome", "HD681", {"cup_accent": True}), ("monitor", "black", "chrome", "HS5", {"cone": "#f2f2f2"}),
    ("monitor", "black", "chrome", "Rokit", {"cone": "#f7d23e"}), ("monitor", "graphite", "chrome", "T5V", {"cone": "#3a3d45"}),
    ("rackbox", "silver", "chrome", "HA400", {}), ("earpads", "black", "chrome", "M50x", {}),
    ("strings", "black", "chrome", "10-46", {}), ("strings", "black", "chrome", "10-46", {}),
    ("strings", "black", "chrome", "11-52", {}), ("strings", "black", "chrome", "12-53", {}),
    ("strings", "black", "chrome", "45-100", {}), ("strings", "black", "chrome", "500AR", {}),
    ("picks", "black", "chrome", ".73", {}), ("picks", "black", "chrome", "MED", {}),
    ("cable", "black", "chrome", "3 м", {}), ("xlr", "black", "chrome", "6 м", {}),
    ("coil", "black", "chrome", "MY206", {}), ("coil", "black", "chrome", "2×2.5", {"cable": "#a8262f"}),
    ("gigbag", "black", "chrome", "Acoustic", {}), ("hardcase", "black", "chrome", "Case", {}),
    ("gstand", "black", "chrome", "GS414B", {}), ("micstand", "black", "chrome", "210/9", {}),
    ("kbstand", "black", "chrome", "X", {}), ("pedal", "orange", "chrome", "DS-1", {}),
    ("pedal", "silver", "chrome", "BIG MUFF", {}), ("tuner", "black", "chrome", "ST-2", {}),
    ("capo", "black", "chrome", "KG6", {}), ("battery", "black", "chrome", "9V", {}),
    ("strap", "brown", "chrome", "Leather", {}), ("patch", "black", "chrome", "Patch", {}),
    ("dj", "black", "chrome", "FLX4", {}), ("dj", "black", "chrome", "REV1", {"acc": "#3b82f6"}),
    ("dj", "graphite", "chrome", "Mixtrack", {"acc": "#f59e0b"}), ("djall", "black", "chrome", "Prime Go", {}),
    ("turntable", "silver", "chrome", "SL-1200", {}), ("cartridge", "black", "chrome", "Concorde", {}),
    ("slipmats", "black", "chrome", "Serato", {}), ("djheadphones", "black", "chrome", "HDJ-X5", {}),
    ("sax", "natural", "gold", "YAS-280", {}), ("recorder", "white", "chrome", "YRS-24B", {"plastic": True}),
    ("violin", "brown", "chrome", "4/4", {"burst": True}), ("bow", "brown", "chrome", "4/4", {}),
    ("rosin", "black", "chrome", "Goldflex", {}), ("reeds", "black", "chrome", "№2.5", {}),
    ("software", "black", "chrome", "FL Studio Producer", {"acc": "#ff8a1e"}),
    ("software", "black", "chrome", "FL Studio Signature", {"acc": "#f15a24"}),
    ("software", "black", "chrome", "FL Studio All Plugins", {"acc": "#e83e3e"}),
    ("software", "black", "chrome", "Sytrus", {"acc": "#3a8ef0"}), ("software", "black", "chrome", "Harmor", {"acc": "#1fbf8f"}),
    ("software", "black", "chrome", "Gross Beat", {"acc": "#a855f7"}), ("software", "black", "chrome", "Serum 2", {"acc": "#16b6d4"}),
    ("software", "black", "chrome", "Kontakt 8", {"acc": "#7a8494"}), ("software", "black", "chrome", "Ozone 11", {"acc": "#6b5cf0"}),
    ("software", "black", "chrome", "Pro-Q 4", {"acc": "#f5b82e"}),
]
assert len(SPEC) == len(PRODUCTS), (len(SPEC), len(PRODUCTS))

STRING_PACK = {59: "#f2c94c", 60: "#ec4899", 61: "#16a34a", 62: "#b45309", 63: "#2563eb", 64: "#dc2626"}
CAT_COLOR = {c[0]: c[3] for c in CATEGORIES}


def palette(i, prod):
    cat, name, brand = prod[0], prod[1], prod[2]
    kind, body, hw, label, extra = SPEC[i]
    acc = extra.get("acc") or STRING_PACK.get(i) or CAT_COLOR[cat]
    p = dict(body=C[body], hw=hw, accent=acc, brand=brand, label=label, cone=extra.get("cone", "#d8dbe2"))
    p.update({k: v for k, v in extra.items() if k != "acc"})
    return kind, p


def skus():
    counters = defaultdict(int)
    out = []
    for prod in PRODUCTS:
        counters[prod[0]] += 1
        out.append(f"ESM-{prod[0]}-{counters[prod[0]]:03d}")
    return out


def svg(content, w=1000, h=1000):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{content}</svg>'


def bg_defs(acc):
    return f"""<defs>
<radialGradient id="bgR" cx="0.5" cy="0.38" r="0.75"><stop offset="0" stop-color="{shade(acc, -0.35)}"/><stop offset="0.55" stop-color="#16131f"/><stop offset="1" stop-color="#0b0a10"/></radialGradient>
<radialGradient id="spot" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="{shade(acc, 0.2)}" stop-opacity="0.45"/><stop offset="1" stop-color="{acc}" stop-opacity="0"/></radialGradient>
<linearGradient id="floor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.06"/><stop offset="1" stop-color="#000" stop-opacity="0.4"/></linearGradient>
<radialGradient id="vign" cx="0.5" cy="0.5" r="0.72"><stop offset="0.6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.55"/></radialGradient>
<radialGradient id="bokeh" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="{shade(acc, 0.3)}" stop-opacity="0.55"/><stop offset="0.8" stop-color="{acc}" stop-opacity="0.25"/><stop offset="1" stop-color="{acc}" stop-opacity="0"/></radialGradient>
<linearGradient id="wall" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a2340"/><stop offset="1" stop-color="#141220"/></linearGradient>
<linearGradient id="concrete" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3b3a44"/><stop offset="1" stop-color="#1b1a22"/></linearGradient>
<linearGradient id="beam" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb347"/><stop offset="1" stop-color="#d97706"/></linearGradient>
<linearGradient id="upright" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#4b6cb7"/><stop offset="1" stop-color="#2a3f78"/></linearGradient>
<radialGradient id="lamp" cx="0.5" cy="0" r="1"><stop offset="0" stop-color="#fff6d8" stop-opacity="0.35"/><stop offset="1" stop-color="#fff6d8" stop-opacity="0"/></radialGradient>
</defs>"""


def view_studio(art, acc):
    s = [rect(0, 0, 1000, 1000, "url(#bgR)"), circ(500, 420, 430, "url(#spot)")]
    s.append(rect(0, 800, 1000, 200, "url(#floor)"))
    s.append(path("M0,800 L1000,800", "none", stroke="#fff", stroke_opacity=0.06, stroke_width=2))
    s.append(g(art, transform="translate(500 470) scale(0.84) translate(-500 -500)"))
    s.append(rect(0, 0, 1000, 1000, "url(#vign)"))
    return "".join(s)


def view_detail(art, kind, acc, rnd):
    x, y, w, h = DETAIL.get(kind, (250, 250, 500, 500))
    side = max(w, h)
    cx, cy = x + w / 2, y + h / 2
    sc = 1000 / (side * 1.08)
    s = [rect(0, 0, 1000, 1000, "#0d0b14")]
    for _ in range(14):
        r = rnd.uniform(40, 150)
        s.append(circ(rnd.uniform(0, 1000), rnd.uniform(0, 1000), r, "url(#bokeh)", opacity=rnd.uniform(0.3, 0.8)))
    s.append(rect(0, 0, 1000, 1000, "#0d0b14", opacity=0.35))
    s.append(g(art, transform=f"translate(500 500) scale({sc:.4f}) translate({-cx:.1f} {-cy:.1f})"))
    s.append(rect(0, 0, 1000, 1000, "url(#vign)"))
    return "".join(s)


def rack_background(rnd, acc, w=1000, h=1000, floor_y=760):
    s = [rect(0, 0, w, h, "url(#wall)")]
    # стеллажи на заднем плане
    for bx in range(-40, w, 330):
        for ux in (bx, bx + 300):
            s.append(rect(ux, 40, 18, floor_y - 40, "url(#upright)", opacity=0.55))
        for ly in (190, 400, 610):
            s.append(rect(bx, ly, 318, 16, "url(#beam)", opacity=0.6))
            x = bx + 26
            while x < bx + 290:
                bw = rnd.uniform(50, 90)
                bh = rnd.uniform(60, 130)
                if x + bw > bx + 300:
                    break
                col = rnd.choice(["#c08a50", "#b07a42", "#d39c5c", shade(acc, -0.2)])
                s.append(rect(x, ly - bh, bw, bh, col, opacity=0.5) + rect(x + bw / 2 - 6, ly - bh, 12, bh * 0.3, "#7c3aed", opacity=0.35))
                x += bw + rnd.uniform(4, 14)
    s.append(rect(0, 0, w, h, "#120f1c", opacity=0.45))  # «размытие» фона
    for lx in range(120, w, 380):
        s.append(path(f"M{lx - 30},0 L{lx + 30},0 L{lx + 220},{floor_y} L{lx - 220},{floor_y} Z", "url(#lamp)"))
        s.append(rect(lx - 40, 0, 80, 14, "#e8e6f0", rx=4))
    s.append(rect(0, floor_y, w, h - floor_y, "url(#concrete)"))
    s.append(rect(0, floor_y + 60, w, 10, "#f5c542", opacity=0.55))  # разметка пола
    return "".join(s)


def view_warehouse(art, kind, p, sku, rnd, digital):
    s = [rack_background(rnd, p["accent"])]
    if digital:
        s.append(g(kind_laptop_daw(p), transform="translate(330 560) scale(0.55) translate(-500 -500)"))
        s.append(g(art, transform="translate(780 600) scale(0.38) translate(-500 -500)"))
    else:
        s.append(shipping_box(600, 560, 270, 220, 90, sku, p["brand"]))
        wide = kind in ("arranger", "dpiano", "stage", "midikb", "mixer", "mixer2", "dj", "djall", "turntable", "interface", "rackbox", "minisynth")
        if wide:
            s.append(g(art, transform="translate(400 560) scale(0.62) translate(-500 -500)"))
        else:
            s.append(g(art, transform="translate(330 560) scale(0.56) translate(-500 -500)"))
    s.append(rect(0, 0, 1000, 1000, "url(#vign)", opacity=0.8))
    return "".join(s)


def render(svg_text, out_path, size=SIZE, quality=86):
    png = cairosvg.svg2png(bytestring=svg_text.encode("utf-8"), output_width=size, output_height=size)
    im = Image.open(io.BytesIO(png)).convert("RGB")
    im.save(out_path, "JPEG", quality=quality, optimize=True, progressive=True)


def warehouse_scene(out_path):
    """Фон экрана входа: склад музыкального магазина 1600×1000 — стеллажи с коробками, инструменты, паллеты."""
    rnd = random.Random(7)
    acc = "#7C3AED"

    def pal(body, hw="chrome", **kw):
        d = dict(body=C[body], hw=hw, accent=acc, brand="ESM", label="", cone="#d8dbe2")
        d.update(kw)
        return d

    W, H, FY = 1600, 1000, 800
    s = [bg_defs(acc), defs(pal("burst")), rack_background(rnd, acc, W, H, FY)]
    # паллета с коробками слева
    s.append(rect(80, FY - 20, 420, 34, "#8a6a42") + rect(80, FY + 14, 420, 16, "#5e4426"))
    s.append(shipping_box(95, FY - 260, 180, 240, 60, "ESM-GTR-001", "Yamaha"))
    s.append(shipping_box(285, FY - 190, 170, 170, 60, "ESM-KEY-004", "Roland"))
    s.append(shipping_box(130, FY - 440, 150, 150, 50, "ESM-ACC-001", "D'Addario", fragile=False))
    s.append(shipping_box(300, FY - 330, 120, 120, 40, "ESM-PRO-004", "Shure", fragile=False))
    # инструменты
    items = [
        ("drumkit", pal("darkred"), 1180, 640, 0.42),
        ("acoustic", pal("burst"), 640, 610, 0.42),
        ("strat", pal("blue", burst=False), 760, 600, 0.4),
        ("amp", pal("black", panel="#c9ccd4"), 930, 690, 0.3),
        ("bassamp", pal("black", panel="#c9ccd4"), 1440, 700, 0.28),
        ("pa", pal("black"), 1500, 590, 0.4),
    ]
    for kind, p, x, y, sc in items:
        s.append(g(defs(p).replace('id="', f'id="{kind}_').replace("url(#", f"url(#{kind}_")
                   + KINDS[kind](p).replace("url(#", f"url(#{kind}_"),
                   transform=f"translate({x} {y}) scale({sc}) translate(-500 -500)"))
    # синтезатор на стойке
    kp = pal("black")
    s.append(g(defs(kp).replace('id="', 'id="kb_').replace("url(#", "url(#kb_") + KINDS["kbstand"](kp).replace("url(#", "url(#kb_"),
               transform="translate(1080 735) scale(0.22 0.18) translate(-500 -500)"))
    s.append(g(defs(kp).replace('id="', 'id="ar_').replace("url(#", "url(#ar_") + KINDS["arranger"](kp).replace("url(#", "url(#ar_"),
               transform="translate(1080 650) scale(0.26) translate(-500 -500)"))
    # тележка с коробками справа на полу
    s.append(rect(1240, FY + 30, 200, 14, "#555a66", rx=4) + circ(1260, FY + 56, 14, "#111") + circ(1420, FY + 56, 14, "#111")
             + line(1440, FY + 30, 1480, FY - 120, "#555a66", w=10))
    s.append(shipping_box(1250, FY - 80, 110, 110, 40, "ESM-DJ-001", "Pioneer DJ", fragile=False))
    # ноты в воздухе
    for _ in range(14):
        x, y = rnd.uniform(500, 1550), rnd.uniform(60, 420)
        sz = rnd.uniform(18, 40)
        s.append(g(ell(0, 0, sz * 0.55, sz * 0.4, "#c4b5fd", transform="rotate(-20)") + rect(sz * 0.42, -sz * 1.6, 3, sz * 1.6, "#c4b5fd"),
                   transform=f"translate({x:.0f} {y:.0f})", opacity=f"{rnd.uniform(0.15, 0.45):.2f}"))
    s.append(f'<defs><linearGradient id="fade" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#0b0a12" stop-opacity="0.15"/>'
             f'<stop offset="1" stop-color="#0b0a12" stop-opacity="0"/></linearGradient></defs>')
    s.append(rect(0, 0, W, H, "url(#fade)"))
    png = cairosvg.svg2png(bytestring=svg("".join(s), W, H).encode("utf-8"), output_width=W, output_height=H)
    Image.open(io.BytesIO(png)).convert("RGB").save(out_path, "JPEG", quality=82, optimize=True, progressive=True)


def main(only=None):
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {}
    for i, (prod, sku) in enumerate(zip(PRODUCTS, skus())):
        if only and sku not in only:
            continue
        kind, p = palette(i, prod)
        rnd = random.Random(sku)
        art = KINDS[kind](p)
        d = defs(p) + bg_defs(p["accent"])
        render(svg(d + view_studio(art, p["accent"])), OUT / f"{sku}-1.jpg")
        render(svg(d + view_detail(art, kind, p["accent"], rnd)), OUT / f"{sku}-2.jpg")
        render(svg(d + view_warehouse(art, kind, p, sku, rnd, prod[0] == "PLG")), OUT / f"{sku}-3.jpg")
        manifest[sku] = dict(kind=kind, label=p["label"])
        print(sku, kind, flush=True)
    if not only:
        (ROOT / "tools" / "gallery_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
        warehouse_scene(ROOT / "assets" / "images" / "warehouse_scene.jpg")


if __name__ == "__main__":
    main(set(sys.argv[1:]) or None)
