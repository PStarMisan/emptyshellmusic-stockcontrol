"""Векторные иллюстрации инструментов EmptyShellMusic (SVG, рамка 1000×1000).

Каждая функция kind_*(p) возвращает SVG-фрагмент инструмента. p — палитра:
  body: (светлый, тёмный) основной цвет корпуса
  accent: цвет категории
  hw: цвет фурнитуры ('chrome' | 'gold' | 'black')
  brand, label — надписи на корпусе
Рисунки упрощённые («как выглядит примерно»), без логотипов брендов.
"""
import math

FONT = "Inter, DejaVu Sans, sans-serif"


# ---------------------------------------------------------------- примитивы
def a(**kw):
    out = []
    for k, v in kw.items():
        if v is None:
            continue
        k = k.rstrip("_").replace("_", "-")
        out.append(f'{k}="{v}"')
    return " ".join(out)


def rect(x, y, w, h, fill, rx=0, **kw):
    return f'<rect {a(x=f"{x:.1f}", y=f"{y:.1f}", width=f"{w:.1f}", height=f"{h:.1f}", rx=rx, fill=fill, **kw)}/>'


def circ(cx, cy, r, fill, **kw):
    return f'<circle {a(cx=f"{cx:.1f}", cy=f"{cy:.1f}", r=f"{r:.1f}", fill=fill, **kw)}/>'


def ell(cx, cy, rx, ry, fill, **kw):
    return f'<ellipse {a(cx=f"{cx:.1f}", cy=f"{cy:.1f}", rx=f"{rx:.1f}", ry=f"{ry:.1f}", fill=fill, **kw)}/>'


def path(d, fill, **kw):
    return f'<path {a(d=d, fill=fill, **kw)}/>'


def line(x1, y1, x2, y2, stroke, w=2, **kw):
    return f'<line {a(x1=f"{x1:.1f}", y1=f"{y1:.1f}", x2=f"{x2:.1f}", y2=f"{y2:.1f}", stroke=stroke, stroke_width=w, **kw)}/>'


def text(x, y, s, size, fill, weight=700, anchor="middle", spacing=None, **kw):
    s = s.replace("&", "&amp;").replace("<", "&lt;")
    return (f'<text {a(x=f"{x:.1f}", y=f"{y:.1f}", font_family=FONT, font_size=size, font_weight=weight, fill=fill, text_anchor=anchor, letter_spacing=spacing, **kw)}>'
            f'{s}</text>')


def g(content, transform=None, **kw):
    return f'<g {a(transform=transform, **kw)}>{"".join(content) if isinstance(content, list) else content}</g>'


def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgbhex(c):
    return "#%02x%02x%02x" % tuple(max(0, min(255, int(v))) for v in c)


def shade(h, t):
    """t<0 — темнее, t>0 — светлее."""
    c = hexrgb(h)
    if t < 0:
        return rgbhex(tuple(v * (1 + t) for v in c))
    return rgbhex(tuple(v + (255 - v) * t for v in c))


# ---------------------------------------------------------------- градиенты
def defs(p):
    b1, b2 = p["body"]
    hw = {"chrome": ("#f4f6fa", "#8d93a1"), "gold": ("#fbe7a1", "#b58a2b"), "black": ("#5a5e69", "#16171c")}[p["hw"]]
    acc = p["accent"]
    return f"""<defs>
<linearGradient id="body" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{b1}"/><stop offset="1" stop-color="{b2}"/></linearGradient>
<radialGradient id="burst" cx="0.5" cy="0.55" r="0.6"><stop offset="0" stop-color="{shade(b1, 0.25)}"/><stop offset="0.55" stop-color="{b1}"/><stop offset="1" stop-color="{b2}"/></radialGradient>
<linearGradient id="wood" x1="0" y1="0" x2="1" y2="0.3"><stop offset="0" stop-color="#e9c48a"/><stop offset="0.5" stop-color="#d6a565"/><stop offset="1" stop-color="#a8733a"/></linearGradient>
<linearGradient id="maple" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#f3d9a6"/><stop offset="1" stop-color="#d9b173"/></linearGradient>
<linearGradient id="rose" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#4a2c1d"/><stop offset="1" stop-color="#2b1810"/></linearGradient>
<linearGradient id="metal" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{hw[0]}"/><stop offset="0.5" stop-color="{shade(hw[1], 0.35)}"/><stop offset="1" stop-color="{hw[1]}"/></linearGradient>
<linearGradient id="chrome" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fafbfd"/><stop offset="0.45" stop-color="#b8bdc8"/><stop offset="0.55" stop-color="#e5e8ee"/><stop offset="1" stop-color="#7d8390"/></linearGradient>
<linearGradient id="brass" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff0b8"/><stop offset="0.4" stop-color="#e2b14a"/><stop offset="0.7" stop-color="#f3cf6e"/><stop offset="1" stop-color="#9c6d1c"/></linearGradient>
<linearGradient id="black" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3b3f4a"/><stop offset="1" stop-color="#121318"/></linearGradient>
<linearGradient id="dark" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2c2f38"/><stop offset="1" stop-color="#0d0e12"/></linearGradient>
<linearGradient id="panel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4a4f5c"/><stop offset="1" stop-color="#262932"/></linearGradient>
<linearGradient id="screen" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#7ef0ff"/><stop offset="1" stop-color="#2a7fd4"/></linearGradient>
<linearGradient id="acc" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{shade(acc, 0.3)}"/><stop offset="1" stop-color="{shade(acc, -0.3)}"/></linearGradient>
<linearGradient id="gloss" x1="0" y1="0" x2="0.6" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.45"/><stop offset="0.5" stop-color="#ffffff" stop-opacity="0.05"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/></linearGradient>
<radialGradient id="cone" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#5b606c"/><stop offset="0.25" stop-color="#1b1d23"/><stop offset="0.85" stop-color="#30333c"/><stop offset="1" stop-color="#0c0d10"/></radialGradient>
<radialGradient id="coneAcc" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#ffffff" stop-opacity="0.6"/><stop offset="0.3" stop-color="{p['cone']}"/><stop offset="1" stop-color="{shade(p['cone'], -0.45)}"/></radialGradient>
<radialGradient id="cym" cx="0.45" cy="0.4" r="0.6"><stop offset="0" stop-color="#fff3c4"/><stop offset="0.5" stop-color="#d9a640"/><stop offset="1" stop-color="#8a5f17"/></radialGradient>
<radialGradient id="mesh" cx="0.4" cy="0.35" r="0.7"><stop offset="0" stop-color="#e8ebf0"/><stop offset="1" stop-color="#7c818d"/></radialGradient>
<radialGradient id="head" cx="0.45" cy="0.4" r="0.65"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#d8d3c6"/></radialGradient>
<radialGradient id="vinyl" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#2a2a30"/><stop offset="0.7" stop-color="#0c0c0f"/><stop offset="1" stop-color="#25252b"/></radialGradient>
<radialGradient id="shadow" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#000" stop-opacity="0.55"/><stop offset="1" stop-color="#000" stop-opacity="0"/></radialGradient>
<linearGradient id="cardboard" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#d8a86a"/><stop offset="1" stop-color="#a9763c"/></linearGradient>
<linearGradient id="cardboardSide" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#b58248"/><stop offset="1" stop-color="#83592a"/></linearGradient>
<linearGradient id="cardboardTop" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#e9bf86"/><stop offset="1" stop-color="#c8935a"/></linearGradient>
<pattern id="grille" width="14" height="14" patternUnits="userSpaceOnUse"><rect width="14" height="14" fill="#1a1c22"/><circle cx="7" cy="7" r="3.2" fill="#3a3e48"/></pattern>
<pattern id="meshDots" width="9" height="9" patternUnits="userSpaceOnUse"><rect width="9" height="9" fill="#9aa0ac"/><circle cx="4.5" cy="4.5" r="2.4" fill="#4a4f5a"/></pattern>
<pattern id="cloth" width="10" height="10" patternUnits="userSpaceOnUse"><rect width="10" height="10" fill="{p.get('cloth', '#2a2620')}"/><path d="M0 10 L10 0" stroke="#000" stroke-opacity="0.25" stroke-width="2"/><path d="M0 0 L10 10" stroke="#fff" stroke-opacity="0.06" stroke-width="2"/></pattern>
<pattern id="tolex" width="8" height="8" patternUnits="userSpaceOnUse"><rect width="8" height="8" fill="{p.get('tolex', '#1d1e22')}"/><circle cx="2" cy="2" r="1" fill="#fff" fill-opacity="0.05"/><circle cx="6" cy="5" r="1" fill="#000" fill-opacity="0.3"/></pattern>
</defs>"""


def shadow(cx, cy, rx, ry, op=1.0):
    return ell(cx, cy, rx, ry, "url(#shadow)", opacity=op)


def knob(x, y, r=14, cap="#1b1c21", mark="#ffffff", ring=None):
    s = []
    if ring:
        s.append(circ(x, y, r + 5, "none", stroke=ring, stroke_width=3, stroke_opacity=0.8))
    s.append(circ(x, y + 2, r, "#000", opacity=0.35))
    s.append(circ(x, y, r, cap))
    s.append(circ(x - r * 0.3, y - r * 0.3, r * 0.45, "#ffffff", opacity=0.12))
    s.append(line(x, y, x + r * 0.55, y - r * 0.65, mark, w=max(2, r / 6), stroke_linecap="round"))
    return "".join(s)


def screw(x, y, r=5):
    return circ(x, y, r, "url(#chrome)") + line(x - r * 0.6, y, x + r * 0.6, y, "#555", w=1.2)


def led(x, y, c, r=5):
    return circ(x, y, r * 2.2, c, opacity=0.25) + circ(x, y, r, c)


def fader(x, y, h, pos, cap="#e9eaee"):
    return (rect(x - 3, y, 6, h, "#0b0c0f", rx=3)
            + rect(x - 13, y + h * pos - 9, 26, 18, cap, rx=3)
            + line(x - 11, y + h * pos, x + 11, y + h * pos, "#333", w=2))


def keys(x, y, w, h, n_white, black_h=0.62, key_fill="#fbfbfd"):
    s = [rect(x, y, w, h, "#d9dbe2", rx=3)]
    kw = w / n_white
    for i in range(n_white):
        s.append(rect(x + i * kw + 0.8, y, kw - 1.6, h, key_fill, rx=2))
        s.append(rect(x + i * kw + 0.8, y + h - 6, kw - 1.6, 6, "#c9ccd4", rx=2))
    pattern = [1, 1, 0, 1, 1, 1, 0]  # чёрные клавиши после C D (нет после E), F G A (нет после B)
    for i in range(n_white - 1):
        if pattern[i % 7]:
            bx = x + (i + 1) * kw - kw * 0.3
            s.append(rect(bx, y, kw * 0.6, h * black_h, "#111216", rx=2))
            s.append(rect(bx + kw * 0.1, y + 2, kw * 0.12, h * black_h - 8, "#ffffff", opacity=0.12, rx=1))
    return "".join(s)


