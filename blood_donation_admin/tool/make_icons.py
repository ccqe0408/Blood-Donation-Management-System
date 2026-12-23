"""Draws the app icon (a white drop on a coloured tile) at every size the
Android, iOS and web folders need, replacing the ones there.

    python tool/make_icons.py <app folder> <colour> [<second colour>]

The admin app is ink (#111113 #1C1C1F); the donor app uses the same drop on
wine red. Needs Pillow.
"""
import glob, os, sys
from PIL import Image, ImageColor, ImageDraw

BIG = 2048


def drop(size, height):
    """A white drop [height] tall (0-1), centred on a transparent square."""
    img = Image.new("RGBA", (BIG, BIG), (255, 255, 255, 0))
    d = ImageDraw.Draw(img)
    h = height * BIG
    # A circle of radius r with a point above it; total height 2.75 r.
    r = h / 2.75
    top = (BIG - h) / 2
    cx, cy = BIG / 2, top + 1.75 * r
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill="white")

    def curve(p0, p1, p2, n=80):
        return [tuple((1 - t) ** 2 * a + 2 * (1 - t) * t * b + t * t * c for a, b, c in zip(p0, p1, p2))
                for t in (i / n for i in range(n + 1))]

    # Sides leave the circle along its tangent, so there is no corner.
    k = 0.28
    side = (r * (1 - k * k) ** 0.5, -k * r)
    s = (cx + side[0], cy + side[1])
    tangent = (-k * r, -r * (1 - k * k) ** 0.5)
    c = (s[0] + tangent[0] * 0.62, s[1] + tangent[1] * 0.62)
    right = curve((cx, top), c, s)
    left = [(2 * cx - x, y) for x, y in right]
    d.polygon(right + [(cx, cy)] + left[::-1], fill="white")
    return img.resize((size, size), Image.LANCZOS)


def tile(size, first, second):
    """The background: a soft diagonal between the two colours."""
    a, b = ImageColor.getrgb(first), ImageColor.getrgb(second)
    small = Image.new("RGB", (64, 64))
    small.putdata([tuple(round(p + (q - p) * ((x + 63 - y) / 126)) for p, q in zip(a, b)) for y in range(64) for x in range(64)])
    return small.resize((size, size), Image.BICUBIC).convert("RGBA")


def icon(size, colours, height=0.56, radius=0.0):
    img = Image.alpha_composite(tile(size, *colours), drop(size, height))
    if radius:
        mask = Image.new("L", (BIG, BIG), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, BIG - 1, BIG - 1], radius * BIG, fill=255)
        img.putalpha(mask.resize((size, size), Image.LANCZOS))
    return img


def main(app, first, second):
    colours = (first, second)
    res = os.path.join(app, "android/app/src/main/res")
    for name, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        folder = os.path.join(res, f"mipmap-{name}")
        icon(size, colours, radius=0.22).save(os.path.join(folder, "ic_launcher.png"))
        # Android 8 and up cut their own shape out of 108 dp, 66 of them safe.
        drop(size * 108 // 48, 0.36).save(os.path.join(folder, "ic_launcher_foreground.png"))
    os.makedirs(os.path.join(res, "mipmap-anydpi-v26"), exist_ok=True)
    files = {
        "mipmap-anydpi-v26/ic_launcher.xml":
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@color/ic_launcher_background" />\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
            '    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />\n'
            '</adaptive-icon>\n',
        "values/ic_launcher_background.xml":
            f'<resources>\n    <color name="ic_launcher_background">{first}</color>\n</resources>\n',
    }
    for path, xml in files.items():
        with open(os.path.join(res, path), "w", encoding="utf8", newline="\n") as f:
            f.write('<?xml version="1.0" encoding="utf-8"?>\n' + xml)

    # iOS rounds the corners itself and refuses transparency.
    for path in glob.glob(os.path.join(app, "ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png")):
        with Image.open(path) as old:
            size = old.width
        icon(size, colours).convert("RGB").save(path)

    web = os.path.join(app, "web")
    icon(64, colours, height=0.66, radius=0.22).save(os.path.join(web, "favicon.png"))
    for size in (192, 512):
        icon(size, colours, radius=0.22).save(os.path.join(web, f"icons/Icon-{size}.png"))
        icon(size, colours, height=0.46).save(os.path.join(web, f"icons/Icon-maskable-{size}.png"))


if __name__ == "__main__":
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2], sys.argv[-1])
