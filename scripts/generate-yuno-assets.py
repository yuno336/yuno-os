#!/usr/bin/env python3
"""Generate Yuno OS icons, custom Yuno Night wallpapers, SDDM/GRUB/Splash branding,
and Plymouth orbiting dot sprites from assets/yuno-logo-source.png.
"""

from __future__ import annotations

import argparse
import os
from math import cos, pi, sin

from PIL import Image, ImageChops, ImageDraw

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE_LOGO = os.path.join(REPO_ROOT, "assets", "yuno-logo-source.png")
DEFAULT_YUNO_THEME_OUT = os.path.join(REPO_ROOT, "02-yuno-desktop", "yuno-theme")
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

# Yuno Night palette tokens
BG_BOTTOM = (0x0E, 0x0A, 0x17)
VIOLET = (0x7B, 0x3C, 0xFF)
TEXT_LIGHT = (0xF1, 0xF0, 0xF4)

ICON_SIZES = (16, 22, 24, 32, 48, 64, 96, 128, 256, 512)
RING_SIZES = (36, 48, 64, 96)
RING_FRAMES = 120
RING_COLS = 12


def extract_clean_mask(src_path: str) -> Image.Image:
    """Extract crisp L glyph mask from PNG logo (handles transparent margin + light tile fills)."""
    rgba = Image.open(src_path).convert("RGBA")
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


def save_jpg(img: Image.Image, path: str, quality: int = 92) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.convert("RGB").save(path, format="JPEG", quality=quality, optimize=True)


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


def ring_frame(size: int, frame: int) -> Image.Image:
    # Stagger six dots along the same clockwise orbit. A periodic velocity
    # curve bunches them at the top and spreads them across the bottom.
    k = 8
    center = size * k / 2
    radius = center * 0.83
    dot = center * 0.09
    mask = Image.new("L", (size * k, size * k))
    draw = ImageDraw.Draw(mask)
    for i in range(6):
        phase = 2 * pi * (frame / RING_FRAMES - i * 0.06)
        angle = phase - 0.4 * sin(phase)
        x = center + radius * sin(angle)
        y = center - radius * cos(angle)
        draw.ellipse((x - dot, y - dot, x + dot, y + dot), fill=255)
    return colorize_mask(mask.resize((size, size), Image.LANCZOS), (255, 255, 255))


