#!/usr/bin/env python3
"""Draws assets/cover.png and assets/logo.png.

    uv run --with pillow tools/logo.py
"""

from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets"
TONES = {"#": (255, 255, 255), "+": (207, 214, 214), "-": (142, 152, 156)}
ROBOT = """
     ##
     ++
  ########
 ##########
 ##########
 ##..##..##
 #+..##..++
 +#+#++#+#+
 ++++++++++
 -+-++++-+-
  --    --
""".strip("\n").split("\n")


def draw(width, height, cell, path):
    picture = Image.new("RGBA", (width, height))
    tall, wide = len(ROBOT), 12
    for y, row in enumerate(ROBOT):
        for x, tone in enumerate(row):
            if tone in TONES:
                picture.putpixel((x + (width - wide) // 2, y + (height - tall) // 2), TONES[tone])
    picture.resize((width * cell, height * cell), Image.Resampling.NEAREST).save(path, optimize=True)


if __name__ == "__main__":
    draw(24, 15, 40, OUT / "cover.png")
    draw(16, 16, 32, OUT / "logo.png")
