#!/usr/bin/env python3
"""Generate Yuno OS logo icons, Splash/GRUB/SDDM branding, and Plymouth animation sprites
from assets/yuno-logo-source.png using the Raye Night palette.
"""

from __future__ import annotations

import argparse
import os
import sys
from math import cos, radians, sin

from PIL import Image, ImageChops, ImageDraw, ImageFilter

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE_LOGO = os.path.join(REPO_ROOT, "assets", "yuno-logo-source.png")
DEFAULT_RAYE_THEME_OUT = os.path.join(REPO_ROOT, "02-yuno-desktop", "yuno-raye-theme")
DEFAULT_PLYMOUTH_OUT = os.path.join(
    REPO_ROOT,
    "02-yuno-desktop",
    "plymouth-theme-yuno",
    "usr",
    "share",
    "plymouth",
    "themes",
    "yuno",
)

# Raye Night palette tokens
BG_TOP = (0x04, 0x04, 0x0C)
BG_BOTTOM = (0x0E, 0x0A, 0x17)
VIOLET = (0x7B, 0x3C, 0xFF)
MAGENTA = (0xC0, 0x40, 0xFF)
TEXT_LIGHT = (0xF1, 0xF0, 0xF4)
TILE_TINT = (0xE6, 0xDF, 0xFA)

ICON_SIZES = (16, 22, 24, 32, 48, 64, 96, 128, 256, 512)
RING_SIZES = (36, 48, 64, 96)
RING_FRAMES = 120
RING_COLS = 12
RING_SHORT = 12
RING_STRETCH = 270
RING_SPIN = 1.25
RING_STROKE = 0.105
RING_PAD = 0.2