def strings_lines(xs_top, y_top, xs_bot, y_bot, color="#e8e8ea", w=1.6):
    return "".join(line(x1, y_top, x2, y_bot, color, w=w, opacity=0.9) for x1, x2 in zip(xs_top, xs_bot))


def spread(c, half, n):
    if n == 1:
        return [c]
    return [c - half + 2 * half * i / (n - 1) for i in range(n)]


def frets(x1, x2, y_nut, scale, until, color="#d9dde5", dots=True):
    s = []
    n = 1
    while True:
        y = y_nut + scale * (1 - 2 ** (-n / 12))
        if y > until:
            break
        s.append(line(x1, y, x2, y, color, w=2.2))
        if dots and n in (3, 5, 7, 9, 15, 17):
            yp = y_nut + scale * (1 - 2 ** (-(n - 0.5) / 12))
            s.append(circ((x1 + x2) / 2, yp, 4.5, "#f0ead8"))
        if dots and n == 12:
            yp = y_nut + scale * (1 - 2 ** (-(n - 0.5) / 12))
            s.append(circ((x1 + x2) / 2 - 9, yp, 4.5, "#f0ead8") + circ((x1 + x2) / 2 + 9, yp, 4.5, "#f0ead8"))
        n += 1
    return "".join(s)


# ================================================================ ГИТАРЫ
def _neck(top, bottom, w_top, w_bot, board="url(#rose)", scale=700, until=None, back="url(#maple)"):
    cx = 500
    s = [path(f"M{cx - w_top / 2 - 3},{top} L{cx + w_top / 2 + 3},{top} L{cx + w_bot / 2 + 3},{bottom} L{cx - w_bot / 2 - 3},{bottom} Z", back)]
    s.append(path(f"M{cx - w_top / 2},{top} L{cx + w_top / 2},{top} L{cx + w_bot / 2},{bottom} L{cx - w_bot / 2},{bottom} Z", board))
    s.append(frets(cx - w_top / 2, cx + w_top / 2, top, scale, until or bottom))
    s.append(rect(cx - w_top / 2 - 2, top - 5, w_top + 4, 7, "#f4efe2", rx=2))  # порожек
    return "".join(s)


def _tuner_peg(x, y, side):
    d = -1 if side == "L" else 1
    return (rect(x + (6 if d > 0 else -22), y - 6, 16, 12, "url(#metal)", rx=3)
            + ell(x + d * 30, y, 9, 13, "url(#metal)") + circ(x, y, 6, "url(#metal)"))


def kind_acoustic(p, classical=False, cutaway=False):
    s = [shadow(500, 945, 260, 30)]
    s.append(path("M500,380 C600,380 650,410 650,470 C650,530 610,560 615,590 C620,620 720,650 720,760 C720,880 610,930 500,930 "
                  "C390,930 280,880 280,760 C280,650 380,620 385,590 C390,560 350,530 350,470 C350,410 400,380 500,380 Z",
                  "url(#burst)", stroke="#f3ead6" if not classical else "#5a3a20", stroke_width=6))
    s.append(path("M500,395 C590,395 632,420 632,470 C632,520 595,550 598,585", "none", stroke="#fff", stroke_opacity=0.18, stroke_width=10, stroke_linecap="round"))
    # розетка и резонатор
    s.append(circ(500, 560, 80, "none", stroke="#3b2414" if not classical else "url(#acc)", stroke_width=12 if classical else 6))
    if classical:
        s.append(circ(500, 560, 80, "none", stroke="#f2e2c0", stroke_width=3, stroke_dasharray="6 6"))
    s.append(circ(500, 560, 64, "#140d08"))
    s.append(circ(500, 560, 64, "none", stroke="#000", stroke_width=4, opacity=0.4))
    if not classical:
        s.append(path("M560,600 C600,610 615,650 600,690 C585,720 545,715 545,690 C545,660 570,640 560,600 Z", "#1c120c", opacity=0.85))
    # подставка
    s.append(rect(425, 800, 150, 26, "#2b1810", rx=8))
    s.append(rect(455, 806, 90, 5, "#f4efe2", rx=2))
    for x in spread(500, 30, 6):
        s.append(circ(x, 818, 3, "#f4efe2"))
    # гриф и голова
    w_top, w_bot = (56, 64) if classical else (46, 56)
    s.append(_neck(110, 490, w_top, w_bot, scale=705, until=480))
    if classical:
        s.append(path("M462,110 L538,110 L548,20 Q500,4 452,20 Z", "url(#rose)"))
        s.append(rect(474, 32, 12, 70, "#0a0604", rx=6) + rect(514, 32, 12, 70, "#0a0604", rx=6))
        for y in (45, 68, 91):
            s.append(_tuner_peg(452, y, "L") + _tuner_peg(548, y, "R"))
        col = "#f4ecd6"
    else:
        s.append(path("M468,112 L532,112 L548,22 Q500,10 452,22 Z", "#21140c"))
        s.append(text(500, 50, p["brand"][:10], 11, "#f3e6c4", weight=600))
        for y in (40, 68, 96):
            s.append(_tuner_peg(452, y, "L") + _tuner_peg(548, y, "R"))
        col = "#e7e2d6"
    s.append(strings_lines(spread(500, w_top / 2 - 6, 6), 108, spread(500, 30, 6), 812, color=col, w=2.1 if classical else 1.7))
    if cutaway:
        s.insert(2, path("M620,600 C690,610 720,660 720,700 L650,640 Z", "#000", opacity=0.0))
    return "".join(s)


def kind_classical(p):
    return kind_acoustic(p, classical=True)


def _strat_body():
    return ("M430,470 C420,430 400,395 380,405 C352,420 362,480 368,520 C374,560 326,585 318,650 C305,760 340,860 430,900 "
            "C470,918 530,918 570,900 C660,860 700,770 685,690 C675,630 640,612 640,572 C640,540 658,500 652,460 "
            "C646,420 616,402 600,425 C590,440 584,470 568,480 Z")


def _single_cut_body():
    return ("M470,470 C450,440 405,438 375,465 C335,505 352,570 342,605 C322,665 300,705 310,785 C325,885 410,930 500,930 "
            "C590,930 678,885 692,785 C702,705 668,655 662,602 C658,575 640,560 610,540 C590,530 580,505 560,480 Z")


def _tele_body():
    return ("M430,480 C400,470 372,470 360,495 C340,540 362,590 345,640 C320,720 320,860 420,905 C470,925 530,925 580,905 "
            "C680,860 680,720 655,640 C640,590 650,555 640,520 C630,490 600,470 570,480 Z")


def _super_body():
    return ("M432,470 C425,420 395,360 370,368 C345,378 352,470 362,520 C372,565 318,600 314,660 C305,770 352,868 440,902 "
            "C480,915 530,915 566,898 C650,860 700,770 690,690 C682,620 640,604 646,560 C652,520 690,440 675,400 "
            "C665,378 630,405 605,440 C590,462 580,475 568,480 Z")


def _humbucker(x, y, w=86, h=34, cover="url(#chrome)"):
    s = rect(x - w / 2 - 6, y - h / 2 - 5, w + 12, h + 10, "#111", rx=6)
    s += rect(x - w / 2, y - h / 2, w, h, cover, rx=4)
    for i in range(6):
        s += circ(x - w / 2 + 10 + i * (w - 20) / 5, y - 6, 3.5, "#8a8f99") + circ(x - w / 2 + 10 + i * (w - 20) / 5, y + 6, 3.5, "#8a8f99")
    return s


def _single(x, y, w=74, h=20, cover="#f6f3ea", angle=0):
    s = rect(x - w / 2, y - h / 2, w, h, cover, rx=10)
    for i in range(6):
        s += circ(x - w / 2 + 11 + i * (w - 22) / 5, y, 3.2, "#9a9da6")
    return g(s, transform=f"rotate({angle} {x} {y})") if angle else s


def kind_electric(p, variant="strat"):
    s = [shadow(500, 945, 250, 28)]
    bodies = {"strat": _strat_body(), "lespaul": _single_cut_body(), "tele": _tele_body(), "super": _super_body()}
    body = bodies[variant]
    if variant == "lespaul":
        s.append(path(body, "#f3e6c4"))
        s.append(g(path(body, "url(#burst)"), transform="translate(500 690) scale(0.975) translate(-500 -690)"))
    else:
        s.append(path(body, "url(#burst)" if p.get("burst") else "url(#body)"))
    s.append(g(path(body, "url(#gloss)"), transform="translate(500 690) scale(0.92) translate(-500 -690)"))
    board = "url(#maple)" if variant in ("strat", "tele") and p.get("maple", True) else "url(#rose)"
    s.append(_neck(120, 520, 44, 54, board=board, scale=680, until=505))
    hw = p["hw"]
    if variant == "strat":
        s.append(path("M420,520 C400,540 380,580 382,640 C384,720 410,780 470,800 L600,800 C640,780 650,730 640,690 "
                      "C630,640 600,610 600,560 L590,520 Z", p.get("guard", "#f7f4ee")))
        s.append(_single(500, 575) + _single(500, 640) + _single(500, 712, angle=-8))
        for (x, y) in ((585, 745), (612, 785), (630, 828)):
            s.append(knob(x, y, 15, cap="#f3f0e8", mark="#333"))
        s.append(rect(450, 752, 100, 34, "url(#chrome)", rx=4))
        for x in spread(500, 35, 6):
            s.append(rect(x - 5, 760, 10, 18, "#9aa0ab", rx=2))
        s.append(rect(560, 690, 8, 40, "#eee", rx=3, transform="rotate(-30 564 710)"))
    elif variant == "lespaul":
        s.append(path("M545,520 C575,540 590,590 575,640 L545,620 Z", "#111"))
        s.append(_humbucker(500, 590) + _humbucker(500, 700))
        s.append(rect(440, 745, 120, 16, "url(#metal)", rx=6) + rect(445, 780, 110, 14, "url(#metal)", rx=6))
        for (x, y) in ((585, 780), (630, 805), (598, 838), (643, 860)):
            s.append(knob(x, y, 15, cap="url(#metal)", mark="#222"))
        s.append(circ(380, 560, 10, "url(#metal)"))
    elif variant == "tele":
        s.append(path("M430,525 L585,525 C620,560 620,640 590,690 L470,700 C430,660 420,600 430,525 Z", "#141414" if p.get("guard_black") else "#f7f4ee"))
        s.append(_single(500, 590))
        s.append(rect(445, 680, 110, 110, "url(#chrome)", rx=6))
        s.append(_single(500, 715, cover="#222", w=64))
        s.append(rect(560, 720, 46, 150, "url(#chrome)", rx=20, transform="rotate(-25 583 795)"))
        s.append(knob(595, 760, 13, cap="url(#chrome)", mark="#222") + knob(612, 805, 13, cap="url(#chrome)", mark="#222"))
    else:  # super
        s.append(_humbucker(500, 585, cover="#151515") + _humbucker(500, 700, cover="#151515"))
        s.append(rect(445, 745, 110, 38, "url(#black)", rx=6))
        for x in spread(500, 35, 6):
            s.append(rect(x - 4, 752, 8, 22, "#777", rx=2))
        s.append(knob(600, 780, 15, cap="#111") + knob(630, 825, 15, cap="#111"))
    # голова
    if variant in ("strat", "super"):
        head = ("M478,122 L522,122 L528,40 C540,10 520,0 498,6 C470,14 455,40 466,70 Z" if variant == "strat"
                else "M478,122 L522,122 L540,30 L515,10 L470,30 Z")
        s.append(path(head, "url(#maple)" if variant == "strat" else "#141414"))
        for i in range(6):
            s.append(circ(476 if variant == "strat" else 480, 110 - i * 16, 6, "url(#metal)") + rect(445, 105 - i * 16, 22, 10, "url(#metal)", rx=3))
        tx, ty = 500, 118
    elif variant == "tele":
        s.append(path("M478,122 L522,122 L532,24 C520,8 490,8 470,18 Z", "url(#maple)"))
        for i in range(6):
            s.append(circ(478, 110 - i * 16, 6, "url(#metal)") + rect(448, 105 - i * 16, 22, 10, "url(#metal)", rx=3))
        tx, ty = 500, 118
    else:
        s.append(path("M474,122 L526,122 L545,22 Q500,6 455,22 Z", "#111"))
        for y in (40, 68, 96):
            s.append(_tuner_peg(455, y, "L") + _tuner_peg(545, y, "R"))
        tx, ty = 500, 118
    s.append(strings_lines(spread(tx, 15, 6), ty, spread(500, 30, 6), 770, w=1.6))
    if hw == "gold":
        s.append(circ(500, 100, 0, "none"))
    return "".join(s)


