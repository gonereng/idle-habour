#!/usr/bin/env python3
"""Turns the CraftPix pack "Free Poison Swamp" into pictures for the harbour (art/pack/).
Usage: python3 -I tools/make_pack_art.py <unpacked folder>
The pack's files must not be passed on, so art/pack/ is not in the repository. Without it the game draws its own art.
Needs numpy, scipy and Pillow."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "pack")
INK = "#3a2a22"
LUM = np.array([.299, .587, .114])
THATCH, SLATE, BRICK = "#d3ae60", "#5f7b8a", "#cb5a42"

rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def load(name):
    """Picture without the poison puddle and without the shadow on the left (the game draws its own)."""
    a = np.array(Image.open(f"{SRC}/PNG/Top-Down Poisonous Swamp_Prop - {name}.png").convert("RGBA")).astype(float)
    c, alpha = a[..., :3], a[..., 3]
    puddle = (np.abs(c - rgb("#90ae3c")).max(-1) < 14) | ((np.abs(c - rgb("#90ae3c")).max(-1) < 40) & (alpha < 250))
    glow = (c[..., 0] > 180) & (alpha > 0)
    soft = (alpha < 110) & ~glow
    gone = puddle | soft
    lab, _ = ndimage.label(np.pad(gone, 1, constant_values=True))
    outside = (lab == lab[0, 0])[1:-1, 1:-1]
    # the rim between outline and puddle is a mix of both: turn the puddle's part into transparency
    rim = ndimage.binary_dilation(outside, iterations=2) & ~outside & ~glow
    mix = np.clip((c @ LUM - 48) / (150 - 48), 0, 1)
    near = ndimage.binary_dilation(puddle & outside, iterations=3)
    alpha = np.where(rim & near, alpha * (1 - mix), alpha)
    a[..., 3] = np.where(outside, 0, alpha)
    # single leftover crumbs
    lab, n = ndimage.label(a[..., 3] > 20)
    if n > 1:
        size = ndimage.sum_labels(np.ones_like(lab), lab, range(1, n + 1))
        for i, s in enumerate(size):
            if s < 60:
                a[lab == i + 1, 3] = 0
    return a


def ramp(base, ink=INK):
    b = rgb(base)
    return [(48, rgb(ink)), (72, b * .62), (88, b * .80), (108, b), (150, b * .55 + 255 * .45), (215, b * .25 + 255 * .75)]


def tint(a, base, where=None, shift=0.0, ink=INK, everything=False):
    """Replaces the greens by shades of `base`; brightness decides the shade. Yellow, red and brown stay."""
    c = a[..., :3]
    lum = c @ LUM
    lum = lum - shift * np.clip((lum - 50) / 15, 0, 1)   # outlines stay dark
    r = ramp(base, ink)
    new = np.stack([np.interp(lum, [q[0] for q in r], [q[1][i] for q in r]) for i in range(3)], -1)
    green = np.ones(lum.shape, bool) if everything else (c[..., 1] >= c[..., 0] - 1) & (c[..., 1] > c[..., 2])
    if where is not None:
        green &= where
    out = a.copy()
    out[green, :3] = np.clip(new[green], 0, 255)
    return out


def save(name, a):
    im = Image.fromarray(a.round().astype("uint8"))
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox())
    # a clear border keeps the edges soft when the picture is scaled
    out = Image.new("RGBA", (im.width + 4, im.height + 4))
    out.paste(im, (2, 2))
    out.save(f"{OUT}/{name}.png", optimize=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    house = load("House")
    m = Image.new("L", (house.shape[1], house.shape[0]))
    ImageDraw.Draw(m).polygon([(196, 220), (228, 220), (322, 291), (322, 430), (98, 430), (98, 291)], fill=255)
    wall = np.array(m) > 0
    looks = {"fish": ("#8fb9c6", THATCH), "plank": ("#c98f55", THATCH), "grain": ("#b8583a", THATCH), "bread": ("#f0dcb0", "#d9833f"),
             "barrel": ("#ae8050", SLATE), "salt": ("#e3e8e6", "#94708d"), "wool": ("#d0ba8e", THATCH), "cloth": ("#adc2d2", BRICK),
             "ware0": ("#bf9260", THATCH), "ware1": ("#d56a56", SLATE), "hut0": ("#c9a06a", THATCH), "hut1": ("#e3d5b0", THATCH), "hut2": ("#b98d5c", THATCH)}
    for i, c in enumerate(["#e07c64", "#f3e6c6", "#e8ad66", "#d86c58", "#d2dfd8"]):
        looks[f"brick{i}"] = (c, BRICK)
        looks[f"slate{i}"] = (c, SLATE)
    for k, (w, r) in looks.items():
        save("house_" + k, tint(tint(house, w, wall, -14), r, ~wall))
    tower = load("Tree Tower Tall")
    banner = (tower[..., 0] > tower[..., 1] * 1.6) & (np.indices(tower.shape[:2])[0] < 235)
    save("tower", tint(tint(tower, "#a87f56", shift=-10), "#4c7fa6", banner, 0, "#24384a", True))
    for i in (1, 2, 3):
        b = load(f"Bushes {i}")
        save(f"bush{i}", tint(b, "#7fae4e", shift=8, ink="#2f4a2c"))
        save(f"fir{i}", tint(b, "#4b8659", shift=8, ink="#22402f"))
        save(f"boulder{i}", tint(load(f"Boulder {i}"), "#a9a596", shift=8))
        save(f"reed{i}", tint(load(f"Water Plant {i}"), "#8aa850", ink="#33472a"))
    for i in range(1, 6):
        save(f"rock{i}", tint(load(f"Rock {i}"), "#a9a596", shift=8))
    for name, src, col in [("lantern", "Lantern", "#8a6748"), ("wreck", "Broken Boat", "#a87848")]:
        save(name, tint(load(src), col))
    save("dolmen", tint(load("Cave Enterance"), "#a8a698", shift=36))
    print(len(os.listdir(OUT)), "files")


main()
