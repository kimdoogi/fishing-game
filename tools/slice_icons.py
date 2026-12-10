"""Cut codex sprite sheets (4x4 on flat magenta) into transparent icons.

python -I tools/slice_icons.py   (run from the project root)
"""
import os
import numpy as np
from PIL import Image

RAW = "assets/ui/raw"
OUT = "assets/ui/icons"
SHEETS = {
    "sheet_map.png": ["lighthouse", "wreck", "ghost_ship", "iceberg", "palm_islet", "rock_islet", "sea_stack",
                      "tentacle", "floating_island", "sky_whale", "harbor", "boat", "coral", "storm", "jelly",
                      "fish_school"],
    "sheet_ui.png": ["coin", "cooler", "rod", "reel", "line", "bait", "engine", "hold", "compass", "map", "dex",
                     "helm", "star", "alert", "shark", "anchor"],
    "sheet_food.png": ["kimbap", "cup_noodle", "sashimi", "grilled_fish", "stew", "cutting_board", "burner", "galley",
                       "hunger", "rice", "mug", "bunk", "chili", "strong", "growl", "big_ship"],
}


def key_out(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGB")).astype(np.float32) / 255.0
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # How magenta a pixel is: strong red and blue, weak green.
    mag = np.clip(np.minimum(r, b) - g, 0.0, 1.0)
    alpha = np.clip(1.0 - (mag - 0.35) / 0.4, 0.0, 1.0)
    # Pull the pink fringe off edge pixels.
    spill = np.clip(np.minimum(r, b) - g, 0.0, None) * (1.0 - alpha)
    r2 = np.clip(r - spill, 0, 1)
    b2 = np.clip(b - spill, 0, 1)
    rgba = np.dstack([r2, g, b2, alpha])
    return Image.fromarray((rgba * 255).astype(np.uint8), "RGBA")


def trim(img: Image.Image, pad: int = 6, size: int = 256) -> Image.Image:
    bbox = img.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()
    if bbox:
        img = img.crop((max(0, bbox[0] - pad), max(0, bbox[1] - pad),
                        min(img.width, bbox[2] + pad), min(img.height, bbox[3] + pad)))
    img.thumbnail((size, size), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(img, ((size - img.width) // 2, (size - img.height) // 2), img)
    return canvas


os.makedirs(OUT, exist_ok=True)
for sheet, names in SHEETS.items():
    img = key_out(Image.open(os.path.join(RAW, sheet)))
    cw, ch = img.width / 4, img.height / 4
    for i, name in enumerate(names):
        x, y = i % 4, i // 4
        ix, iy = cw * 0.04, ch * 0.04
        cell = img.crop((int(x * cw + ix), int(y * ch + iy), int((x + 1) * cw - ix), int((y + 1) * ch - iy)))
        trim(cell).save(os.path.join(OUT, name + ".png"))
trim(key_out(Image.open(os.path.join(RAW, "compass.png"))), 4, 512).save(os.path.join(OUT, "compass_rose.png"))
Image.open(os.path.join(RAW, "parchment.png")).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(
    os.path.join(OUT, "parchment.png"))
print(sorted(os.listdir(OUT)))
