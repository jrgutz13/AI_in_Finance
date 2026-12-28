"""The portals of "Portals Compilation": their order, names, and which of
them the renderer has to compile for a given moment (see portals.glsl)."""

import math

SPEED = 0.75                    # must match SPEED in portals.glsl
START = 5.0                     # the video opens this far inside the first portal
MINUTE = 60.0                   # each portal lasts one minute of video
FAR, OVERLAP = 38.0, 2.2        # must match FAR and OV in portals.glsl

# the order they are flown through (numbers as in the original list)
ORDER = [*range(16, 31), *range(1, 16), *range(31, 61)]

NAMES = {
    16: "Metatron's Cube Stargates",
    17: 'Crystal Mandalas',
    18: 'Sri Yantra',
    19: 'Flower of Life',
    20: 'Fractal Dodecahedrons',
    21: 'Golden Astrolabe',
    22: 'Cathedral of Light',
    23: 'Hexagon Stargates',
    24: 'Silver Filigree Mandalas',
    25: 'Toroidal Energy Field',
    26: 'Celestial Clockwork',
    27: 'Rainbow Prism',
    28: 'Merkaba Star Crystals',
    29: 'Lotus Portals',
    30: 'Black and Gold Grid',
    1: 'Indigo Wormhole',
    2: 'Golden Event Horizon',
    3: 'Emerald Black Hole',
    4: 'Warped Spacetime',
    5: 'Crimson Nebula Vortex',
    6: 'Electric Plasma Rings',
    7: 'Dark-Matter Crystal Tunnel',
    8: 'Pearl and Teal Wormhole',
    9: 'Eclipse Ring of Fire',
    10: 'Liquid Mercury Rings',
    11: 'Abyssal Wormhole',
    12: 'Galaxy Core',
    13: 'Frosted Ice Rings',
    14: 'Gravity Well',
    15: 'Double Helix',
    31: 'Space Coral',
    32: 'Amethyst Cavern',
    33: 'Glowing Fungal Threads',
    34: 'Jellyfish Tendrils',
    35: 'Willow Vines',
    36: 'Cosmic Pearl Shell',
    37: 'Plankton Rings',
    38: 'Glass Petals',
    39: 'Deep-Sea Trench',
    40: 'Amber Tree Roots',
    41: 'Anemone Portal',
    42: 'Glowing Moss Spheres',
    43: 'Butterfly-Wing Tunnel',
    44: 'Kelp Forest',
    45: 'Ice Flower',
    46: 'Marble Colonnade',
    47: 'Stained-Glass Windows',
    48: 'Obsidian Arches',
    49: 'Liquid Gold',
    50: 'Basalt Monoliths',
    51: 'Lantern Path',
    52: 'Silk Aurora Ribbons',
    53: 'Temple of the Star Gate',
    54: 'Mirror Shards',
    55: 'Sunset Smoke Rings',
    56: 'Ancient Rune Ring',
    57: 'Glass Galaxies',
    58: 'Starlight Waterfall',
    59: 'Golden Halos over a Dark Ocean',
    60: 'White-Gold Star Core',
}

LENGTH = MINUTE * len(ORDER)    # one full round, seconds


def variant(local_time, speed, loop):
    """(defines, uniforms) for the portals in view: the one the camera is in,
    the next one once it is near enough to see, and the last one while it is
    still sliding past."""
    n = len(ORDER)
    stretch = (loop or LENGTH) * speed * SPEED / n
    z = local_time * speed * SPEED + START
    s0 = math.floor(z / stretch)
    into = z - s0 * stretch
    prev = ORDER[(s0 - 1) % n] if into < OVERLAP + 6.5 else 0
    nxt = ORDER[(s0 + 1) % n] if stretch - into < FAR + OVERLAP + 0.5 else 0
    return {"COUNT": n, "PREV": prev, "CUR": ORDER[s0 % n], "NEXT": nxt}, {"u_s0": float(s0)}


def chapters(duration, loop):
    """(seconds, name) for every portal, from the moment it fills the view.
    Only the first round is listed one by one: three rounds would not fit in
    a YouTube description."""
    n, out, length = len(ORDER), [], loop or LENGTH
    for k in range(n):
        t = 0.0 if k == 0 else k * length / n - START / SPEED
        if k == 0 or 0 < t < duration:
            out.append((t, NAMES[ORDER[k]]))
    k = 1
    while k * length < duration - 1:
        out.append((k * length, f"All {n} portals again (round {k + 1})"))
        k += 1
    return out
