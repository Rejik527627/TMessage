# -*- coding: utf-8 -*-
"""
Применяет favicon.png из корня проекта ко всем местам:
  * web/favicon.png, web/public/favicon.png, logo.png, logo.jpg
  * PWA: web/public/icons/*, web/public/manifest.json
  * Android (Capacitor): mipmap-*/ic_launcher(.round|_foreground).png, splash.png, фон адаптивной иконки
Запуск:  C:\\Python314\\python.exe tools\\apply_favicon.py
"""
import os
from PIL import Image, ImageDraw, ImageChops

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "favicon.png")
WEB = os.path.join(ROOT, "web")
ANDROID_RES = os.path.join(WEB, "android", "app", "src", "main", "res")
BLACK = (0, 0, 0, 255)
TRANSPARENT = (0, 0, 0, 0)


def log(*a):
    print("[icon]", *a)


# ── 1. Источник: находим bounding box светлого глифа на чёрном фоне ──────────
src = Image.open(SRC).convert("RGBA")
w, h = src.size
gray = src.convert("L")
# маска светлых пикселей (глиф) — всё, что заметно светлее фона
mask = gray.point(lambda v: 255 if v > 45 else 0)
bbox = mask.getbbox() or (0, 0, w, h)
glyph_w = bbox[2] - bbox[0]
glyph_h = bbox[3] - bbox[1]
log("source:", w, "x", h, "glyph bbox:", bbox, "->", glyph_w, "x", glyph_h)


def compose(size, glyph_frac, bg, round_mask=False):
    """Чёрный канвас(или прозрачный) + арт, отмасштабированный так,
    что глиф занимает glyph_frac от размера канваса, по центру."""
    canvas = Image.new("RGBA", (size, size), bg)
    s = (glyph_frac * size) / max(glyph_w, glyph_h)
    art = src.resize((int(round(w * s)), int(round(h * s))), Image.LANCZOS)
    # сдвиг: центр глифа должен попасть в центр канваса
    gcx, gcy = (bbox[0] + bbox[2]) / 2 * s, (bbox[1] + bbox[3]) / 2 * s
    ox = int(round(size / 2 - gcx))
    oy = int(round(size / 2 - gcy))
    canvas.alpha_composite(art, (ox, oy))
    if round_mask:
        m = Image.new("L", (size, size), 0)
        ImageDraw.Draw(m).ellipse((0, 0, size - 1, size - 1), fill=255)
        canvas.putalpha(ImageChops.multiply(canvas.split()[3], m))
    return canvas


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, "PNG", optimize=True)
    log("saved", os.path.relpath(path, ROOT), img.size)


# ── 2. Web: favicon / логотип ────────────────────────────────────────────────
web_icon = compose(1024, 0.80, BLACK)
save(web_icon, os.path.join(WEB, "favicon.png"))          # старый Flutter-favicon (JPEG) заменяем
save(web_icon, os.path.join(WEB, "public", "favicon.png"))
save(web_icon, os.path.join(WEB, "public", "logo.png"))
# logo.jpg лежит в public, но не используется — на всякий случай кладём реальный JPEG
web_icon.convert("RGB").save(os.path.join(WEB, "public", "logo.jpg"), "JPEG", quality=92)
log("saved web/public/logo.jpg (real JPEG)")

# ── 3. PWA-иконки + манифест ─────────────────────────────────────────────────
save(compose(192, 0.80, BLACK), os.path.join(WEB, "public", "icons", "Icon-192.png"))
save(compose(512, 0.80, BLACK), os.path.join(WEB, "public", "icons", "Icon-512.png"))
save(compose(192, 0.60, BLACK), os.path.join(WEB, "public", "icons", "Icon-maskable-192.png"))
save(compose(512, 0.60, BLACK), os.path.join(WEB, "public", "icons", "Icon-maskable-512.png"))
# те же иконки для Flutter-папки web/icons (осталась от прежней структуры)
save(compose(192, 0.80, BLACK), os.path.join(WEB, "icons", "Icon-192.png"))
save(compose(512, 0.80, BLACK), os.path.join(WEB, "icons", "Icon-512.png"))
save(compose(192, 0.60, BLACK), os.path.join(WEB, "icons", "Icon-maskable-192.png"))
save(compose(512, 0.60, BLACK), os.path.join(WEB, "icons", "Icon-maskable-512.png"))

