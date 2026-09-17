# -*- coding: utf-8 -*-
"""Быстрая сверка фавикона и всех сгенерированных иконок."""
from PIL import Image
import os

ROOT = r"C:\Users\3Dark\OneDrive\Рабочий стол\TMessage"

PATHS = [
    "favicon.png",
    r"web\public\favicon.png",
    r"web\public\icons\Icon-192.png",
    r"web\public\icons\Icon-512.png",
    r"web\public\icons\Icon-maskable-192.png",
    r"web\public\icons\Icon-maskable-512.png",
    r"web\android\app\src\main\res\mipmap-mdpi\ic_launcher.png",
    r"web\android\app\src\main\res\mipmap-xxxhdpi\ic_launcher.png",
    r"web\android\app\src\main\res\mipmap-xxxhdpi\ic_launcher_foreground.png",
    r"web\android\app\src\main\res\mipmap-xxxhdpi\ic_launcher_round.png",
    r"web\android\app\src\main\res\drawable\splash.png",
    r"desktop\build\icon.ico",
    r"desktop\build\icon.png",
]

src = None
if os.path.exists(os.path.join(ROOT, "favicon.png")):
    src = Image.open(os.path.join(ROOT, "favicon.png")).convert("RGB")
    small = src.resize((4, 4))
    px = list(small.getdata())
    avg = tuple(sum(c[i] for c in px) // len(px) for i in range(3))
    # сколько тёмных пикселей в центре
    g = src.convert("L")
    w, h = g.size
    center = g.crop((w // 4, h // 4, w * 3 // 4, h * 3 // 4))
    hist = center.histogram()
    dark = sum(hist[:80])
    total = sum(hist)
    print(f"ROOT favicon.png: size={src.size} avg_rgb={avg} dark_center={dark * 100 // max(total,1)}%")
else:
    print("ROOT favicon.png: MISSING")

print("-" * 70)
for rel in PATHS:
    p = os.path.join(ROOT, rel)
    if not os.path.exists(p):
        print(f"MISSING   {rel}")
        continue
    im = Image.open(p)
    st = os.stat(p)
    info = f"{im.size[0]}x{im.size[1]} {im.mode}"
    diff = ""
    if src is not None and im.mode in ("RGB", "RGBA"):
        try:
            a = src.resize(im.size).convert("RGB")
            b = im.convert("RGB")
            bd = Image.new("RGB", im.size)
            import itertools
            d = 0
            pa, pb = list(a.getdata()), list(b.getdata())
            for i in range(0, len(pa), 7):
                d += abs(pa[i][0] - pb[i][0]) + abs(pa[i][1] - pb[i][1]) + abs(pa[i][2] - pb[i][2])
            d = d // max(len(range(0, len(pa), 7)), 1)
            diff = f" diff_vs_root={d}"
        except Exception as e:
            diff = f" diff_err={e}"
    print(f"OK        {rel:60s} {info:14s} {st.st_size:8d}B {st.st_mtime:.0f}{diff}")