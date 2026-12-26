#!/usr/bin/env python3
"""
Generates high-resolution PNG PBR textures, realistic steering wheel HUD sprite,
and Android launcher icon for Sana'a GTA 3D (Godot 4.3).
"""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

TEX_DIR = Path("/home/ubuntu/sanaa-gta-godot/assets/textures")
ICON_PATH = Path("/home/ubuntu/sanaa-gta-godot/assets/icon.png")
TEX_DIR.mkdir(parents=True, exist_ok=True)


def gen_asphalt(filename, kind="two_way"):
    W, H = 512, 512
    img = Image.new("RGB", (W, H), (84, 81, 77) if kind != "side" else (98, 93, 86))
    draw = ImageDraw.Draw(img)
    rng = random.Random(101 if kind == "two_way" else (202 if kind == "one_way" else 303))

    # Realistic dusty edge gradient + subtle wheel wear tracks
    px = img.load()
    for x in range(W):
        u = x / float(W)
        # Dusty curb margins + dark tire tracks
        edge_dust = max(0.0, 1.0 - min(u, 1.0 - u) / 0.14)
        track1 = math.exp(-((u - 0.30) ** 2) / 0.008)
        track2 = math.exp(-((u - 0.70) ** 2) / 0.008)
        darken = int((track1 + track2) * 14)
        dust_r = int(edge_dust * 54)
        dust_g = int(edge_dust * 45)
        dust_b = int(edge_dust * 32)
        base = (84, 81, 77) if kind != "side" else (98, 93, 86)
        r0 = max(35, min(220, base[0] - darken + dust_r))
        g0 = max(35, min(210, base[1] - darken + dust_g))
        b0 = max(35, min(200, base[2] - darken + dust_b))
        for y in range(H):
            n = rng.randint(-3, 3)
            px[x, y] = (max(20, min(240, r0 + n)), max(20, min(240, g0 + n)), max(20, min(240, b0 + n)))

    # Concrete sidewalks & authentic Sana'a black/white curbs
    curb_w = 24 if kind != "side" else 16
    draw.rectangle([0, 0, curb_w, H], fill=(198, 185, 162))
    draw.rectangle([W - curb_w, 0, W, H], fill=(198, 185, 162))

    if kind != "side":
        for y in range(0, H, 64):
            col = (238, 234, 224) if (y // 64) % 2 == 0 else (38, 40, 44)
            draw.rectangle([curb_w - 8, y, curb_w + 2, y + 64], fill=col)
            draw.rectangle([W - curb_w - 2, y, W - curb_w + 8, y + 64], fill=col)

    if kind == "two_way":
        # Center amber divider + dashed lane lines
        draw.rectangle([W // 2 - 4, 0, W // 2 + 4, H], fill=(232, 178, 62))
        for y in range(24, H, 104):
            draw.rectangle([136, y, 143, y + 48], fill=(235, 238, 242))
            draw.rectangle([369, y, 376, y + 48], fill=(235, 238, 242))
    elif kind == "one_way":
        # Crisp dashed white lane divider for dual-carriageway (Al-Zubayri!)
        for y in range(24, H, 96):
            draw.rectangle([W // 2 - 4, y, W // 2 + 4, y + 48], fill=(240, 243, 248))
    else:
        for y in range(36, H, 128):
            draw.rectangle([W // 2 - 3, y, W // 2 + 3, y + 48], fill=(215, 218, 222))

    img.save(TEX_DIR / filename)


def gen_old_sanaa():
    W, H = 512, 1024
    img = Image.new("RGB", (W, H), (168, 92, 56))
    draw = ImageDraw.Draw(img)
    rng = random.Random(77)

    # Lower Yemeni stone base (y: 660..1024)
    draw.rectangle([0, 660, W, H], fill=(142, 124, 98))
    # Subtle brick courses upper
    for y in range(0, 660, 14):
        c = 158 + rng.randint(-8, 8)
        draw.rectangle([0, y, W, y + 12], fill=(c, int(c * 0.56), int(c * 0.35)))
        draw.line([(0, y + 13), (W, y + 13)], fill=(112, 60, 36), width=2)

    # Lower stone blocks
    for y in range(660, H, 42):
        off = 40 if ((y - 660) // 42) % 2 else 0
        for x in range(-40, W + 40, 80):
            s = 138 + rng.randint(-12, 10)
            draw.rectangle([x + off, y, x + off + 78, y + 40], fill=(s, int(s * 0.88), int(s * 0.72)), outline=(95, 82, 65), width=2)

    # Iconic white gypsum (جص) friezes (Hizam)
    for fy in (32, 240, 448, 652):
        draw.rectangle([0, fy, W, fy + 22], fill=(246, 242, 232))
        for x in range(8, W, 32):
            draw.polygon([(x, fy + 11), (x + 8, fy + 4), (x + 16, fy + 11), (x + 8, fy + 18)], fill=(166, 90, 56))
        draw.rectangle([0, fy + 27, W, fy + 33], fill=(246, 242, 232))

    # Arched Qamariyah windows (قمريات صنعانية)
    for ry in (88, 296, 504):
        for cx in (52, 196, 340):
            # White gypsum frame
            draw.rectangle([cx - 10, ry + 36, cx + 94, ry + 128], fill=(246, 242, 232))
            draw.pieslice([cx - 10, ry - 12, cx + 94, ry + 88], 180, 360, fill=(246, 242, 232))
            # Stained glass Qamariyah fanlight
            draw.pieslice([cx + 4, ry + 2, cx + 80, ry + 76], 180, 360, fill=(32, 64, 108))
            draw.pieslice([cx + 16, ry + 14, cx + 68, ry + 64], 180, 360, fill=(56, 189, 248))
            draw.pieslice([cx + 28, ry + 24, cx + 56, ry + 52], 180, 360, fill=(253, 224, 71))
            # White gypsum radial ribs
            mx, my = cx + 42, ry + 40
            for k in range(1, 6):
                ang = math.pi + k * math.pi / 6.0
                draw.line([(mx, my), (mx + math.cos(ang) * 38, my + math.sin(ang) * 38)], fill=(246, 242, 232), width=3)
            # Wooden shutters below
            draw.rectangle([cx + 4, ry + 44, cx + 80, ry + 118], fill=(60, 38, 22), outline=(140, 96, 60), width=4)
            draw.line([(cx + 42, ry + 44), (cx + 42, ry + 118)], fill=(140, 96, 60), width=4)

    # Arched ground door
    draw.rectangle([184, 808, 328, H], fill=(242, 236, 222))
    draw.pieslice([198, 780, 314, 892], 180, 360, fill=(58, 36, 20))
    draw.rectangle([198, 836, 314, H], fill=(58, 36, 20))

    img.save(TEX_DIR / "tex_old_sanaa.png")


def gen_yemeni_stone():
    W, H = 512, 1024
    img = Image.new("RGB", (W, H), (220, 206, 180))
    draw = ImageDraw.Draw(img)
    rng = random.Random(88)

    for y in range(0, H, 38):
        off = 48 if (y // 38) % 2 else 0
        for x in range(-48, W + 48, 96):
            v = 216 + rng.randint(-12, 10)
            draw.rectangle([x + off, y, x + off + 94, y + 36], fill=(v, int(v * 0.94), int(v * 0.83)), outline=(170, 158, 138), width=2)

    # Dark volcanic basalt (حجر حبش) architectural bands
    for by in (0, 236, 480, 724, 976):
        draw.rectangle([0, by, W, by + 30], fill=(76, 72, 68))

    # Reflective modern Yemeni arched-top windows
    for fy in (64, 304, 548, 792):
        for wx in (48, 200, 352):
            draw.rectangle([wx - 8, fy - 8, wx + 112, fy + 128], fill=(242, 234, 218))
            draw.rectangle([wx, fy, wx + 104, fy + 120], fill=(34, 62, 96))
            # Reflection highlight band
            draw.polygon([(wx + 8, fy + 8), (wx + 56, fy + 8), (wx + 24, fy + 112), (wx + 8, fy + 112)], fill=(58, 98, 142))
            draw.line([(wx + 52, fy), (wx + 52, fy + 120)], fill=(205, 215, 226), width=4)
            draw.line([(wx, fy + 40), (wx + 104, fy + 40)], fill=(205, 215, 226), width=4)

    img.save(TEX_DIR / "tex_yemeni_stone.png")


def gen_commercial():
    W, H = 512, 1024
    img = Image.new("RGB", (W, H), (212, 195, 166))
    draw = ImageDraw.Draw(img)

    for y in (20, 256, 492, 720):
        draw.rectangle([0, y, W, y + 18], fill=(172, 152, 120))

    # Upper apartments + AC units
    for fy in (72, 308, 544):
        for wx in (40, 196, 352):
            draw.rectangle([wx - 6, fy - 6, wx + 122, fy + 130], fill=(240, 232, 214))
            draw.rectangle([wx, fy, wx + 116, fy + 124], fill=(32, 54, 78))
            draw.line([(wx + 58, fy), (wx + 58, fy + 124)], fill=(220, 224, 230), width=4)
            # AC condenser box
            draw.rectangle([wx + 80, fy + 92, wx + 112, fy + 118], fill=(228, 232, 238), outline=(140, 148, 158), width=2)

    # Ground floor commercial streetfront
    draw.rectangle([0, 740, W, H], fill=(58, 62, 68))
    # Colorful Yemeni shop banners (red & teal with gold frames)
    draw.rectangle([12, 752, 248, 822], fill=(185, 28, 28), outline=(251, 191, 36), width=5)
    draw.rectangle([264, 752, 500, 822], fill=(15, 118, 110), outline=(248, 250, 252), width=5)
    # Striped shop awnings
    for x in range(16, 244, 24):
        draw.rectangle([x, 826, x + 12, 854], fill=(220, 38, 38))
        draw.rectangle([x + 12, 826, x + 24, 854], fill=(248, 250, 252))
    for x in range(268, 496, 24):
        draw.rectangle([x, 826, x + 12, 854], fill=(13, 148, 136))
        draw.rectangle([x + 12, 826, x + 24, 854], fill=(248, 250, 252))

    # Lit glass shop interiors + rolled shutters
    draw.rectangle([24, 858, 236, 1014], fill=(38, 48, 64))
    draw.rectangle([34, 868, 226, 1004], fill=(185, 158, 98))
    draw.rectangle([276, 858, 488, 1014], fill=(42, 52, 68))
    draw.rectangle([286, 868, 478, 1004], fill=(170, 185, 195))
    for sy in range(868, 940, 14):
        draw.line([(276, sy), (488, sy)], fill=(100, 112, 128), width=3)

    img.save(TEX_DIR / "tex_commercial.png")


def gen_mosque():
    W, H = 512, 512
    img = Image.new("RGB", (W, H), (242, 235, 220))
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 28, W, 56], fill=(180, 83, 9))
    draw.rectangle([0, 64, W, 78], fill=(21, 128, 61))
    for cx in (96, 256, 416):
        draw.pieslice([cx - 46, 190, cx + 46, 282], 180, 360, fill=(30, 58, 95), outline=(217, 119, 6), width=5)
        draw.rectangle([cx - 46, 236, cx + 46, 396], fill=(30, 58, 95), outline=(217, 119, 6), width=5)
    img.save(TEX_DIR / "tex_mosque.png")


def gen_steering_wheel():
    # High-resolution 512x512 realistic stitched leather steering wheel
    S = 512
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    c = S // 2

    # Soft outer ambient shadow ring
    draw.ellipse([16, 16, S - 16, S - 16], outline=(0, 0, 0, 110), width=58)
    # Main thick matte-black leather rim
    draw.ellipse([24, 24, S - 24, S - 24], outline=(22, 26, 34, 248), width=48)
    # Sculpted leather highlight inner/outer bevel
    draw.ellipse([30, 30, S - 30, S - 30], outline=(82, 92, 108, 120), width=5)
    draw.ellipse([66, 66, S - 66, S - 66], outline=(10, 12, 16, 200), width=5)

    # Ergonomic thumb grip bolsters at 9:30 and 2:30
    draw.pieslice([18, 18, S - 18, S - 18], 195, 225, outline=(36, 42, 54, 255), width=54)
    draw.pieslice([18, 18, S - 18, S - 18], 315, 345, outline=(36, 42, 54, 255), width=54)

    # Prominent amber/gold 12-o'clock top-center racing alignment band
    draw.rounded_rectangle([c - 14, 18, c + 14, 74], radius=7, fill=(245, 158, 11, 255), outline=(254, 240, 138, 220), width=3)

    # Brushed metallic 3-spoke steering wheel frame
    # Left & right horizontal spokes
    draw.polygon([(68, c - 26), (c - 48, c - 32), (c - 48, c + 24), (68, c + 18)], fill=(54, 64, 80, 250), outline=(148, 163, 184, 170))
    draw.polygon([(S - 68, c - 26), (c + 48, c - 32), (c + 48, c + 24), (S - 68, c + 18)], fill=(54, 64, 80, 250), outline=(148, 163, 184, 170))
    # Twin-split bottom spoke (Land Cruiser / sports wheel style!)
    draw.polygon([(c - 34, c + 44), (c - 10, c + 44), (c - 18, S - 68), (c - 42, S - 68)], fill=(54, 64, 80, 250), outline=(148, 163, 184, 160))
    draw.polygon([(c + 10, c + 44), (c + 34, c + 44), (c + 42, S - 68), (c + 18, S - 68)], fill=(54, 64, 80, 250), outline=(148, 163, 184, 160))

    # Sculpted airbag horn pad center boss
    draw.ellipse([c - 78, c - 72, c + 78, c + 76], fill=(16, 22, 34, 252), outline=(100, 116, 139, 180), width=6)
    draw.ellipse([c - 64, c - 58, c + 64, c + 62], fill=(24, 32, 48, 252), outline=(245, 158, 11, 235), width=5)

    # Metallic Toyota-inspired gold center emblem ring
    draw.ellipse([c - 34, c - 22, c + 34, c + 22], outline=(251, 191, 36, 255), width=6)
    draw.ellipse([c - 14, c - 22, c + 14, c + 22], outline=(251, 191, 36, 255), width=5)
    draw.ellipse([c - 32, c - 14, c + 32, c + 6], outline=(251, 191, 36, 255), width=4)

    img.save(TEX_DIR / "steering_wheel.png")


def gen_app_icon():
    S = 512
    img = Image.new("RGB", (S, S), (15, 23, 42))
    draw = ImageDraw.Draw(img)
    # Golden Sana'a sunset gradient sky
    for y in range(S):
        t = y / float(S)
        r = int(28 + t * 215)
        g = int(42 + t * 110)
        b = int(95 + (1 - t) * 85)
        draw.line([(0, y), (S, y)], fill=(min(255, r), min(255, g), min(255, b)))

    # Glowing Yemeni sun
    draw.ellipse([146, 86, 366, 306], fill=(253, 224, 71))
    # Jabal Nuqum silhouette
    draw.polygon([(0, 340), (130, 250), (310, 235), (440, 275), (512, 320), (512, 512), (0, 512)], fill=(96, 54, 38))
    # Old Sana'a tower houses silhouette with white gypsum stripes
    towers = [(34, 240, 120), (132, 200, 128), (272, 215, 124), (404, 250, 92)]
    for tx, ty, tw in towers:
        draw.rectangle([tx, ty, tx + tw, 445], fill=(138, 66, 38))
        for fy in range(ty + 22, 420, 56):
            draw.rectangle([tx, fy, tx + tw, fy + 10], fill=(248, 244, 235))
            # Glowing windows
            for wx in range(tx + 14, tx + tw - 20, 34):
                draw.rectangle([wx, fy + 18, wx + 18, fy + 40], fill=(254, 240, 138))
    # Asphalt foreground + amber road center line
    draw.polygon([(0, 440), (512, 440), (512, 512), (0, 512)], fill=(38, 40, 46))
    draw.polygon([(246, 440), (266, 440), (288, 512), (224, 512)], fill=(245, 158, 11))

    img.save(ICON_PATH)


def main():
    gen_asphalt("tex_asphalt_two_way.png", "two_way")
    gen_asphalt("tex_asphalt_one_way.png", "one_way")
    gen_asphalt("tex_asphalt_side.png", "side")
    gen_old_sanaa()
    gen_yemeni_stone()
    gen_commercial()
    gen_mosque()
    gen_steering_wheel()
    gen_app_icon()
    print("Generated all high-res textures and icon in", TEX_DIR)


if __name__ == "__main__":
    main()