# ── 4. Android (Capacitor) ───────────────────────────────────────────────────
DENSITIES = {
    "mdpi": (48, 108),
    "hdpi": (72, 162),
    "xhdpi": (96, 216),
    "xxhdpi": (144, 324),
    "xxxhdpi": (192, 432),
}
for d, (legacy, adaptive) in DENSITIES.items():
    base = os.path.join(ANDROID_RES, "mipmap-" + d)
    save(compose(legacy, 0.72, BLACK), os.path.join(base, "ic_launcher.png"))
    save(compose(legacy, 0.72, BLACK, round_mask=True), os.path.join(base, "ic_launcher_round.png"))
    # foreground для adaptive-icon: прозрачный канвас, глиф в safe zone (60% от 108dp)
    save(compose(adaptive, 0.60, TRANSPARENT), os.path.join(base, "ic_launcher_foreground.png"))

# фон адаптивной иконки — чёрный (под цвет фона фавикона)
bg_xml = os.path.join(ANDROID_RES, "values", "ic_launcher_background.xml")
with open(bg_xml, "w", encoding="utf-8") as f:
    f.write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        '    <color name="ic_launcher_background">#000000</color>\n'
        "</resources>\n"
    )
log("saved values/ic_launcher_background.xml -> #000000")

# ── 5. Android splash-экраны ─────────────────────────────────────────────────
import glob

for path in glob.glob(os.path.join(ANDROID_RES, "drawable*", "splash.png")):
    im = Image.open(path)
    size = im.size
    canvas = Image.new("RGBA", size, BLACK)
    art = compose(max(size), 0.26, TRANSPARENT)
    canvas.alpha_composite(art, ((size[0] - art.size[0]) // 2, (size[1] - art.size[1]) // 2))
    canvas.convert("RGB").save(path, "PNG", optimize=True)
    log("saved", os.path.relpath(path, ROOT), size)

# ── 6. .ico (браузеры запрашивают /favicon.ico автоматически) ────────────────
ICO_SIZES = [16, 24, 32, 48, 64, 128, 256]
ico_main = compose(256, 0.80, BLACK)
ico_main.save(
    os.path.join(WEB, "public", "favicon.ico"),
    "ICO",
    sizes=[(s, s) for s in ICO_SIZES],
)
log("saved web/public/favicon.ico", ICO_SIZES)
# Windows-приложение (electron-builder берёт desktop/build/icon.ico)
ico_main.save(
    os.path.join(ROOT, "desktop", "build", "icon.ico"),
    "ICO",
    sizes=[(s, s) for s in ICO_SIZES],
)
log("saved desktop/build/icon.ico", ICO_SIZES)

# ── 7. PWA-манифест ──────────────────────────────────────────────────────────
manifest = """{
  "name": "TMessage",
  "short_name": "TMessage",
  "description": "TMessage \\u2014 \\u043c\\u0435\\u0441\\u0441\\u0435\\u043d\\u0434\\u0436\\u0435\\u0440",
  "start_url": "/",
  "scope": "/",
  "display": "standalone",
  "orientation": "any",
  "background_color": "#000000",
  "theme_color": "#09090b",
  "icons": [
    { "src": "/icons/Icon-192.png", "sizes": "192x192", "type": "image/png" },
    { "src": "/icons/Icon-512.png", "sizes": "512x512", "type": "image/png" },
    { "src": "/icons/Icon-maskable-192.png", "sizes": "192x192", "type": "image/png", "purpose": "maskable" },
    { "src": "/icons/Icon-maskable-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable" }
  ]
}
"""
with open(os.path.join(WEB, "public", "manifest.json"), "w", encoding="utf-8") as f:
    f.write(manifest)
log("saved web/public/manifest.json")

# apple-touch-icon для iOS (180x180)
save(compose(180, 0.80, BLACK), os.path.join(WEB, "public", "apple-touch-icon.png"))

log("DONE")