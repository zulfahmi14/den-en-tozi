#!/usr/bin/env python3
"""Generates every texture in den-en-tozi (ads, fabrics, floor, facades, ground...).

Usage:  python3 tools/gen_textures.py   (needs Pillow; uses the project's OFL fonts)
All brands on the ads are fictional. Output is original work released with the project.
"""
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "assets", "textures")
FONT_BOLD = os.path.join(ROOT, "assets", "fonts", "MPLUSRounded1c-ExtraBold.ttf")
FONT_MED = os.path.join(ROOT, "assets", "fonts", "MPLUSRounded1c-Medium.ttf")
os.makedirs(OUT, exist_ok=True)
rnd = random.Random(42)


def font(size, bold=True):
    return ImageFont.truetype(FONT_BOLD if bold else FONT_MED, size)


def save(img, name):
    img.save(os.path.join(OUT, name), optimize=True)


def noise_overlay(img, amount=10, seed=1):
    r = random.Random(seed)
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            d = r.randint(-amount, amount)
            px[x, y] = tuple(max(0, min(255, c + d)) for c in p[:3]) + p[3:]
    return img


def centered(draw, xy_box, text, f, fill):
    x0, y0, x1, y1 = xy_box
    bb = draw.textbbox((0, 0), text, font=f)
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    draw.text((x0 + (x1 - x0 - w) / 2 - bb[0], y0 + (y1 - y0 - h) / 2 - bb[1]), text, font=f, fill=fill)


# ------------------------------------------------------------------ ads (fictional)

ADS = [
    # (file, bg, fg, accent, big text, small text)
    ("ad_homes.png", (236, 246, 238), (20, 90, 50), (242, 194, 48), "でんえん不動産", "Den-en Homes  駅チカ 新築"),
    ("ad_coffee.png", (60, 38, 28), (250, 236, 210), (214, 140, 60), "TOZI COFFEE", "朝の一杯 ¥180"),
    ("ad_english.png", (32, 92, 180), (255, 255, 255), (255, 214, 0), "英会話 えいかいわ", "ENGLISH in 3 months!"),
    ("ad_onsen.png", (250, 240, 228), (150, 40, 40), (90, 140, 200), "週末は温泉へ", "ONSEN  1泊2日 ¥9,800"),
    ("ad_ramen.png", (200, 30, 30), (255, 248, 230), (255, 214, 0), "ラーメン 多摩", "こってり とんこつ"),
    ("ad_anime.png", (30, 30, 50), (255, 255, 255), (255, 90, 160), "新作アニメ", "毎週金曜 24:00"),
]


def ad(file, bg, fg, accent, big, small, size=(512, 256)):
    img = Image.new("RGB", size, bg)
    d = ImageDraw.Draw(img)
    w, h = size
    d.rectangle([0, 0, w, 22], fill=accent)
    d.rectangle([0, h - 16, w, h], fill=accent)
    # simple illustration block
    d.ellipse([w - 150, 50, w - 30, 170], fill=accent)
    d.ellipse([w - 128, 72, w - 52, 148], fill=bg)
    centered(d, (20, 40, w - 160, 150), big, font(54 if len(big) < 7 else 38), fg)
    centered(d, (20, 150, w - 160, 220), small, font(28, False), fg)
    save(img, file)


def above_window_ad(i):
    file, bg, fg, accent, big, small = ADS[i]
    img = Image.new("RGB", (512, 160), bg)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 18, 160], fill=accent)
    centered(d, (30, 10, 512, 100), big, font(50), fg)
    centered(d, (30, 100, 512, 150), small, font(26, False), fg)
    save(img, file.replace("ad_", "adw_"))


# ------------------------------------------------------------------ materials

def fabric(name, base, dot, size=128):
    img = Image.new("RGB", (size, size), base)
    d = ImageDraw.Draw(img)
    step = 16
    for y in range(0, size, step):
        for x in range(0, size, step):
            ox = step // 2 if (y // step) % 2 else 0
            cx, cy = x + ox, y + step // 2
            d.polygon([(cx, cy - 4), (cx + 4, cy), (cx, cy + 4), (cx - 4, cy)], fill=dot)
    img = noise_overlay(img, 8, 3)
    save(img, name)


