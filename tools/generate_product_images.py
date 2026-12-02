#!/usr/bin/env python3
"""Генерирует иллюстрации товаров (PNG 640×640) для Supabase Storage.

Запуск: python tools/generate_product_images.py <путь к materialdesignicons-webfont.ttf>
Результат: supabase/storage/product-images/products/<SKU>.png
Иконки — Material Design Icons (Apache 2.0). Барабаны/тарелки/кахон рисуются вручную.
"""
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).parent))
from seed_catalog import CATEGORIES, PRODUCTS  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "supabase" / "storage" / "product-images" / "products"
FONT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/mdifont/package/fonts/materialdesignicons-webfont.ttf"
CODES = json.load(open(sys.argv[2] if len(sys.argv) > 2 else "/tmp/mdifont/map.json"))
TEXT_FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
S = 640

KIND_ICON = {
    "acoustic": "guitar-acoustic", "acoustic2": "guitar-acoustic", "classical": "guitar-acoustic",
    "electric": "guitar-electric", "lespaul": "guitar-electric", "bass": "guitar-electric",
    "synth": "piano", "synth2": "piano", "synth3": "knob", "piano": "piano", "midi": "midi-port",
    "mixer": "tune-vertical", "mixer2": "equalizer", "mic": "microphone", "condenser": "microphone-variant",
    "interface": "audio-input-xlr", "pa": "speaker", "amp": "amplifier", "headphones": "headphones",
    "headphones2": "headset", "monitor": "speaker", "strings": "music-clef-treble", "strings2": "music-clef-treble",
    "picks": "guitar-pick", "cable": "audio-input-stereo-minijack", "coil": "cable-data", "gigbag": "bag-personal",
    "micstand": "microphone-variant", "pedal": "knob", "tuner": "gauge", "djcontroller": "disc-player",
    "djcontroller2": "album", "turntable": "record-player", "sax": "saxophone", "violin": "violin",
    "flstudio": "waveform", "plugin": "puzzle",
}
CAT_COLOR = {c[0]: c[3] for c in CATEGORIES}


def hex2rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def background(color):
    base = hex2rgb(color)
    dark = (15, 16, 21)
    img = Image.new("RGB", (S, S), dark)
    px = img.load()
    for y in range(S):
        for x in range(S):
            d = math.hypot(x - S * 0.35, y - S * 0.3) / (S * 0.95)
            px[x, y] = mix(mix(base, dark, 0.15), dark, min(1, d))
    return img


def draw_drum(d, kind, fg):
    c = S // 2
    if kind == "cymbal":
        d.ellipse((90, 230, 550, 360), fill=fg)
        d.ellipse((290, 270, 350, 310), fill=(200, 200, 210))
        d.line((320, 300, 320, 520), fill=fg, width=14)
        d.line((240, 520, 400, 520), fill=fg, width=14)
    elif kind == "sticks":
        for off in (-40, 40):
            d.line((c - 170 + off, 470, c + 130 + off, 150), fill=fg, width=26)
            d.ellipse((c + 115 + off, 130, c + 150 + off, 165), fill=fg)
    elif kind == "cajon":
        d.rounded_rectangle((190, 150, 450, 500), radius=18, fill=fg)
        d.ellipse((280, 220, 360, 300), fill=(40, 30, 60))
        d.rectangle((210, 470, 430, 480), fill=(180, 170, 200))
    else:  # edrum — ударная установка
        d.ellipse((200, 330, 440, 520), fill=fg)
        d.ellipse((235, 360, 405, 490), fill=(60, 50, 90))
        d.ellipse((120, 250, 260, 320), fill=fg)
        d.ellipse((380, 250, 520, 320), fill=fg)
        d.ellipse((90, 170, 270, 205), fill=fg)
        d.ellipse((380, 160, 560, 195), fill=fg)
        d.line((180, 205, 180, 330), fill=fg, width=8)
        d.line((470, 195, 470, 330), fill=fg, width=8)


def main():
    mdi = ImageFont.truetype(FONT, 330)
    small = ImageFont.truetype(TEXT_FONT, 30)
    tiny = ImageFont.truetype(TEXT_FONT, 20)
    OUT.mkdir(parents=True, exist_ok=True)
    counters = {}
    made = 0
    for cat, name, brand, unit, cost, cons, img in PRODUCTS:
        counters[cat] = counters.get(cat, 0) + 1
        sku = f"ESM-{cat}-{counters[cat]:03d}"
        if not img:
            continue
        im = background(CAT_COLOR[cat])
        glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.ellipse((140, 120, 500, 480), fill=hex2rgb(CAT_COLOR[cat]) + (110,))
        glow = glow.filter(ImageFilter.GaussianBlur(60))
        im.paste(glow, (0, 0), glow)
        d = ImageDraw.Draw(im)
        fg = (245, 243, 255)
        if img in ("edrum", "cymbal", "sticks", "cajon"):
            draw_drum(d, img, fg)
        else:
            icon = KIND_ICON.get(img, "music-note")
            ch = chr(int(CODES[icon], 16))
            shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
            ImageDraw.Draw(shadow).text((S // 2 + 8, S // 2 - 12), ch, font=mdi, anchor="mm", fill=(0, 0, 0, 120))
            shadow = shadow.filter(ImageFilter.GaussianBlur(10))
            im.paste(shadow, (0, 0), shadow)
            d = ImageDraw.Draw(im)
            d.text((S // 2, S // 2 - 20), ch, font=mdi, anchor="mm", fill=fg)
            if img == "bass":
                d.text((S // 2 + 170, S // 2 + 120), chr(int(CODES["music-clef-bass"], 16)),
                       font=ImageFont.truetype(FONT, 110), anchor="mm", fill=(255, 255, 255))
        d.rounded_rectangle((0, S - 96, S, S), radius=0, fill=(10, 10, 16))
        d.text((32, S - 70), brand.upper(), font=small, fill=fg)
        d.text((32, S - 34), sku, font=tiny, fill=(170, 165, 190))
        d.text((S - 32, S - 34), "EmptyShellMusic", font=tiny, anchor="ra", fill=(167, 139, 250))
        im.save(OUT / f"{sku}.png", optimize=True)
        made += 1
    # логотип
    logo = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    ld = ImageDraw.Draw(logo)
    for i in range(512):
        ld.line((0, i, 512, i), fill=mix(hex2rgb("#7C3AED"), hex2rgb("#6366F1"), i / 512) + (255,))
    mask = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 512, 512), radius=120, fill=255)
    logo.putalpha(mask)
    ld = ImageDraw.Draw(logo)
    ld.text((256, 256), chr(int(CODES["waveform"], 16)), font=ImageFont.truetype(FONT, 330), anchor="mm", fill="white")
    (ROOT / "assets" / "images").mkdir(parents=True, exist_ok=True)
    logo.save(ROOT / "assets" / "images" / "logo.png")
    print(f"images: {made} → {OUT}")


if __name__ == "__main__":
    main()
