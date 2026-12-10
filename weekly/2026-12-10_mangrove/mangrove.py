"""Alien Mangrove — a slow forward drift through a flooded, bioluminescent
mangrove forest at midnight, rendered photoreal with Cycles.

Render inside Blender 4.5 LTS:

    blender -b --factory-startup -P mangrove.py -- --start 0 --end 480 \\
        --outdir frames --width 3840 --height 2160 --fps 24 --seed 1

    blender -b --factory-startup -P mangrove.py -- --still 9 --out look.png

The forest: twisted, braided prop roots arch out of the trunks and plunge
into black mirror-still water. Thin veins in the bark glow soft violet,
brightest near the waterline, and light the roots and the water around
them. Glowing pods cling to the roots, luminous algae drift in patches on
the water, jellyfish-like creatures float through the air trailing glowing
tentacles, and fireflies wander between the trees. Low mist hangs over the
water, lit from inside by everything that glows. A dim moon glints off
the leaves and ripples. Real lens: shallow depth of field with oval
(anamorphic) bokeh.

Seamless loop (--loop SECONDS, default 20): the forest is built as one
tile, copied end to end; the camera crosses exactly one tile per loop.
Textures that move (ripples, mist) are drawn on coordinates that repeat
every tile, and every moving thing turns a whole number of cycles per
loop, so the last frame flows straight into the first.
"""

import argparse
import math
import os
import sys
import time

import bpy
import numpy as np

TAU = 2.0 * math.pi
L = 24.0             # tile length (m): the camera crosses one tile per loop
HALF_W = 13.0        # forest half-width
COPIES = range(-1, 6)  # tile copies (behind the camera .. far ahead)
CHANNEL = 2.2        # open water the camera drifts along (half-width)
VIOLET = (0.42, 0.10, 1.0)


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------

def setp(obj, attr, value):
    try:
        if obj is not None and hasattr(obj, attr):
            setattr(obj, attr, value)
            return True
    except (AttributeError, TypeError, ValueError):
        pass
    return False


def sock(node, *names):
    for n in names:
        if n in node.inputs:
            return node.inputs[n]
    return None


def rng_for(seed, *key):
    return np.random.default_rng([seed & 0x7FFFFFFF] + [int(k) & 0x7FFFFFFF for k in key])