def kind_bass(p, variant="p"):
    s = [shadow(500, 950, 250, 26)]
    body = ("M432,520 C418,470 395,400 370,410 C345,420 360,500 362,545 C366,590 322,620 314,680 C303,790 345,880 440,912 "
            "C480,924 530,924 566,908 C650,870 700,790 688,705 C680,645 640,630 644,590 C648,550 680,500 666,470 "
            "C652,445 620,470 600,500 C590,515 582,522 568,528 Z")
    s.append(path(body, "url(#burst)" if p.get("burst") else "url(#body)"))
    s.append(g(path(body, "url(#gloss)"), transform="translate(500 700) scale(0.9) translate(-500 -700)"))
    s.append(_neck(40, 560, 42, 58, board="url(#rose)", scale=760, until=545))
    if variant == "p":
        s.append(path("M420,560 C395,600 380,660 395,720 C410,770 440,800 480,808 L560,800 C620,790 640,740 630,690 L600,560 Z", p.get("guard", "#1a1a1a")))
        s.append(rect(450, 640, 48, 24, "#101010", rx=6) + rect(502, 652, 48, 24, "#101010", rx=6))
        s.append(rect(452, 718, 96, 24, "#101010", rx=6))
    else:
        s.append(_humbucker(500, 650, w=96, cover="#141414") + _humbucker(500, 735, w=96, cover="#141414"))
    s.append(rect(452, 800, 96, 40, "url(#chrome)", rx=4))
    for (x, y) in ((600, 820), (625, 860), (590, 880)):
        s.append(knob(x, y, 14, cap="#111"))
    s.append(path("M476,42 L524,42 L530,-20 L470,-20 Z", "url(#rose)"))
    # головка: 4 колка в ряд по одну сторону
    s.append(path("M476,44 L524,44 L530,-30 C515,-50 470,-40 462,-10 Z", "#1a120c"))
    for i in range(4):
        y = 30 - i * 18
        s.append(circ(474, y, 7, "url(#metal)") + ell(438, y, 14, 9, "url(#metal)"))
    s.append(strings_lines(spread(500, 14, 4), 40, spread(500, 30, 4), 815, w=2.6, color="#d0d3da"))
    return g("".join(s), transform="translate(0 40) scale(0.95) translate(26 0)")


# ================================================================ КЛАВИШНЫЕ
def kind_keyboard(p, variant="arranger"):
    s = [shadow(500, 720, 470, 40)]
    x0, x1 = 60, 940
    if variant == "piano":
        y0, h = 400, 260
    elif variant == "mini":
        x0, x1, y0, h = 230, 770, 380, 300
    elif variant == "stage":
        y0, h = 380, 280
    else:
        y0, h = 360, 320
    w = x1 - x0
    body = "url(#body)"
    s.append(rect(x0, y0 + 14, w, h, "#07080a", rx=22))  # толщина
    s.append(rect(x0, y0, w, h, body, rx=22))
    s.append(rect(x0, y0, w, h * 0.4, "url(#gloss)", rx=22))
    key_y = y0 + h * (0.42 if variant != "mini" else 0.55)
    key_h = y0 + h - key_y - 14
    n = {"arranger": 35, "piano": 52, "stage": 42, "mini": 14, "controller": 28}.get(variant, 35)
    s.append(rect(x0 + 16, key_y - 6, w - 32, key_h + 8, "#0b0c0e", rx=6))
    s.append(keys(x0 + 22, key_y, w - 44, key_h, n))
    top = y0 + 18
    if variant == "arranger":
        for cx in (x0 + 90, x1 - 90):
            s.append(rect(cx - 70, top + 8, 140, 92, "url(#grille)", rx=14))
        s.append(rect(430, top + 14, 140, 70, "#0d1b1f", rx=6) + rect(438, top + 20, 124, 58, "url(#screen)", rx=4, opacity=0.9))
        s.append(text(500, top + 56, "STYLE 001", 13, "#0d2733", weight=800))
        for i in range(10):
            s.append(rect(240 + i * 18, top + 30, 13, 22, "#d4d6dd" if i % 3 else "url(#acc)", rx=3))
        for i in range(10):
            s.append(rect(610 + i * 14, top + 30, 10, 22, "#d4d6dd", rx=3))
        s.append(knob(260, top + 80, 14) + knob(300, top + 80, 14))
        s.append(text(x0 + 30, top + 6, p["brand"].upper(), 16, "#e9e9ee", anchor="start"))
    elif variant == "piano":
        s.append(rect(x0 + 30, top + 6, 200, 40, "#111", rx=8))
        for i in range(6):
            s.append(rect(x0 + 260 + i * 30, top + 14, 20, 18, "#2b2e36", rx=3))
        s.append(led(x0 + 450, top + 24, "#3dd68c", 4))
        s.append(text(x1 - 30, top + 36, p["brand"].upper(), 18, "#cfd2da", anchor="end"))
    elif variant == "stage":
        s.append(rect(x0 + 30, top + 6, w - 60, h * 0.42 - 36, "#1b1c20", rx=8))
        for i in range(8):
            s.append(knob(x0 + 70 + i * 52, top + 40, 15, cap="#2c2e33", ring="#ff5a4f"))
        s.append(rect(560, top + 22, 120, 40, "#0f1112", rx=4) + text(620, top + 50, "88.4", 22, "#ff4d3a", weight=800))
        for i in range(6):
            s.append(rect(710 + i * 30, top + 28, 22, 18, "#2b2e36", rx=3) + led(721 + i * 30, top + 60, "#ff4d3a", 3))
        s.append(text(x0 + 40, y0 + h * 0.42 - 2, p["brand"].upper(), 15, "#fff", anchor="start"))
    elif variant == "mini":
        s.append(rect(x0 + 20, top, w - 40, h * 0.5, "#1d1f25", rx=10))
        for r_ in range(2):
            for c_ in range(5):
                s.append(knob(x0 + 80 + c_ * 70, top + 45 + r_ * 62, 17, cap="#2e3139", ring="url(#acc)" if r_ == 0 else None))
        s.append(rect(x1 - 120, top + 20, 80, 26, "#081014", rx=4) + text(x1 - 80, top + 40, "A.11", 16, "#ff5a5a", weight=800))
        s.append(path(f"M{x0 + 40},{top} C{x0 + 30},{top - 120} {x0 + 140},{top - 150} {x0 + 170},{top - 210}", "none", stroke="#1c1d22", stroke_width=12, stroke_linecap="round"))
        s.append(ell(x0 + 175, top - 220, 18, 26, "url(#meshDots)"))
    else:  # controller
        for i in range(8):
            px = x0 + 250 + i * 70
            s.append(rect(px, top + 10, 58, 58, "url(#acc)", rx=10, opacity=0.95))
            s.append(rect(px + 6, top + 14, 46, 18, "#fff", opacity=0.18, rx=6))
        for i in range(8):
            s.append(knob(x0 + 260 + i * 70, top + 100, 14))
        s.append(rect(x0 + 40, top + 10, 150, 50, "#111", rx=6) + rect(x0 + 50, top + 18, 130, 34, "url(#screen)", rx=3, opacity=0.85))
        s.append(rect(x0 + 60, top + 85, 28, 40, "#0c0c0e", rx=6) + rect(x0 + 110, top + 85, 28, 40, "#0c0c0e", rx=6))
        s.append(text(x1 - 40, top + 6 + 120, p["brand"].upper(), 14, "#dfe1e8", anchor="end"))
    return "".join(s)


# ================================================================ УДАРНЫЕ
def _drum(cx, cy, r, depth, shell, head="url(#head)", lugs=8):
    s = rect(cx - r, cy, 2 * r, depth, shell)
    s += ell(cx, cy + depth, r, r * 0.32, shell)
    s += rect(cx - r, cy + depth * 0.15, 2 * r, depth * 0.12, "#ffffff", opacity=0.12)
    for i in range(lugs):
        x = cx - r * 0.9 + i * (1.8 * r) / max(1, lugs - 1)
        s += rect(x - 4, cy + depth * 0.25, 8, depth * 0.5, "url(#chrome)", rx=3)
    s += ell(cx, cy, r + 4, r * 0.32 + 3, "url(#chrome)")
    s += ell(cx, cy, r, r * 0.32, head)
    return s


def _cymbal(cx, cy, r, tilt=0.18):
    s = line(cx, cy, cx, cy + 340, "url(#chrome)", w=8)
    s += ell(cx, cy, r, r * tilt, "url(#cym)")
    for k in (0.35, 0.6, 0.85):
        s += ell(cx, cy, r * k, r * tilt * k, "none", stroke="#7a5313", stroke_opacity=0.35, stroke_width=1.5)
    s += ell(cx, cy - 2, r * 0.12, r * tilt * 0.6, "#c48d2c")
    return s