def extract_clean_mask(src_path: str) -> Image.Image:
    """Extract crisp L glyph mask from PNG logo (handles transparent margin + light tile fills)."""
    rgba = Image.open(src_path).convert("RGBA")
    # Composite onto opaque white so A=0 background AND light off-white tile fills
    # both map cleanly to bright white (>225) while black Y-U-N-O ink stays near 0.
    white_bg = Image.new("RGBA", rgba.size, (255, 255, 255, 255))
    gray = Image.alpha_composite(white_bg, rgba).convert("L")
    alpha = gray.point(lambda v: max(0, min(255, round((200 - v) * 2.0))))
    bbox = alpha.getbbox()
    if not bbox:
        raise RuntimeError(f"No glyph ink detected in {src_path}")
    cropped = alpha.crop(bbox)
    side = max(cropped.width, cropped.height)
    square = Image.new("L", (side, side), 0)
    square.paste(cropped, ((side - cropped.width) // 2, (side - cropped.height) // 2))
    return square


def colorize_mask(mask: Image.Image, rgb: tuple[int, int, int]) -> Image.Image:
    img = Image.new("RGBA", mask.size, rgb + (0,))
    img.putalpha(mask)
    return img


def find_split_xy(mask: Image.Image) -> tuple[int, int]:
    """Locate the center horizontal and vertical gap separating the 2x2 Y-U-N-O quadrants."""
    w, h = mask.size
    px = mask.load()
    mid_x0, mid_x1 = int(w * 0.42), int(w * 0.58)
    mid_y0, mid_y1 = int(h * 0.42), int(h * 0.58)

    col_sums = [(sum(px[x, y] for y in range(h)), x) for x in range(mid_x0, mid_x1)]
    row_sums = [(sum(px[x, y] for x in range(w)), y) for y in range(mid_y0, mid_y1)]
    split_x = min(col_sums, key=lambda item: item[0])[1]
    split_y = min(row_sums, key=lambda item: item[0])[1]
    return split_x, split_y


def save_png(img: Image.Image, path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, format="PNG", optimize=True)


def radial_glow(size: int, color: tuple[int, int, int], alpha: float, falloff: float) -> Image.Image:
    img = Image.new("RGBA", (size, size), color + (0,))
    a = Image.new("L", (size, size), 0)
    c = (size - 1) / 2.0
    px = a.load()
    for y in range(size):
        for x in range(size):
            d = (((x - c) ** 2 + (y - c) ** 2) ** 0.5) / c
            v = max(0.0, 1.0 - d) ** falloff
            px[x, y] = round(255 * alpha * v)
    img.putalpha(a)
    return img


def bezier(x1: float, y1: float, x2: float, y2: float):
    def at(a: float, b: float, t: float) -> float:
        return 3 * a * t * (1 - t) ** 2 + 3 * b * t * t * (1 - t) + t ** 3

    def f(x: float) -> float:
        if x <= 0:
            return 0.0
        if x >= 1:
            return 1.0
        lo, hi = 0.0, 1.0
        for _ in range(40):
            mid = (lo + hi) / 2
            if at(x1, x2, mid) < x:
                lo = mid
            else:
                hi = mid
        return at(y1, y2, (lo + hi) / 2)

    return f


RING_EASE = bezier(0.6, 0.0, 0.3, 1.0)


def ring_arc(i: int) -> tuple[float, float]:
    u = i / RING_FRAMES
    turn = 360 * RING_SPIN * u
    head = turn + RING_SHORT + RING_STRETCH * RING_EASE(u / 0.6)
    tail = turn + RING_STRETCH * RING_EASE((u - 0.4) / 0.6)
    return tail, head


def mix(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return tuple(round(p + (q - p) * t) for p, q in zip(a, b))


def ring_frame(size: int, tail: float, head: float, k: int = 4) -> Image.Image:
    pad = round(size * RING_PAD)
    side = size + 2 * pad
    n = side * k
    w = size * RING_STROKE * k
    c = n / 2
    outer = size * k / 2
    mid = outer - w / 2
    box = (c - outer, c - outer, c + outer, c + outer)

    def point(deg: float) -> tuple[float, float]:
        a = radians(deg)
        return c + mid * sin(a), c - mid * cos(a)

    def cap(d: ImageDraw.ImageDraw, deg: float, fill) -> None:
        x, y = point(deg)
        d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=fill)

    mask = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(mask)
    d.arc(box, tail - 90, head - 90, fill=255, width=round(w))
    cap(d, tail, 255)
    cap(d, head, 255)

    color = Image.new("RGB", (n, n), VIOLET)
    d = ImageDraw.Draw(color)
    steps = max(12, round((head - tail) / 2))
    for j in range(steps):
        a = tail + (head - tail) * j / steps
        b = tail + (head - tail) * (j + 1) / steps
        d.arc(
            box,
            a - 90,
            b - 90 + 1,
            fill=mix(VIOLET, MAGENTA, j / max(1, steps - 1)),
            width=round(w) + 2 * k,
        )
    cap(d, head, MAGENTA)
    arc = color.convert("RGBA")
    arc.putalpha(mask)
    arc = arc.convert("RGBa").resize((side, side), Image.LANCZOS).convert("RGBA")

    light = Image.new("RGBA", (side, side), MAGENTA + (0,))
    light.putalpha(arc.getchannel("A").point(lambda v: round(v * 0.55)))
    light = light.filter(ImageFilter.GaussianBlur(size * RING_STROKE * 0.9))
    return Image.alpha_composite(light, arc)


def ring_track(size: int, k: int = 4) -> Image.Image:
    pad = round(size * RING_PAD)
    side = size + 2 * pad
    n = side * k
    w = round(size * RING_STROKE * k)
    c = n / 2
    outer = size * k / 2
    a = Image.new("L", (n, n), 0)
    ImageDraw.Draw(a).ellipse((c - outer, c - outer, c + outer, c + outer), outline=255, width=w)
    img = Image.new("RGBA", (n, n), VIOLET + (0,))
    img.putalpha(a.point(lambda v: round(v * 0.16)))
    return img.convert("RGBa").resize((side, side), Image.LANCZOS).convert("RGBA")


def ring_sheet(size: int) -> Image.Image:
    frames = [ring_frame(size, *ring_arc(i)) for i in range(RING_FRAMES)]
    side = frames[0].width
    rows = -(-RING_FRAMES // RING_COLS)
    sheet = Image.new("RGBA", (side * RING_COLS, side * rows), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, ((i % RING_COLS) * side, (i // RING_COLS) * side))
    return sheet.quantize(256, method=Image.Quantize.LIBIMAGEQUANT)


def bullet_picture() -> Image.Image:
    k = 8
    img = Image.new("RGBA", (10 * k, 10 * k), (0, 0, 0, 0))
    ImageDraw.Draw(img).ellipse((k, k, 9 * k - 1, 9 * k - 1), fill=TEXT_LIGHT + (255,))
    return img.resize((10, 10), Image.LANCZOS)


def field_picture() -> Image.Image:
    w, h, k = 360, 40, 8
    img = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=4 * k, fill=(255, 255, 255, round(255 * 0.10)))
    d.rounded_rectangle((k, k, w * k - k - 1, h * k - k - 1), radius=3 * k, fill=(255, 255, 255, round(255 * 0.06)))
    mask = Image.new("L", (w * k, h * k), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=4 * k, fill=255)
    line = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0))
    ImageDraw.Draw(line).rectangle((0, (h - 2) * k, w * k, h * k), fill=VIOLET + (255,))
    line.putalpha(ImageChops.multiply(line.getchannel("A"), mask))
    return Image.alpha_composite(img, line).resize((w, h), Image.LANCZOS)


def background_picture(w: int = 480, h: int = 270) -> Image.Image:
    img = Image.new("RGB", (w, h))
    px = img.load()
    reach = 0.75 * (w * w + h * h) ** 0.5
    for y in range(h):
        t = y / (h - 1)
        base = [a + (b - a) * t for a, b in zip(BG_TOP, BG_BOTTOM)]
        for x in range(w):
            c = list(base)
            for color, alpha, (gx, gy) in ((VIOLET, 0.14, (0, 0)), (MAGENTA, 0.08, (w, h))):
                d = (((x - gx) ** 2 + (y - gy) ** 2) ** 0.5) / reach
                k = alpha * max(0.0, 1.0 - d) ** 2
                c = [p + (q - p) * k for p, q in zip(c, color)]
            px[x, y] = tuple(round(v) for v in c)
    return img


def sddm_face_avatar(logo_white: Image.Image, size: int = 512) -> Image.Image:
    canvas = Image.new("RGBA", (size, size), BG_BOTTOM + (255,))
    glow = radial_glow(size, VIOLET, 0.45, 2.4)
    canvas = Image.alpha_composite(canvas, glow)
    inner = round(size * 0.62)
    mark = logo_white.resize((inner, inner), Image.LANCZOS)
    off = (size - inner) // 2
    canvas.alpha_composite(mark, (off, off))
    return canvas


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate Yuno OS logo & Plymouth assets.")
    parser.add_argument("--raye-out", default=DEFAULT_RAYE_THEME_OUT, help="Output root for yuno-raye-theme")
    parser.add_argument("--plymouth-out", default=DEFAULT_PLYMOUTH_OUT, help="Output dir for yuno plymouth theme")
    args = parser.parse_args()

    raye_theme_out = args.raye_out
    plymouth_out = args.plymouth_out

    if not os.path.isfile(SOURCE_LOGO):
        raise FileNotFoundError(f"Missing source logo: {SOURCE_LOGO}")

    mask = extract_clean_mask(SOURCE_LOGO)
    logo_light = colorize_mask(mask, TEXT_LIGHT)

    # 1. Desktop / LookAndFeel / GRUB / SDDM icons
    for sz in ICON_SIZES:
        resized = logo_light.resize((sz, sz), Image.LANCZOS)
        save_png(
            resized,
            os.path.join(
                raye_theme_out,
                "usr",
                "share",
                "icons",
                "hicolor",
                f"{sz}x{sz}",
                "apps",
                "yuno-logo.png",
            ),
        )

    save_png(logo_light.resize((512, 512), Image.LANCZOS), os.path.join(raye_theme_out, "usr", "share", "pixmaps", "yuno-logo.png"))
    save_png(
        logo_light.resize((256, 256), Image.LANCZOS),
        os.path.join(
            raye_theme_out,
            "usr",
            "share",
            "plasma",
            "look-and-feel",
            "org.yuno.night.desktop",
            "contents",
            "splash",
            "yuno-splash-logo.png",
        ),
    )
    save_png(logo_light.resize((220, 220), Image.LANCZOS), os.path.join(raye_theme_out, "boot", "grub", "themes", "yuno", "logo.png"))
    save_png(logo_light.resize((32, 32), Image.LANCZOS), os.path.join(raye_theme_out, "boot", "grub", "themes", "yuno", "icons", "yuno.png"))
    save_png(sddm_face_avatar(logo_light, 512), os.path.join(raye_theme_out, "usr", "share", "yuno", "sddm-face.png"))

    # 2. Plymouth 2x2 kinetic tile assets
    sx, sy = find_split_xy(mask)
    quads = {
        "y": mask.crop((0, 0, sx, sy)),
        "u": mask.crop((sx, 0, mask.width, sy)),
        "n": mask.crop((0, sy, sx, mask.height)),
        "o": mask.crop((sx, sy, mask.width, mask.height)),
    }
    tile_px = 220
    for key, qmask in quads.items():
        qbox = qmask.getbbox()
        if qbox:
            qmask = qmask.crop(qbox)
        qmask_norm = qmask.resize((tile_px, tile_px), Image.LANCZOS)
        base_tile = colorize_mask(qmask_norm, TILE_TINT)
        sheen_tile = colorize_mask(qmask_norm, (255, 255, 255))
        # Add subtle violet bloom behind sheen highlight
        bloom = colorize_mask(qmask_norm, MAGENTA).filter(ImageFilter.GaussianBlur(8))
        sheen_comp = Image.alpha_composite(bloom, sheen_tile)
        save_png(base_tile, os.path.join(plymouth_out, f"tile-{key}.png"))
        save_png(sheen_comp, os.path.join(plymouth_out, f"tile-{key}-sheen.png"))

    glow = Image.alpha_composite(radial_glow(512, MAGENTA, 0.28, 2.1), radial_glow(512, VIOLET, 0.42, 2.8))
    save_png(glow, os.path.join(plymouth_out, "glow.png"))
    save_png(radial_glow(360, VIOLET, 0.34, 3.2), os.path.join(plymouth_out, "glow-tight.png"))
    save_png(background_picture(), os.path.join(plymouth_out, "background.png"))
    save_png(bullet_picture(), os.path.join(plymouth_out, "bullet.png"))
    save_png(field_picture(), os.path.join(plymouth_out, "field.png"))

    for n in RING_SIZES:
        save_png(ring_sheet(n), os.path.join(plymouth_out, f"ring-{n}.png"))
        save_png(ring_track(n), os.path.join(plymouth_out, f"ring-{n}-track.png"))

    print("Generated Yuno OS icons, splash/GRUB/SDDM branding, and Plymouth animation sprites.")


if __name__ == "__main__":
    main()
