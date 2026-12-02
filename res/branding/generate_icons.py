"""Regenerate every app icon from res/branding/logo.png.

Usage (from the repository root):  python res/branding/generate_icons.py
Requires Pillow (pip install pillow).
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
LOGO = ROOT / "res" / "branding" / "logo.png"
# Left part of the logo (the two monitors), used as the square icon.
ICON_CROP_MAX_X = 650


def square(img: Image.Image, size: int, margin: float = 0.06) -> Image.Image:
    inner = int(size * (1 - 2 * margin))
    w, h = img.size
    scale = inner / max(w, h)
    resized = img.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(resized, ((size - resized.width) // 2, (size - resized.height) // 2), resized)
    return canvas


def white_silhouette(img: Image.Image) -> Image.Image:
    # Keep only the dark outlines (monitor frames); screens become transparent.
    lum = img.convert("L").point(lambda v: 255 if v < 80 else 0)
    alpha = Image.composite(img.getchannel("A"), Image.new("L", img.size, 0), lum)
    return Image.merge("LA", (Image.new("L", img.size, 255), alpha))


def main() -> None:
    logo = Image.open(LOGO).convert("RGBA")
    logo = logo.crop(logo.getchannel("A").getbbox())
    monitors = logo.crop((0, 0, ICON_CROP_MAX_X, logo.height))
    monitors = monitors.crop(monitors.getchannel("A").getbbox())

    big = square(monitors, 1024)

    # Desktop / Windows
    big.save(ROOT / "res" / "icon.png")
    for size, name in [(32, "32x32.png"), (64, "64x64.png"), (128, "128x128.png"), (256, "128x128@2x.png")]:
        big.resize((size, size), Image.LANCZOS).save(ROOT / "res" / name)
    ico_sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    big.save(ROOT / "res" / "icon.ico", sizes=ico_sizes)
    big.save(ROOT / "flutter" / "windows" / "runner" / "resources" / "app_icon.ico", sizes=ico_sizes)
    square(monitors, 256, margin=0.0).save(
        ROOT / "res" / "tray-icon.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48)]
    )

    # Flutter UI assets (icon in tabs/cm window, full logo on home page)
    big.resize((256, 256), Image.LANCZOS).save(ROOT / "flutter" / "assets" / "icon.png")
    logo_h = 120
    logo.resize((round(logo.width * logo_h / logo.height), logo_h), Image.LANCZOS).save(
        ROOT / "flutter" / "assets" / "logo.png"
    )

    # Android
    res = ROOT / "flutter" / "android" / "app" / "src" / "main" / "res"
    densities = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for d, k in densities.items():
        folder = res / f"mipmap-{d}"
        launcher = square(monitors, round(48 * k), margin=0.08)
        bg = Image.new("RGBA", launcher.size, (255, 255, 255, 255))
        bg.alpha_composite(launcher)
        bg.save(folder / "ic_launcher.png")
        # Round icon: white circle with the logo inside.
        size = round(48 * k)
        mask = Image.new("L", (size * 4, size * 4), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
        mask = mask.resize((size, size), Image.LANCZOS)
        round_bg = Image.new("RGBA", (size, size), (255, 255, 255, 255))
        round_bg.alpha_composite(square(monitors, size, margin=0.18))
        round_bg.putalpha(mask)
        round_bg.save(folder / "ic_launcher_round.png")
        # Adaptive foreground: 108dp canvas, artwork within the 66dp safe zone.
        fg_size = round(108 * k)
        square(monitors, fg_size, margin=(108 - 60) / 2 / 108).save(folder / "ic_launcher_foreground.png")
        # Notification icon: white silhouette.
        stat = square(white_silhouette(monitors).convert("RGBA"), round(24 * k), margin=0.04)
        Image.merge("LA", (Image.new("L", stat.size, 255), stat.getchannel("A"))).save(
            folder / "ic_stat_logo.png"
        )


if __name__ == "__main__":
    main()