def kind_drumkit(p, electronic=False):
    shell = "url(#body)"
    head = "url(#meshDots)" if electronic else "url(#head)"
    s = [shadow(500, 880, 420, 50)]
    s.append(_cymbal(250, 300, 120) + _cymbal(760, 280, 135))
    # hi-hat
    s.append(line(150, 430, 150, 840, "url(#chrome)", w=7) + ell(150, 430, 85, 15, "url(#cym)") + ell(150, 418, 85, 15, "url(#cym)"))
    # floor tom
    s.append(_drum(745, 560, 115, 220, shell, head) + "".join(line(x, 780, x + d, 860, "url(#chrome)", w=6) for x, d in ((650, -20), (840, 20))))
    # бас-барабан
    s.append(circ(500, 640, 210, "url(#chrome)"))
    s.append(circ(500, 640, 200, shell))
    s.append(circ(500, 640, 175, "#efe9dc" if not electronic else "url(#dark)"))
    s.append(circ(500, 640, 175, "url(#gloss)"))
    if not electronic:
        s.append(circ(500, 640, 50, "#2a2a2e") + text(500, 720, p["brand"].upper(), 30, shade(p["body"][1], -0.2)))
    else:
        s.append(text(500, 650, p["brand"].upper(), 30, "#e4e6ec"))
    for i in range(10):
        ang = i * math.pi * 2 / 10
        s.append(rect(500 + 205 * math.cos(ang) - 6, 640 + 205 * math.sin(ang) - 6, 12, 12, "url(#chrome)", rx=3))
    # том-томы на бочке
    s.append(_drum(415, 380, 80, 95, shell, head) + _drum(585, 380, 88, 105, shell, head))
    # малый
    s.append(_drum(270, 540, 105, 70, "url(#chrome)" if not electronic else shell, head, lugs=10))
    s.append(line(230, 610, 210, 850, "url(#chrome)", w=6) + line(310, 610, 330, 850, "url(#chrome)", w=6))
    if electronic:
        s.append(rect(860, 430, 110, 80, "url(#black)", rx=8) + rect(872, 442, 86, 30, "url(#screen)", rx=3)
                 + knob(890, 490, 9) + knob(930, 490, 9))
    return "".join(s)


def kind_cymbal(p, hihat=False):
    s = [shadow(500, 820, 340, 40)]
    if hihat:
        s.append(g(_cymbal(500, 520, 330, 0.22).replace("<line", "<line opacity=\"0\""), transform="translate(-40 60)"))
        s.append(g(_cymbal(500, 520, 330, 0.22).replace("<line", "<line opacity=\"0\""), transform="translate(40 -40)"))
    else:
        s.append(ell(500, 520, 380, 380, "url(#cym)", transform="rotate(-8 500 520)", ry_scale=None) if False else "")
        s.append(circ(500, 500, 370, "url(#cym)"))
        for k in range(1, 26):
            s.append(circ(500, 500, 370 * k / 26, "none", stroke="#6c4810", stroke_opacity=0.18, stroke_width=1.6))
        s.append(circ(500, 500, 70, "#d9a640") + circ(500, 500, 70, "none", stroke="#6c4810", stroke_opacity=0.5, stroke_width=3))
        s.append(circ(500, 500, 14, "#2a1d08"))
        s.append(path("M250,260 C340,190 470,160 560,170", "none", stroke="#fff", stroke_opacity=0.5, stroke_width=24, stroke_linecap="round"))
        s.append(text(500, 760, p["brand"].upper(), 34, "#3a2606", weight=800, opacity=0.55))
    return "".join(s)


def kind_sticks(p):
    s = [shadow(500, 860, 330, 30)]
    for ang, dx in ((-28, -40), (-18, 40)):
        st = (rect(475, 120, 50, 760, "url(#wood)", rx=25) + ell(500, 120, 22, 34, "#f4dcb0")
              + rect(475, 700, 50, 150, "#000", opacity=0.12, rx=25) + text(500, 600, p["brand"].upper(), 22, "#5a3415", transform="rotate(-90 500 600)"))
        s.append(g(st, transform=f"translate({dx} 0) rotate({ang} 500 500)"))
    return "".join(s)


def kind_drumhead(p):
    s = [shadow(500, 860, 360, 40)]
    s.append(circ(500, 500, 380, "url(#chrome)") + circ(500, 500, 360, "url(#head)"))
    for k in range(6):
        s.append(circ(500, 500, 350 - k * 4, "none", stroke="#cfc8b8", stroke_width=1))
    s.append(text(500, 470, p["brand"].upper(), 60, "#1d1d24", weight=800))
    s.append(text(500, 530, p["label"], 30, "#555", weight=600))
    return "".join(s)


def kind_cajon(p):
    s = [shadow(520, 900, 260, 34)]
    s.append(path("M300,230 L640,230 L720,190 L380,190 Z", "#d9b37c"))  # верх
    s.append(path("M640,230 L720,190 L720,850 L640,890 Z", "url(#rose)"))  # бок
    s.append(rect(300, 230, 340, 660, "url(#wood)"))
    s.append(rect(320, 250, 300, 620, "#000", opacity=0.06))
    for x, y in ((318, 248), (622, 248), (318, 872), (622, 872), (470, 248), (470, 872)):
        s.append(screw(x, y, 6))
    s.append(path("M320,320 C420,300 520,340 620,310", "none", stroke="#7b4f22", stroke_opacity=0.35, stroke_width=3))
    s.append(path("M320,640 C420,620 520,660 620,630", "none", stroke="#7b4f22", stroke_opacity=0.3, stroke_width=3))
    s.append(text(470, 820, p["brand"].upper(), 26, "#4a2a10"))
    return "".join(s)


def kind_shaker(p):
    s = [shadow(500, 830, 220, 30)]
    s.append(g(ell(500, 500, 120, 300, "url(#acc)") + ell(460, 380, 40, 120, "#fff", opacity=0.25)
               + rect(380, 470, 240, 60, "#151515", rx=10) + text(500, 512, p["brand"].upper(), 28, "#fff"),
               transform="rotate(-25 500 500)"))
    return "".join(s)


def kind_bdpedal(p):
    s = [shadow(500, 880, 330, 34)]
    s.append(rect(200, 820, 600, 40, "url(#black)", rx=10))
    s.append(path("M330,820 L670,820 L620,520 L380,520 Z", "url(#metal)"))  # педаль-площадка
    s.append(path("M350,800 L650,800 L610,560 L390,560 Z", "#1e2026"))
    for i in range(8):
        s.append(line(380 + i * 34, 600, 370 + i * 36, 780, "#2e3138", w=6))
    s.append(rect(270, 260, 30, 560, "url(#chrome)", rx=8) + rect(700, 260, 30, 560, "url(#chrome)", rx=8))
    s.append(rect(270, 250, 460, 40, "url(#chrome)", rx=12))
    s.append(path("M500,520 L500,320", "none", stroke="#9aa0ab", stroke_width=10, stroke_dasharray="14 6"))
    s.append(line(500, 270, 520, 120, "url(#chrome)", w=12) + ell(522, 100, 36, 46, "#f2f2f2") + ell(522, 100, 36, 46, "none", stroke="#555", stroke_width=4))
    s.append(text(500, 720, p["brand"].upper(), 26, "#d6d8de"))
    return "".join(s)


# ================================================================ ЗВУК
def kind_mixer(p, variant=1):
    s = [shadow(500, 830, 450, 40)]
    x0, y0, w, h = 90, 170, 820, 640
    s.append(rect(x0, y0 + 22, w, h, "#050506", rx=26))
    s.append(rect(x0, y0, w, h, "url(#body)", rx=26))
    s.append(rect(x0, y0, w, 70, "url(#gloss)", rx=26))
    n = 6 if variant == 1 else 8
    cw = (w - 260) / n
    for c in range(n):
        cx = x0 + 40 + cw * c + cw / 2
        s.append(rect(cx - cw / 2 + 4, y0 + 40, cw - 8, h - 70, "#000", opacity=0.12, rx=10))
        s.append(circ(cx, y0 + 70, 18, "#0c0c0e") + circ(cx, y0 + 70, 9, "#3a3a40"))  # вход
        for r_, col in enumerate(("#d84a4a", "#f0f0f0", "#f0f0f0", "#4a8ef0", "#f0c03a", "#f0f0f0")):
            s.append(knob(cx, y0 + 130 + r_ * 58, 15, cap="#1f2026", mark=col))
        s.append(fader(cx, y0 + 490, 120, 0.35 + 0.1 * (c % 3)))
    mx = x0 + w - 200
    s.append(rect(mx, y0 + 40, 170, h - 70, "#000", opacity=0.16, rx=12))
    s.append(rect(mx + 20, y0 + 60, 130, 60, "#050b10", rx=6) + text(mx + 85, y0 + 100, "FX 12", 22, "#46e0ff", weight=800))
    for i in range(12):
        col = "#3ddc84" if i < 7 else ("#f5c542" if i < 10 else "#ff5050")
        s.append(rect(mx + 30, y0 + 420 - i * 22, 22, 14, col, rx=3, opacity=0.95 if i < 8 else 0.35))
        s.append(rect(mx + 118, y0 + 420 - i * 22, 22, 14, col, rx=3, opacity=0.95 if i < 6 else 0.35))
    s.append(knob(mx + 85, y0 + 170, 24, cap="#1f2026", ring="url(#acc)") + knob(mx + 85, y0 + 250, 18, cap="#1f2026"))
    s.append(fader(mx + 85, y0 + 470, 140, 0.3, cap="#ff5050"))
    s.append(text(x0 + 30, y0 + h - 20, p["brand"].upper(), 20, "#f3f3f6", anchor="start"))
    s.append(text(x0 + w - 30, y0 + h - 20, p["label"], 16, "#c4c6cf", anchor="end", weight=600))
    return g("".join(s), transform="translate(500 500) scale(1 0.92) translate(-500 -500)")


def kind_mic(p, condenser=False):
    s = [shadow(500, 930, 120, 20)]
    if condenser:
        s.append(circ(500, 430, 210, "none", stroke="#1a1b20", stroke_width=14))
        for ang in (30, 150, 210, 330):
            r = math.radians(ang)
            s.append(line(500 + 210 * math.cos(r), 430 + 210 * math.sin(r), 500 + 110 * math.cos(r), 430 + 110 * math.sin(r), "#555", w=3))
        s.append(rect(410, 120, 180, 560, p["body"][1] if p.get("dark_body") else "url(#metal)", rx=90))
        s.append(rect(418, 128, 164, 250, "url(#meshDots)", rx=82))
        s.append(rect(410, 380, 180, 14, "#1a1b20"))
        s.append(rect(430, 140, 40, 520, "#fff", opacity=0.15, rx=20))
        s.append(text(500, 500, p["brand"].upper(), 18, "#20232a", transform=None))
        s.append(rect(470, 680, 60, 60, "url(#black)", rx=8))
        s.append(rect(470, 740, 60, 190, "url(#chrome)", rx=10))
    else:
        s.append(path("M440,420 L560,420 L530,880 Q500,900 470,880 Z", "url(#black)"))
        s.append(path("M455,430 L475,430 L488,860 L478,860 Z", "#fff", opacity=0.12))
        s.append(rect(430, 400, 140, 40, "url(#chrome)", rx=10))
        s.append(circ(500, 280, 150, "url(#chrome)"))
        s.append(circ(500, 280, 140, "url(#meshDots)"))
        for k in (-70, 0, 70):
            s.append(path(f"M{360},{280 + k} Q500,{250 + k} {640},{280 + k}", "none", stroke="#c8ccd4", stroke_width=6, opacity=0.8))
        s.append(ell(450, 220, 50, 30, "#fff", opacity=0.25))
        s.append(text(500, 640, p["brand"].upper(), 18, "#cfd2d8", transform="rotate(-90 500 640)"))
    return "".join(s)