def floor():
    img = Image.new("RGB", (256, 256), (122, 132, 142))
    img = noise_overlay(img, 14, 5)
    d = ImageDraw.Draw(img)
    for _ in range(140):
        x, y = rnd.randint(0, 255), rnd.randint(0, 255)
        c = rnd.choice([(150, 158, 166), (96, 104, 112), (170, 176, 182)])
        d.ellipse([x, y, x + 2, y + 2], fill=c)
    save(img.filter(ImageFilter.SMOOTH), "floor.png")


def wall():
    img = Image.new("RGB", (256, 256), (230, 233, 236))
    img = noise_overlay(img, 4, 7)
    d = ImageDraw.Draw(img)
    d.line([(0, 0), (0, 255)], fill=(200, 205, 210), width=3)
    d.line([(0, 128), (255, 128)], fill=(215, 219, 223), width=1)
    save(img, "wall.png")


def facade(name, wall_c, win_c, cols=4, rows=4, size=128):
    img = Image.new("RGB", (size, size), wall_c)
    d = ImageDraw.Draw(img)
    cw, rh = size // cols, size // rows
    for r in range(rows):
        for c in range(cols):
            x0, y0 = c * cw + cw * 0.18, r * rh + rh * 0.22
            x1, y1 = (c + 1) * cw - cw * 0.18, (r + 1) * rh - rh * 0.25
            shade = rnd.randint(-25, 25)
            col = tuple(max(0, min(255, v + shade)) for v in win_c)
            d.rectangle([x0, y0, x1, y1], fill=col)
            d.line([(x0, y0), (x1, y0)], fill=(255, 255, 255), width=1)
        d.line([(0, r * rh), (size, r * rh)], fill=tuple(v - 18 for v in wall_c), width=2)
    save(img, name)


def grass():
    img = Image.new("RGB", (256, 256), (112, 150, 86))
    img = noise_overlay(img, 22, 11)
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    save(img, "grass.png")


def ballast():
    img = Image.new("RGB", (128, 128), (128, 120, 110))
    d = ImageDraw.Draw(img)
    for _ in range(500):
        x, y = rnd.randint(0, 127), rnd.randint(0, 127)
        g = rnd.randint(85, 175)
        r = rnd.randint(1, 3)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(g, g - 6, g - 14))
    save(img, "ballast.png")


def asphalt():
    img = Image.new("RGB", (128, 128), (88, 90, 94))
    img = noise_overlay(img, 12, 13)
    save(img, "asphalt.png")


# ------------------------------------------------------------------ station (Kakekomi!)

def station_tiles():
    """terrazzo floor tiles: 4x4 tiles of 0.6 m in one 2.4 m texture."""
    img = Image.new("RGB", (256, 256), (206, 204, 198))
    img = noise_overlay(img, 8, 21)
    d = ImageDraw.Draw(img)
    for _ in range(900):
        x, y = rnd.randint(0, 255), rnd.randint(0, 255)
        c = rnd.choice([(170, 166, 160), (226, 224, 220), (150, 148, 146), (190, 180, 170)])
        d.ellipse([x, y, x + 1, y + 1], fill=c)
    for i in range(5):
        d.line([(i * 64, 0), (i * 64, 255)], fill=(176, 174, 170), width=2)
        d.line([(0, i * 64), (255, i * 64)], fill=(176, 174, 170), width=2)
    save(img, "station_tiles.png")


def concrete():
    img = Image.new("RGB", (256, 256), (176, 176, 172))
    img = noise_overlay(img, 12, 23)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    d = ImageDraw.Draw(img)
    d.line([(0, 0), (255, 0)], fill=(150, 150, 146), width=2)
    save(img, "concrete.png")


