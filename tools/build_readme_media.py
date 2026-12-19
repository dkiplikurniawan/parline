"""Builds the README images from the app's own rendered screens.

1. Render the screens (demo mode, simulated data):
       cd mobile && flutter test tool/capture_screenshots_test.dart
   This writes docs/screenshots/raw/ and docs/screenshots/flow/ (git-ignored).
2. Frame them and build the media:
       python tools/build_readme_media.py
   Needs Pillow, numpy, cairocffi and ffmpeg. Writes docs/media/: hero.jpg, screens/*.png
   (every screen in an iPhone-style frame with a 9:41 status bar) and
   offline_conflict_flow.gif. The dashboard images in docs/media/ are browser screenshots of
   the Streamlit dashboard at 1440 x 900 and are not made here.
"""

import glob
import math
import os
import shutil
import subprocess
import tempfile

import cairocffi as cairo
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "docs", "screenshots")
OUT = os.path.join(ROOT, "docs", "media")
FONTS = os.path.join(ROOT, "dashboard", "static", "fonts")
FONT = os.path.join(FONTS, "PlusJakartaSans-SemiBold.ttf")
FONT_SB = FONT
CANVAS = (242, 244, 247, 255)

S = 3  # px per pt
W, H = 1179, 2556
R = 55 * S  # screen corner radius
B = 13 * S  # bezel width


def surface(w, h):
    return cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)