def kind_interface(p):
    s = [shadow(500, 760, 420, 40)]
    x0, y0, w, h = 110, 360, 780, 300
    s.append(path(f"M{x0},{y0} L{x0 + 60},{y0 - 120} L{x0 + w + 60},{y0 - 120} L{x0 + w},{y0} Z", shade(p["body"][0], 0.15)))
    s.append(path(f"M{x0 + w},{y0} L{x0 + w + 60},{y0 - 120} L{x0 + w + 60},{y0 + h - 120} L{x0 + w},{y0 + h} Z", shade(p["body"][1], -0.3)))
    s.append(rect(x0, y0, w, h, "url(#body)", rx=10))
    s.append(rect(x0, y0, w, 60, "url(#gloss)", rx=10))
    for i, cx in enumerate((x0 + 110, x0 + 270)):
        s.append(circ(cx, y0 + 150, 62, "#16171b") + circ(cx, y0 + 150, 48, "#2c2e34") + circ(cx, y0 + 150, 22, "#0b0b0d"))
        for k in range(3):
            s.append(circ(cx + 14 * math.cos(k * 2.09 - 1.57), y0 + 150 + 14 * math.sin(k * 2.09 - 1.57), 5, "#555"))
        s.append(knob(cx + 0, y0 + 245, 18, cap="#1c1d22", ring="#3ddc84"))
    s.append(circ(x0 + 500, y0 + 150, 82, "none", stroke="#3ddc84", stroke_width=6, stroke_dasharray="22 8"))
    s.append(knob(x0 + 500, y0 + 150, 62, cap="url(#black)"))
    s.append(rect(x0 + 640, y0 + 110, 70, 70, "#16171b", rx=35) + circ(x0 + 675, y0 + 145, 14, "#0b0b0d"))
    s.append(text(x0 + 30, y0 + h - 22, p["brand"].upper(), 22, "#ffffff", anchor="start"))
    s.append(led(x0 + 380, y0 + 60, "#3ddc84", 5) + led(x0 + 410, y0 + 60, "#3ddc84", 5))
    return "".join(s)


def kind_pa(p):
    s = [shadow(500, 945, 290, 30)]
    s.append(path("M280,70 L720,70 L760,930 L240,930 Z", "url(#black)"))
    s.append(path("M300,95 L700,95 L735,905 L265,905 Z", "url(#grille)"))
    s.append(circ(500, 640, 210, "url(#cone)") + circ(500, 640, 60, "#2b2e36"))
    s.append(circ(500, 640, 212, "none", stroke="#0a0a0c", stroke_width=10))
    s.append(path("M380,180 L620,180 L580,330 L420,330 Z", "#141519") + path("M420,200 L580,200 L555,310 L445,310 Z", "#0a0a0c"))
    s.append(rect(430, 860, 140, 30, "#e9e9ee", rx=4) + text(500, 882, p["brand"].upper(), 20, "#111"))
    s.append(path("M280,70 L720,70 L715,100 L285,100 Z", "#fff", opacity=0.1))
    return "".join(s)


def kind_amp(p, bass=False):
    s = [shadow(500, 900, 400, 40)]
    x0, y0, w, h = 130, 230, 740, 650
    s.append(rect(x0, y0, w, h, "url(#tolex)", rx=30))
    s.append(rect(x0 + 30, y0 + 140, w - 60, h - 170, "url(#cloth)", rx=12))
    if bass:
        s.append(circ(500, y0 + 140 + (h - 170) / 2, 220, "url(#cone)") + circ(500, y0 + 140 + (h - 170) / 2, 70, "#555a66"))
    s.append(rect(x0 + 30, y0 + 25, w - 60, 95, p.get("panel", "#1a1b20"), rx=10))
    kn = 8
    for i in range(kn):
        s.append(knob(x0 + 140 + i * 66, y0 + 72, 18, cap=p.get("knob", "#111"), mark="#fff"))
    s.append(circ(x0 + 70, y0 + 72, 16, "#0b0b0d") + circ(x0 + 70, y0 + 72, 6, "#444"))
    s.append(led(x0 + w - 60, y0 + 72, "#ff4040", 6))
    s.append(rect(400, y0 + 165, 200, 50, p.get("plate", "#e9e9ee"), rx=8) + text(500, y0 + 200, p["brand"].upper(), 26, "#151515"))
    s.append(rect(400, y0 - 40, 200, 40, "#121214", rx=14))
    for cx in (x0 + 10, x0 + w - 10):
        for cy in (y0 + 10, y0 + h - 10):
            s.append(circ(cx, cy, 22, "url(#chrome)"))
    return "".join(s)


# ================================================================ НАУШНИКИ / МОНИТОРЫ
def kind_headphones(p, dj=False):
    s = [shadow(500, 900, 300, 32)]
    s.append(path("M250,560 C230,260 360,130 500,130 C640,130 770,260 750,560", "none", stroke="#16171c", stroke_width=46, stroke_linecap="round"))
    s.append(path("M290,470 C290,260 390,190 500,190 C610,190 710,260 710,470", "none", stroke="url(#acc)" if dj else "#2a2c33", stroke_width=26, stroke_linecap="round"))
    s.append(path("M300,230 C350,170 430,150 500,150", "none", stroke="#fff", stroke_opacity=0.15, stroke_width=10, stroke_linecap="round"))
    for cx, side in ((260, -1), (740, 1)):
        s.append(rect(cx - 16, 470, 32, 110, "url(#chrome)", rx=10))
        s.append(ell(cx, 680, 120, 160, "url(#body)"))
        s.append(ell(cx, 680, 120, 160, "url(#gloss)"))
        s.append(ell(cx - side * 30, 680, 70, 120, "#0e0f12"))
        s.append(ell(cx, 680, 60, 80, "url(#acc)" if p.get("cup_accent") else "#2d3038"))
        s.append(text(cx, 690, p["brand"][:8].upper(), 16, "#f3f3f6"))
    s.append(path("M740,840 C760,900 820,920 860,950", "none", stroke="#111", stroke_width=10))
    return "".join(s)


def kind_earpads(p):
    s = [shadow(500, 820, 360, 36)]
    for cx in (330, 670):
        s.append(ell(cx, 520, 170, 220, "#151619") + ell(cx, 520, 170, 220, "url(#gloss)"))
        s.append(ell(cx, 520, 95, 135, "#2b2d33") + ell(cx, 520, 70, 100, "url(#meshDots)", opacity=0.6))
        s.append(path(f"M{cx - 120},{380} C{cx - 60},{330} {cx + 60},{330} {cx + 120},{380}", "none", stroke="#fff", stroke_opacity=0.15, stroke_width=12, stroke_linecap="round"))
    return "".join(s)


def kind_monitor(p):
    s = [shadow(500, 930, 290, 30)]
    s.append(path("M705,120 L760,90 L760,880 L705,910 Z", shade(p["body"][1], -0.4)))
    s.append(path("M290,120 L705,120 L760,90 L345,90 Z", shade(p["body"][0], 0.15)))
    s.append(rect(290, 120, 415, 790, "url(#body)", rx=18))
    s.append(rect(290, 120, 415, 120, "url(#gloss)", rx=18))
    s.append(circ(497, 610, 170, "#0b0b0d") + circ(497, 610, 150, "url(#coneAcc)") + circ(497, 610, 50, shade(p["cone"], -0.5)))
    s.append(circ(497, 610, 150, "none", stroke="#000", stroke_width=10, stroke_opacity=0.5))
    s.append(circ(497, 300, 86, "#0b0b0d") + circ(497, 300, 60, "url(#chrome)") + circ(497, 300, 22, "#2b2e36"))
    s.append(rect(397, 820, 200, 50, "#0d0e12", rx=25) + text(497, 852, p["brand"].upper(), 20, "#f1f1f4"))
    s.append(led(640, 160, "#ffffff", 5))
    return "".join(s)


def kind_rackbox(p):
    s = [shadow(500, 680, 430, 36)]
    s.append(path("M110,400 L170,320 L890,320 L830,400 Z", "#7e8390"))
    s.append(path("M830,400 L890,320 L890,560 L830,640 Z", "#3a3e48"))
    s.append(rect(110, 400, 720, 240, "url(#metal)", rx=10))
    for i in range(4):
        s.append(knob(220 + i * 150, 510, 34, cap="url(#black)") + led(220 + i * 150, 445, "#3ddc84", 5))
    s.append(text(140, 615, p["brand"].upper(), 20, "#1b1c21", anchor="start"))
    for i in range(4):
        s.append(circ(780, 450 + i * 45, 11, "#121316"))
    return "".join(s)


# ================================================================ АКСЕССУАРЫ
def kind_strings(p):
    s = [shadow(500, 900, 300, 30)]
    s.append(g(rect(250, 160, 500, 680, "url(#acc)", rx=18) + rect(250, 160, 500, 160, "url(#gloss)", rx=18)
               + rect(280, 400, 440, 300, "#ffffff", opacity=0.95, rx=12)
               + circ(500, 520, 110, "none", stroke="url(#brass)", stroke_width=6)
               + circ(500, 520, 92, "none", stroke="url(#chrome)", stroke_width=4)
               + circ(500, 520, 76, "none", stroke="url(#brass)", stroke_width=3)
               + text(500, 260, p["brand"].upper(), 38, "#ffffff", weight=800)
               + text(500, 760, p["label"], 34, "#ffffff", weight=800)
               + text(500, 670, "GAUGE", 18, "#555", weight=700, spacing=4),
               transform="rotate(-6 500 500)"))
    return "".join(s)


def kind_picks(p):
    s = [shadow(500, 830, 330, 30)]
    cols = [p["accent"], "#f2c94c", "#2d9cdb", "#eb5757", "#27ae60", "#f2f2f2"]
    for i, ang in enumerate((-50, -30, -10, 10, 30, 50)):
        pick = path("M500,300 C620,300 650,380 620,450 C590,520 540,600 500,640 C460,600 410,520 380,450 C350,380 380,300 500,300 Z",
                    cols[i % len(cols)], stroke="#000", stroke_opacity=0.15, stroke_width=3)
        pick += path("M440,330 C470,318 520,318 550,330", "none", stroke="#fff", stroke_opacity=0.45, stroke_width=10, stroke_linecap="round")
        pick += text(500, 470, p["label"], 26, "#111" if i in (1, 5) else "#fff", weight=800)
        s.append(g(pick, transform=f"rotate({ang} 500 760)"))
    return "".join(s)


def _jack(x, y, ang, xlr=False):
    if xlr:
        body = rect(-30, -24, 110, 48, "url(#black)", rx=12) + rect(-62, -20, 34, 40, "url(#chrome)", rx=6)
    else:
        body = (rect(-10, -18, 90, 36, "url(#black)", rx=10) + rect(-40, -9, 34, 18, "url(#chrome)", rx=3)
                + rect(-70, -6, 32, 12, "url(#chrome)", rx=6) + rect(-46, -9, 4, 18, "#222"))
    return g(body, transform=f"translate({x} {y}) rotate({ang})")


