"""Draws the TwinCalc icon (own design) and writes every platform size.

Usage: python tool/make_icons.py   (needs Pillow; the results are checked in)
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
S = 1024


def art(tile: bool, scale=1.0) -> Image.Image:
    """Two overlapping calculators, the front one with an equals sign."""
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if tile:
        d.rounded_rectangle((40, 40, S - 40, S - 40), 210, fill=(228, 232, 240, 255))

    def r(x0, y0, x1, y1, rad, fill):
        c = S / 2
        d.rounded_rectangle([c + (v - c) * scale for v in (x0, y0, x1, y1)], rad * scale, fill=fill)

    r(420, 150, 850, 800, 80, (240, 166, 58, 255))
    r(190, 210, 660, 890, 86, (20, 33, 58, 255))
    r(244, 268, 606, 470, 26, (197, 208, 211, 255))
    r(330, 326, 520, 352, 6, (20, 33, 58, 255))
    r(330, 386, 520, 412, 6, (20, 33, 58, 255))
    for j in range(3):
        for i in range(3):
            col = (200, 69, 47, 255) if (i, j) == (2, 0) else (243, 234, 217, 255)
            x, y = 244 + i * 129, 530 + j * 106
            r(x, y, x + 104, y + 76, 20, col)
    return im


def save(im, size, path):
    p = ROOT / path
    p.parent.mkdir(parents=True, exist_ok=True)
    im.resize((size, size), Image.LANCZOS).save(p)


full = art(True)
save(full, 512, 'assets/icon/twincalc.png')
full.save(ROOT / 'windows/runner/resources/app_icon.ico',
          sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])
res = 'android/app/src/main/res'
fore = art(False, 0.62)
for name, k in dict(mdpi=1, hdpi=1.5, xhdpi=2, xxhdpi=3, xxxhdpi=4).items():
    save(full, int(48 * k), f'{res}/mipmap-{name}/ic_launcher.png')
    save(fore, int(108 * k), f'{res}/mipmap-{name}/ic_launcher_foreground.png')
