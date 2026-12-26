"""A tileable 3D noise volume, baked once at start-up and sampled by the
volumetric scenes (u_noise3d). One texture fetch replaces dozens of hash
computations, and because the volume tiles exactly, scenes can fly through it
for hours with no loss of precision.

Channels: R = cloud noise (4 octaves), G = thin filaments (ridged noise),
B = broad soft noise for warping, A = a second, independent cloud noise."""

import numpy as np

SIZE = 128
BASE = 5                        # cells of the largest octave across the volume


def _gradient_noise(rng, freq):
    """Tileable Perlin noise with `freq` cells per side, roughly -1..1."""
    g = rng.normal(size=(freq, freq, freq, 3)).astype(np.float32)
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    x = np.arange(SIZE, dtype=np.float32) * (freq / SIZE)
    i = np.floor(x).astype(int)
    f = x - i
    w = f * f * f * (f * (f * 6 - 15) + 10)
    out = np.zeros((SIZE,) * 3, np.float32)
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                gr = g[np.ix_((i + a) % freq, (i + b) % freq, (i + c) % freq)]
                d = (gr[..., 0] * (f - a)[:, None, None] + gr[..., 1] * (f - b)[None, :, None]
                     + gr[..., 2] * (f - c)[None, None, :])
                wa = (w if a else 1 - w)[:, None, None]
                wb = (w if b else 1 - w)[None, :, None]
                wc = (w if c else 1 - w)[None, None, :]
                out += d * wa * wb * wc
    return out * 1.5


def _unit(v):
    """Rescale so nearly all values fill 0..1 (soft, no hard clipping)."""
    v = (v - v.mean()) / v.std()
    return 0.5 + 0.5 * np.tanh(v * 0.62)


def volume(seed=11):
    rng = np.random.default_rng(seed)
    octs = [_gradient_noise(rng, BASE * 2 ** k) for k in range(4)]
    cloud = sum(o * 0.52 ** k for k, o in enumerate(octs))
    octs2 = [_gradient_noise(rng, BASE * 2 ** k) for k in range(4)]
    ridged = sum((1.0 - np.minimum(np.abs(o) * 2.6, 1.0)) ** 2 * 0.55 ** k for k, o in enumerate(octs2))
    broad = _gradient_noise(rng, BASE)
    octs3 = [_gradient_noise(rng, BASE * 2 ** k) for k in range(4)]
    cloud2 = sum(o * 0.52 ** k for k, o in enumerate(octs3))
    ridged = (ridged - ridged.min()) / (ridged.max() - ridged.min())
    return np.stack([_unit(cloud), ridged, _unit(broad), _unit(cloud2)], -1).astype(np.float16)