def kind_cable(p, xlr=False):
    s = [shadow(500, 860, 360, 36)]
    col = p.get("cable", "#1a1b20")
    for k in range(7):
        s.append(ell(500 + k * 4, 500 + k * 3, 260 - k * 6, 200 - k * 4, "none", stroke=col, stroke_width=22))
        s.append(ell(500 + k * 4, 492 + k * 3, 260 - k * 6, 200 - k * 4, "none", stroke="#fff", stroke_opacity=0.07, stroke_width=4))
    s.append(path("M240,520 C200,620 220,700 300,760", "none", stroke=col, stroke_width=22, stroke_linecap="round"))
    s.append(_jack(330, 780, 35, xlr) + _jack(770, 330, -150, xlr))
    s.append(rect(450, 270, 100, 40, "url(#acc)", rx=8) + text(500, 297, p["brand"].upper(), 16, "#fff"))
    return "".join(s)


def kind_coil(p):
    s = [shadow(500, 900, 360, 36)]
    s.append(ell(500, 500, 330, 330, shade(p.get("cable", "#1a1b20"), 0.1)))
    for k in range(20):
        s.append(circ(500, 500, 320 - k * 8, "none", stroke=p.get("cable", "#1a1b20"), stroke_width=7))
        s.append(circ(500, 498, 320 - k * 8, "none", stroke="#fff", stroke_opacity=0.08, stroke_width=1.5))
    s.append(circ(500, 500, 150, "url(#cardboard)") + circ(500, 500, 110, "#2a2a2e"))
    s.append(rect(390, 440, 220, 120, "#fff", rx=10) + text(500, 495, p["brand"].upper(), 30, "#111") + text(500, 535, p["label"], 22, "#555", weight=600))
    return "".join(s)


def kind_gigbag(p, hard=False):
    s = [shadow(500, 950, 260, 30)]
    shape = ("M500,40 C540,40 560,60 560,110 L560,360 C640,370 670,420 668,470 C665,520 630,560 634,590 C640,620 730,650 730,770 "
             "C730,890 620,940 500,940 C380,940 270,890 270,770 C270,650 360,620 366,590 C370,560 335,520 332,470 C330,420 360,370 440,360 L440,110 C440,60 460,40 500,40 Z")
    s.append(path(shape, "url(#dark)" if not hard else "url(#black)", stroke="#000", stroke_width=6))
    s.append(path(shape, "url(#gloss)", transform="translate(500 500) scale(0.96) translate(-500 -500)"))
    if hard:
        for y in (480, 700, 860):
            s.append(rect(255, y, 40, 30, "url(#chrome)", rx=6))
        s.append(rect(700, 600, 40, 120, "#1b1b1f", rx=12))
        s.append(path(shape, "none", stroke="url(#chrome)", stroke_width=4, transform="translate(500 500) scale(0.93) translate(-500 -500)"))
    else:
        s.append(path(shape, "none", stroke="#9a9ea8", stroke_width=4, stroke_dasharray="14 8", transform="translate(500 500) scale(0.93) translate(-500 -500)"))
        s.append(rect(390, 640, 220, 200, "#202227", rx=18, stroke="#3a3d45", stroke_width=3))
        s.append(rect(450, 600, 100, 24, "#111", rx=12))
        s.append(path("M560,180 C620,260 640,500 620,700", "none", stroke="#15161a", stroke_width=26, stroke_linecap="round"))
    s.append(rect(430, 720 if hard else 700, 140, 34, "url(#acc)", rx=8) + text(500, 744 if hard else 724, p["brand"].upper(), 18, "#fff"))
    return "".join(s)


def kind_gstand(p):
    s = [shadow(500, 900, 340, 30)]
    st = "url(#black)"
    s.append(line(500, 300, 260, 880, "#16171b", w=26) + line(500, 300, 740, 880, "#16171b", w=26))
    s.append(line(500, 300, 500, 880, "#202227", w=20))
    s.append(path("M320,700 C400,760 600,760 680,700", "none", stroke="#16171b", stroke_width=22, stroke_linecap="round"))
    s.append(rect(320, 640, 70, 40, "#2b2d33", rx=14) + rect(610, 640, 70, 40, "#2b2d33", rx=14))
    s.append(path("M430,130 L570,130 L560,190 L440,190 Z", "#1b1c20") + rect(490, 120, 20, 200, st, rx=8))
    s.append(path("M430,150 C430,110 570,110 570,150", "none", stroke="#2b2d33", stroke_width=14))
    for x in (260, 740, 500):
        s.append(rect(x - 30, 870, 60, 24, "#0f0f12", rx=10))
    return "".join(s)


def kind_micstand(p):
    s = [shadow(500, 920, 330, 30)]
    s.append(line(500, 560, 280, 900, "#16171b", w=14) + line(500, 560, 720, 900, "#16171b", w=14) + line(500, 560, 520, 910, "#16171b", w=14))
    s.append(rect(488, 300, 24, 280, "#1b1c20", rx=8) + rect(480, 540, 40, 40, "#2a2c32", rx=8))
    s.append(line(260, 420, 820, 160, "#16171b", w=16) + circ(500, 308, 24, "#2a2c32"))
    s.append(rect(220, 390, 70, 70, "#2a2c32", rx=20))
    s.append(g(rect(-25, -70, 50, 90, "#222", rx=10), transform="translate(840 150) rotate(25)"))
    return "".join(s)


def kind_kbstand(p):
    s = [shadow(500, 880, 380, 30)]
    s.append(line(200, 360, 800, 860, "#1a1b20", w=30) + line(800, 360, 200, 860, "#1a1b20", w=30))
    s.append(circ(500, 610, 34, "#2a2c32") + circ(500, 610, 14, "url(#chrome)"))
    for x in (180, 640):
        s.append(rect(x, 340, 180, 30, "#16171b", rx=12) + rect(x + 10, 330, 40, 20, "#3a3c44", rx=6))
    for x in (200, 800):
        s.append(rect(x - 30, 850, 60, 20, "#0f0f12", rx=8))
    return "".join(s)


def kind_pedal(p):
    s = [shadow(500, 880, 300, 30)]
    s.append(path("M250,300 L750,300 L790,250 L290,250 Z", shade(p["body"][0], 0.2)))
    s.append(path("M750,300 L790,250 L790,800 L750,850 Z", shade(p["body"][1], -0.35)))
    s.append(rect(250, 300, 500, 550, "url(#body)", rx=26))
    s.append(rect(250, 300, 500, 120, "url(#gloss)", rx=26))
    for i, lab in enumerate(("LEVEL", "TONE", "DIST")):
        s.append(knob(350 + i * 150, 400, 38, cap="url(#black)") + text(350 + i * 150, 470, lab, 18, "#111", weight=800))
    s.append(led(500, 520, "#ff3030", 9))
    s.append(path("M290,560 L710,560 L710,820 L290,820 Z", "#111", opacity=0.85))
    s.append(circ(500, 690, 44, "url(#chrome)") + circ(500, 690, 26, "#c8ccd4"))
    s.append(text(500, 610, p["brand"].upper(), 26, "#f1f1f4"))
    s.append(text(500, 790, p["label"], 22, "#e4e4e8", weight=700))
    for x in (240, 760):
        s.append(rect(x - 30, 520, 30 if x == 240 else 30, 60, "url(#chrome)", rx=6, transform=f"translate({0 if x == 240 else 30} 0)"))
    return "".join(s)


def kind_tuner(p):
    s = [shadow(500, 860, 220, 26)]
    s.append(path("M470,500 L530,500 L560,840 L440,840 Z", "#1b1c20"))
    s.append(rect(430, 780, 140, 80, "#24262c", rx=20))
    s.append(circ(500, 420, 30, "#2a2c32"))
    s.append(rect(300, 200, 400, 260, "url(#body)", rx=60))
    s.append(rect(330, 225, 340, 210, "#081014", rx=40))
    s.append(text(500, 360, "E", 120, "#3ddc84", weight=800))
    for i in range(11):
        s.append(rect(350 + i * 28, 250, 16, 22, "#3ddc84" if i == 5 else "#1d3a2a", rx=3))
    return "".join(s)


def kind_capo(p):
    s = [shadow(500, 820, 300, 30)]
    s.append(path("M260,520 C260,340 380,260 500,260 C640,260 740,360 740,500 L680,500 C680,400 600,330 500,330 C410,330 330,400 330,520 Z", "url(#acc)"))
    s.append(rect(230, 520, 140, 50, "#141518", rx=20) + rect(240, 580, 520, 60, "url(#black)", rx=26))
    s.append(path("M740,500 L820,700 L760,720 L700,520 Z", "url(#acc)"))
    s.append(circ(705, 505, 24, "url(#chrome)"))
    s.append(text(500, 620, p["brand"].upper(), 22, "#f1f1f4"))
    return "".join(s)


def kind_battery(p):
    s = [shadow(500, 860, 320, 30)]
    for dx, ang in ((-120, -6), (120, 6)):
        b = (rect(-110, -220, 220, 440, "url(#acc)", rx=18) + rect(-110, 40, 220, 180, "#111", rx=18)
             + rect(-60, -250, 40, 34, "url(#chrome)", rx=6) + path("M30,-250 l40,0 l-10,30 l-20,0 Z", "url(#chrome)")
             + text(0, -60, p["brand"].upper(), 28, "#111", weight=800) + text(0, 150, "9V", 64, "#f2c94c", weight=800)
             + rect(-110, -220, 60, 440, "#fff", opacity=0.15, rx=18))
        s.append(g(b, transform=f"translate({500 + dx} 520) rotate({ang})"))
    return "".join(s)


def kind_strap(p):
    s = [shadow(500, 860, 360, 30)]
    s.append(path("M150,360 C300,260 520,700 850,560", "none", stroke=p["body"][1], stroke_width=120, stroke_linecap="round"))
    s.append(path("M150,360 C300,260 520,700 850,560", "none", stroke=p["body"][0], stroke_width=96, stroke_linecap="round"))
    s.append(path("M150,360 C300,260 520,700 850,560", "none", stroke="#fff", stroke_opacity=0.4, stroke_width=3, stroke_dasharray="10 10"))
    s.append(rect(430, 470, 140, 40, "#1b1b1f", rx=8, transform="rotate(20 500 490)") + text(500, 497, p["brand"].upper(), 20, "#e8d8b8", transform="rotate(20 500 490)"))
    for x, y in ((140, 360), (860, 560)):
        s.append(ell(x, y, 70, 46, "#3a2412") + ell(x, y, 16, 10, "#120a05"))
    return "".join(s)


def kind_patch(p):
    s = [shadow(500, 860, 360, 30)]
    cols = ["#e74c3c", "#f39c12", "#2ecc71", "#3498db", "#9b59b6", "#ecf0f1"]
    for i, c in enumerate(cols):
        y = 300 + i * 80
        s.append(path(f"M300,{y} C420,{y - 60} 580,{y + 60} 700,{y}", "none", stroke=c, stroke_width=16, stroke_linecap="round"))
        for x, d in ((300, -1), (700, 1)):
            s.append(rect(x + (d * 10 if d > 0 else -40), y - 18, 30, 36, "url(#black)", rx=6) + rect(x + (40 if d > 0 else -60), y - 22, 20, 44, "url(#chrome)", rx=4))
    return "".join(s)


