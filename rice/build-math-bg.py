#!/usr/bin/env python3
"""Builds a seamless animated monochrome ASCII math GIF for Firefox backgrounds."""
import math, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "firefox/chrome/math-bg.gif"
FONT = Path(__file__).resolve().parent.parent / "ui/MathIntro/fonts/DepartureMono-Regular.otf"

W, H = 960, 540
FPS = 10
LOOP_SEC = 8.0
FRAMES = int(FPS * LOOP_SEC)

FONT_PX = 18
CELL_W = FONT_PX * 0.6
CELL_H = FONT_PX * 1.14
COLS = int(W / CELL_W)
ROWS = int(H / CELL_H)
SHADES = " .:-=+*#%@"

ALPHABET = "∫Σπ∞∂√λθφζΔ≈≠≤≥×÷±·"
FORMULA = "exp(i*pi) + 1 = 0"


def build_tables(nu=120, nv=56):
    uc = [math.cos(i / nu * math.tau) for i in range(nu)]
    us = [math.sin(i / nu * math.tau) for i in range(nu)]
    vc = [math.cos(j / nv * math.tau) for j in range(nv)]
    vs = [math.sin(j / nv * math.tau) for j in range(nv)]
    return uc, us, vc, vs


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    font = ImageFont.truetype(str(FONT), FONT_PX)
    formula_font = ImageFont.truetype(str(FONT), max(13, int(FONT_PX * 0.58)))
    uc, us, vc, vs = build_tables()

    # deterministic scatter, looping vertically by an integer number of rows per loop
    seed = 1337
    def rnd():
        nonlocal seed
        seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF
        return seed / 4294967296

    glyphs = []
    for _ in range(max(16, COLS * ROWS // 70)):
        glyphs.append({
            "col": rnd() * COLS,
            "row0": rnd() * (ROWS + 4),
            "rows_per_loop": 1 + int(rnd() * 2),
            "phase": rnd() * math.tau,
            "twinkle": 1 + int(rnd() * 2),
            "glyph": ALPHABET[int(rnd() * len(ALPHABET))],
            "alpha": 0.08 + rnd() * 0.16,
            "drift": int(rnd() * 3) - 1,
        })

    D, R, r = 4.2, 1.0, 0.46
    lx, ly, lz = -0.45, -0.55, -0.70
    cc, cr = COLS * 0.5, ROWS * 0.47
    proj_max = (R + r) / (D - (R + r))
    cell_aspect = CELL_W / CELL_H
    scale = min(COLS * 0.205 / proj_max, ROWS * 0.315 / (proj_max * cell_aspect))
    shade_max = len(SHADES) - 1

    frames = []
    for f in range(FRAMES):
        ph = f / FRAMES  # 0..1 seamless
        t = ph * LOOP_SEC
        img = Image.new("RGB", (W, H), (0, 0, 0))
        draw = ImageDraw.Draw(img)

        # drifting glyphs
        for g in glyphs:
            gy = (g["row0"] + ph * g["rows_per_loop"] * (ROWS + 4)) % (ROWS + 4) - 2
            gx = (g["col"] + ph * g["drift"] * COLS) % COLS
            a = g["alpha"] * (0.55 + 0.45 * math.sin(ph * math.tau * g["twinkle"] + g["phase"]))
            v = int(max(0, min(1, a)) * 255)
            draw.text((gx * CELL_W, (gy + 0.5) * CELL_H), g["glyph"], font=font, fill=(v, v, v), anchor="lm")

        # rotating torus
        ay = ph * math.tau
        ax = 0.52 + 0.20 * math.sin(ph * math.tau)
        cos_ay, sin_ay = math.cos(ay), math.sin(ay)
        cos_ax, sin_ax = math.cos(ax), math.sin(ax)
        zbuf = [1e9] * (COLS * ROWS)
        shade_buf = [0] * (COLS * ROWS)
        for i in range(len(uc)):
            cu, su = uc[i], us[i]
            for j in range(len(vc)):
                cv, sv = vc[j], vs[j]
                rr = R + r * cv
                x, y, zz = rr * cu, rr * su, r * sv
                x1 = x * cos_ay + zz * sin_ay
                z1 = -x * sin_ay + zz * cos_ay
                y2 = y * cos_ax - z1 * sin_ax
                z2 = y * sin_ax + z1 * cos_ax
                nx, ny, nz = cv * cu, cv * su, sv
                nx1 = nx * cos_ay + nz * sin_ay
                nz1 = -nx * sin_ay + nz * cos_ay
                ny2 = ny * cos_ax - nz1 * sin_ax
                nz2 = ny * sin_ax + nz1 * cos_ax
                ooz = 1 / (D + z2)
                col = round(cc + x1 * ooz * scale)
                row = round(cr + y2 * ooz * scale * cell_aspect)
                if col < 0 or col >= COLS or row < 0 or row >= ROWS:
                    continue
                idx = row * COLS + col
                if z2 >= zbuf[idx]:
                    continue
                zbuf[idx] = z2
                lum = nx1 * lx + ny2 * ly + nz2 * lz
                if lum < 0:
                    lum = 0
                lum = 0.12 + 0.88 * lum
                si = 1 + int(lum * shade_max)
                shade_buf[idx] = min(si, shade_max)

        for row in range(ROWS):
            base = row * COLS
            for col in range(COLS):
                si = shade_buf[base + col]
                if not si:
                    continue
                v = int((0.24 + 0.58 * si / shade_max) * 255)
                draw.text((col * CELL_W, (row + 0.5) * CELL_H), SHADES[si], font=font, fill=(v, v, v), anchor="lm")

        # formula ticker, fading once per loop
        fade = max(0.0, min(1.0, 0.5 - 0.5 * math.cos(ph * math.tau)))
        if fade > 0.02:
            v = int(0.55 * fade * 255)
            draw.text((W * 0.5, H - FONT_PX * 1.6), FORMULA, font=formula_font, fill=(v, v, v), anchor="mm")

        # quantize to a small grayscale palette for good GIF compression
        frames.append(img.convert("P", palette=Image.ADAPTIVE, colors=8))

    frames[0].save(OUT, save_all=True, append_images=frames[1:], duration=int(1000 / FPS), loop=0, optimize=True)
    print("wrote", OUT, OUT.stat().st_size, "bytes", FRAMES, "frames")


main()
