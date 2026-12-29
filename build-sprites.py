#!/usr/bin/env python3
"""Draws the easter egg sprites from text and turns glegle into a pixel moon."""
import pathlib, subprocess

ROOT = pathlib.Path(__file__).resolve().parent
OUT = ROOT / "ui" / "MathIntro" / "eggs"
COLORS = {"k": "000000", "w": "F2F2F2", "o": "9E9E9E", "p": "D0D0D0", "y": "FFFFFF", "g": "8A8A8A",
          "b": "BDBDBD", "v": "A8A8A8", "s": "6E6E6E", "d": "3A3A3A", "r": "E0E0E0"}
SPRITES = {
    "tortoise": """
....gggggg....
...gdggdggg.oo
..ggggggggggko
..gdggdggdgooo
.ssssssssssso.
...oo....oo...
...oo....oo...
""",
    "achilles0": """
...rrrr...
..rryyyr..
.rr.yyyy..
.r..oko...
....ooo...
..yyyyyyoo
.ooyyyy...
.o.yyyy...
...rrrr...
..oo..oo..
.oo....oo.
.y......y.
""",
    "achilles1": """
...rrrr...
..rryyyr..
.rr.yyyy..
.r..oko...
....ooo...
...yyyyo..
..oyyyoo..
...yyyy...
...rrrr...
....ooo...
....oo....
....yy....
""",
    "muncher0": """
...yyyyy...
.yyyyyyyyy.
.yyyykyyyy.
yyyyyyyy...
yyyyyy.....
yyyy.......
yyyyyy.....
yyyyyyyy...
.yyyyyyyyy.
.yyyyyyyyy.
...yyyyy...
""",
    "muncher1": """
...yyyyy...
.yyyyyyyyy.
.yyyykyyyy.
yyyyyyyyyyy
yyyyyyyyyyy
yyyyyyyyyyy
yyyyyyyyyyy
yyyyyyyyyyy
.yyyyyyyyy.
.yyyyyyyyy.
...yyyyy...
""",
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, art in SPRITES.items():
        rows = art.strip("\n").split("\n")
        width = max(map(len, rows))
        data = b"".join(bytes.fromhex(COLORS[c] + "FF") if c in COLORS else b"\0\0\0\0" for row in rows for c in row.ljust(width, "."))
        head = f"P7\nWIDTH {width}\nHEIGHT {len(rows)}\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n".encode()
        subprocess.run(["magick", "pam:-", f"PNG32:{OUT / name}.png"], input=head + data, check=True)
    subprocess.run(["magick", str(ROOT / "rice" / "glegle.png"), "-filter", "box", "-resize", "46x46!", "-colors", "14",
                    "-fill", "#FFFFFF", "-tint", "35", "(", "-size", "46x46", "xc:black", "+antialias", "-fill", "white",
                    "-draw", "circle 22.5,22.5 22.5,0.5", ")", "-alpha", "off", "-compose", "CopyOpacity", "-composite",
                    f"PNG32:{OUT / 'moon.png'}"], check=True)


main()