# ================================================================ DJ
def _jog(cx, cy, r):
    s = circ(cx, cy, r + 12, "#0a0a0c") + circ(cx, cy, r, "url(#metal)") + circ(cx, cy, r * 0.8, "url(#vinyl)")
    for k in range(4):
        s += circ(cx, cy, r * (0.4 + k * 0.1), "none", stroke="#fff", stroke_opacity=0.05, stroke_width=2)
    s += circ(cx, cy, r * 0.25, "url(#acc)") + circ(cx, cy, 8, "#ddd")
    s += path(f"M{cx - r * 0.7},{cy - r * 0.3} A{r * 0.76},{r * 0.76} 0 0 1 {cx - r * 0.2},{cy - r * 0.74}", "none", stroke="#fff", stroke_opacity=0.35, stroke_width=6)
    return s


def kind_dj(p, variant="controller"):
    s = [shadow(500, 780, 470, 40)]
    x0, y0, w, h = 40, 250, 920, 480
    s.append(rect(x0, y0 + 20, w, h, "#030304", rx=30))
    s.append(rect(x0, y0, w, h, "url(#black)", rx=30))
    s.append(rect(x0, y0, w, 60, "url(#gloss)", rx=30))
    r = 150 if variant != "allinone" else 120
    for cx in (x0 + 190, x0 + w - 190):
        s.append(_jog(cx, y0 + 230, r))
        for i in range(8):
            s.append(rect(cx - 140 + (i % 4) * 72, y0 + h - 95 + (i // 4) * 40, 60, 30, "url(#acc)" if i % 3 == 0 else "#2b2e36", rx=6))
    mx = 500
    s.append(rect(mx - 100, y0 + 30, 200, h - 60, "#14151a", rx=14))
    if variant == "allinone":
        s.append(rect(mx - 180, y0 - 150, 360, 170, "#0a0b0d", rx=12) + rect(mx - 165, y0 - 138, 330, 146, "url(#screen)", rx=6, opacity=0.85))
        for i in range(30):
            hgt = 20 + 40 * abs(math.sin(i * 0.7))
            s.append(rect(mx - 160 + i * 11, y0 - 60 - hgt / 2, 6, hgt, "#ffffff", opacity=0.8))
    for c in (-45, 45):
        for r_ in range(3):
            s.append(knob(mx + c, y0 + 70 + r_ * 55, 14))
        s.append(fader(mx + c, y0 + 250, 120, 0.3))
    s.append(rect(mx - 60, y0 + h - 70, 120, 14, "#0b0c0f", rx=7) + rect(mx - 12, y0 + h - 78, 24, 30, "#e9eaee", rx=4))
    s.append(text(x0 + 40, y0 + h - 22, p["brand"].upper(), 18, "#e4e6ec", anchor="start"))
    return "".join(s)


def kind_turntable(p):
    s = [shadow(500, 830, 460, 40)]
    x0, y0, w, h = 60, 180, 880, 640
    s.append(rect(x0, y0 + 24, w, h, "#030304", rx=24))
    s.append(rect(x0, y0, w, h, "url(#metal)" if p["hw"] == "chrome" else "url(#black)", rx=24))
    s.append(circ(400, 500, 280, "#2b2e34"))
    for i in range(60):
        ang = i * math.pi * 2 / 60
        s.append(circ(400 + 270 * math.cos(ang), 500 + 270 * math.sin(ang), 4, "#b8bcc6"))
    s.append(circ(400, 500, 250, "url(#vinyl)"))
    for k in range(18):
        s.append(circ(400, 500, 240 - k * 8, "none", stroke="#fff", stroke_opacity=0.04, stroke_width=2))
    s.append(circ(400, 500, 80, "url(#acc)") + circ(400, 500, 8, "#ddd"))
    s.append(path("M260,330 A200,200 0 0 1 400,290", "none", stroke="#fff", stroke_opacity=0.25, stroke_width=10))
    s.append(circ(790, 290, 50, "url(#chrome)") + circ(790, 290, 24, "#222"))
    s.append(path("M790,290 L780,600 L660,700", "none", stroke="url(#chrome)", stroke_width=12, stroke_linecap="round"))
    s.append(rect(640, 690, 50, 34, "#111", rx=4, transform="rotate(-40 665 707)"))
    s.append(rect(840, 520, 50, 220, "#111", rx=8) + rect(842, 600, 46, 20, "#ddd", rx=3))
    s.append(circ(130, 760, 30, "url(#chrome)") + circ(210, 760, 22, "#1a1a1c"))
    s.append(text(x0 + w - 40, y0 + h - 25, p["brand"].upper(), 20, "#1c1d22" if p["hw"] == "chrome" else "#ddd", anchor="end"))
    return "".join(s)


def kind_cartridge(p):
    s = [shadow(500, 800, 300, 30)]
    s.append(path("M250,400 L700,400 L760,470 L760,560 L250,560 Z", "url(#acc)"))
    s.append(rect(250, 400, 510, 50, "url(#gloss)"))
    s.append(path("M650,560 L740,560 L700,660 L690,660 Z", "url(#chrome)") + line(698, 660, 700, 700, "#ddd", w=3))
    s.append(rect(220, 340, 200, 60, "url(#black)", rx=10))
    s.append(text(480, 500, p["brand"].upper(), 34, "#fff"))
    return "".join(s)


def kind_slipmats(p):
    s = [shadow(500, 860, 400, 36)]
    for dx, dy in ((-80, 40), (80, -40)):
        s.append(circ(500 + dx, 500 + dy, 320, "#111216") + circ(500 + dx, 500 + dy, 320, "none", stroke="#2a2c33", stroke_width=6))
        s.append(circ(500 + dx, 500 + dy, 150, "none", stroke="url(#acc)", stroke_width=14))
        s.append(circ(500 + dx, 500 + dy, 10, "#ddd"))
    s.append(text(580, 380, p["brand"].upper(), 50, "#f1f1f4", weight=800))
    return "".join(s)


# ================================================================ ДУХОВЫЕ / СМЫЧКОВЫЕ
def kind_sax(p):
    s = [shadow(520, 940, 260, 30)]
    body = "M430,120 C470,110 500,140 505,200 L520,640 C525,760 560,840 640,850 C720,860 760,800 750,700 L745,620 L830,560 L860,600 L800,660 C820,800 760,920 630,920 C500,920 440,840 440,690 L420,220 Z"
    s.append(path(body, "url(#brass)", stroke="#8a5f17", stroke_width=4))
    s.append(path("M430,120 C400,80 350,70 300,90 L290,110 C340,100 380,110 410,140 Z", "url(#brass)"))
    s.append(rect(270, 88, 50, 26, "#111", rx=8, transform="rotate(-15 295 101)"))
    for i in range(9):
        y = 260 + i * 48
        s.append(circ(470 + i * 2, y, 20, "url(#chrome)") + circ(470 + i * 2, y, 12, "#f5ecd5"))
    s.append(ell(800, 600, 40, 70, "#5a3a0c", transform="rotate(-40 800 600)"))
    s.append(path("M455,200 L470,620", "none", stroke="#fff", stroke_opacity=0.35, stroke_width=10))
    s.append(path("M560,850 C620,880 700,860 730,800", "none", stroke="#fff", stroke_opacity=0.3, stroke_width=10))
    return "".join(s)


def kind_recorder(p):
    s = [shadow(500, 900, 160, 20)]
    tube = (rect(-40, -380, 80, 760, "url(#acc)" if p.get("plastic") else "url(#wood)", rx=36) + rect(-40, -380, 80, 110, "#f3ead6", rx=36)
            + path("M-30,-330 L30,-330 L20,-300 L-20,-300 Z", "#222") + rect(-24, -380, 18, 760, "#fff", opacity=0.2, rx=8)
            + ell(0, 370, 60, 26, "#f3ead6"))
    for i in range(7):
        tube += circ(0, -180 + i * 70, 12, "#1a1a1a")
    s.append(g(tube, transform="translate(500 480) rotate(25)"))
    return "".join(s)


def _violin_body():
    return ("M500,380 C580,380 620,400 618,450 C616,500 575,520 580,560 C585,590 650,610 650,700 C650,830 580,880 500,880 "
            "C420,880 350,830 350,700 C350,610 415,590 420,560 C425,520 384,500 382,450 C380,400 420,380 500,380 Z")


def kind_violin(p):
    s = [shadow(500, 930, 200, 24)]
    s.append(path(_violin_body(), "url(#burst)", stroke="#3a1c08", stroke_width=6))
    s.append(path(_violin_body(), "url(#gloss)", transform="translate(500 620) scale(0.9) translate(-500 -620)"))
    for d in (-1, 1):
        x = 500 + d * 70
        s.append(path(f"M{x},{560} C{x + d * 10},{600} {x - d * 10},{660} {x},{700}", "none", stroke="#140802", stroke_width=6))
        s.append(circ(x, 560, 6, "#140802") + circ(x, 700, 6, "#140802"))
    s.append(path("M480,150 L520,150 L528,640 L472,640 Z", "#0f0f10"))
    s.append(rect(460, 690, 80, 12, "#e6d3a8", rx=3))
    s.append(path("M470,760 L530,760 L520,860 L480,860 Z", "#0f0f10"))
    s.append(ell(430, 830, 48, 34, "#0f0f10"))
    s.append(rect(482, 70, 36, 90, "url(#burst)", rx=8))
    s.append(circ(500, 50, 26, "url(#burst)") + circ(500, 50, 12, "#3a1c08"))
    for y in (85, 120):
        s.append(rect(450, y, 100, 10, "#120a05", rx=5))
    s.append(strings_lines(spread(500, 10, 4), 155, spread(500, 22, 4), 760, color="#e8e2d0", w=1.6))
    return "".join(s)


def kind_bow(p):
    s = [shadow(500, 860, 400, 26)]
    s.append(g(rect(-420, -8, 840, 16, "url(#rose)", rx=8) + rect(-400, 18, 800, 8, "#f3f0e8", rx=4)
               + rect(300, -16, 90, 42, "#111", rx=8) + circ(395, 5, 10, "url(#chrome)") + path("M-420,-8 L-450,30 L-400,26 Z", "#e8e2d0"),
               transform="translate(500 500) rotate(-25)"))
    return "".join(s)


def kind_rosin(p):
    s = [shadow(500, 800, 320, 34)]
    s.append(rect(200, 330, 600, 380, "url(#acc)", rx=40) + rect(200, 330, 600, 100, "url(#gloss)", rx=40))
    s.append(ell(500, 520, 200, 120, "#c27b1c") + ell(470, 495, 120, 60, "#f2b24a", opacity=0.6))
    s.append(text(500, 690, p["brand"].upper(), 30, "#fff"))
    return "".join(s)


def kind_reeds(p):
    s = [shadow(500, 860, 320, 30)]
    s.append(rect(270, 260, 460, 560, "url(#acc)", rx=20) + rect(270, 260, 460, 120, "url(#gloss)", rx=20))
    for i in range(5):
        s.append(g(path("M-30,-220 L30,-220 L40,200 Q0,230 -40,200 Z", "#e9d29a", stroke="#a5843a", stroke_width=2),
                   transform=f"translate({330 + i * 85} 560) rotate({-6 + i * 3}) scale(0.62)"))
    s.append(text(500, 330, p["brand"].upper(), 34, "#fff"))
    s.append(text(500, 790, p["label"], 30, "#fff", weight=800))
    return "".join(s)


# ================================================================ СОФТ
def kind_software(p):
    s = [shadow(520, 900, 330, 34)]
    s.append(path("M300,160 L700,160 L780,110 L380,110 Z", shade(p["accent"], 0.25)))
    s.append(path("M700,160 L780,110 L780,820 L700,870 Z", shade(p["accent"], -0.45)))
    s.append(rect(300, 160, 400, 710, "url(#acc)"))
    s.append(rect(300, 160, 400, 200, "url(#gloss)"))
    # «скриншот» интерфейса на коробке
    s.append(rect(330, 420, 340, 220, "#0d0f14", rx=10))
    for i in range(26):
        hgt = 20 + 70 * abs(math.sin(i * 0.55 + len(p["label"])))
        s.append(rect(345 + i * 12.5, 530 - hgt / 2, 7, hgt, shade(p["accent"], 0.4), rx=3))
    for i in range(4):
        s.append(knob(370 + i * 85, 605, 16, cap="#2a2d36", ring=shade(p["accent"], 0.3)))
    s.append(text(500, 230, p["brand"].upper(), 22, "#fff", weight=700, spacing=2))
    words = p["label"].split()
    for i, wd in enumerate(words[:3]):
        s.append(text(500, 300 + i * 46 if len(words) > 1 else 320, wd.upper(), 40 if len(wd) < 10 else 30, "#fff", weight=800))
    s.append(text(500, 730, "DIGITAL LICENSE", 20, "#fff", weight=700, spacing=3, opacity=0.8))
    s.append(rect(400, 760, 200, 40, "#000", opacity=0.25, rx=20) + text(500, 787, "WIN · MAC", 18, "#fff"))
    return "".join(s)


def kind_laptop_daw(p):
    """Ноутбук с открытым DAW — для третьего ракурса цифровых товаров."""
    s = [shadow(500, 860, 440, 34)]
    s.append(path("M120,780 L880,780 L960,850 L40,850 Z", "url(#metal)"))
    s.append(rect(150, 250, 700, 520, "#0b0c10", rx=18))
    s.append(rect(170, 270, 660, 480, "#141821", rx=6))
    s.append(rect(170, 270, 660, 36, "#1e2330"))
    for i in range(6):
        s.append(rect(180, 320 + i * 42, 120, 34, "#252b3a", rx=4) + rect(310, 320 + i * 42, 30 + (i * 97) % 400, 34, shade(p["accent"], 0.2 - i * 0.05), rx=4, opacity=0.9))
    for i in range(16):
        s.append(rect(190 + i * 40, 600, 30, 130, "#1e2330", rx=4) + rect(197 + i * 40, 690 - (i * 37) % 80, 16, 30, "#3ddc84", rx=3))
    s.append(line(520, 306, 520, 590, "#ffffff", w=2, opacity=0.8))
    return "".join(s)


# ================================================================ упаковка/склад
def shipping_box(x, y, w, h, d, label_sku, brand, fragile=True):
    """Картонная коробка в изометрии: передняя грань w×h, глубина d (вверх-вправо)."""
    s = [shadow(x + w / 2 + d / 2, y + h + 10, w * 0.75, 26)]
    s.append(path(f"M{x},{y} L{x + d},{y - d * 0.6} L{x + w + d},{y - d * 0.6} L{x + w},{y} Z", "url(#cardboardTop)"))
    s.append(path(f"M{x + w},{y} L{x + w + d},{y - d * 0.6} L{x + w + d},{y + h - d * 0.6} L{x + w},{y + h} Z", "url(#cardboardSide)"))
    s.append(rect(x, y, w, h, "url(#cardboard)"))
    # скотч
    s.append(path(f"M{x + w / 2 - 22 + d / 2},{y - d * 0.3 - 0} l44,0 l{-d / 2},{d * 0.3} l-44,0 Z", "#7c3aed", opacity=0.85))
    s.append(path(f"M{x + w / 2 - 14},{y - d * 0.6 * 0.5} L{x + w / 2 + d - 14},{y - d * 0.6} L{x + w / 2 + d + 14},{y - d * 0.6} L{x + w / 2 + 14},{y - d * 0.3} Z", "#7c3aed", opacity=0.0))
    s.append(rect(x + w / 2 - 22, y, 44, h * 0.28, "#7c3aed", opacity=0.85))
    s.append(text(x + w / 2, y + h * 0.18, "ESM", 16 * w / 270, "#fff", weight=800))
    # этикетка со штрихкодом
    lx, ly, lw, lh = x + w * 0.1, y + h * 0.4, w * 0.5, h * 0.42
    k = w / 270
    s.append(rect(lx, ly, lw, lh, "#ffffff", rx=6 * k))
    s.append(text(lx + 10 * k, ly + 24 * k, "EmptyShellMusic", 13 * k, "#111", anchor="start"))
    s.append(text(lx + 10 * k, ly + 42 * k, brand[:18], 11 * k, "#555", anchor="start", weight=600))
    bx = lx + 12 * k
    seed = sum(ord(c) for c in label_sku)
    for i in range(34):
        wbar = 1.5 + ((seed * (i + 3)) % 4)
        if bx + wbar * k > lx + lw - 12 * k:
            break
        s.append(rect(bx, ly + 52 * k, wbar * k, lh - 78 * k, "#111"))
        bx += (wbar + 2 + ((seed + i) % 3)) * k
    s.append(text(lx + lw / 2, ly + lh - 9 * k, label_sku, 11 * k, "#111", weight=700))
    if fragile:
        fr = []
        fx, fy = 0, 0
        fr.append(path(f"M{fx - 18},{fy - 30} L{fx + 18},{fy - 30} C{fx + 18},{fy} {fx},{fy + 4} {fx},{fy + 4} C{fx},{fy + 4} {fx - 18},{fy} {fx - 18},{fy - 30} Z", "none", stroke="#3a250f", stroke_width=4))
        fr.append(line(fx, fy + 4, fx, fy + 34, "#3a250f", w=4) + line(fx - 14, fy + 34, fx + 14, fy + 34, "#3a250f", w=4))
        for k in range(3):
            fr.append(path(f"M{fx - 20 + k * 14},{fy + 52} l7,-10 l7,10", "none", stroke="#3a250f", stroke_width=3))
        s.append(g("".join(fr), transform=f"translate({x + w * 0.75:.1f} {y + h * 0.55:.1f}) scale({w / 270:.3f})"))
    return "".join(s)


KINDS = {
    "acoustic": kind_acoustic, "classical": kind_classical,
    "strat": lambda p: kind_electric(p, "strat"), "lespaul": lambda p: kind_electric(p, "lespaul"),
    "tele": lambda p: kind_electric(p, "tele"), "super": lambda p: kind_electric(p, "super"),
    "bass_p": lambda p: kind_bass(p, "p"), "bass_h": lambda p: kind_bass(p, "h"),
    "arranger": lambda p: kind_keyboard(p, "arranger"), "dpiano": lambda p: kind_keyboard(p, "piano"),
    "stage": lambda p: kind_keyboard(p, "stage"), "minisynth": lambda p: kind_keyboard(p, "mini"),
    "midikb": lambda p: kind_keyboard(p, "controller"),
    "drumkit": kind_drumkit, "edrum": lambda p: kind_drumkit(p, True), "cymbal": kind_cymbal,
    "hihat": lambda p: kind_cymbal(p, True), "sticks": kind_sticks, "drumhead": kind_drumhead,
    "cajon": kind_cajon, "shaker": kind_shaker, "bdpedal": kind_bdpedal,
    "mixer": kind_mixer, "mixer2": lambda p: kind_mixer(p, 2), "mic": kind_mic,
    "condenser": lambda p: kind_mic(p, True), "interface": kind_interface, "pa": kind_pa,
    "amp": kind_amp, "bassamp": lambda p: kind_amp(p, True),
    "headphones": kind_headphones, "djheadphones": lambda p: kind_headphones(p, True), "earpads": kind_earpads,
    "monitor": kind_monitor, "rackbox": kind_rackbox,
    "strings": kind_strings, "picks": kind_picks, "cable": kind_cable, "xlr": lambda p: kind_cable(p, True),
    "coil": kind_coil, "gigbag": kind_gigbag, "hardcase": lambda p: kind_gigbag(p, True),
    "gstand": kind_gstand, "micstand": kind_micstand, "kbstand": kind_kbstand, "pedal": kind_pedal,
    "tuner": kind_tuner, "capo": kind_capo, "battery": kind_battery, "strap": kind_strap, "patch": kind_patch,
    "dj": kind_dj, "djall": lambda p: kind_dj(p, "allinone"), "turntable": kind_turntable,
    "cartridge": kind_cartridge, "slipmats": kind_slipmats,
    "sax": kind_sax, "recorder": kind_recorder, "violin": kind_violin, "bow": kind_bow,
    "rosin": kind_rosin, "reeds": kind_reeds, "software": kind_software,
}

# Область «крупного плана» для второго ракурса: (x, y, w, h) в координатах рисунка
DETAIL = {
    "acoustic": (360, 430, 280, 280), "classical": (360, 430, 280, 280), "strat": (380, 520, 300, 300),
    "lespaul": (380, 520, 300, 300), "tele": (380, 540, 300, 300), "super": (380, 520, 300, 300),
    "bass_p": (370, 560, 300, 300), "bass_h": (370, 560, 300, 300),
    "arranger": (380, 360, 300, 180), "dpiano": (60, 400, 420, 260), "stage": (60, 380, 460, 250),
    "minisynth": (230, 300, 320, 220), "midikb": (300, 350, 380, 220),
    "drumkit": (300, 330, 400, 400), "edrum": (300, 330, 400, 400), "mixer": (620, 170, 300, 300),
    "mixer2": (620, 170, 300, 300), "mic": (340, 120, 320, 320), "condenser": (360, 100, 280, 320),
    "interface": (300, 350, 400, 260), "pa": (300, 150, 400, 400), "amp": (130, 200, 520, 300),
    "bassamp": (130, 200, 520, 300), "headphones": (130, 500, 300, 360), "djheadphones": (130, 500, 300, 360),
    "monitor": (300, 200, 400, 400), "dj": (60, 240, 420, 420), "djall": (300, 80, 400, 300),
    "turntable": (150, 250, 500, 500), "pedal": (280, 330, 440, 400), "software": (310, 400, 380, 260),
    "violin": (380, 500, 240, 240), "sax": (380, 200, 260, 400),
}
