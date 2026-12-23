"""Generates Perch's launcher icon and in-app brand mark.

Usage: python tool/generate_branding.py
Requires Pillow. Outputs PNGs into assets/branding/.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "branding"
OUT.mkdir(parents=True, exist_ok=True)

PINE = (33, 77, 60, 255)
PINE_DEEP = (24, 61, 48, 255)
PINE_LIGHT = (42, 96, 73, 255)
CREAM = (255, 249, 238, 255)
TERRACOTTA = (224, 122, 82, 255)
S = 1024
SS = 4  # supersampling for crisp edges


def scaled(points):
    return [(x * SS, y * SS) for x, y in points]


def draw_mark(size, transparent=True):
    """Returns the Perch mark (house + sun + door) as an RGBA image."""
    w = size * SS
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    k = w / 1024.0

    def p(x, y):
        return (x * k, y * k)

    # Sun peeking out from behind the roof, upper right.
    cx, cy = p(790, 318)
    radius = 104 * k
    d.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=TERRACOTTA)

    # House body: a soft, friendly pentagon with rounded corners.
    roof = p(502, 168)
    eave_r = p(818, 444)
    base_r = p(818, 796)
    base_l = p(208, 796)
    eave_l = p(208, 444)
    house_pts = [roof, eave_r, base_r, base_l, eave_l]
    # Round every corner smoothly: draw a sharp mask, soften it, then threshold.
    mask = Image.new("L", (w, w), 0)
    ImageDraw.Draw(mask).polygon(house_pts, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(26 * k)).point(lambda v: 255 if v > 127 else 0)
    img.paste(Image.new("RGBA", (w, w), CREAM), (0, 0), mask)

    # Arched doorway.
    door_l, door_r = 418, 588
    door_bottom = 796
    arch_cy = 596
    arch_r = (door_r - door_l) / 2
    d.rounded_rectangle(
        (*p(door_l, arch_cy), *p(door_r, door_bottom)),
        radius=12 * k,
        fill=TERRACOTTA,
    )
    d.ellipse(
        (*p(door_l, arch_cy - arch_r), *p(door_r, arch_cy + arch_r)),
        fill=TERRACOTTA,
    )
    d.rectangle((*p(door_l, arch_cy), *p(door_r, door_bottom)), fill=TERRACOTTA)

    # A small round window balances the doorway.
    wx, wy = p(672, 610)
    wr = 30 * k
    d.ellipse((wx - wr, wy - wr, wx + wr, wy + wr), fill=PINE)
    d.ellipse((wx - wr * 0.56, wy - wr * 0.56, wx + wr * 0.56, wy + wr * 0.56), fill=TERRACOTTA)

    target = int(size)
    return img.resize((target, target), Image.LANCZOS)


def rounded_mask(size, radius):
    m = Image.new("L", (size * SS, size * SS), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size * SS - 1, size * SS - 1), radius=radius * SS, fill=255)
    return m.resize((size, size), Image.LANCZOS)


def gradient_bg(size):
    """Vertical-diagonal gradient from PINE_LIGHT to PINE_DEEP."""
    w = size * SS
    grad = Image.new("RGBA", (w, w), PINE)
    px = grad.load()
    for y in range(w):
        for x in range(0, w, 4):
            t = (x / w * 0.35 + y / w * 0.65)
            c = tuple(int(PINE_LIGHT[i] * (1 - t) + PINE_DEEP[i] * t) for i in range(3)) + (255,)
            for dx in range(4):
                if x + dx < w:
                    px[x + dx, y] = c
    return grad.resize((size, size), Image.LANCZOS)


def make_icon():
    size = 1024
    bg = gradient_bg(size)
    # Soft glow behind the mark.
    glow = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((120 * SS, 80 * SS, 900 * SS, 860 * SS), fill=(255, 255, 255, 18))
    glow = glow.resize((size, size), Image.LANCZOS).filter(ImageFilter.GaussianBlur(18))
    bg.alpha_composite(glow)

    mark = draw_mark(640)
    # Scale mark to 72% and center it with a tiny upward optical adjustment.
    icon = bg.copy()
    offset = ((size - mark.width) // 2, (size - mark.height) // 2 - 6)
    icon.alpha_composite(mark, offset)
    icon.putalpha(rounded_mask(size, 232))
    icon.save(OUT / "icon.png")

    # Store / splash-friendly full-bleed square (no transparent corners).
    full = bg.copy()
    full.alpha_composite(mark, offset)
    full.convert("RGB").save(OUT / "icon_full.png")

    # Adaptive foreground: transparent canvas, mark kept inside the safe zone.
    fg = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    fg_mark = draw_mark(560)
    fg.alpha_composite(fg_mark, ((size - fg_mark.width) // 2, (size - fg_mark.height) // 2 - 4))
    fg.save(OUT / "icon_foreground.png")

    # In-app brand mark on transparent background.
    draw_mark(512).save(OUT / "mark.png")

    # Splash mark on transparent background.
    draw_mark(420).save(OUT / "splash_mark.png")


def preview():
    icon = Image.open(OUT / "icon.png")
    canvas = Image.new("RGBA", (1200, 520), (247, 243, 236, 255))
    big = icon.resize((360, 360), Image.LANCZOS)
    canvas.alpha_composite(big, (60, 80))
    for i, s in enumerate((144, 96, 64, 48)):
        small = icon.resize((s, s), Image.LANCZOS)
        canvas.alpha_composite(small, (500 + sum((144, 96, 64, 48)[:i]) + i * 26, 200 - s // 2))
    mark = Image.open(OUT / "mark.png").resize((200, 200), Image.LANCZOS)
    canvas.alpha_composite(mark, (940, 80))
    canvas.convert("RGB").save(ROOT / "tool" / "branding_preview.png")


if __name__ == "__main__":
    make_icon()
    preview()
    print("Branding generated in", OUT)
