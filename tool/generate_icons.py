#!/usr/bin/env python3
"""Generate the SSHLink launcher artwork.

The iOS icon is full-bleed black (iOS applies its own rounded mask). Android
gets a black adaptive background plus a transparent glyph, while macOS/Windows
get a nearly full-bleed black tile with rounded corners and a small transparent
margin so it looks native on the desktop.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "brand"
OUT.mkdir(parents=True, exist_ok=True)

BLACK = (18, 19, 22, 255)
WHITE = (255, 255, 255, 255)
LIME = (201, 244, 91, 255)


def draw_glyph(draw: ImageDraw.ImageDraw, size: int, left: float, top: float, scale: float):
    """Draw the prompt glyph inside a square of `scale * size` at (left, top)."""
    box = size * scale
    ox = size * left
    oy = size * top
    stroke = max(3, int(box * 0.13))
    # chevron
    p1 = (ox + box * 0.08, oy + box * 0.22)
    p2 = (ox + box * 0.42, oy + box * 0.50)
    p3 = (ox + box * 0.08, oy + box * 0.78)
    draw.line([p1, p2, p3], fill=WHITE, width=stroke, joint="curve")
    for point in (p1, p2, p3):
        r = stroke / 2
        draw.ellipse([point[0] - r, point[1] - r, point[0] + r, point[1] + r], fill=WHITE)
    # underscore
    u1 = (ox + box * 0.54, oy + box * 0.78)
    u2 = (ox + box * 0.92, oy + box * 0.78)
    draw.line([u1, u2], fill=LIME, width=stroke)
    for point in (u1, u2):
        r = stroke / 2
        draw.ellipse([point[0] - r, point[1] - r, point[0] + r, point[1] + r], fill=LIME)
    # status dot
    r = box * 0.075
    cx, cy = ox + box * 0.92, oy + box * 0.22
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=LIME)


def ios_icon(size: int = 1024) -> Image.Image:
    img = Image.new("RGB", (size, size), BLACK)
    draw_glyph(ImageDraw.Draw(img), size, 0.17, 0.17, 0.66)
    return img


def foreground(size: int = 1024) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw_glyph(ImageDraw.Draw(img), size, 0.17, 0.17, 0.66)
    return img


def desktop_icon(size: int = 1024) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    margin = int(size * 0.035)
    radius = int(size * 0.235)
    tile = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    d.rounded_rectangle(
        [margin, margin, size - margin, size - margin],
        radius=radius,
        fill=BLACK,
    )
    draw_glyph(ImageDraw.Draw(tile), size, 0.17, 0.17, 0.66)
    img.alpha_composite(tile)
    return img


def main():
    ios_icon().save(OUT / "app_icon.png")
    ios_icon(512).save(OUT / "app_icon_512.png")
    foreground().save(OUT / "app_icon_foreground.png")
    desktop_icon().save(OUT / "app_icon_macos.png")
    print("wrote", OUT / "app_icon.png")
    print("wrote", OUT / "app_icon_foreground.png")
    print("wrote", OUT / "app_icon_macos.png")


if __name__ == "__main__":
    main()