def catmull(points, step=0.12):
    """Smooth path through control points, sampled every ~step metres."""
    p = np.asarray(points, float)
    p = np.vstack([p[0] * 2 - p[1], p, p[-1] * 2 - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        n = max(2, int(np.linalg.norm(c - b) / step))
        for t in np.linspace(0, 1, n, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2
                              + (-a + 3 * b - 3 * c + d) * t3))
    out.append(p[-2])
    return np.array(out)


def perp_frame(path):
    """Two unit vectors perpendicular to the path at each point."""
    tan = np.gradient(path, axis=0)
    tan /= np.linalg.norm(tan, axis=1, keepdims=True) + 1e-9
    up = np.where(np.abs(tan[:, 2:3]) > 0.9, [[1.0, 0, 0]], [[0, 0, 1.0]])
    u = np.cross(tan, up)
    u /= np.linalg.norm(u, axis=1, keepdims=True) + 1e-9
    v = np.cross(tan, u)
    return u, v


def add_spline(curve, pts, radii):
    sp = curve.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    co = np.hstack([pts, np.ones((len(pts), 1))]).ravel()
    sp.points.foreach_set("co", co)
    sp.points.foreach_set("radius", np.asarray(radii, float))


def make_mesh(name, verts, faces, color=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    if smooth:
        me.shade_smooth()
    if color is not None:
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        attr.data.foreach_set("color", np.hstack([color, np.ones((len(color), 1))]).ravel())
    me.update()
    return me


ICO_V = None


def ico():
    """Unit icosphere (1 subdivision) vertices and faces."""
    global ICO_V
    if ICO_V is None:
        t = (1 + 5 ** 0.5) / 2
        v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t),
             (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
        f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4),
             (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8),
             (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
        v = [np.array(x, float) / np.linalg.norm(x) for x in v]
        cache = {}
        faces = []

        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in cache:
                m = v[a] + v[b]
                v.append(m / np.linalg.norm(m))
                cache[k] = len(v) - 1
            return cache[k]
        for a, b, c in f:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            faces += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        ICO_V = (np.array(v), np.array(faces))
    return ICO_V


# ---------------------------------------------------------------------------
# shader-node helpers
# ---------------------------------------------------------------------------

class NT:
    def __init__(self, mat):
        mat.use_nodes = True
        self.nt = mat.node_tree
        self.nt.nodes.clear()
        self.out = self.n("ShaderNodeOutputMaterial")

    def n(self, kind, **inputs):
        node = self.nt.nodes.new(kind)
        for k, v in inputs.items():
            if k.startswith("_"):
                setattr(node, k[1:], v)
            else:
                self.set(node.inputs[k], v)
        return node

    def set(self, socket, v):
        if hasattr(v, "bl_idname") or hasattr(v, "is_output"):
            self.nt.links.new(v if hasattr(v, "is_output") else v.outputs[0], socket)
        else:
            socket.default_value = v

    def math(self, op, a, b=0.0, clamp=False):
        m = self.n("ShaderNodeMath", _operation=op, _use_clamp=clamp)
        self.set(m.inputs[0], a)
        self.set(m.inputs[1], b)
        return m.outputs[0]

    def link(self, a, b):
        self.nt.links.new(a if hasattr(a, "is_output") else a.outputs[0], b)

    def mix_rgb(self, fac, a, b, blend="MIX"):
        """Colour mix; returns the colour output. (The Mix node's float
        sockets share the names A/B, so the colour ones go by index.)"""
        m = self.n("ShaderNodeMix", _data_type="RGBA", _blend_type=blend)
        self.set(m.inputs[0], fac)
        self.set(m.inputs[6], a)
        self.set(m.inputs[7], b)
        return m.outputs[2]


def periodic_coords(t, scale, zscale=1.0):
    """Texture coordinates that repeat exactly every tile along y: the y axis
    is wrapped around a circle (radius L/2pi keeps the scale even), and a
    small drift (a Value node set each frame) circles back every loop.
    Returns (vector socket, w socket) for a 4D noise."""
    geo = t.n("ShaderNodeNewGeometry")
    sep = t.n("ShaderNodeSeparateXYZ")
    t.link(geo.outputs["Position"], sep.inputs[0])
    r = L / TAU
    ang = t.math("MULTIPLY", sep.outputs["Y"], TAU / L)
    dx = t.n("ShaderNodeValue", _label="drift_x")
    dy = t.n("ShaderNodeValue", _label="drift_y")
    x = t.math("ADD", sep.outputs["X"], dx)
    cy = t.math("ADD", t.math("MULTIPLY", t.math("COSINE", ang), r), dy)
    sy = t.math("MULTIPLY", t.math("SINE", ang), r)
    comb = t.n("ShaderNodeCombineXYZ")
    t.link(x, comb.inputs[0])
    t.link(cy, comb.inputs[1])
    t.link(sy, comb.inputs[2])
    vec = t.n("ShaderNodeVectorMath", _operation="SCALE")
    t.link(comb.outputs[0], vec.inputs[0])
    vec.inputs["Scale"].default_value = scale
    w = t.math("MULTIPLY", sep.outputs["Z"], scale * zscale)
    return vec.outputs[0], w, sep.outputs["Z"], (dx, dy)


def noise4(t, vec, w, scale=1.0, detail=4.0, rough=0.5):
    nz = t.n("ShaderNodeTexNoise", _noise_dimensions="4D")
    t.link(vec, nz.inputs["Vector"])
    t.link(w, nz.inputs["W"])
    nz.inputs["Scale"].default_value = scale
    nz.inputs["Detail"].default_value = detail
    nz.inputs["Roughness"].default_value = rough
    return nz.outputs["Fac"]


# ---------------------------------------------------------------------------
# materials
# ---------------------------------------------------------------------------

def mat_bark(vein_strength):
    m = bpy.data.materials.new("bark")
    t = NT(m)
    bsdf = t.n("ShaderNodeBsdfPrincipled")
    tc = t.n("ShaderNodeTexCoord")
    obj = tc.outputs["Object"]
    sep = t.n("ShaderNodeSeparateXYZ")
    t.link(obj, sep.inputs[0])
    z = sep.outputs["Z"]
    # bark: fine fibrous noise stretched along the roots + coarse blotches
    fine = t.n("ShaderNodeTexNoise", Scale=22.0, Detail=10.0, Roughness=0.62)
    t.link(obj, fine.inputs["Vector"])
    coarse = t.n("ShaderNodeTexNoise", Scale=1.6, Detail=4.0)
    t.link(obj, coarse.inputs["Vector"])
    col = t.mix_rgb(coarse.outputs["Fac"], (0.030, 0.024, 0.021, 1),
                    (0.016, 0.022, 0.014, 1))                    # bark / moss
    # wet and darker near the waterline
    wet = t.math("SUBTRACT", 1.0, t.n("ShaderNodeMapRange", Value=z, **{"From Min": 0.0,
                                                                        "From Max": 1.0}).outputs[0])
    dark = t.mix_rgb(wet, col, (0.010, 0.009, 0.010, 1))
    t.link(dark, bsdf.inputs["Base Color"])
    rough = t.n("ShaderNodeMapRange", Value=wet, **{"To Min": 0.62, "To Max": 0.22})
    t.link(rough.outputs[0], bsdf.inputs["Roughness"])
    bump = t.n("ShaderNodeBump", Strength=0.55, Distance=0.02)
    t.link(fine.outputs["Fac"], bump.inputs["Height"])
    t.link(bump.outputs[0], bsdf.inputs["Normal"])
    # violet veins: thin lines where a noise field crosses 0.5
    vn = t.n("ShaderNodeTexNoise", Scale=1.5, Detail=1.0, Roughness=0.4)
    t.link(obj, vn.inputs["Vector"])
    d = t.math("ABSOLUTE", t.math("SUBTRACT", vn.outputs["Fac"], 0.5))
    line = t.n("ShaderNodeMapRange", Value=d, **{"From Min": 0.0, "From Max": 0.009,
                                                 "To Min": 1.0, "To Max": 0.0})
    # only some stretches of root glow: a slow mask switches veins on and off
    mk = t.n("ShaderNodeTexNoise", Scale=0.35, Detail=1.0)
    t.link(obj, mk.inputs["Vector"])
    patch = t.n("ShaderNodeMapRange", Value=mk.outputs["Fac"], **{"From Min": 0.44,
                                                                  "From Max": 0.6})
    line = t.math("MULTIPLY", line.outputs[0], patch.outputs[0])
    height = t.n("ShaderNodeMapRange", Value=z, **{"From Min": 0.0, "From Max": 2.2,
                                                   "To Min": 1.0, "To Max": 0.0})
    pulse = t.n("ShaderNodeValue", _label="pulse")
    pulse.outputs[0].default_value = 1.0
    # veins plus a soft glow from inside the wood on the glowing stretches
    glow = t.math("ADD", line, t.math("MULTIPLY", patch.outputs[0], 0.03))
    strength = t.math("MULTIPLY", t.math("MULTIPLY", glow, height.outputs[0]), pulse)
    t.link(t.math("MULTIPLY", strength, vein_strength), sock(bsdf, "Emission Strength"))
    sock(bsdf, "Emission Color", "Emission").default_value = (*VIOLET, 1)
    t.link(bsdf.outputs[0], t.out.inputs["Surface"])
    return m, pulse


def mat_leaf():
    m = bpy.data.materials.new("leaf")
    t = NT(m)
    bsdf = t.n("ShaderNodeBsdfPrincipled")
    info = t.n("ShaderNodeObjectInfo")
    attr = t.n("ShaderNodeAttribute", _attribute_name="Col")
    t.link(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.38
    setp(sock(bsdf, "Subsurface Weight", "Subsurface"), "default_value", 0.0)
    tr = t.n("ShaderNodeBsdfTranslucent")
    t.link(attr.outputs["Color"], tr.inputs["Color"])
    mix = t.n("ShaderNodeMixShader", Fac=0.25)
    t.link(bsdf.outputs[0], mix.inputs[1])
    t.link(tr.outputs[0], mix.inputs[2])
    t.link(mix.outputs[0], t.out.inputs["Surface"])
    del info
    return m


def mat_glow_attr(name, strength, translucent=True):
    """Glowing pods / algae: colour per vertex, a soft lit-from-inside look."""
    m = bpy.data.materials.new(name)
    t = NT(m)
    attr = t.n("ShaderNodeAttribute", _attribute_name="Col")
    em = t.n("ShaderNodeEmission", Strength=strength)
    t.link(attr.outputs["Color"], em.inputs["Color"])
    if translucent:
        bsdf = t.n("ShaderNodeBsdfPrincipled", Roughness=0.25)
        t.link(attr.outputs["Color"], bsdf.inputs["Base Color"])
        lw = t.n("ShaderNodeLayerWeight", Blend=0.35)
        mix = t.n("ShaderNodeMixShader")
        t.link(lw.outputs["Facing"], mix.inputs[0])
        t.link(em.outputs[0], mix.inputs[1])
        t.link(bsdf.outputs[0], mix.inputs[2])
        t.link(mix.outputs[0], t.out.inputs["Surface"])
    else:
        t.link(em.outputs[0], t.out.inputs["Surface"])
    return m


def mat_jelly(color, strength):
    """Jellyfish bell: see-through, with a glowing rim and a faint core."""
    m = bpy.data.materials.new("jelly")
    t = NT(m)
    lw = t.n("ShaderNodeLayerWeight", Blend=0.55)
    em = t.n("ShaderNodeEmission", Color=(*color, 1), Strength=strength)
    tp = t.n("ShaderNodeBsdfTransparent")
    gl = t.n("ShaderNodeBsdfGlossy", Roughness=0.05)
    rim = t.n("ShaderNodeMixShader")
    t.link(lw.outputs["Facing"], rim.inputs[0])
    t.link(tp.outputs[0], rim.inputs[1])
    t.link(em.outputs[0], rim.inputs[2])
    add = t.n("ShaderNodeAddShader")
    t.link(rim.outputs[0], add.inputs[0])
    gls = t.n("ShaderNodeMixShader", Fac=0.92)
    t.link(gl.outputs[0], gls.inputs[1])
    t.link(tp.outputs[0], gls.inputs[2])
    t.link(gls.outputs[0], add.inputs[1])
    t.link(add.outputs[0], t.out.inputs["Surface"])
    return m


def mat_emit(name, color, strength):
    m = bpy.data.materials.new(name)
    t = NT(m)
    em = t.n("ShaderNodeEmission", Color=(*color, 1), Strength=strength)
    t.link(em.outputs[0], t.out.inputs["Surface"])
    return m


def mat_water():
    m = bpy.data.materials.new("water")
    t = NT(m)
    bsdf = t.n("ShaderNodeBsdfPrincipled", Roughness=0.025, IOR=1.33)
    bsdf.inputs["Base Color"].default_value = (0.004, 0.004, 0.007, 1)
    vec, w, _, drift = periodic_coords(t, 1.0, zscale=0.0)
    # slow broad swell + fine ripples
    big = noise4(t, vec, w, scale=0.35, detail=2.0)
    small = noise4(t, vec, w, scale=2.2, detail=3.0)
    h = t.math("ADD", big, t.math("MULTIPLY", small, 0.35))
    bump = t.n("ShaderNodeBump", Strength=0.07, Distance=0.3)
    t.link(h, bump.inputs["Height"])
    t.link(bump.outputs[0], bsdf.inputs["Normal"])
    t.link(bsdf.outputs[0], t.out.inputs["Surface"])
    return m, drift


def mat_mist(density):
    m = bpy.data.materials.new("mist")
    t = NT(m)
    vol = t.n("ShaderNodeVolumePrincipled")
    vol.inputs["Color"].default_value = (0.78, 0.74, 1.0, 1)
    vol.inputs["Anisotropy"].default_value = 0.55
    vec, w, z, drift = periodic_coords(t, 1.0, zscale=1.0)
    nz = noise4(t, vec, w, scale=0.28, detail=3.0, rough=0.55)
    puff = t.n("ShaderNodeMapRange", Value=nz, **{"From Min": 0.38, "From Max": 0.72,
                                                  "To Min": 0.08, "To Max": 1.0})
    fall = t.math("EXPONENT", t.math("MULTIPLY", t.math("MAXIMUM", z, 0.0), -1.1))
    dens = t.math("MULTIPLY", t.math("MULTIPLY", puff.outputs[0], fall), density)
    t.link(dens, vol.inputs["Density"])
    t.link(vol.outputs[0], t.out.inputs["Volume"])
    return m, drift


def setup_world(scene):
    w = bpy.data.worlds.new("night")
    scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(sep.outputs["Z"], ramp.inputs[0])
    ramp.color_ramp.elements[0].position = 0.45
    ramp.color_ramp.elements[0].color = (0.010, 0.010, 0.030, 1)
    ramp.color_ramp.elements[1].position = 0.85
    ramp.color_ramp.elements[1].color = (0.020, 0.026, 0.075, 1)
    # stars: tiny bright points where a fine Voronoi is near its cell centre
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = 420.0
    nt.links.new(tc.outputs["Generated"], vor.inputs["Vector"])
    st = nt.nodes.new("ShaderNodeMapRange")
    nt.links.new(vor.outputs["Distance"], st.inputs[0])
    st.inputs["From Min"].default_value = 0.0
    st.inputs["From Max"].default_value = 0.06
    st.inputs["To Min"].default_value = 0.6
    st.inputs["To Max"].default_value = 0.0
    up = nt.nodes.new("ShaderNodeMath")
    up.operation = "GREATER_THAN"
    nt.links.new(sep.outputs["Z"], up.inputs[0])
    up.inputs[1].default_value = 0.55
    stars = nt.nodes.new("ShaderNodeMath")
    stars.operation = "MULTIPLY"
    nt.links.new(st.outputs[0], stars.inputs[0])
    nt.links.new(up.outputs[0], stars.inputs[1])
    add = nt.nodes.new("ShaderNodeMix")
    add.data_type = "RGBA"
    add.blend_type = "ADD"
    add.inputs[0].default_value = 1.0
    nt.links.new(ramp.outputs["Color"], add.inputs[6])
    nt.links.new(stars.outputs[0], add.inputs[7])
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 1.0
    nt.links.new(add.outputs[2], bg.inputs["Color"])
    nt.links.new(bg.outputs[0], out.inputs["Surface"])


# ---------------------------------------------------------------------------
# the forest tile
# ---------------------------------------------------------------------------

class Tile:
    """Everything static in one tile, built once and shared by every copy."""

    def __init__(self, seed):
        rng = rng_for(seed, 1)
        self.bark = bpy.data.curves.new("bark", "CURVE")
        self.bark.dimensions = "3D"
        self.bark.bevel_depth = 1.0
        self.bark.bevel_resolution = 4
        self.bark.use_fill_caps = True
        self.aerial = bpy.data.curves.new("aerial", "CURVE")
        self.aerial.dimensions = "3D"
        self.aerial.bevel_depth = 1.0
        self.aerial.bevel_resolution = 2
        leaves_v, leaves_f, leaves_c = [], [], []
        pods = []          # (centre, radius, colour)
        self.trees = []
        # trees on both banks, spaced so they never block the channel
        for side in (-1, 1):
            y = rng.uniform(0, 3.0)
            while y < L:
                x = side * rng.uniform(CHANNEL + 1.6, HALF_W)
                if abs(x) < CHANNEL + 4.5 and rng.random() < 0.35:
                    x = side * rng.uniform(CHANNEL + 4.5, HALF_W)
                self.trees.append((x, y))
                y += rng.uniform(2.2, 4.2)
        for i, (tx, ty) in enumerate(self.trees):
            self.tree(rng_for(seed, 2, i), tx, ty, leaves_v, leaves_f, leaves_c, pods)
        # an occasional low root arch reaching over the channel's edge
        for i in range(3):
            r = rng_for(seed, 3, i)
            side = 1 if i % 2 else -1
            y = (i + r.uniform(0.2, 0.8)) * L / 3
            a = np.array([side * (CHANNEL + 2.6), y, -0.3])
            b = np.array([side * (CHANNEL - 0.4), y + r.uniform(-1, 1), r.uniform(1.0, 1.6)])
            c = np.array([side * (CHANNEL + 1.2), y + r.uniform(-2, 2), -0.3])
            self.root(r, [a, (a + b) / 2 + [0, 0, 0.5], b, (b + c) / 2 + [0, 0, 0.3], c],
                      0.06, pods)

        self.leaves = make_mesh("leaves", np.vstack(leaves_v), np.vstack(leaves_f),
                                np.vstack(leaves_c), smooth=False)
        pv, pf, pc = [], [], []
        iv, ifc = ico()
        for k, (cen, rad, col) in enumerate(pods):
            pv.append(iv * rad * np.array([1, 1, 1.25]) + cen)
            pf.append(ifc + k * len(iv))
            pc.append(np.repeat([col], len(iv), axis=0))
        self.pods = make_mesh("pods", np.vstack(pv), np.vstack(pf), np.vstack(pc))
        self.algae = self.make_algae(rng_for(seed, 4))

    def root(self, rng, ctrl, r0, pods, braid=True):
        path = catmull(ctrl, 0.08)
        n = len(path)
        radii = np.linspace(r0, r0 * 0.45, n)
        if braid and r0 > 0.035:
            # two strands twisting around each other: a "twisted" root
            u, v = perp_frame(path)
            s = np.cumsum(np.r_[0, np.linalg.norm(np.diff(path, axis=0), axis=1)])
            turns = rng.uniform(0.7, 1.3)
            ph0 = rng.uniform(0, TAU)
            for k in (0, 1):
                a = TAU * turns * s + ph0 + k * math.pi
                off = (np.cos(a)[:, None] * u + np.sin(a)[:, None] * v) * radii[:, None] * 0.55
                add_spline(self.bark, path + off, radii * 0.62)
        else:
            add_spline(self.bark, path, radii)
        # glowing pods near the waterline
        for j in range(n):
            z = path[j, 2]
            if 0.02 < z < 1.3 and rng.random() < 0.035:
                tint = rng.choice([0, 1, 2], p=[0.5, 0.3, 0.2])
                col = [(0.1, 1.0, 0.75), (0.95, 0.25, 0.85), (0.35, 0.55, 1.0)][tint]
                for _ in range(int(rng.integers(1, 4))):
                    pods.append((path[j] + rng.normal(0, radii[j] * 1.2, 3),
                                 rng.uniform(0.018, 0.04), col))

    def tree(self, rng, tx, ty, lv, lf, lc, pods):
        base = rng.uniform(1.6, 2.6)          # where the trunk leaves its roots
        top = rng.uniform(5.5, 8.5)
        lean = rng.normal(0, 0.25, 2)
        trunk = [np.array([tx, ty, base * 0.55]), np.array([tx, ty, base])]
        for k in range(1, 4):
            f = k / 3
            trunk.append(np.array([tx + lean[0] * f * 2 + rng.normal(0, 0.15),
                                   ty + lean[1] * f * 2 + rng.normal(0, 0.15),
                                   base + (top - base) * f]))
        tr = rng.uniform(0.17, 0.26)
        path = catmull(trunk, 0.1)
        add_spline(self.bark, path, np.linspace(tr, tr * 0.45, len(path)))
        # prop roots: arch outward from the trunk and plunge into the water
        nroots = int(rng.integers(9, 15))
        for k in range(nroots):
            a = TAU * k / nroots + rng.normal(0, 0.25)
            d = np.array([math.cos(a), math.sin(a), 0.0])
            hs = rng.uniform(0.5, base + 0.4)
            R = rng.uniform(1.0, 2.8) * (0.6 + hs / base * 0.5)
            p0 = np.array([tx, ty, hs]) + d * tr * 0.6
            ctrl = [p0,
                    p0 + d * R * 0.35 + [0, 0, rng.uniform(0.15, 0.45)],
                    np.array([tx, ty, 0]) + d * R * 0.8 + [0, 0, hs * 0.45],
                    np.array([tx, ty, -0.45]) + d * R]
            ctrl = [c + np.r_[rng.normal(0, 0.12, 2), 0] for c in ctrl]
            self.root(rng, ctrl, rng.uniform(0.04, 0.075), pods)
        # branches and their leaf clusters
        tops = []
        for k in range(int(rng.integers(4, 7))):
            a = rng.uniform(0, TAU)
            d = np.array([math.cos(a), math.sin(a), 0.0])
            h0 = rng.uniform(top * 0.6, top)
            p0 = np.array([tx, ty, h0])
            ln = rng.uniform(1.4, 2.8)
            ctrl = [p0, p0 + d * ln * 0.5 + [0, 0, ln * 0.35], p0 + d * ln + [0, 0, ln * 0.45]]
            bp = catmull(ctrl, 0.1)
            add_spline(self.bark, bp, np.linspace(0.08, 0.025, len(bp)))
            tops.append(bp[-1])
            # aerial roots: thin strands hanging from the branches to the water
            if rng.random() < 0.6:
                for _ in range(int(rng.integers(1, 4))):
                    q = bp[int(rng.integers(len(bp) // 3, len(bp)))]
                    sway = rng.normal(0, 0.15, 2)
                    hang = [q, q + [sway[0], sway[1], -q[2] * 0.5],
                            np.array([q[0] + sway[0] * 1.5, q[1] + sway[1] * 1.5, -0.3])]
                    hp = catmull(hang, 0.15)
                    add_spline(self.aerial, hp, np.full(len(hp), rng.uniform(0.008, 0.016)))
        tops.append(np.array([tx, ty, top + 0.3]))
        # leaves: small glossy blades clustered into a canopy around the tips
        for c in tops:
            nl = int(rng.integers(700, 1100))
            cr = rng.uniform(0.9, 1.6)
            pos = c + rng.normal(0, 1, (nl, 3)) * [cr, cr, cr * 0.4] * rng.uniform(0.3, 1.0, (nl, 1))
            self.leaf_batch(rng, pos, lv, lf, lc)

    def leaf_batch(self, rng, pos, lv, lf, lc):
        n = len(pos)
        size = rng.uniform(0.07, 0.13, n)
        yaw = rng.uniform(0, TAU, n)
        tilt = rng.normal(0, 0.5, n)
        fwd = np.stack([np.cos(yaw) * np.cos(tilt), np.sin(yaw) * np.cos(tilt), np.sin(tilt)], 1)
        side = np.stack([-np.sin(yaw), np.cos(yaw), np.zeros(n)], 1)
        s = size[:, None]
        quad = [pos - fwd * s, pos - side * s * 0.38, pos + fwd * s, pos + side * s * 0.38]
        off = sum(len(v) for v in lv)
        lv.append(np.stack(quad, 1).reshape(-1, 3))
        idx = off + np.arange(n)[:, None] * 4
        lf.append(np.hstack([idx, idx + 1, idx + 2, idx + 3]))
        g = rng.uniform(0.6, 1.0, n)[:, None]
        base = np.array([0.010, 0.028, 0.012])
        lc.append(np.repeat(base * g * rng.uniform(0.8, 1.2, (n, 3)), 4, axis=0))

    def make_algae(self, rng):
        """Patches of luminous algae floating on the water."""
        v, f, c = [], [], []
        disc = np.array([[math.cos(a), math.sin(a), 0] for a in np.linspace(0, TAU, 7)[:-1]])
        k = 0
        for _ in range(40):
            cx = rng.uniform(-HALF_W, HALF_W)
            cy = rng.uniform(0, L)
            if abs(cx) < CHANNEL + 0.3 and rng.random() < 0.6:
                cx = math.copysign(CHANNEL + rng.uniform(0.3, 3), cx)
            col = [(0.15, 1.0, 0.8), (0.4, 0.5, 1.0), (0.9, 0.3, 1.0)][int(rng.integers(0, 3))]
            for _ in range(int(rng.integers(30, 90))):
                p = np.array([cx, cy, 0.004]) + np.r_[rng.normal(0, 0.7, 2), 0]
                r = rng.uniform(0.006, 0.02)
                v.append(np.vstack([p, p + disc * r]))
                f.append(np.array([[k, k + 1 + j, k + 1 + (j + 1) % 6] for j in range(6)]))
                c.append(np.repeat([np.array(col) * rng.uniform(0.5, 1.0)], 7, axis=0))
                k += 7
        return make_mesh("algae", np.vstack(v), np.vstack(f), np.vstack(c), smooth=False)


# ---------------------------------------------------------------------------
# scene
# ---------------------------------------------------------------------------

def setup_cycles(scene, samples):
    scene.render.engine = "CYCLES"
    cy = scene.cycles
    gpu = None
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        for dt in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
            try:
                prefs.compute_device_type = dt
            except TypeError:
                continue
            for refresh in ("refresh_devices", "get_devices"):
                if hasattr(prefs, refresh):
                    getattr(prefs, refresh)()
                    break
            if [d for d in prefs.devices if d.type == dt]:
                for d in prefs.devices:
                    d.use = d.type == dt
                gpu = dt
                break
    except (KeyError, AttributeError):
        pass
    cy.device = "GPU" if gpu else "CPU"
    setp(scene.render, "use_persistent_data", True)
    cy.samples = samples
    setp(cy, "use_adaptive_sampling", True)
    setp(cy, "adaptive_threshold", 0.04)
    try:
        import _cycles
        has_oidn = bool(getattr(_cycles, "with_openimagedenoise", False))
    except ImportError:
        has_oidn = False
    setp(cy, "use_denoising", has_oidn)
    if has_oidn:
        setp(cy, "denoiser", "OPENIMAGEDENOISE")
        setp(cy, "denoising_use_gpu", bool(gpu))
    for k, v in (("max_bounces", 6), ("diffuse_bounces", 2), ("glossy_bounces", 3),
                 ("transmission_bounces", 2), ("transparent_max_bounces", 8),
                 ("volume_bounces", 0), ("caustics_reflective", False),
                 ("caustics_refractive", False), ("blur_glossy", 0.5),
                 ("sample_clamp_indirect", 4.0), ("volume_step_rate", 3.0),
                 ("volume_max_steps", 160)):
        setp(cy, k, v)
    return gpu or "CPU"


class World:
    def __init__(self, args):
        self.args = args
        self.dur = args.loop or 20.0
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = self.scene = bpy.context.scene
        scene.render.resolution_x = args.width
        scene.render.resolution_y = args.height
        scene.render.resolution_percentage = 100
        self.engine = setup_cycles(scene, args.samples)
        vs = scene.view_settings
        for vt in ("AgX", "Filmic"):
            if setp(vs, "view_transform", vt):
                break
        for look in ("AgX - Medium High Contrast", "Medium High Contrast"):
            if setp(vs, "look", look):
                break
        vs.exposure = 1.3
        setup_world(scene)

        tile = Tile(args.seed)
        self.bark_mat, self.pulse = mat_bark(6.0)
        aerial_mat = self.bark_mat
        leaf_mat = mat_leaf()
        pod_mat = mat_glow_attr("pods", 5.0)
        algae_mat = mat_glow_attr("algae", 3.0, translucent=False)
        tile.bark.materials.append(self.bark_mat)
        tile.aerial.materials.append(aerial_mat)
        tile.leaves.materials.append(leaf_mat)
        tile.pods.materials.append(pod_mat)
        tile.algae.materials.append(algae_mat)
        for k in COPIES:
            for data in (tile.bark, tile.aerial, tile.leaves, tile.pods, tile.algae):
                ob = bpy.data.objects.new(f"{data.name}_{k}", data)
                ob.location = (0, -k * L, 0)
                scene.collection.objects.link(ob)

        # water and mist span every tile
        span = L * (len(COPIES) + 1)
        y0 = L * 1.5 - span / 2 - L * (len(COPIES) - 2)
        wv = np.array([[-60, 0, 0], [60, 0, 0], [60, 0, 0], [-60, 0, 0]], float)
        wv[:, 1] = [L * 1.5, L * 1.5, -span, -span]
        water = bpy.data.objects.new("water", make_mesh("water", wv, [(0, 1, 2, 3)], smooth=False))
        self.water_mat, self.water_drift = mat_water()
        water.data.materials.append(self.water_mat)
        scene.collection.objects.link(water)
        self.water = water
        del y0
        bv = []
        for z in (-0.05, 4.0):
            for x, y in ((-30, L * 1.5), (30, L * 1.5), (30, -span), (-30, -span)):
                bv.append((x, y, z))
        box = make_mesh("mistbox", bv, [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2),
                                        (2, 6, 7, 3), (3, 7, 4, 0)], smooth=False)
        mist = bpy.data.objects.new("mist", box)
        self.mist_mat, self.mist_drift = mat_mist(0.22)
        box.materials.append(self.mist_mat)
        scene.collection.objects.link(mist)
        self.mist = mist

        # moonlight: a faint cool light from high behind the left bank
        sun = bpy.data.lights.new("moon", "SUN")
        sun.energy = 1.2
        sun.color = (0.62, 0.70, 1.0)
        setp(sun, "angle", math.radians(0.6))
        so = bpy.data.objects.new("moon", sun)
        so.rotation_euler = (math.radians(55), 0, math.radians(-150))
        scene.collection.objects.link(so)

        self.make_creatures(args.seed)

        cam = bpy.data.cameras.new("cam")
        cam.lens = 26
        cam.clip_start = 0.05
        cam.clip_end = 90    # within the tile copies at every moment: exact loop
        cam.dof.use_dof = True
        cam.dof.focus_distance = 6.5
        cam.dof.aperture_fstop = 2.2
        cam.dof.aperture_blades = 0
        setp(cam.dof, "aperture_ratio", 1.6)     # anamorphic: oval bokeh
        self.cam = bpy.data.objects.new("cam", cam)
        self.cam.rotation_mode = "XYZ"
        scene.collection.objects.link(self.cam)
        scene.camera = self.cam

    def make_creatures(self, seed):
        rng = rng_for(seed, 5)
        scene = self.scene
        # jellyfish-like floaters: a glowing bell trailing glowing tentacles
        self.jellies = []
        cols = [(0.95, 0.25, 0.9), (0.2, 0.9, 1.0), (0.55, 0.35, 1.0), (0.3, 1.0, 0.6)]
        bell_v, bell_f = [], []
        rings, segs = 7, 20
        for i in range(rings + 1):
            th = (math.pi / 2) * i / rings
            for j in range(segs):
                a = TAU * j / segs
                rr = math.sin(th) * (1 + 0.06 * math.cos(8 * a))
                bell_v.append((rr * math.cos(a), rr * math.sin(a), math.cos(th) * 0.75))
        for i in range(rings):
            for j in range(segs):
                a, b = i * segs + j, i * segs + (j + 1) % segs
                bell_f.append((a, b, b + segs, a + segs))
        self.bell_mesh = make_mesh("bell", bell_v, bell_f)
        self.bell_mesh.materials.append(None)       # one slot, filled per object
        self.jelly_data = []
        for i in range(5):
            col = cols[i % len(cols)]
            bell_mat = mat_jelly(col, 4.0)
            tent = bpy.data.curves.new(f"tent{i}", "CURVE")
            tent.dimensions = "3D"
            tent.bevel_depth = 1.0
            tent.bevel_resolution = 1
            tent.materials.append(mat_emit(f"tent{i}", col, 2.0))
            for k in range(9):
                a = TAU * k / 9
                ln = rng.uniform(2.0, 4.5)
                z = np.linspace(0, ln, 28)
                pts = np.c_[0.8 * math.cos(a) * (1 + 0.25 * z / ln) + 0.3 * np.sin(z * 1.7 + k) * z / ln,
                            0.8 * math.sin(a) * (1 + 0.25 * z / ln) + 0.3 * np.cos(z * 1.3 + k) * z / ln, -z]
                add_spline(tent, pts, np.linspace(0.035, 0.012, len(pts)))
            x = rng.choice([-1, 1]) * rng.uniform(0.8, 6.0)
            y = rng.uniform(0, L)
            z = rng.uniform(1.0, 3.2)
            size = rng.uniform(0.16, 0.28)
            self.jelly_data.append((np.array([x, y, z]), size, rng.uniform(0, TAU),
                                    int(rng.integers(1, 3)), bell_mat, tent))
        for k in COPIES:
            for i, (p, size, ph, f, bell_mat, tent) in enumerate(self.jelly_data):
                root = bpy.data.objects.new(f"jelly_{k}_{i}", None)
                bell = bpy.data.objects.new(f"bell_{k}_{i}", self.bell_mesh)
                bell.material_slots[0].link = "OBJECT"
                bell.material_slots[0].material = bell_mat
                ten = bpy.data.objects.new(f"tent_{k}_{i}", tent)
                for ob in (root, bell, ten):
                    scene.collection.objects.link(ob)
                bell.parent = root
                ten.parent = root
                root.scale = (size, size, size)
                self.jellies.append((root, k, i))
        # fireflies: one mesh of tiny glowing beads, moved every frame
        n = 70
        self.ff_base = np.c_[rng.uniform(-HALF_W, HALF_W, n), rng.uniform(0, L, n),
                             rng.uniform(0.3, 3.5, n)]
        self.ff_r = rng.uniform(0.2, 0.8, (n, 3))
        self.ff_f = rng.integers(1, 4, (n, 3))
        self.ff_ph = rng.uniform(0, TAU, (n, 4))
        iv, ifc = ico()
        self.ff_unit = iv
        verts = np.zeros((n * len(iv), 3))
        faces = np.vstack([ifc + k * len(iv) for k in range(n)])
        col = np.repeat(rng.choice(np.array([(1.0, 0.85, 0.35), (0.5, 1.0, 0.4),
                                             (0.4, 0.9, 1.0)]), n), len(iv), axis=0)
        self.ff_mesh = make_mesh("fireflies", verts, faces, col)
        self.ff_mesh.materials.append(mat_glow_attr("firefly", 40.0, translucent=False))
        for k in COPIES:
            ob = bpy.data.objects.new(f"fireflies_{k}", self.ff_mesh)
            ob.location = (0, -k * L, 0)
            scene.collection.objects.link(ob)

    def update(self, t):
        ph = TAU * (t / self.dur)
        y = -L * (t / self.dur)
        cx = 0.7 * math.sin(ph)
        cz = 1.25 + 0.12 * math.sin(2 * ph + 0.6)
        self.cam.location = (cx, y, cz)
        # water and mist travel with the camera; their textures are pinned
        # to the world (and repeat every tile), so the move is invisible and
        # their far edge stays the same distance away at every moment
        self.water.location.y = y
        self.mist.location.y = y
        yaw = 0.10 * math.sin(ph + 0.9)
        self.cam.rotation_euler = (math.radians(86) + 0.02 * math.sin(3 * ph),
                                   0.012 * math.sin(2 * ph + 1.3),
                                   math.pi + yaw)
        # textures drift on small circles: back where they started each loop
        for (dx, dy), r, k in ((self.water_drift, 0.9, 1), (self.mist_drift, 2.5, 1)):
            dx.outputs[0].default_value = r * math.cos(k * ph)
            dy.outputs[0].default_value = r * math.sin(k * ph)
        self.pulse.outputs[0].default_value = 1.0 + 0.12 * math.sin(2 * ph)
        for root, k, i in self.jellies:
            p, size, jp, f, _, _ = self.jelly_data[i]
            root.location = (p[0] + 0.25 * math.sin(f * ph + jp),
                             p[1] - k * L + 0.3 * math.cos(f * ph + jp),
                             p[2] + 0.18 * math.sin(2 * f * ph + jp))
            pulse = 1.0 + 0.08 * math.sin(4 * ph + jp)
            root.scale = (size * pulse, size * pulse, size / pulse)
            root.rotation_euler = (0.15 * math.sin(f * ph + jp), 0.15 * math.cos(f * ph + jp), jp)
        pos = self.ff_base + self.ff_r * np.sin(self.ff_f * ph + self.ff_ph[:, :3])
        rad = 0.010 * (0.55 + 0.45 * np.sin(3 * ph + self.ff_ph[:, 3]))
        verts = (self.ff_unit[None] * rad[:, None, None] + pos[:, None, :]).reshape(-1, 3)
        self.ff_mesh.vertices.foreach_set("co", verts.ravel())
        self.ff_mesh.update()

    def render_to(self, path):
        tmp = path + (".part.jpg" if path.endswith(".jpg") else ".part.png")
        self.scene.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        os.replace(tmp, path)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--start", type=int, default=0)
    ap.add_argument("--end", type=int, default=1)
    ap.add_argument("--outdir", default="frames")
    ap.add_argument("--still", type=float, default=None)
    ap.add_argument("--out", default="still.png")
    ap.add_argument("--width", type=int, default=1920)
    ap.add_argument("--height", type=int, default=1080)
    ap.add_argument("--fps", type=float, default=24.0)
    ap.add_argument("--samples", type=int, default=64)
    ap.add_argument("--engine", choices=["cycles"], default="cycles")
    ap.add_argument("--style", default=None)
    ap.add_argument("--loop", type=float, default=20.0, metavar="SECONDS")
    args = ap.parse_args(argv)

    world = World(args)
    print(f"BLENDER {bpy.app.version_string} ENGINE {world.engine}", flush=True)
    img = world.scene.render.image_settings
    if args.still is not None:
        img.file_format = "PNG"
        world.update(args.still)
        world.render_to(os.path.abspath(args.out))
        print("STILL", os.path.abspath(args.out), flush=True)
        return
    img.file_format = "JPEG"
    setp(img, "quality", 95)
    os.makedirs(args.outdir, exist_ok=True)
    for f in range(args.start, args.end):
        path = os.path.abspath(os.path.join(args.outdir, f"f_{f:07d}.jpg"))
        if os.path.exists(path) and os.path.getsize(path) > 0:
            continue
        t0 = time.time()
        world.update(f / args.fps)
        world.render_to(path)
        print(f"FRAME {f} {time.time() - t0:.2f}", flush=True)


if __name__ == "__main__":
    main()