def ring_sheet(size: int) -> Image.Image:
    frames = [ring_frame(size, i) for i in range(RING_FRAMES)]
    side = frames[0].width
    rows = -(-RING_FRAMES // RING_COLS)
    sheet = Image.new("RGBA", (side * RING_COLS, side * rows), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, ((i % RING_COLS) * side, (i // RING_COLS) * side))
    return sheet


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


def sddm_face_avatar(logo_white: Image.Image, size: int = 512) -> Image.Image:
    canvas = Image.new("RGBA", (size, size), BG_BOTTOM + (255,))
    glow = radial_glow(size, VIOLET, 0.45, 2.4)
    canvas = Image.alpha_composite(canvas, glow)
    inner = round(size * 0.62)
    mark = logo_white.resize((inner, inner), Image.LANCZOS)
    off = (size - inner) // 2
    canvas.alpha_composite(mark, (off, off))
    return canvas


def render_wallpaper(mask: Image.Image) -> Image.Image:
    """Project the square glyph onto a right-facing trapezoid at 4K."""
    wall = Image.new("RGB", (3840, 2160), "#111111")
    side = round(wall.width * 0.20)
    pad = 4  # Leave room for the Lanczos filter around the projected corners.
    scale = 4
    size = (side + 2 * pad) * scale
    if mask.mode == "RGBA":
        mask = mask.getchannel("A")

    # Pillow maps destination pixels back to the source. The projected
    # height grows from 72% to 100% across the emblem, around its midline.
    # For local (x, y), u = x / height, v = 1/2 + (y - side/2) / height.
    slope = 0.28
    height_at_origin = scale * (side * (1 - slope) - pad * slope)
    sx = mask.width / height_at_origin
    sy = mask.height / height_at_origin
    inverse = (
        sx, 0, -sx * pad * scale,
        sy * slope / 2, sy, (mask.height - sy * size) / 2,
        slope / height_at_origin, 0,
    )
    projected = mask.transform(
        (size, size), Image.Transform.PERSPECTIVE, inverse,
        resample=Image.Resampling.BICUBIC, fillcolor=0,
    )
    alpha = projected.resize((size // scale,) * 2, Image.Resampling.LANCZOS)
    left = round(wall.width * 0.64) - pad
    top = (wall.height - side) // 2 - pad
    wall.paste("#0078D7", (left, top, left + alpha.width, top + alpha.height), alpha)
    return wall


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate Yuno OS branding, wallpapers & Plymouth assets.")
    parser.add_argument("--theme-out", dest="theme_out", default=DEFAULT_YUNO_THEME_OUT, help="Output root for yuno-theme")
    parser.add_argument("--plymouth-out", default=DEFAULT_PLYMOUTH_OUT, help="Output dir for yuno plymouth theme")
    args = parser.parse_args()

    theme_out = args.theme_out
    plymouth_out = args.plymouth_out

    if not os.path.isfile(SOURCE_LOGO):
        raise FileNotFoundError(f"Missing source logo: {SOURCE_LOGO}")

    mask = extract_clean_mask(SOURCE_LOGO)
    logo_light = colorize_mask(mask, TEXT_LIGHT)

    # 1. Desktop / LookAndFeel / GRUB / SDDM / Sign-In icons
    for sz in ICON_SIZES:
        resized = logo_light.resize((sz, sz), Image.LANCZOS)
        for icon_theme in ("hicolor", "Yuno", "Yuno-Dark"):
            save_png(
                resized,
                os.path.join(theme_out, "usr", "share", "icons", icon_theme, f"{sz}x{sz}", "apps", "yuno-logo.png"),
            )

    save_png(logo_light.resize((512, 512), Image.LANCZOS), os.path.join(theme_out, "usr", "share", "pixmaps", "yuno-logo.png"))
    for lnf in ("org.yuno.night.desktop", "org.yuno.day.desktop"):
        save_png(
            logo_light.resize((256, 256), Image.LANCZOS),
            os.path.join(theme_out, "usr", "share", "plasma", "look-and-feel", lnf, "contents", "splash", "yuno-splash-logo.png"),
        )
    save_png(logo_light.resize((220, 220), Image.LANCZOS), os.path.join(theme_out, "boot", "grub", "themes", "yuno", "logo.png"))
    save_png(logo_light.resize((32, 32), Image.LANCZOS), os.path.join(theme_out, "boot", "grub", "themes", "yuno", "icons", "yuno.png"))

    face_512 = sddm_face_avatar(logo_light, 512)
    face_256 = face_512.resize((256, 256), Image.LANCZOS)
    save_png(face_512, os.path.join(theme_out, "usr", "share", "yuno", "sddm-face.png"))
    save_png(face_512, os.path.join(theme_out, "usr", "share", "yuno", "signin", "face-512.png"))
    save_png(face_256, os.path.join(theme_out, "usr", "share", "yuno", "signin", "face-256.png"))

    # 2. Keep the original sign-in filenames for theme compatibility.
    wall_4k = render_wallpaper(mask)
    wall_1080 = wall_4k.resize((1920, 1080), Image.LANCZOS)
    wall_dir = os.path.join(theme_out, "usr", "share", "wallpapers", "Yuno", "contents", "images")
    save_png(wall_4k, os.path.join(wall_dir, "3840x2160.png"))
    save_png(wall_1080, os.path.join(wall_dir, "1920x1080.png"))

    signin_dir = os.path.join(theme_out, "usr", "share", "yuno", "signin")
    save_jpg(wall_4k, os.path.join(signin_dir, "yuno-night-blur-3840.jpg"))
    save_jpg(wall_1080, os.path.join(signin_dir, "yuno-night-blur-1920.jpg"))
    save_png(wall_4k.resize((800, 450), Image.LANCZOS), os.path.join(theme_out, "usr", "share", "sddm", "themes", "yuno", "preview.png"))

    # Keep GRUB background solid #111111 so it never overlaps logo.png or boot_menu text.
    grub_dir = os.path.join(theme_out, "boot", "grub", "themes", "yuno")
    save_png(Image.new("RGB", (1920, 1080), "#111111"), os.path.join(grub_dir, "background.png"))
    # Replace upstream purple pill widgets with sharp Windows 10 #0078D7 GRUB widgets.
    win10_blue = (0x00, 0x78, 0xD7, 255)
    save_png(Image.new("RGBA", (22, 44), win10_blue), os.path.join(grub_dir, "select_w.png"))
    save_png(Image.new("RGBA", (4, 44), win10_blue), os.path.join(grub_dir, "select_c.png"))
    save_png(Image.new("RGBA", (22, 44), win10_blue), os.path.join(grub_dir, "select_e.png"))
    timer_track = Image.new("RGBA", (2, 28), (0, 0, 0, 0))
    ImageDraw.Draw(timer_track).rectangle((0, 12, 1, 15), fill=(0x33, 0x33, 0x33, 255))
    save_png(timer_track, os.path.join(grub_dir, "timer_c.png"))
    timer_fill = Image.new("RGBA", (2, 28), (0, 0, 0, 0))
    ImageDraw.Draw(timer_fill).rectangle((0, 12, 1, 15), fill=win10_blue)
    save_png(timer_fill, os.path.join(grub_dir, "timer_fill_c.png"))
    # Neutral crisp arrow/enter keycap hint image (130x26, zero purple).
    hint = Image.new("RGBA", (130, 26), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hint)
    fg = (0xCC, 0xCC, 0xCC, 220)
    hd.rectangle((1, 1, 29, 24), outline=fg, width=1)
    hd.line([(15, 7), (15, 18)], fill=fg, width=2)
    hd.line([(10, 12), (15, 7), (20, 12)], fill=fg, width=2)
    hd.rectangle((36, 1, 64, 24), outline=fg, width=1)
    hd.line([(50, 7), (50, 18)], fill=fg, width=2)
    hd.line([(45, 13), (50, 18), (55, 13)], fill=fg, width=2)
    hd.rectangle((82, 1, 128, 24), outline=fg, width=1)
    hd.line([(112, 8), (112, 14), (96, 14)], fill=fg, width=2)
    hd.line([(101, 10), (96, 14), (101, 18)], fill=fg, width=2)
    save_png(hint, os.path.join(grub_dir, "hint.png"))

    # 3. Keep the source glyph spacing intact in the single boot sprite.
    white = (255, 255, 255)
    save_png(colorize_mask(mask, white), os.path.join(plymouth_out, "logo.png"))
    save_png(Image.new("RGB", (480, 270), "black"), os.path.join(plymouth_out, "background.png"))

    # Compatibility assets for initramfs verification. No animation uses these.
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
        tile = colorize_mask(qmask_norm, white)
        for name in (f"tile-{key}", f"tile-{key}-sheen", f"morph-{key}"):
            save_png(tile, os.path.join(plymouth_out, name + ".png"))

    for name in ("glow.png", "glow-tight.png"):
        save_png(Image.new("RGBA", (1, 1)), os.path.join(plymouth_out, name))
    save_png(bullet_picture(), os.path.join(plymouth_out, "bullet.png"))
    save_png(field_picture(), os.path.join(plymouth_out, "field.png"))

    for n in RING_SIZES:
        save_png(ring_sheet(n), os.path.join(plymouth_out, f"ring-{n}.png"))
        save_png(Image.new("RGBA", (n, n)), os.path.join(plymouth_out, f"ring-{n}-track.png"))

    print("Generated Yuno OS icons, custom wallpapers, SDDM/Lockscreen backdrops, and Plymouth dot sprites.")


if __name__ == "__main__":
    main()
