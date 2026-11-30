"""Erzeugt das App-Symbol von VegaPPT: AppIcon.png (1024 px) und AppIcon.icns.

Aufruf:  python3 app/icon/make_icon.py      (braucht Pillow und iconutil)
"""
import os
import shutil
import subprocess
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
S = 2048                          # in doppelter Größe zeichnen, dann verkleinern
FONT = "/System/Library/Fonts/Avenir Next.ttc"
HEAVY, MEDIUM = 8, 5              # Schnitte in Avenir Next.ttc


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def vertical_gradient(size, top, bottom):
    img = Image.new("RGBA", size)
    d = ImageDraw.Draw(img)
    for y in range(size[1]):
        d.line([(0, y), (size[0], y)], fill=lerp(top, bottom, y / (size[1] - 1)))
    return img


def main():
    # macOS-Raster: Körper 824/1024 mit 100 px Rand, Eckenradius ~185 px
    inset, radius = int(S * 100 / 1024), int(S * 185 / 1024)
    body = (inset, inset, S - inset, S - inset)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle(body, radius=radius, fill=255)

    icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    # Schlagschatten unter dem Körper
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((inset, inset + 24, S - inset, S - inset + 24),
                                             radius=radius, fill=(0, 0, 0, 150))
    icon.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(36)))

    # Hintergrund: dunkler Verlauf + roter Schein hinter dem Blitz
    bg = vertical_gradient((S, S), (34, 32, 44, 255), (10, 10, 14, 255))
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cx, cy = S // 2, int(S * 0.375)
    ImageDraw.Draw(glow).ellipse((cx - 480, cy - 460, cx + 480, cy + 460), fill=(255, 70, 40, 125))
    bg.alpha_composite(glow.filter(ImageFilter.GaussianBlur(220)))

    # Blitz (Punkte relativ zur Mitte, in 1024er-Einheiten)
    pts = [(70, -300), (-170, 40), (-15, 40), (-75, 290), (175, -60), (20, -60), (95, -300)]
    k = 0.62                      # Blitzgröße: Platz für den Schriftzug darunter
    bolt = [(cx + x * k * S / 1024, cy + y * k * S / 1024) for x, y in pts]
    bolt_mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(bolt_mask).polygon(bolt, fill=255)
    halo = Image.new("RGBA", (S, S), (255, 90, 40, 0))
    halo.putalpha(bolt_mask.filter(ImageFilter.GaussianBlur(60)).point(lambda v: int(v * 0.9)))
    bg.alpha_composite(halo)
    # Verlauf Gelb -> Rot genau über die Höhe des Blitzes
    top, bottom = int(min(y for _, y in bolt)), int(max(y for _, y in bolt))
    fill = Image.new("RGBA", (S, S), (255, 58, 38, 255))
    fill.paste(vertical_gradient((S, bottom - top), (255, 222, 96, 255), (255, 52, 36, 255)), (0, top))
    bg.paste(fill, (0, 0), bolt_mask)
    edge = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(edge).polygon(bolt, outline=(255, 240, 200, 140), width=6)
    bg.alpha_composite(edge)

    # Schrift
    d = ImageDraw.Draw(bg)
    title = ImageFont.truetype(FONT, int(S * 128 / 1024), index=HEAVY)
    byline = ImageFont.truetype(FONT, int(S * 50 / 1024), index=MEDIUM)
    d.text((cx, int(S * 742 / 1024)), "VegaPPT", font=title, fill=(245, 245, 250, 255), anchor="ms")
    d.text((cx, int(S * 820 / 1024)), "by bagueDev", font=byline, fill=(160, 160, 182, 255), anchor="ms")

    # feiner heller Rand oben, wie bei macOS-Symbolen
    rim = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle(body, radius=radius, outline=(255, 255, 255, 38), width=5)
    bg.alpha_composite(rim)

    icon.paste(bg, (0, 0), mask)
    png = icon.resize((1024, 1024), Image.LANCZOS)
    png.save(os.path.join(HERE, "AppIcon.png"))

    iconset = os.path.join(HERE, "AppIcon.iconset")
    shutil.rmtree(iconset, ignore_errors=True)
    os.makedirs(iconset)
    for size in (16, 32, 128, 256, 512):
        png.resize((size, size), Image.LANCZOS).save(os.path.join(iconset, f"icon_{size}x{size}.png"))
        png.resize((size * 2, size * 2), Image.LANCZOS).save(os.path.join(iconset, f"icon_{size}x{size}@2x.png"))
    subprocess.run(["iconutil", "-c", "icns", iconset, "-o", os.path.join(HERE, "AppIcon.icns")], check=True)
    shutil.rmtree(iconset)
    print("AppIcon.png + AppIcon.icns geschrieben")


if __name__ == "__main__":
    main()
