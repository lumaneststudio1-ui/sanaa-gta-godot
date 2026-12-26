#!/usr/bin/env python3
"""
Pre-bakes a crisp 1024x800 Sana'a minimap image combining real Zoom-17 satellite
imagery with all 392 OSM roads so Godot MinimapControl renders in ONE single draw call (60 FPS!).
"""
import json
from pathlib import Path
from PIL import Image, ImageDraw

DATA_PATH = Path("/home/ubuntu/sanaa-gta-godot/assets/data/sanaa_map.json")
SAT_PATH = Path("/home/ubuntu/sanaa-gta-godot/assets/textures/sanaa_satellite.jpg")
OUT_PATH = Path("/home/ubuntu/sanaa-gta-godot/assets/textures/sanaa_minimap.jpg")


def main():
    data = json.loads(DATA_PATH.read_text(encoding="utf-8"))
    bx = float(data["meta"]["boundX"])
    bz = float(data["meta"]["boundZ"])
    W = 1024
    H = int(round(W * (bz / bx)))
    sx = W / (bx * 2.0)
    sy = H / (bz * 2.0)

    canvas = Image.new("RGBA", (W, H), (14, 20, 32, 255))

    sat = data["meta"].get("satellite")
    if sat and SAT_PATH.exists():
        sat_img = Image.open(SAT_PATH).convert("RGBA")
        x0 = int(round((sat["minX"] + bx) * sx))
        y0 = int(round((sat["minZ"] + bz) * sy))
        sw = int(round(sat["width"] * sx))
        sh = int(round(sat["height"] * sy))
        sat_resized = sat_img.resize((max(1, sw), max(1, sh)), Image.Resampling.LANCZOS)
        canvas.paste(sat_resized, (x0, y0))
        # Subtle dark GTA radar tint so roads & icons pop crisply
        overlay = Image.new("RGBA", (W, H), (10, 16, 28, 105))
        canvas = Image.alpha_composite(canvas, overlay)

    draw = ImageDraw.Draw(canvas)

    def to_px(wx, wz):
        return (wx + bx) * sx, (wz + bz) * sy

    roads = sorted(data.get("roads", []), key=lambda r: -int(r.get("t", 3)))
    for r in roads:
        pts = r.get("p", [])
        if len(pts) < 2:
            continue
        tier = int(r.get("t", 3))
        coords = [to_px(float(p[0]), float(p[1])) for p in pts]
        if tier == 0:
            col, width = (245, 158, 11, 245), 6
        elif tier == 1:
            col, width = (236, 242, 248, 225), 4
        elif tier == 2:
            col, width = (195, 208, 222, 185), 3
        else:
            col, width = (130, 145, 165, 125), 2
        draw.line(coords, fill=col, width=width, joint="curve")

    # Landmark colored dots
    for lm in data.get("landmarks", []):
        lx, ly = to_px(float(lm["x"]), float(lm["z"]))
        c = lm.get("c", "#fbbf24").lstrip("#")
        rgb = tuple(int(c[i:i+2], 16) for i in (0, 2, 4))
        draw.ellipse([lx - 6, ly - 6, lx + 6, ly + 6], fill=rgb + (255,), outline=(255, 255, 255, 255), width=2)

    canvas.convert("RGB").save(OUT_PATH, "JPEG", quality=86, optimize=True)
    print(f"Baked {OUT_PATH} ({OUT_PATH.stat().st_size / 1024:.1f} KB, {W}x{H})")


if __name__ == "__main__":
    main()
