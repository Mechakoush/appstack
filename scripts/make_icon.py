#!/usr/bin/env python3
"""Regenerates AppStack's original app icon (AppIcon.appiconset). Requires Pillow."""
import json, os, sys
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "AppStack", "Assets.xcassets", "AppIcon.appiconset")
S = 4  # supersampling
N = 1024 * S

def rounded(size, box, r, fill):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle(box, r, fill=fill)
    return m

def gradient(size, top, bottom):
    w, h = size
    g = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / (h - 1)
        g.putpixel((0, y), tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return g.resize((w, h))

canvas = Image.new("RGBA", (N, N), (0, 0, 0, 0))
inset, side = 100 * S, 824 * S
box = (inset, inset, inset + side, inset + side)
radius = 185 * S

# Soft shadow per macOS icon grid.
shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
shadow.putalpha(rounded((N, N), (box[0], box[1] + 12 * S, box[2], box[3] + 12 * S), radius, 90))
shadow = shadow.filter(ImageFilter.GaussianBlur(14 * S))
canvas.alpha_composite(shadow)

body = gradient((N, N), (64, 156, 255), (28, 84, 214)).convert("RGBA")
body.putalpha(rounded((N, N), box, radius, 255))
canvas.alpha_composite(body)

# 2x2 grid of frosted tiles.
gap = 64 * S
tile = (824 * S - 2 * 170 * S - gap) // 2
alphas = [235, 200, 200, 160]
for i in range(4):
    cx, cy = i % 2, i // 2
    x0 = inset + 170 * S + cx * (tile + gap)
    y0 = inset + 170 * S + cy * (tile + gap)
    t = Image.new("RGBA", (N, N), (255, 255, 255, 0))
    t.putalpha(rounded((N, N), (x0, y0, x0 + tile, y0 + tile), int(tile * 0.27), alphas[i]))
    canvas.alpha_composite(t)

master = canvas.resize((1024, 1024), Image.LANCZOS)
os.makedirs(OUT, exist_ok=True)
images = []
for pt in (16, 32, 128, 256, 512):
    for scale in (1, 2):
        px = pt * scale
        name = f"icon_{pt}x{pt}{'@2x' if scale == 2 else ''}.png"
        master.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, name))
        images.append({"idiom": "mac", "size": f"{pt}x{pt}", "scale": f"{scale}x", "filename": name})
with open(os.path.join(OUT, "Contents.json"), "w") as f:
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
print("wrote", len(images), "icons to", os.path.normpath(OUT))
