#!/usr/bin/env python3
"""Builds flat, seamless, horizontally tileable monochrome math PNGs for Firefox."""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / "ui/MathIntro/fonts/DepartureMono-Regular.otf"
OUT = ROOT / "firefox/chrome"
OUT.mkdir(parents=True, exist_ok=True)

FORMULAS = [
    "e^(i*pi) + 1 = 0",
    "int exp(-x^2) dx = sqrt(pi)",
    "zeta(2) = pi^2 / 6",
    "sin^2 x + cos^2 x = 1",
    "d/dx ln(x) = 1/x",
    "sum 1/n^2 = pi^2 / 6",
    "lim (1 + 1/n)^n = e",
    "F(w) = int f(t) exp(-i w t) dt",
    "det(A - lambda I) = 0",
    "a^2 + b^2 = c^2",
    "Gamma(n) = (n - 1)!",
    "d^2 u / dt^2 = c^2 lap(u)",
    "f'(x) = lim (f(x+h)-f(x))/h",
    "P(A|B) = P(A cap B) / P(B)",
    "exp(i theta) = cos(theta) + i sin(theta)",
    "aleph_0, pi, e, phi, sqrt(2)",
]


def font(px):
    return ImageFont.truetype(str(FONT), px)


def make_bar():
    W, H = 1600, 110
    img = Image.new("RGB", (W, H), (0, 0, 0))
    d = ImageDraw.Draw(img)
    rows = [
        ("e^(i*pi)+1=0   ∫ x² dx = x³/3   sum 1/n² = pi²/6   d/dx sin x = cos x   a²+b²=c²   lim (1+1/n)^n = e", 22, 92),
        ("π = 3.14159...   Σ 1/n! = e   div F = rho/eps0   zeta(2) = π²/6   dy/dx = ky   ∫ e^(-x²) dx = √π", 17, 62),
    ]
    for text, px, gray in rows:
        f = font(px)
        # draw with safe edge margin; repeat if short
        x = 40
        y = 18 if px == 22 else 66
        d.text((x, y), text, font=f, fill=(gray, gray, gray))
    # small tick marks / waveform along the bottom
    for x in range(0, W, 8):
        y = 101 + int(3 * math.sin(x / 45.0))
        d.point((x, y), fill=(45, 45, 45))
    img.save(OUT / "math-bar.png", optimize=True)
    print("wrote", OUT / "math-bar.png")


def make_page():
    W, H = 1600, 900
    img = Image.new("RGB", (W, H), (0, 0, 0))
    d = ImageDraw.Draw(img)

    # faint flat dot grid
    for y in range(20, H, 40):
        for x in range(20, W, 40):
            d.point((x, y), fill=(20, 20, 20))

    # faint large flat mathematical glyphs / symbols as background texture
    big = font(210)
    for text, x, y, gray in [
        ("∫", 110, 70, 30), ("Σ", 1220, 40, 28), ("π", 760, 330, 24),
        ("∞", 120, 560, 26), ("∂", 1320, 590, 24), ("√", 520, 80, 22),
        ("θ", 980, 660, 22), ("λ", 240, 360, 20), ("Δ", 1460, 310, 20),
    ]:
        d.text((x, y), text, font=big, fill=(gray, gray, gray))

    # rows of flat equations
    rows = [
        (48, 40, 25, 105), (48, 230, 21, 75), (48, 500, 22, 82), (48, 760, 21, 72),
        (820, 40, 22, 88), (820, 230, 20, 68), (820, 500, 22, 80), (820, 760, 21, 72),
    ]
    f25 = font(25); f22 = font(22); f21 = font(21); f20 = font(20)
    fonts = {25: f25, 22: f22, 21: f21, 20: f20}
    texts = [
        "e^(i*pi) + 1 = 0",
        "int exp(-x^2) dx = sqrt(pi)",
        "zeta(2) = sum 1/n^2 = pi^2/6",
        "sin^2 x + cos^2 x = 1",
        "d/dx ln(x) = 1/x",
        "F(w) = int f(t) exp(-i w t) dt",
        "lim (1 + 1/n)^n = e",
        "det(A - lambda I) = 0",
        "a^2 + b^2 = c^2",
        "Gamma(n) = (n - 1)!",
        "d^2 u / dt^2 = c^2 lap(u)",
        "P(A|B) = P(A cap B) / P(B)",
        "f'(x) = lim (f(x+h)-f(x))/h",
        "exp(i theta) = cos(theta) + i sin(theta)",
    ]
    for (x, y, px, gray), t in zip(rows, texts):
        d.text((x, y), t, font=fonts[px], fill=(gray, gray, gray))

    # flat ASCII sine plot across the middle
    pts = []
    for x in range(120, W - 120, 12):
        y = 690 + int(55 * math.sin(x / 110.0))
        pts.append((x, y))
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        d.line((x1, y1, x2, y2), fill=(90, 90, 90), width=1)
    d.line((120, 690, W - 120, 690), fill=(35, 35, 35), width=1)

    img.save(OUT / "math-page.png", optimize=True)
    print("wrote", OUT / "math-page.png")


make_bar()
make_page()