def to_pil(sf):
    sf.flush()
    w, h = sf.get_width(), sf.get_height()
    a = np.ndarray((h, sf.get_stride() // 4, 4), np.uint8, buffer=sf.get_data())[:, :w]
    rgb = a[..., [2, 1, 0]].astype(np.float32)
    alpha = a[..., 3:4].astype(np.float32)
    rgb = np.where(alpha > 0, rgb * 255.0 / np.maximum(alpha, 1), 0)
    return Image.fromarray(np.concatenate([rgb, alpha], 2).clip(0, 255).astype(np.uint8), "RGBA")


def rrect(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 1.5 * math.pi)
    ctx.close_path()


def status_bar(dark_text: bool) -> Image.Image:
    c = (0.0, 0.0, 0.0) if dark_text else (1.0, 1.0, 1.0)
    sf = surface(W, 59 * S)
    ctx = cairo.Context(sf)
    ctx.set_source_rgb(*c)
    cy = 31 * S
    # signal: 4 bars
    x = 290 * S
    for i, hgt in enumerate((4, 6, 8.5, 11)):
        rrect(ctx, x + i * 4.6 * S, cy + 5.5 * S - hgt * S, 3 * S, hgt * S, 1 * S)
        ctx.fill()
    # wi-fi: three arcs and a dot
    wx, wy = 318.5 * S, cy + 5 * S
    ctx.set_line_width(1.9 * S)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    for r in (3.6, 7.0, 10.4):
        ctx.arc(wx, wy, r * S, math.radians(225), math.radians(315))
        ctx.stroke()
    ctx.arc(wx, wy, 1.2 * S, 0, 2 * math.pi)
    ctx.fill()
    # battery
    bx, by, bw, bh = 333 * S, cy - 6 * S, 25 * S, 12 * S
    ctx.set_line_width(1 * S)
    ctx.set_source_rgba(*c, 0.4)
    rrect(ctx, bx, by, bw, bh, 3.6 * S)
    ctx.stroke()
    rrect(ctx, bx + bw + 1.2 * S, cy - 2 * S, 1.6 * S, 4 * S, 0.8 * S)
    ctx.fill()
    ctx.set_source_rgb(*c)
    rrect(ctx, bx + 2 * S, by + 2 * S, bw - 4 * S, bh - 4 * S, 2 * S)
    ctx.fill()
    img = to_pil(sf)
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONT, 17 * S)
    col = (0, 0, 0, 255) if dark_text else (255, 255, 255, 255)
    d.text((70 * S, cy), "9:41", font=f, fill=col, anchor="mm")
    return img


BAR_DARK, BAR_LIGHT = status_bar(True), status_bar(False)


def bezel_and_mask():
    fw, fh = W + 2 * B, H + 2 * B
    sf = surface(fw, fh)
    ctx = cairo.Context(sf)
    rrect(ctx, 0, 0, fw, fh, R + B)
    ctx.set_source_rgb(0.11, 0.11, 0.118)
    ctx.fill()
    rrect(ctx, 1.5, 1.5, fw - 3, fh - 3, R + B - 1.5)
    ctx.set_source_rgba(1, 1, 1, 0.18)
    ctx.set_line_width(3)
    ctx.stroke()
    bezel = to_pil(sf)
    msf = surface(W, H)
    mctx = cairo.Context(msf)
    rrect(mctx, 0, 0, W, H, R)
    mctx.set_source_rgb(1, 1, 1)
    mctx.fill()
    mask = to_pil(msf).split()[3]
    isf = surface(W, 60 * S)
    ictx = cairo.Context(isf)
    rrect(ictx, (W - 125 * S) / 2, 11 * S, 125 * S, 37 * S, 18.5 * S)
    ictx.set_source_rgb(0, 0, 0)
    ictx.fill()
    return bezel, mask, to_pil(isf)


BEZEL, MASK, ISLAND = bezel_and_mask()


def framed(path: str) -> Image.Image:
    shot = Image.open(path).convert("RGBA")
    assert shot.size == (W, H), shot.size
    top = np.asarray(shot.convert("L").crop((0, 0, W, 59 * S)), np.float32).mean()
    shot.alpha_composite(BAR_DARK if top > 140 else BAR_LIGHT, (0, 0))
    shot.alpha_composite(ISLAND, (0, 0))
    shot.putalpha(MASK)
    out = BEZEL.copy()
    out.alpha_composite(shot, (B, B))
    return out


os.makedirs(os.path.join(OUT, "screens"), exist_ok=True)
FRAMED = {
    os.path.splitext(os.path.basename(p))[0]: framed(p)
    for p in sorted(glob.glob(f"{SRC}/raw/*.png")) + sorted(glob.glob(f"{SRC}/flow/*.png"))
}
if not FRAMED:
    raise SystemExit("No screens in docs/screenshots/: run the capture test first (see above).")


def scaled(name, height):
    im = FRAMED[name]
    return im.resize((round(im.width * height / im.height), height), Image.LANCZOS)


def shadow_for(phone, blur=28, offset=(0, 22), alpha=0.22, pad=96):
    """Soft shadow on a canvas larger than the phone, so it never ends in a hard edge.
    Blurred at quarter size, then scaled back up. Returns the layer and where to put it."""
    a = Image.new("L", (phone.width + 2 * pad, phone.height + 2 * pad), 0)
    a.paste(phone.split()[3], (pad, pad))
    small = a.resize((a.width // 4, a.height // 4))
    small = Image.eval(small, lambda v: int(v * alpha)).filter(ImageFilter.GaussianBlur(blur / 4))
    layer = Image.new("RGBA", a.size, (16, 24, 40, 0))
    layer.putalpha(small.resize(a.size, Image.BILINEAR))
    return layer, (offset[0] - pad, offset[1] - pad)


def quantized(img):
    return img.quantize(
        colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG
    )


# 1. hero: four phones in a row
names = ["02_staff_home", "07_conflict_sheet", "10_forecast_detail", "08_manager_overview"]
ph = 1080
phones = [scaled(n, ph) for n in names]
gap, margin_x, margin_y = 56, 80, 70
cw = sum(p.width for p in phones) + gap * 3 + margin_x * 2
canvas = Image.new("RGBA", (cw, ph + margin_y * 2 + 20), CANVAS)
x = margin_x
for p in phones:
    sh, (dx, dy) = shadow_for(p)
    canvas.alpha_composite(sh, (x + dx, margin_y + dy))
    canvas.alpha_composite(p, (x, margin_y))
    x += p.width + gap
canvas.convert("RGB").save(f"{OUT}/hero.jpg", quality=90)
print("hero", canvas.size)

# 2. gallery: every framed screen at 540 px wide
for name, im in sorted(FRAMED.items()):
    if name[0].isdigit():
        small = im.resize((540, round(im.height * 540 / im.width)), Image.LANCZOS)
        quantized(small).save(f"{OUT}/screens/{name}.png", optimize=True)

# 3. flow GIF frames with captions
captions = [
    ("f01_offline_on", "1  The Wi-Fi drops (simulated offline)"),
    ("f02_search", "2  Find the item to count"),
    ("f03_count", "3  Count it: 9 on the shelf"),
    ("f04_saved_offline", "4  Saved on this phone, waiting to sync"),
    ("f05_back_online", "5  Back online: the outbox uploads"),
    ("f06_needs_review", "6  Someone recounted meanwhile"),
    ("f07_conflict_sheet", "7  No silent overwrite: you choose"),
    ("f08_kept_mine", "8  Keep my count: sent as a new event"),
    ("f09_synced", "9  Synced, with the audit trail kept"),
]
fdir = tempfile.mkdtemp()
fw, fh, phone_h = 600, 1060, 940
font = ImageFont.truetype(FONT_SB, 27)
for i, (name, text) in enumerate(captions):
    fr = Image.new("RGBA", (fw, fh), CANVAS)
    p = scaled(name, phone_h)
    fr.alpha_composite(p, ((fw - p.width) // 2, 24))
    d = ImageDraw.Draw(fr)
    d.text((fw // 2, 24 + phone_h + 50), text, font=font, fill=(16, 24, 40, 255), anchor="mm")
    fr.convert("RGB").save(f"{fdir}/{i:02d}.png")
with open(f"{fdir}/list.txt", "w") as f:
    for i in range(len(captions)):
        f.write(f"file '{i:02d}.png'\nduration {2.6 if i in (6,) else 1.7}\n")
    f.write(f"file '{len(captions) - 1:02d}.png'\n")
palette = (
    "scale=420:-1:flags=lanczos,split[a][b];"
    "[a]palettegen=max_colors=128:stats_mode=full[p];[b][p]paletteuse=dither=sierra2_4a"
)
subprocess.run(
    ["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0"]
    + ["-i", f"{fdir}/list.txt", "-vf", palette, "-loop", "0"]
    + [f"{OUT}/offline_conflict_flow.gif"],
    check=True,
)

shutil.rmtree(fdir)

for f in sorted(os.listdir(OUT)):
    p = os.path.join(OUT, f)
    if os.path.isfile(p):
        print(f, os.path.getsize(p) // 1024, "KB")
screens = [os.path.join(OUT, "screens", f) for f in os.listdir(f"{OUT}/screens")]
print("screens total", sum(os.path.getsize(f) for f in screens) // 1024, "KB")
