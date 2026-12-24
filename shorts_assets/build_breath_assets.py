#!/usr/bin/env python3
"""Developer tool: pre-renders the breathing-guide text used by
make_shorts.py into shorts_assets/breath_text.npz, so the laptop needs no
font library. Font: Inter Medium / SemiBold (SIL Open Font License).

    python shorts_assets/build_breath_assets.py /path/to/Inter-Medium.otf /path/to/Inter-SemiBold.otf
"""

import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

TEXTS = {
    # key: (text, size, tracking px, font: 0 medium / 1 semibold)
    "title_478": ("4-7-8 BREATHING", 66, 10, 1),
    "title_box": ("BOX BREATHING", 66, 10, 1),
    "sub": ("follow the circle", 38, 2, 0),
    "INHALE": ("INHALE", 64, 9, 0),
    "HOLD": ("HOLD", 64, 9, 0),
    "EXHALE": ("EXHALE", 64, 9, 0),
    "help_nose": ("in through your nose", 40, 2, 0),
    "help_hold": ("hold your breath", 40, 2, 0),
    "help_mouth": ("out through your mouth", 40, 2, 0),
    "help_slow": ("slowly out", 40, 2, 0),
    "help_rest": ("hold, lungs empty", 40, 2, 0),
}
for d in range(1, 9):
    TEXTS[f"d{d}"] = (str(d), 50, 0, 0)


def render(text, size, tracking, font_path):
    font = ImageFont.truetype(font_path, size)
    widths = [font.getlength(c) for c in text]
    w = int(sum(widths) + tracking * (len(text) - 1)) + 2
    asc, desc = font.getmetrics()
    pad = 28
    W, H = w + 2 * pad, asc + desc + 2 * pad
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    x = pad
    for c, cw in zip(text, widths):
        d.text((x, pad), c, font=font, fill=255)
        x += cw + tracking
    m = np.asarray(mask, np.float32) / 255
    # a soft dark halo keeps the white text readable over bright footage
    halo = np.asarray(mask.filter(ImageFilter.GaussianBlur(9)), np.float32) / 255
    halo = np.clip(halo * 1.6, 0, 1) * 0.55
    a = m + halo * (1 - m)
    rgb = np.where(a[..., None] > 0, (m[..., None] * 255) / np.maximum(a[..., None], 1e-6), 0)
    out = np.dstack([np.repeat(rgb, 3, 2), a[..., None] * 255])
    return np.clip(out + 0.5, 0, 255).astype(np.uint8)


def main():
    med, semi = sys.argv[1], sys.argv[2]
    arrays = {k: render(t, s, tr, semi if f else med) for k, (t, s, tr, f) in TEXTS.items()}
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "breath_text.npz")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    np.savez_compressed(out, **arrays)
    print(out, sum(a.nbytes for a in arrays.values()) // 1024, "KB raw")


if __name__ == "__main__":
    main()
