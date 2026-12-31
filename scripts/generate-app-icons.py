#!/usr/bin/env python3
"""Warm-paper and cobalt Take a Lap app icons (Pillow)."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
PAPER = (247, 246, 242, 255)
COBALT = (29, 91, 255, 255)


def paint(size: int) -> Image.Image:
    img = Image.new("RGBA", (size, size), PAPER)
    draw = ImageDraw.Draw(img)
    inset = size * 0.23
    width = max(2, int(round(size * 0.10)))
    box = [inset, inset, size - inset - 1, size - inset - 1]
    draw.ellipse(box, outline=COBALT, width=width)
    return img


def save(path: Path, size: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    paint(size).save(path, "PNG")


def main() -> None:
    ios = ROOT / "SitBreakIOS/Resources/Assets.xcassets/AppIcon.appiconset"
    watch = ROOT / "SitBreakWatch/Resources/Assets.xcassets/AppIcon.appiconset"
    mac = ROOT / "SitBreakMac/Resources/Assets.xcassets/AppIcon.appiconset"
    save(ios / "AppIcon.png", 1024)
    save(watch / "AppIcon.png", 1024)
    for name, size in [
        ("icon_16.png", 16),
        ("icon_32.png", 32),
        ("icon_64.png", 64),
        ("icon_128.png", 128),
        ("icon_256.png", 256),
        ("icon_512.png", 512),
        ("icon_1024.png", 1024),
    ]:
        save(mac / name, size)


if __name__ == "__main__":
    main()