def tactile():
    """yellow tactile paving: guiding bars (lengthwise)."""
    img = Image.new("RGB", (128, 128), (236, 190, 40))
    d = ImageDraw.Draw(img)
    for i in range(4):
        x = 10 + i * 30
        d.rounded_rectangle([x, 6, x + 16, 122], radius=7, fill=(250, 208, 60), outline=(200, 156, 24))
    d.line([(0, 0), (0, 127)], fill=(190, 150, 30), width=2)
    save(img, "tactile.png")


def escalator_steps():
    img = Image.new("RGB", (128, 128), (70, 72, 76))
    d = ImageDraw.Draw(img)
    for x in range(0, 128, 6):
        d.line([(x, 0), (x, 127)], fill=(52, 54, 58), width=2)
    d.rectangle([0, 0, 127, 7], fill=(240, 196, 40))  # yellow step edge
    d.rectangle([0, 0, 9, 127], fill=(240, 196, 40))
    d.rectangle([118, 0, 127, 127], fill=(240, 196, 40))
    save(img, "escalator_steps.png")


def manners_poster():
    """fictional manners poster: please don't rush onto trains."""
    img = Image.new("RGB", (256, 384), (255, 250, 236))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 255, 70], fill=(30, 140, 90))
    centered(d, (0, 0, 256, 70), "マナー", font(40), (255, 255, 255))
    # running figure + closing doors
    d.rectangle([40, 110, 110, 260], fill=(200, 206, 212), outline=(90, 96, 104), width=4)
    d.rectangle([146, 110, 216, 260], fill=(200, 206, 212), outline=(90, 96, 104), width=4)
    d.ellipse([112, 112, 142, 142], fill=(40, 48, 60))
    d.line([(127, 142), (122, 200)], fill=(40, 48, 60), width=10)
    d.line([(122, 200), (100, 240)], fill=(40, 48, 60), width=9)
    d.line([(122, 200), (146, 236)], fill=(40, 48, 60), width=9)
    d.line([(125, 160), (98, 178)], fill=(40, 48, 60), width=8)
    d.line([(125, 160), (152, 150)], fill=(40, 48, 60), width=8)
    d.ellipse([70, 100, 190, 220], outline=(217, 74, 74), width=10)
    d.line([(88, 202), (172, 118)], fill=(217, 74, 74), width=10)
    centered(d, (0, 275, 256, 325), "かけこみ乗車は", font(30), (40, 48, 60))
    centered(d, (0, 322, 256, 372), "おやめください", font(30), (217, 74, 74))
    save(img, "poster_manners.png")


def travel_poster(name, bg, fg, big, small):
    img = Image.new("RGB", (256, 384), bg)
    d = ImageDraw.Draw(img)
    for i in range(6):
        y = 150 + i * 18
        d.ellipse([20 - i * 6, y, 236 + i * 6, y + 140], outline=tuple(min(255, c + 30) for c in bg), width=3)
    centered(d, (0, 30, 256, 110), big, font(44), fg)
    centered(d, (0, 300, 256, 350), small, font(22, False), fg)
    save(img, name)


def main():
    for a in ADS:
        ad(*a)
    for i in range(len(ADS)):
        above_window_ad(i)
    fabric("seat_fabric.png", (46, 122, 84), (34, 98, 66))
    fabric("priority_fabric.png", (70, 92, 140), (230, 160, 60))
    floor()
    wall()
    facade("facade_office.png", (200, 204, 210), (70, 96, 124), 4, 4)
    facade("facade_apartment.png", (232, 226, 212), (96, 110, 120), 3, 3)
    grass()
    ballast()
    asphalt()
    station_tiles()
    concrete()
    tactile()
    escalator_steps()
    manners_poster()
    travel_poster("poster_mountain.png", (60, 120, 170), (255, 255, 255), "夏の高原", "Highlands  特急で2時間")
    travel_poster("poster_festival.png", (230, 120, 40), (255, 250, 230), "花火大会", "Fireworks  8/24  多摩川")
    print("textures written to", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
