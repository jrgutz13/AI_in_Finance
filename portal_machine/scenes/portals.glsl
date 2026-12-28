// Portals Compilation: one endless tunnel made of 60 very different portals.
// Every portal owns a stretch of the tunnel, one minute long. The next one
// already hangs in the dark centre ahead, grows as you approach, and you fly
// into it while the last one slides past the edges of the frame: no cuts and
// no crossfades, and the last portal leads back into the first.
//
// A portal is an entry in portal() plus a variation on one of eight families
// (look for its number):
//   GAS      marched volume of glowing gas (as in the Living Wormhole)
//   GATES    glowing line art and glass hanging across the tunnel
//   DISKS    rings of plasma, fire, ice around a dark centre
//   STRANDS  glowing threads, filaments and wire frames in 3D
//   HANGING  vines, tendrils, kelp, streams of light
//   SOLIDS   architecture, crystals, metal, glass, with real reflections
//   WALLS    a patterned tunnel wall
//   POINTS   swarms of stars and plankton
//
// The renderer compiles one small program per minute of video: PREV, CUR and
// NEXT are the numbers of the portals in view (0 = none), see portals.py.
// Outputs linear HDR light (see the lens pass in renderer.py).
// Everything is a function of the place in the current portal, or a wave that
// completes whole cycles per loop (see clk), so the loop is exact.
// Flash safety: things soften as they rush past the camera (calmL, calmC).

#ifndef CUR
#define COUNT 60
#define PREV 0
#define CUR 16
#define NEXT 17
#endif

uniform sampler3D u_noise3d;     // tileable: R cloud, G filaments, B broad, A cloud 2
uniform float u_loop;            // seconds until the video repeats exactly
uniform float u_s0;              // which stretch of the tunnel the camera is in

const float PORTALS = float(COUNT);
const float FAR   = 38.0;
const float GRID  = 31.27;       // 1 / log(1.0325): depth steps per e-fold
const float OV    = 2.2;         // neighbouring portals overlap this far
const int GAS = 0, GATES = 1, DISKS = 2, STRANDS = 3, HANGING = 4, SOLIDS = 5, WALLS = 6, POINTS = 7;

float powr(float x, float y) { return pow(max(x, 0.0), y); }   // safe from rounding below zero
float T, Tp;                     // scene time, loop length in scene time
float SEC;                       // length of one portal along the tunnel
const float SPEED = 0.75;        // units per second (the tunnel is ~1 unit in radius)
float zc, ign, pix;              // camera position, dither, size of a pixel at distance 1
vec2 pc, rd;                     // camera offset, ray: (pc + rd * d, zc + d)
float len;

float clk(float kz, float w, float unit) {
    float x = Tp * (SPEED * kz + w);
    w += (floor(x / unit + 0.5) * unit - x) / Tp;
    return mod(T * w, unit);
}
float wave(float w) { return sin(clk(0.0, w, TAU)); }

vec4 cPath;
vec2 path(float z) {
    vec4 a = sin(z * vec4(0.083, 0.041, 0.067, 0.029) + vec4(0.0, 1.3, 2.1, 0.4) + cPath);
    return u_p1 * vec2(1.7 * a.x + a.y, 1.2 * a.z + 0.8 * a.w);
}

// ------------------------------------------------------------------ portals
struct Portal {
    int family;
    vec3 a, b, c;                // main color, second color, accent (light)
    vec3 sky;                    // tint of the nebula outside
};
Portal portal(int id) {
    if (id == 1) return Portal(GAS, vec3(0.10, 0.10, 0.95), vec3(0.50, 0.06, 0.95), vec3(0.55, 0.45, 1.00), vec3(0.14, 0.10, 0.45));
    if (id == 2) return Portal(DISKS, vec3(1.00, 0.52, 0.12), vec3(1.00, 0.75, 0.35), vec3(1.00, 0.92, 0.75), vec3(0.10, 0.05, 0.02));
    if (id == 3) return Portal(DISKS, vec3(0.03, 0.80, 0.40), vec3(0.05, 0.70, 0.95), vec3(0.70, 1.00, 0.92), vec3(0.01, 0.09, 0.10));
    if (id == 4) return Portal(WALLS, vec3(0.25, 0.70, 1.00), vec3(0.70, 0.45, 1.00), vec3(0.90, 0.95, 1.00), vec3(0.02, 0.02, 0.06));
    if (id == 5) return Portal(GAS, vec3(0.90, 0.06, 0.18), vec3(0.95, 0.08, 0.62), vec3(1.00, 0.82, 0.55), vec3(0.32, 0.03, 0.14));
    if (id == 6) return Portal(DISKS, vec3(0.12, 0.40, 1.00), vec3(0.75, 0.82, 0.95), vec3(0.85, 0.93, 1.00), vec3(0.03, 0.05, 0.18));
    if (id == 7) return Portal(WALLS, vec3(0.35, 0.12, 1.00), vec3(0.65, 0.25, 1.00), vec3(0.75, 0.60, 1.00), vec3(0.07, 0.03, 0.20));
    if (id == 8) return Portal(GAS, vec3(0.02, 0.60, 0.66), vec3(0.30, 0.66, 0.82), vec3(1.00, 0.90, 0.88), vec3(0.03, 0.16, 0.19));
    if (id == 9) return Portal(DISKS, vec3(1.00, 0.32, 0.07), vec3(1.00, 0.55, 0.20), vec3(1.00, 0.80, 0.55), vec3(0.05, 0.02, 0.01));
    if (id == 10) return Portal(SOLIDS, vec3(0.80, 0.86, 0.95), vec3(0.40, 0.45, 0.60), vec3(0.95, 0.97, 1.00), vec3(0.34, 0.16, 0.46));
    if (id == 11) return Portal(STRANDS, vec3(0.05, 0.65, 0.95), vec3(0.35, 0.25, 1.00), vec3(0.60, 1.00, 0.95), vec3(0.01, 0.08, 0.20));
    if (id == 12) return Portal(POINTS, vec3(1.00, 0.62, 0.20), vec3(1.00, 0.82, 0.50), vec3(1.00, 0.95, 0.85), vec3(0.16, 0.08, 0.03));
    if (id == 13) return Portal(DISKS, vec3(0.60, 0.80, 1.00), vec3(1.00, 0.65, 0.85), vec3(0.90, 1.00, 0.98), vec3(0.12, 0.14, 0.26));
    if (id == 14) return Portal(STRANDS, vec3(0.05, 0.85, 0.85), vec3(0.05, 0.45, 0.95), vec3(0.70, 1.00, 1.00), vec3(0.01, 0.08, 0.13));
    if (id == 15) return Portal(STRANDS, vec3(1.00, 0.50, 0.10), vec3(0.06, 0.24, 1.00), vec3(0.75, 0.85, 1.00), vec3(0.05, 0.09, 0.26));
    if (id == 16) return Portal(GATES, vec3(1.00, 0.52, 0.12), vec3(1.00, 0.72, 0.32), vec3(1.00, 0.86, 0.60), vec3(0.16, 0.07, 0.22));
    if (id == 17) return Portal(GATES, vec3(0.10, 0.75, 1.00), vec3(0.50, 0.22, 1.00), vec3(0.70, 0.95, 1.00), vec3(0.05, 0.10, 0.26));
    if (id == 18) return Portal(GATES, vec3(1.00, 0.16, 0.42), vec3(1.00, 0.55, 0.20), vec3(1.00, 0.80, 0.55), vec3(0.10, 0.02, 0.08));
    if (id == 19) return Portal(GATES, vec3(0.55, 0.72, 1.00), vec3(0.85, 0.90, 1.00), vec3(1.00, 0.95, 0.90), vec3(0.06, 0.08, 0.20));
    if (id == 20) return Portal(STRANDS, vec3(0.05, 1.00, 0.42), vec3(0.02, 0.55, 0.35), vec3(0.60, 1.00, 0.75), vec3(0.02, 0.10, 0.09));
    if (id == 21) return Portal(STRANDS, vec3(1.00, 0.58, 0.16), vec3(1.00, 0.36, 0.08), vec3(1.00, 0.85, 0.55), vec3(0.07, 0.05, 0.18));
    if (id == 22) return Portal(GATES, vec3(1.00, 0.50, 0.14), vec3(0.20, 0.18, 1.00), vec3(1.00, 0.78, 0.45), vec3(0.07, 0.06, 0.30));
    if (id == 23) return Portal(GATES, vec3(0.04, 0.85, 0.72), vec3(0.04, 0.50, 0.70), vec3(0.55, 1.00, 0.92), vec3(0.02, 0.12, 0.14));
    if (id == 24) return Portal(GATES, vec3(0.70, 0.78, 0.92), vec3(0.88, 0.90, 1.00), vec3(1.00, 1.00, 1.00), vec3(0.10, 0.06, 0.18));
    if (id == 25) return Portal(STRANDS, vec3(0.18, 0.35, 1.00), vec3(1.00, 0.35, 0.12), vec3(0.80, 0.85, 1.00), vec3(0.05, 0.05, 0.20));
    if (id == 26) return Portal(SOLIDS, vec3(1.00, 0.62, 0.18), vec3(0.60, 0.25, 0.05), vec3(1.00, 0.80, 0.42), vec3(0.22, 0.11, 0.04));
    if (id == 27) return Portal(WALLS, vec3(0.90, 0.95, 1.00), vec3(0.60, 0.60, 0.70), vec3(1.00, 1.00, 1.00), vec3(0.08, 0.05, 0.16));
    if (id == 28) return Portal(STRANDS, vec3(0.60, 0.28, 1.00), vec3(0.95, 0.45, 1.00), vec3(0.90, 0.85, 1.00), vec3(0.20, 0.05, 0.42));
    if (id == 29) return Portal(GATES, vec3(1.00, 0.30, 0.55), vec3(1.00, 0.70, 0.55), vec3(1.00, 0.88, 0.70), vec3(0.14, 0.04, 0.14));
    if (id == 30) return Portal(WALLS, vec3(1.00, 0.60, 0.16), vec3(1.00, 0.78, 0.36), vec3(1.00, 0.90, 0.65), vec3(0.03, 0.02, 0.01));
    if (id == 31) return Portal(SOLIDS, vec3(1.00, 0.32, 0.30), vec3(0.10, 0.80, 0.85), vec3(1.00, 0.70, 0.45), vec3(0.02, 0.08, 0.16));
    if (id == 32) return Portal(SOLIDS, vec3(0.50, 0.16, 1.00), vec3(0.85, 0.35, 1.00), vec3(0.90, 0.70, 1.00), vec3(0.20, 0.08, 0.38));
    if (id == 33) return Portal(GAS, vec3(0.04, 0.65, 0.90), vec3(0.95, 0.10, 0.70), vec3(0.55, 0.90, 1.00), vec3(0.08, 0.03, 0.16));
    if (id == 34) return Portal(HANGING, vec3(1.00, 0.35, 0.75), vec3(0.30, 0.45, 1.00), vec3(1.00, 0.80, 0.95), vec3(0.06, 0.04, 0.22));
    if (id == 35) return Portal(HANGING, vec3(0.04, 0.80, 0.34), vec3(0.45, 0.95, 0.22), vec3(1.00, 0.70, 0.25), vec3(0.04, 0.17, 0.20));
    if (id == 36) return Portal(WALLS, vec3(1.00, 0.85, 0.90), vec3(0.70, 0.95, 0.95), vec3(1.00, 0.97, 0.92), vec3(0.05, 0.05, 0.12));
    if (id == 37) return Portal(POINTS, vec3(0.05, 0.75, 1.00), vec3(0.10, 1.00, 0.70), vec3(0.70, 1.00, 1.00), vec3(0.01, 0.06, 0.18));
    if (id == 38) return Portal(GATES, vec3(0.25, 0.85, 0.85), vec3(1.00, 0.50, 0.62), vec3(0.95, 1.00, 1.00), vec3(0.05, 0.07, 0.18));
    if (id == 39) return Portal(HANGING, vec3(0.05, 0.60, 1.00), vec3(0.75, 0.20, 1.00), vec3(0.40, 1.00, 0.85), vec3(0.01, 0.08, 0.26));
    if (id == 40) return Portal(SOLIDS, vec3(1.00, 0.45, 0.08), vec3(0.40, 0.20, 0.08), vec3(1.00, 0.70, 0.28), vec3(0.08, 0.07, 0.16));
    if (id == 41) return Portal(STRANDS, vec3(0.55, 0.15, 0.95), vec3(0.20, 0.80, 0.70), vec3(0.75, 1.00, 0.40), vec3(0.07, 0.02, 0.18));
    if (id == 42) return Portal(SOLIDS, vec3(0.20, 0.95, 0.30), vec3(0.10, 0.50, 0.20), vec3(0.75, 1.00, 0.50), vec3(0.08, 0.06, 0.36));
    if (id == 43) return Portal(WALLS, vec3(0.04, 0.75, 0.80), vec3(0.50, 0.20, 1.00), vec3(0.75, 1.00, 1.00), vec3(0.03, 0.05, 0.14));
    if (id == 44) return Portal(HANGING, vec3(0.10, 0.75, 0.45), vec3(0.85, 0.70, 0.20), vec3(0.65, 1.00, 0.80), vec3(0.01, 0.08, 0.11));
    if (id == 45) return Portal(GATES, vec3(0.60, 0.82, 1.00), vec3(0.90, 0.96, 1.00), vec3(1.00, 1.00, 1.00), vec3(0.06, 0.12, 0.28));
    if (id == 46) return Portal(SOLIDS, vec3(1.00, 0.70, 0.30), vec3(0.85, 0.85, 0.90), vec3(1.00, 0.85, 0.55), vec3(0.05, 0.05, 0.13));
    if (id == 47) return Portal(GATES, vec3(0.90, 0.20, 0.25), vec3(0.15, 0.30, 1.00), vec3(1.00, 0.85, 0.55), vec3(0.05, 0.03, 0.12));
    if (id == 48) return Portal(SOLIDS, vec3(0.04, 0.70, 0.75), vec3(0.10, 0.35, 0.95), vec3(0.45, 1.00, 0.95), vec3(0.03, 0.27, 0.34));
    if (id == 49) return Portal(SOLIDS, vec3(1.00, 0.62, 0.18), vec3(1.00, 0.45, 0.10), vec3(1.00, 0.85, 0.50), vec3(0.20, 0.12, 0.10));
    if (id == 50) return Portal(SOLIDS, vec3(0.55, 0.15, 1.00), vec3(0.30, 0.10, 0.70), vec3(0.85, 0.60, 1.00), vec3(0.20, 0.06, 0.42));
    if (id == 51) return Portal(SOLIDS, vec3(1.00, 0.50, 0.16), vec3(1.00, 0.30, 0.12), vec3(1.00, 0.80, 0.50), vec3(0.05, 0.04, 0.14));
    if (id == 52) return Portal(STRANDS, vec3(0.05, 0.90, 0.50), vec3(0.95, 0.15, 0.70), vec3(0.25, 0.20, 1.00), vec3(0.03, 0.04, 0.12));
    if (id == 53) return Portal(SOLIDS, vec3(0.35, 0.70, 1.00), vec3(1.00, 0.75, 0.45), vec3(0.95, 0.97, 1.00), vec3(0.10, 0.12, 0.34));
    if (id == 54) return Portal(SOLIDS, vec3(1.00, 0.20, 0.70), vec3(0.10, 0.75, 1.00), vec3(0.95, 0.95, 1.00), vec3(0.26, 0.10, 0.34));
    if (id == 55) return Portal(GAS, vec3(1.00, 0.45, 0.12), vec3(0.50, 0.15, 0.95), vec3(1.00, 0.75, 0.45), vec3(0.10, 0.05, 0.20));
    if (id == 56) return Portal(SOLIDS, vec3(0.10, 0.75, 1.00), vec3(0.40, 0.42, 0.48), vec3(0.65, 0.95, 1.00), vec3(0.05, 0.10, 0.24));
    if (id == 57) return Portal(SOLIDS, vec3(0.60, 0.75, 1.00), vec3(1.00, 0.60, 0.80), vec3(1.00, 1.00, 1.00), vec3(0.26, 0.14, 0.42));
    if (id == 58) return Portal(HANGING, vec3(0.45, 0.75, 1.00), vec3(0.85, 0.92, 1.00), vec3(1.00, 1.00, 1.00), vec3(0.02, 0.04, 0.13));
    if (id == 59) return Portal(DISKS, vec3(1.00, 0.62, 0.20), vec3(1.00, 0.80, 0.42), vec3(1.00, 0.92, 0.70), vec3(0.05, 0.05, 0.13));
    if (id == 60) return Portal(GAS, vec3(1.00, 0.46, 0.12), vec3(1.00, 0.72, 0.36), vec3(1.00, 0.84, 0.58), vec3(0.13, 0.06, 0.03));
    return Portal(GAS, vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));
}

// presence of a portal at local depth zl: rises over its first units, falls
// over its last ones, overlapping its neighbours
// new portals come out of the darkness far ahead instead of popping in
float dawn(float d) { return smoothstep(FAR, FAR - 11.0, d); }
float present(float zl) {
    return smoothstep(-OV, OV, zl) * (1.0 - smoothstep(SEC - OV, SEC + OV, zl));
}

// ---------------------------------------------------------------- backdrop
vec3 nebula(vec2 d, vec3 tint) {
    d = rot(clk(0.0, 0.0045, TAU)) * d;
    vec4 a = textureLod(u_noise3d, vec3(d * 0.11, 0.13 + clk(0.0, 0.0004, 1.0)), 1.5);
    vec4 b = textureLod(u_noise3d, vec3(d.yx * 0.23 + 0.37, 0.61 - clk(0.0, 0.0004, 1.0)), 1.0);
    float cloud = smoothstep(0.38, 0.95, a.r * 0.65 + b.r * 0.45);
    float dust = smoothstep(0.45, 0.8, b.a);
    vec3 neb = mix(tint, tint.bgr * 0.45 + tint * 0.5, smoothstep(0.35, 0.75, a.a)) * cloud + tint * cloud * cloud * cloud * 1.2;
    return (neb * 0.9 + vec3(0.003, 0.004, 0.010)) * (1.0 - 0.7 * dust);
}
vec3 stars(vec2 d) {
    d = rot(clk(0.0, 0.0045, TAU)) * d;
    vec3 col = vec3(0.0);
    for (int i = 0; i < 3; i++) {
        float s = 9.0 * powr(1.9, float(i));
        vec2 p = d * s + float(i) * 17.3, id = floor(p), f = fract(p) - 0.5;
        float h = hash21(id + float(i) * 7.0), h2 = hash21(id + 31.7);
        if (h < 0.84) continue;
        vec2 o = (vec2(h2, fract(h2 * 57.3)) - 0.5) * 0.5;
        float rad = 0.05 + 0.07 * fract(h * 91.7), r = length(f - o);
        float disc = smoothstep(rad, rad * 0.55, r) * 0.8 + exp(-r * r / (rad * rad * 1.6)) * 0.4;
        vec3 tint = mix(vec3(0.65, 0.78, 1.0), vec3(1.0, 0.80, 0.58), fract(h2 * 7.7));
        col += tint * disc * (powr(fract(h * 13.1), 5.0) * 3.2 + 0.12)
             * (0.85 + 0.15 * sin(clk(0.0, 0.5 + h2, TAU) + h * 40.0));
    }
    return col;
}

// ---------------------------------------------------------------- toolbox
// a glowing line of half-width w seen at distance dist from its centre, at
// depth d: hot core, tight halo, wide halo (never thinner than a pixel)
vec3 neon(float dist, float w, float d, vec3 col) {
    float px = pix * d, ww = max(w, 0.75 * px);
    float core = smoothstep(ww + px, ww - px, dist) * (w / ww);
    float halo = exp(-dist / (w * 1.6 + px)) * 1.1 + w / (w + dist * 3.0) * exp(-dist * 3.2) * 0.55;
    return mix(col, vec3(1.0, 0.95, 0.88), 0.25) * core * 2.3 + col * halo * 0.9 * min(1.0, w / px + 0.35);
}
// glow of a thread, to be added up along the ray
float glo(float dist, float w0, float wmin) { float w = max(w0, wmin); return w0 / (dist * dist + w * w); }
float seg(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
vec2 fold(vec2 p, float n) {                    // mirror into one of n wedges, along +x
    float s = TAU / n, a = abs(mod(atan(p.y, p.x) + 0.5 * s, s) - 0.5 * s);
    return length(p) * vec2(cos(a), sin(a));
}
float ngon(vec2 p, float n, float r) { return fold(p, n).x - r; }   // flat side towards +x
float box2(vec2 p, vec2 b) { vec2 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0); }
float box3(vec3 p, vec3 b) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0); }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
vec3 spectrum(float h) { return 0.5 + 0.5 * cos(TAU * (h + vec3(0.0, 0.33, 0.67))); }
vec3 jewel(float h) {                           // stained-glass colors
    return h < 0.25 ? vec3(0.85, 0.03, 0.07) : h < 0.45 ? vec3(0.04, 0.10, 0.95) : h < 0.60 ? vec3(1.0, 0.50, 0.04)
         : h < 0.75 ? vec3(0.02, 0.60, 0.22) : h < 0.90 ? vec3(0.42, 0.05, 0.85) : vec3(0.02, 0.55, 0.75);
}
vec4 tex(vec3 p, float lod) { return textureLod(u_noise3d, p, lod); }

// --------------------------------------------------------------------- gas
void gas(int id, Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float lat = length(rd - (path(zc + 4.0) - pc) / 4.0) + 0.16;
    float detail = 128.0 * length(vec2(lat - 0.16, 0.17));
    float n0 = max(0.0, floor(log((da + 0.656) / 0.756) * GRID));
    float d0 = 0.756 * exp(n0 / GRID) - 0.656;
    float cGas = clk(0.0, 0.0075, 2.0), cW = clk(0.0, 0.0031, 1.0), cF = clk(0.0, 0.006, 1.0);
    float t1 = clk(0.0, 0.031, TAU), t2 = clk(0.0, 0.060, TAU), t3 = clk(0.0, 0.047, TAU), t4 = clk(0.0, 0.55, TAU);
    // character of this gas: twist, stretch along the tunnel, filaments,
    // openings, body light
    float TW = 0.42, ZF = 0.085, HOT = 1.0, OPN = 0.7, BODY = 1.0, LOBE = 1.0, DEN = 1.0;
    if (id == 5)  { TW = 0.05; ZF = 0.150; HOT = 0.22; OPN = 0.95; BODY = 1.25; }
    if (id == 8)  { TW = 0.22; ZF = 0.060; HOT = 0.55; OPN = 0.45; BODY = 1.15; LOBE = 0.6; }
    if (id == 33) { TW = 0.12; ZF = 0.230; HOT = 2.60; OPN = 1.30; BODY = 0.10; LOBE = 0.7; DEN = 0.30; }
    if (id == 55) { TW = 0.00; ZF = 0.200; HOT = 0.05; OPN = 0.20; BODY = 1.5; LOBE = 0.0; }
    if (id == 60) { TW = 0.16; ZF = 0.090; HOT = 0.35; OPN = 1.00; BODY = 0.95; LOBE = 0.5; DEN = 0.55; }
    for (int i = 0; i < 62; i++) {
        float cell = 0.0325 * (d0 + 0.656), d = d0 + ign * cell, z = zc + d, zl = z - z0;
        vec2 q = pc + rd * d - path(z);
        float r = length(q) + 1e-4;
        vec2 n = q / r, n2 = vec2(n.x * n.x - n.y * n.y, 2.0 * n.x * n.y);
        vec2 n3 = vec2(n2.x * n.x - n2.y * n.y, n2.x * n.y + n2.y * n.x);
        float R = 1.12 + LOBE * (0.20 * sin(zl * 0.23 + t1) + 0.24 * dot(n2, sin(zl * 0.21 + t2 + vec2(1.57, 0.0)))
                + 0.16 * dot(n3, sin(t3 - zl * 0.16 + vec2(1.57, 0.0))));
        if (id == 8) R += 0.10 * sin(zl * 4.2 - t4 + 0.6 * dot(n, vec2(1.0, 0.4)));       // gentle waves
        float ring = 0.0;
        if (id == 55) {                                                                   // smoke rings
            float S = SEC / 13.0, u = mod(zl, S) / S - 0.5;
            ring = u * S;
            R = 1.02;
        }
        float pr = present(zl), s = r - max(R, 0.62) - (1.0 - pr) * 0.9;
        float s0 = s;
        if (id == 55) { s = 0.42 - length(vec2(r - 1.22 - (1.0 - pr) * 0.9, ring)); s = min(s, 0.6); }
        float jump = min(0.55 * (-s0 - 0.42) / lat, 0.10 * d + 0.5);
        n0 += jump > 2.0 * cell ? floor(log(1.0 + jump / (d0 + 0.656)) * GRID) : 1.0;
        float d1 = 0.756 * exp(n0 / GRID) - 0.656, dt = d1 - d0;

        float KN = SEC / 5.0, k = (floor(zl / KN) + 0.5) * KN, dk = zl - k;
        float edge = smoothstep(0.5 * KN, 0.22 * KN, abs(dk)) * pr;
        if (id == 55) { edge = pr; dk = ring; k = zl - ring; }
        vec3 em = P.c * edge / (1.0 + 1.1 * dk * dk + 1.6 * r * r) * (id == 60 ? 0.12 : id == 5 ? 0.06 : id == 55 ? 0.004 : 0.035);
        float ab = 0.006;
        if (s > -0.46 && s0 < 1.7 && pr > 0.01) {
            float lod = clamp(log2(0.6 + d * 0.16), 0.0, 3.0);
            mat2 tw = rot(zl * TW + (id == 55 ? floor(zl * 13.0 / SEC) * 1.3 : 1.1 * sin(zl * 0.13)));
            vec2 g = tw * q;
            vec3 p = vec3(g * 0.30, zl * ZF + cGas);
            vec4 w = tex(p * 0.5 + vec3(0.2, 0.7, -cW), 1.0);
            p += (w.bar - 0.5) * vec3(0.15, 0.15, 0.09);
            vec4 c0 = tex(p, lod);
            float fine = exp(-d * 0.10) * smoothstep(20.0, 14.0, d);
            vec4 f = vec4(0.5);
            if (d < 20.0) f = tex(vec3(p.xy * 3.3, p.z * 1.5 + cF), max(lod, log2(cell * detail) - 1.4));
            float c = c0.r * 0.56 + f.r * 0.44 * fine + 0.22 * (1.0 - fine);
            float open_ = smoothstep(0.60, 0.26, w.a) * OPN;
            float wall = smoothstep(-0.10, 0.62, s + (c - 0.5) * 1.15 - open_ * 0.55)
                       * (id == 55 ? 1.0 : 1.0 - smoothstep(0.55, 1.65, s + open_ * 0.5));
            float dens = wall * (0.15 + 3.0 * c * c * c) * pr * DEN, lit = 0.0, key = 0.0;
            if (dens > 0.004) {
                vec3 L = normalize(vec3(-q, k - zl) + vec3(0.0, 0.0, 1e-3));
                if (id == 55) L = normalize(vec3(n * (1.22 - r), -ring) + vec3(1e-3));    // lit from within
                vec3 Lt = vec3(tw * L.xy * 0.30, L.z * ZF);
                float ax = id == 55 ? -0.6 : dot(L.xy, n);
                float o1 = tex(p + Lt * 0.11, lod).r, o2 = tex(p + Lt * 0.32, lod + 0.7).r;
                float w1 = smoothstep(-0.10, 0.62, s + ax * 0.11 + (o1 - 0.5) * 1.15 - open_ * 0.55);
                float w2 = smoothstep(-0.10, 0.62, s + ax * 0.32 + (o2 - 0.5) * 1.15 - open_ * 0.55);
                lit = exp(-4.4 * (w1 * (0.15 + 3.0 * o1 * o1 * o1) * 0.8 + w2 * (0.15 + 3.0 * o2 * o2 * o2) * 1.3));
                key = 4.4 * edge / (1.0 + 0.42 * dk * dk + 0.5 * r * r) * (0.45 + 0.55 * smoothstep(0.3, 4.0, d));
                if (id == 55) key = 2.6 * edge * exp(-6.0 * dot(vec2(r - 1.22, ring), vec2(r - 1.22, ring))) * smoothstep(0.1, 2.6, d);
            }
            float fil = c0.g * 0.62 + f.g * 0.38 * fine + 0.10 * (1.0 - fine);
            float hot = smoothstep(0.38, 0.72, fil) * smoothstep(-0.30, 0.10, s) * exp(-max(s, 0.0) * 1.5) * pr;
            vec3 body = mix(P.a, P.b, smoothstep(0.35, 0.68, c0.a));
            if (id == 55) body = mix(P.a, P.b, mod(floor(zl * 13.0 / SEC), 2.0) * 0.75 + 0.25 * c0.a);
            float dust = smoothstep(0.50, 0.80, c0.r * 0.6 + f.a * 0.4);
            vec3 fc = id == 33 ? body * 1.2 : P.c;
            em += (dens * lit * key * (body * 3.6 + P.c * 0.30) * (1.0 - 0.80 * dust) + dens * body * 0.12 * (1.0 - 0.7 * dust)) * BODY;
            em += (mix(fc, vec3(1.0), 0.25 * hot) * hot * 3.6 + vec3(1.0) * hot * hot * hot * 3.0) * (0.30 + dens) * (0.35 + 0.30 * key) * HOT;
            ab += dens * 7.0;
        }
        em *= dawn(d); ab = max(ab * dawn(d), 1e-4);
        float st = dt * len, a = 1.0 - exp(-ab * st);
        acc += tr * em * a / ab * exp(-d * 0.030);
        hit = tr > 0.5 && tr * (1.0 - a) <= 0.5 ? d : hit;
        tr *= 1.0 - a;
        d0 = d1;
        if (tr < 0.02 || d0 > db || s0 > 1.75 && pr > 0.9) break;
    }
}

// ------------------------------------------------------------------- gates
// Metatron's Cube: 13 circles, every centre joined to every other. The
// figure is folded into one 30-degree wedge. Returns (circles, lines).
vec2 metatron(vec2 p) {
    const vec2 h = vec2(0.5, 0.8660254);
    p = fold(p, 6.0);
    vec2 A1 = vec2(1.0, 0.0), A2 = vec2(2.0, 0.0), B1 = h, B2 = h * 2.0, G1 = vec2(0.5, -h.y), G2 = vec2(1.0, -2.0 * h.y);
    float c = min(abs(length(p) - 0.5), min(abs(length(p - A1) - 0.5), abs(length(p - A2) - 0.5)));
    c = min(c, abs(length(p - B1) - 0.5));
    float l = min(seg(p, vec2(0.0), A2), min(seg(p, A1, B1), seg(p, A2, B2)));
    l = min(l, min(seg(p, B1, G1), seg(p, B2, G2)));
    l = min(l, min(seg(p, A1, vec2(-0.5, h.y)), seg(p, A2, vec2(-1.0, 2.0 * h.y))));
    return vec2(c, min(l, min(seg(p, B2, G1), seg(p, G2, B1))));
}
float triangle(vec2 p, float base, float w, float apex) {       // outline of an isosceles triangle
    p.x = abs(p.x);
    return min(seg(p, vec2(0.0, base), vec2(w, base)), seg(p, vec2(w, base), vec2(0.0, apex)));
}
// one petal along +x from r0 to r1, half-width w: signed distance (approx.)
float petal(vec2 m, float r0, float r1, float w, float sharp) {
    float u = clamp((m.x - r0) / (r1 - r0), 0.0, 1.0);
    float hw = w * powr(sin(3.14159 * powr(u, sharp)), 0.8);
    return max(abs(m.y) - hw, max(r0 - m.x, m.x - r1)) * 0.8;
}
float calmL, calmC;              // how much fine / coarse lines have calmed down

void pattern(int id, Portal P, vec2 q, float k, float d, float w, out vec3 line, out vec4 fill) {
    line = vec3(0.0); fill = vec4(0.0);
    float r = length(q), th = atan(q.y, q.x);
    float spin = clk(0.0, 0.055, TAU), dir = mod(k, 2.0) * 2.0 - 1.0, flow = clk(0.0, 1.1, TAU);
    if (id == 16) {
        vec2 m = metatron(rot(dir * spin + k * 0.12) * q / 0.74) * 0.74;
        float run = 0.62 + 0.38 * sin(r * 5.0 - flow + k * 1.9);
        line = neon(m.y, w * 0.75, d, P.a) * 0.42 * run * calmL + neon(m.x, w * 1.25, d, mix(P.a, P.b, 0.35)) * 0.70 * (0.6 + 0.4 * run) * calmC;
    } else if (id == 17) {                       // interlocking crystal mandalas
        for (int l = 0; l < 2; l++) {
            float s = l == 0 ? 1.0 : -1.0;
            vec2 m = fold(rot(s * spin + k * 0.3) * q, 12.0);
            float a = petal(m, 0.42, 1.10, 0.20, 0.8), b = petal(m, 0.95, 1.72, 0.17, 1.2);
            vec3 c = l == 0 ? P.a : P.b;
            line += neon(abs(a), w, d, c) * 0.42 * calmC + neon(abs(b), w, d, c) * 0.40 * calmC;
            line += neon(abs(m.y - 0.02), w * 0.5, d, c) * 0.16 * calmL * step(0.42, r) * step(r, 1.7);
            float face = 0.5 + 0.5 * cos(atan(m.y, m.x - 0.75) * 3.0 + k);
            fill.rgb += c * (smoothstep(0.02, -0.06, a) * (0.03 + 0.13 * face) + smoothstep(0.02, -0.06, b) * (0.02 + 0.10 * face)) * calmC;
            fill.a += 0.16 * smoothstep(0.01, -0.02, min(a, b));
        }
        line += neon(abs(r - 0.40), w, d, P.c) * 0.5 * calmC;
    } else if (id == 18) {                       // Sri Yantra
        vec2 p = rot(0.10 * wave(0.05)) * q / 0.98;
        float t = triangle(p, 0.33, 0.94, -0.98);
        t = min(t, triangle(p, -0.34, 0.94, 0.98)); t = min(t, triangle(p, 0.55, 0.62, -0.60));
        t = min(t, triangle(p, -0.57, 0.60, 0.72)); t = min(t, triangle(p, 0.72, 0.40, -0.34));
        t = min(t, triangle(p, -0.18, 0.56, 0.55)); t = min(t, triangle(p, 0.17, 0.42, -0.57));
        t = min(t, triangle(p, -0.05, 0.25, 0.33)); t = min(t, triangle(p, 0.09, 0.17, -0.18));
        float pulse = 0.7 + 0.3 * sin(r * 6.0 - flow + k);
        line = neon(t * 0.98, w * 0.8, d, mix(P.a, P.b, smoothstep(0.9, 0.1, r))) * 0.62 * pulse * calmL;
        line += neon(min(abs(r - 1.02), abs(r - 1.30)), w, d, P.b) * 0.5 * calmC;
        float l8 = petal(fold(q, 8.0), 1.02, 1.32, 0.27, 0.75), l16 = petal(fold(q, 16.0), 1.30, 1.62, 0.17, 0.75);
        line += (neon(abs(l8), w, d, P.a) + neon(abs(l16), w, d, mix(P.a, P.b, 0.5))) * 0.45 * calmC;
        fill.rgb = P.a * (smoothstep(0.0, -0.1, l8) + smoothstep(0.0, -0.1, l16)) * 0.10 * calmC;
    } else if (id == 19) {                       // Flower of Life
        vec2 p = rot(dir * spin * 0.5) * q;
        const vec2 e = vec2(0.5, 0.0), f = vec2(0.25, 0.4330127);
        float j = floor(p.y / f.y + 0.5), i0 = floor((p.x - j * 0.25) * 2.0 + 0.5), c = 9.0;
        for (int a = -1; a <= 1; a++) for (int b = -1; b <= 1; b++) {
            vec2 o = (i0 + float(a)) * e + (j + float(b)) * f;
            if (length(o) < 1.03) c = min(c, abs(length(p - o) - 0.5));
        }
        vec3 pr = mix(P.a, spectrum(th / TAU + r * 0.35 - flow / TAU), 0.42);           // prismatic
        float tw = 0.6 + 0.4 * sin(th * 3.0 + r * 4.0 - flow);
        line = neon(c, w, d, pr) * 0.60 * tw * calmC * mix(1.0, calmL, 0.5);
        line += neon(min(abs(r - 1.53), abs(r - 1.60)), w, d, P.b) * 0.5 * calmC;
        fill.rgb = pr * smoothstep(1.5, 0.2, r) * 0.018;
    } else if (id == 22) {                       // cathedral of light
        vec2 p = vec2(abs(q.x), q.y + 0.25);
        for (int i = 0; i < 3; i++) {
            float hw = 0.78 + 0.34 * float(i), R = hw * 1.9;
            float o = p.y > 0.0 ? abs(length(p - vec2(hw - R, 0.0)) - R) : (p.y > -1.3 ? abs(p.x - hw) : 9.0);
            vec3 c = mix(P.a, P.b, mod(k + float(i), 2.0) * 0.85);
            line += neon(o, w * (1.6 - 0.4 * float(i)), d, c) * 0.62 * calmC;
            fill.rgb += c * exp(-o * 5.0) * 0.10 * calmC;
        }
        // shafts of light falling through the vault
        float sh = tex(vec3(p.x * 0.32 + q.y * 0.10 + k * 0.17, q.x * 0.08, clk(0.0, 0.004, 1.0)), 0.5).r;
        fill.rgb += mix(P.a, P.b, 0.5 + 0.5 * sin(k)) * smoothstep(0.52, 0.85, sh) * exp(-r * 0.55) * 0.20 * calmC;
        float rose = min(abs(length(p - vec2(0.0, 1.05)) - 0.16), abs(ngon(p - vec2(0.0, 1.05), 8.0, 0.10)));
        line += neon(rose, w, d, P.c) * 0.4 * calmL;
    } else if (id == 23) {                       // nested hexagon stargates
        float puls = 0.65 + 0.35 * sin(clk(0.0, 0.5, TAU) - k * 0.7);
        for (int i = 0; i < 4; i++) {
            float R = 0.62 + 0.30 * float(i), s = mod(float(i) + k, 2.0) * 2.0 - 1.0;
            vec2 p = rot(s * spin + float(i) * 0.26) * q;
            float h = abs(ngon(p, 6.0, R));
            line += neon(h, w * (1.7 - 0.3 * float(i)), d, mix(P.a, P.b, float(i) / 3.0)) * 0.70 * puls * calmC;
            vec2 m = fold(rot(0.5236) * p, 6.0);
            float ch = seg(m, vec2(R * 1.155 + 0.03, 0.0), vec2(R * 1.155 - 0.05, 0.09));
            line += neon(ch, w, d, P.c) * 0.42 * calmL;
            fill.rgb += P.a * exp(-h * 9.0) * 0.09 * calmC;
        }
    } else if (id == 24) {                       // silver filigree turning to dust
        vec2 p = rot(dir * spin) * q, m = fold(p, 16.0), m8 = fold(p, 8.0);
        float f = min(abs(length(m - vec2(0.62, 0.05)) - 0.10), abs(length(m - vec2(0.86, 0.12)) - 0.075));
        f = min(f, min(abs(length(m - vec2(1.12, 0.07)) - 0.13), abs(length(m - vec2(1.12, 0.07)) - 0.06)));
        f = min(f, min(abs(petal(m8, 0.75, 1.45, 0.26, 0.9)), abs(length(m - vec2(1.46, 0.10)) - 0.12)));
        f = min(f, abs(petal(m, 1.36, 1.72, 0.12, 0.8)));
        float rim = min(abs(r - 0.46), min(abs(r - 0.76), abs(r - 1.34)));
        float ns = tex(vec3(p * 0.55, k * 0.21), 0.0).r, keep = smoothstep(-0.10, 0.10, ns - mix(1.05, 0.05, smoothstep(0.6, 6.0, d)));
        line = (neon(f, w * 0.8, d, P.a) * 0.55 * calmL + neon(rim, w, d, P.b) * 0.5 * calmC) * keep;
        vec2 g = p * 17.0, id2 = floor(g); float h = hash21(id2 + k * 7.0);
        float dd = length(fract(g) - 0.5 - (vec2(fract(h * 71.0), fract(h * 137.0)) - 0.5) * 0.6) / 17.0;
        fill.rgb = P.c * smoothstep(0.62, 1.0, h) * smoothstep(0.009 + pix * d, 0.002, dd) * (1.0 - keep) * smoothstep(1.8, 1.4, r) * step(0.42, r) * 1.6 * calmL;
    } else if (id == 29 || id == 38) {           // lotus / glass petals: overlapping, see-through
        float open_ = id == 29 ? 0.75 + 0.25 * smoothstep(9.0, 1.5, d) : 1.0;
        for (int l = 0; l < 3; l++) {
            float fl = float(l), n = id == 29 ? 8.0 + 4.0 * fl : 6.0;
            vec2 m = fold(rot(id == 29 ? fl * 0.2 + dir * spin * 0.5 : k * 2.39996 + fl * 0.35 + spin) * q, n);
            float r0 = id == 29 ? (0.44 + 0.30 * fl) * open_ : 0.50 + 0.12 * fl, r1 = r0 + (id == 29 ? 0.58 : 1.25);
            float pt = petal(m, r0, r1, id == 29 ? 0.23 : 0.52, id == 29 ? 0.85 : 0.70), in_ = smoothstep(0.012, -0.02, pt);
            float u = clamp((m.x - r0) / (r1 - r0), 0.0, 1.0);
            vec3 c = id == 29 ? mix(mix(P.b, vec3(1.0, 0.10, 0.42), u), P.c, 0.12 * fl) : mix(P.a, P.b, 0.5 + 0.5 * sin(fl * 2.0 + k * 1.3 + u * 2.0));
            float veins = powr(abs(sin(m.y / (0.10 + 0.30 * u) * 9.0)), 6.0);
            float body = id == 29 ? 0.05 + 0.30 * u * u + 0.05 * veins : 0.030 + 0.20 * exp(min(pt, 0.0) * 14.0) + 0.02 * veins;
            fill.rgb = fill.rgb * (1.0 - 0.45 * in_) + c * in_ * body * calmC;
            fill.a = max(fill.a, in_ * (id == 29 ? 0.42 : 0.16));
            line += neon(abs(pt), w * 0.9, d, mix(c, P.c, 0.4)) * (id == 29 ? 0.16 : 0.26) * calmC;
        }
        line += neon(abs(r - 0.42 * open_), w, d, P.c) * 0.35 * calmC;
    } else if (id == 45) {                       // ice flower
        vec2 p = rot(dir * spin + k * 0.5236) * q, m = fold(p, 6.0);
        float f = seg(m, vec2(0.40, 0.0), vec2(1.70, 0.0));
        for (int i = 0; i < 5; i++) {
            float x = 0.55 + 0.23 * float(i), l = 0.36 * (1.0 - 0.5 * abs(float(i) - 1.6) / 2.6);
            vec2 a = vec2(x, 0.0), b = a + l * vec2(0.5, 0.866);
            f = min(f, seg(m, a, b));
            f = min(f, seg(m, mix(a, b, 0.55), mix(a, b, 0.55) + vec2(0.10, 0.0)));
        }
        float plate = abs(ngon(rot(0.5236) * p, 6.0, 0.46)), hexo = abs(ngon(p, 6.0, 1.36));
        vec3 pr = mix(P.a, spectrum(r * 0.8 + th / TAU), 0.28);
        float tw = 0.65 + 0.35 * sin(r * 7.0 - flow + k * 2.0);
        line = neon(f, w * 0.9, d, pr) * 0.42 * tw * calmC + (neon(plate, w, d, P.b) * 0.5 + neon(hexo, w * 0.7, d, pr) * 0.25) * calmC;
        float ice = tex(vec3(p * 0.9, k * 0.3), 0.0).g;
        fill.rgb = pr * exp(-f * 16.0) * (0.05 + 0.32 * smoothstep(0.35, 0.8, ice)) * calmC;
        fill.a = 0.10 * exp(-f * 16.0);
    } else if (id == 47) {                       // stained-glass rose window
        vec2 p = rot(dir * clk(0.0, 0.033, TAU) + k * 0.2) * q;
        float a = atan(p.y, p.x) / TAU + 0.5, lead = 9.0, h = 0.0, ri = -1.0;
        float rb[5] = float[5](0.46, 0.80, 1.14, 1.48, 1.76); float nn[4] = float[4](8.0, 16.0, 16.0, 32.0);
        for (int i = 0; i < 4; i++) {
            lead = min(lead, abs(r - rb[i]));
            if (r > rb[i] && r < rb[i + 1]) {
                float u = a * nn[i] + 0.5 * mod(float(i), 2.0), fu = fract(u) - 0.5;
                lead = min(lead, (0.5 - abs(fu)) * TAU * r / nn[i]);
                float rm = 0.5 * (rb[i] + rb[i + 1]), ro = 0.125 - 0.012 * float(i);
                float c = petal(vec2(r, fu * TAU * r / nn[i]), rb[i] + 0.03, rb[i + 1] - 0.02, 0.36 * TAU * rm / nn[i], i == 0 ? 1.4 : 0.8);   // a leaf-shaped pane in each cell
                lead = min(lead, abs(c)); ri = float(i);
                h = hash11(float(i) * 3.1 + (c < 0.0 ? 11.0 : 0.0) + mod(floor(u), nn[i] / 8.0) * 5.3 + mod(k, 7.0) * 1.7 + 0.4);
            }
        }
        lead = min(lead, abs(r - 1.76));
        float glass = step(0.0, ri), lit = tex(vec3(p * 0.6, k * 0.23), 0.0).r;
        float sun = 0.55 + 0.45 * sin(a * TAU + clk(0.0, 0.25, TAU));
        float lw = 0.016 + pix * d;
        fill.rgb = jewel(h) * glass * smoothstep(lw * 0.5, lw * 1.4, lead) * (0.22 + 0.55 * lit) * (0.55 + 0.45 * sun) * 0.95 * calmC;
        fill.a = glass * 0.80 * calmC;
        line = neon(min(abs(r - 0.46), abs(r - 1.76)), w, d, P.c) * 0.5 * calmC;
    }
}
void gates(int id, Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float want = id == 47 ? 3.6 : id == 38 ? 2.0 : id == 29 ? 2.4 : id == 22 ? 1.9 : id == 23 ? 2.3 : id == 18 ? 3.4 : 2.7;
    float n = floor(SEC / want + 0.5), S = SEC / n, k0 = ceil((zc + da - z0) / S - 0.5);
    for (int i = 0; i < 24; i++) {
        float k = k0 + float(i), zl = (k + 0.5) * S, d = z0 + zl - zc;
        if (d > db || tr < 0.02) break;
        float pr = present(zl);
        if (d < 0.04 || pr < 0.01) continue;
        // gates widen away at the ends of a portal
        vec2 q = (pc + rd * d - path(z0 + zl)) / mix(1.7, 1.0, pr) / (1.0 + 0.05 * wave(0.21));
        float r = length(q), w = 0.0062 * min(1.0, d / 1.1);
        // flash safety: a gate's lines sweep over the screen ever faster as it
        // passes, so they calm down on the way: first the fine ones, then the
        // coarse, which stay as a soft outline until they leave the frame
        calmL = smoothstep(0.9, 2.6, d); calmC = 0.10 + 0.90 * smoothstep(0.5, 2.3, d);
        vec3 line; vec4 fill;
        pattern(id, P, q, k, d, w, line, fill);
        float vis = pr * smoothstep(0.04, 0.35, d) * dawn(d), fade = vis * exp(-d * (id == 47 || id == 29 || id == 38 ? 0.07 : 0.13)) * 1.25;
        // a breath of lit dust in the plane of each gate
        vec4 du = tex(vec3(q * 0.35, k * 0.137 + clk(0.0, 0.004, 1.0)), 0.5);
        if (id != 47) line += P.a * smoothstep(0.45, 0.9, du.r) * exp(-r * r * 0.45) * (id == 22 ? 0.10 : 0.13) * calmL;
        acc += tr * (line + fill.rgb) * fade;
        tr *= 1.0 - min(fill.a + 0.04 * exp(-r * r * 0.4), 1.0) * vis;
        if (tr < 0.5 && hit >= FAR) hit = d;
    }
}

// ------------------------------------------------------------------- disks
// rings in the plane of the tunnel, textured with streaming plasma
void disks(int id, Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float want = id == 2 ? 1.15 : id == 3 ? 3.2 : id == 6 ? 1.7 : id == 9 ? 5.6 : id == 13 ? 1.9 : 3.0;
    float n = floor(SEC / want + 0.5), S = SEC / n, k0 = ceil((zc + da - z0) / S - 0.5);
    float flow = clk(0.0, 0.16, TAU), tz = clk(0.0, 0.010, 1.0), rip = clk(0.0, 0.9, TAU);
    for (int i = 0; i < 40; i++) {
        float k = k0 + float(i), zl = (k + 0.5) * S, d = z0 + zl - zc;
        if (d > db || tr < 0.02) break;
        float pr = present(zl);
        if (d < 0.04 || pr < 0.01) continue;
        vec2 q = pc + rd * d - path(z0 + zl);
        if (id == 59 && q.y < -0.92) { q.y = -1.84 - q.y; }                  // seen in the water, see mirror()
        if (id == 59) q.y -= 0.10;
        q /= mix(1.8, 1.0, pr);
        // a slight tilt, different for every ring
        if (id != 59) q *= vec2(1.0 + 0.05 * sin(k * 1.7), 1.0 + 0.05 * cos(k * 2.3));
        float r = length(q), px = pix * d;
        calmL = smoothstep(0.7, 2.6, d); calmC = 0.10 + 0.90 * smoothstep(0.4, 2.4, d);
        vec3 em = vec3(0.0); float al = 0.0;
        float dir = mod(k, 2.0) * 2.0 - 1.0, lod = clamp(log2(px * 60.0), 0.0, 4.0);
        if (id == 2) {                           // liquid starlight bending round the core
            vec2 p = rot(flow + 1.6 / (r + 0.35) + k * 0.13) * q;
            vec4 t = tex(vec3(p * 0.21, k * 0.045 + tz), max(lod, 2.6));
            float R = 0.98 + 0.26 * sin(k * 0.42) + (t.r - 0.5) * 0.44, e = abs(r - R);
            float bands = 0.5 + 0.5 * sin((r - R) * 46.0 + t.a * 9.0 - rip);
            em = mix(P.a, P.b, t.a) * (exp(-e * 11.0) * (0.25 + 0.75 * bands * calmL) * 0.55 + exp(-e * 45.0) * 1.0);
            em += P.c * exp(-e * 130.0 / (1.0 + px * 60.0)) * 0.8 + P.a * exp(-abs(r - R) * 3.0) * 0.045;
            al = exp(-e * 12.0) * 0.16;
        } else if (id == 3) {                    // black hole and its accretion disk
            float sw = flow * 2.0 * 0.5 + 2.4 / (r + 0.25);
            vec2 n2 = (rot(sw * 1.0 + k * 1.1) * q) / max(r, 1e-3);
            vec4 t = tex(vec3(n2 * (0.24 + 0.05 * r), r * 0.85 - tz * 1.0 + k * 0.31), lod);
            vec4 t2 = tex(vec3(n2 * 0.62, r * 2.1 + k * 0.17), lod + 0.6);
            float in_ = smoothstep(0.66, 0.84, r), out_ = exp(-max(r - 0.84, 0.0) * 1.35);
            float dop = 1.0 + 0.55 * dot(q / max(r, 1e-3), vec2(cos(k), sin(k)));       // one side comes towards us
            float g = (0.12 + smoothstep(0.30, 0.95, t.r * 0.7 + t2.g * 0.5)) * in_ * out_ * dop;
            em = mix(P.a, P.b, smoothstep(0.35, 0.7, t.a)) * g * 1.15 + P.c * smoothstep(0.62, 0.95, t2.g) * in_ * out_ * 0.55 * calmL;
            em += P.c * (exp(-abs(r - 0.68) / (0.010 + px)) * 1.5 + exp(-abs(r - 0.68) * 14.0) * 0.28) * min(1.0, 0.010 / px + 0.4);
            em *= calmC; al = in_ * out_ * 0.55 * smoothstep(0.3, 0.7, t.r + 0.1);
        } else if (id == 6) {                    // rings of electric plasma
            for (int j = 0; j < 3; j++) {
                float fj = float(j), R = 0.70 + 0.36 * fj;
                vec2 p = rot(dir * flow * (1.0 + 0.0 * fj) + fj + k * 0.7) * q / max(r, 1e-3);
                float jit = (tex(vec3(p * (0.42 + 0.1 * fj), tz + k * 0.21 + fj * 0.37), 0.0).r - 0.5) * 0.16;
                float jit2 = (tex(vec3(p * 1.3, tz * 2.0 + k * 0.33 + fj * 0.19), 0.0).a - 0.5) * 0.10;
                vec3 c = mix(P.a, P.b, mod(fj + k, 2.0));
                em += neon(abs(r - R - jit), 0.0060, d, c) * 0.50 * calmC + neon(abs(r - R - jit2 - 0.02), 0.0035, d, P.a) * 0.40 * calmL;
                em += c * exp(-abs(r - R) * 8.0) * 0.07 * calmC;
            }
            al = 0.05;
        } else if (id == 9) {                    // eclipse: a ring of fire
            vec2 u = q / max(r, 1e-3);
            float R = 0.94, o = r - R;
            vec4 t = tex(vec3(u * 0.55, o * 0.22 - tz + k * 0.37), 0.0), t2 = tex(vec3(rot(flow * 1.0) * u * 1.7, o * 0.5 - tz * 2.0 + k * 0.2), lod);
            float fl = smoothstep(0.35, 0.95, t.r * 0.6 + t2.r * 0.5);
            float cor = exp(-max(o, 0.0) * mix(5.5, 1.5, fl)) * step(0.0, o) + exp(min(o, 0.0) * 60.0) * step(o, 0.0);
            em = mix(P.a, P.b, fl) * cor * (0.20 + 0.75 * fl) * 1.15 + P.c * exp(-abs(o) / (0.012 + px)) * 1.7;
            em += P.a * exp(-abs(o) * 3.5) * 0.10;
            em *= calmC; al = smoothstep(0.0, 0.3, cor) * 0.5;
        } else if (id == 13) {                   // frosted ice rings in aurora light
            vec2 p = rot(dir * flow * 1.0 + k) * q;
            vec4 t = tex(vec3(p * 0.42, k * 0.23), lod), t2 = tex(vec3(p * 1.5, k * 0.41), lod);
            float R = 1.12 + 0.12 * sin(k * 1.1), hw = 0.34 + 0.08 * (t.r - 0.5), e = abs(r - R) - hw;
            float in_ = smoothstep(0.012, -0.012, e), frost = smoothstep(0.30, 0.85, t2.g) * 0.8 + 0.25 * t2.r;
            vec3 au = mix(mix(P.a, P.b, 0.5 + 0.5 * sin(atan(q.y, q.x) * 2.0 + k + flow * 2.0)), vec3(0.55, 1.0, 0.80), 0.35 * t.a);
            em = au * in_ * (0.13 + 0.34 * frost) + P.c * exp(-abs(e) / (0.008 + px)) * 0.55 + au * exp(-max(e, 0.0) * 6.0) * 0.06;
            em *= calmC; al = in_ * (0.18 + 0.25 * frost);
        } else {                                 // golden halos
            float R = 0.72, e = abs(r - R);
            float run = 0.75 + 0.25 * sin(atan(q.y, q.x) * 2.0 + rip * 1.0 + k);
            em = (neon(e, 0.016, d, P.a) * 0.75 + P.b * exp(-e * 6.0) * 0.20 + P.a * exp(-e * 2.2) * 0.07) * run * calmC;
            al = exp(-e * 30.0) * 0.3;
        }
        float vis = pr * smoothstep(0.04, 0.4, d) * dawn(d);
        acc += tr * em * vis * exp(-d * (id == 2 ? 0.085 : id == 6 ? 0.10 : 0.06));
        tr *= 1.0 - min(al, 1.0) * vis;
        if (tr < 0.5 && hit >= FAR) hit = d;
    }
}

// ------------------------------------------------------------------ points
// swarms of tiny lights in many thin sheets across the tunnel
void points(int id, Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float n = floor(SEC / 0.42 + 0.5), S = SEC / n, k0 = ceil((zc + da - z0) / S);
    float t1 = clk(0.0, 0.07, TAU), t2 = clk(0.0, 0.45, TAU), tz = clk(0.0, 0.006, 1.0);
    for (int i = 0; i < 84; i++) {
        float k = k0 + float(i), zl = k * S, d = z0 + zl - zc;
        if (d > db) break;
        float pr = present(zl);
        if (d < 0.10 || pr < 0.01) continue;
        vec2 q = pc + rd * d - path(z0 + zl);
        float r = length(q) + 1e-4, th = atan(q.y, q.x), px = pix * d;
        float dens, glow;
        if (id == 12) {                          // spiral arms of a galaxy
            float arm = 0.5 + 0.5 * cos(3.0 * (th + 1.35 * log(r + 0.25) - t1) - zl * 0.42);
            dens = smoothstep(0.62, 1.0, r) * exp(-max(r - 1.0, 0.0) * 0.9) * (0.20 + 1.0 * arm * arm);
            glow = arm * arm * smoothstep(0.55, 1.15, r) * exp(-max(r - 1.0, 0.0) * 1.3);
        } else {                                 // plankton gathering in rings
            float ring = max(0.5 + 0.5 * cos(TAU * zl * 9.0 / SEC), 0.0), R = 1.15 + 0.16 * sin(th * 3.0 + zl * 0.6 + t2);
            float e = abs(r - R);
            dens = exp(-e * e * 60.0) * (0.02 + 2.2 * powr(ring, 9.0)) + 0.006 * smoothstep(0.6, 1.0, r);
            glow = exp(-e * e * 22.0) * powr(ring, 9.0) * 2.4;
        }
        float vis = pr * dawn(d) * smoothstep(0.10, 1.2, d);
        vec4 t = tex(vec3(rot(t1) * q * 0.42, zl * 0.11 + tz), 0.5);
        acc += tr * mix(P.a, P.b, t.a) * glow * smoothstep(0.30, 0.85, t.r) * vis * exp(-d * 0.055) * (id == 12 ? 0.075 : 0.060);
        for (int l = 0; l < 2; l++) {
            float G = l == 0 ? 7.0 : 16.0;
            vec2 g = rot((id == 12 ? t1 : 0.6 * t1 * 0.0) + k * 2.4) * q * G + (id == 37 ? 0.25 * vec2(sin(t2 + k), cos(t2 + k * 1.3)) : vec2(0.0));
            vec2 c = floor(g); float h = hash21(c + k * 3.7 + float(l) * 51.0), h2 = fract(h * 137.3);
            if (h > dens * (l == 0 ? 0.42 : 0.62)) continue;
            vec2 o = (vec2(h2, fract(h2 * 57.3)) - 0.5) * 0.55;
            float dist = length(fract(g) - 0.5 - o) / G;
            float size = (l == 0 ? 0.0085 : 0.0040) * (0.5 + h2), coc = 0.010 * abs(d / 3.0 - 1.0) * smoothstep(3.5, 0.8, d);
            float R = max(size + coc, 0.9 * px), fl = size * size / (R * R);
            float disc = smoothstep(R, R * 0.4, dist) + 0.30 * exp(-dist * dist / (R * R * 4.0));
            vec3 c3 = mix(mix(P.a, P.b, h2 * h2), P.c, (id == 12 ? 0.12 : 0.35) * fract(h2 * 7.0));
            acc += tr * c3 * disc * fl * vis * (id == 12 ? 2.0 : 4.6) * (0.75 + 0.25 * sin(t2 * 1.0 + h2 * 40.0)) * exp(-d * 0.02);
        }
        tr *= 1.0 - glow * 0.05 * vis;
    }
}

// ----------------------------------------------------------------- strands
// icosahedral symmetry: folds space so that one edge stands for all 30
vec3 icoFold(vec3 p) {
    const vec3 nc = vec3(-0.5, -0.80901699, 0.30901699);
    for (int i = 0; i < 5; i++) { p.xy = abs(p.xy); p -= 2.0 * min(0.0, dot(p, nc)) * nc; }
    return p;
}
float dodecaEdges(vec3 p) {                     // wire dodecahedron, corners at distance 1
    p = icoFold(p) - vec3(0.0, 0.35682209, 0.93417236);
    return length(p - min(0.0, p.y) * vec3(0.0, 1.0, 0.0));
}
float starTetra(vec3 p) {                       // edges of two interlocked tetrahedra in the unit cube
    p = abs(p);
    if (p.x > p.z) p = p.zyx;
    if (p.y > p.z) p = p.xzy;
    float over = max(max(p.x, p.y) - 1.0, 0.0);
    return length(vec3((p.x - p.y) * 0.70711, p.z - 1.0, over));
}
void strandField(int id, Portal P, vec2 q, float zl, float d, float pr, out vec3 em, out float near) {
    em = vec3(0.0); near = 9.0;
    float r = length(q) + 1e-4, th = atan(q.y, q.x), wmin = 0.8 * pix * d;
    float spin = clk(0.0, 0.10, TAU), flow = clk(0.0, 1.7, TAU), br = clk(0.0, 0.35, TAU), open_ = (1.0 - pr) * 1.6;
    if (id == 15) {                              // a double helix of braided filaments
        const float W = 0.85;
        float R = (0.98 + 0.13 * sin(zl * 0.31)) * mix(2.6, 1.0, pr), slope = 1.0 / sqrt(1.0 + R * R * W * W);
        for (int s = 0; s < 2; s++) {
            float da_ = mod(th - W * zl - spin - float(s) * 3.14159 + 3.14159, TAU) - 3.14159;
            vec2 u = vec2(r - R, da_ * min(r, R * 1.3) * slope);
            float side = s == 0 ? 1.0 : -1.0;
            vec2 v = rot(side * (zl * 1.9 + br)) * u;
            float a7 = mod(atan(v.y, v.x) + TAU / 14.0, TAU / 7.0) - TAU / 14.0, ring = 0.17 + 0.05 * sin(zl * 0.9 + float(s) * 2.0);
            float d1 = length(length(v) * vec2(cos(a7), sin(a7)) - vec2(ring, 0.0));
            float a4 = mod(atan(u.y, u.x) - side * (zl * 3.1) + TAU / 6.0, TAU / 3.0) - TAU / 6.0;
            float d2 = length(length(u) * vec2(cos(a4), sin(a4)) - vec2(0.055, 0.0));
            vec3 c = s == 0 ? P.a : P.b;
            float pulse = 0.55 + 0.45 * sin(zl * 2.3 - flow + float(s) * 1.7);
            em += c * glo(d1, 0.0045, wmin) * 0.032 * (0.7 + 0.6 * pulse);
            em += mix(c, vec3(1.0, 0.96, 0.9), 0.45) * glo(d2, 0.007, wmin) * 0.040 * (0.4 + 1.1 * pulse);
            em += c * exp(-dot(u, u) * 11.0) * 0.26;
            near = min(near, min(d1, d2));
        }
        float a18 = mod(th + 0.30 * zl + spin, TAU / 12.0) - TAU / 24.0, Ro = 1.62 + 0.22 * sin(zl * 0.27 + 1.0) + open_;
        float d3 = length(vec2(r - Ro, a18 * r * 0.83));
        em += mix(P.b, P.c, 0.35) * glo(d3, 0.004, max(wmin, 0.007)) * 0.040 * (0.5 + 0.5 * sin(zl * 1.1 + flow));
        near = min(near, d3);
    } else if (id == 11) {                       // abyssal light filaments
        for (int s = 0; s < 3; s++) {
            float fs = float(s), N = 9.0 + 4.0 * fs, bend = 0.42 * sin(zl * 0.47 + fs * 2.1 + br) + 0.13 * sin(zl * 1.3 - br * 1.0 + fs);
            float u = (th + bend + fs) / TAU * N, ix = mod(floor(u), N), f = (fract(u) - 0.5) * TAU / N * r;
            float R = 1.08 + 0.30 * fs + 0.15 * sin(zl * 0.8 + ix * 2.1 + br) + open_;
            float dd = length(vec2(r - R, f));
            vec3 c = mix(P.a, P.b, 0.5 + 0.5 * sin(ix * 1.7 + fs));
            float bead = powr(0.5 + 0.5 * sin(zl * 2.6 + ix * 2.4 - flow), 10.0);
            em += c * glo(dd, 0.0050, wmin) * (0.034 + 0.12 * bead) + P.c * bead * exp(-dd * dd * 260.0) * 0.8;
            em += c * exp(-dd * dd * 30.0) * 0.055;
            near = min(near, dd);
        }
    } else if (id == 14) {                       // light falling through a gravity well
        float u = zl * 4.0 / SEC, R0 = 1.12 + 0.52 * cos(TAU * u) + open_, sw = th - 0.55 * zl - 0.8 * sin(TAU * u) - spin;
        for (int s = 0; s < 2; s++) {
            float N = 16.0 + 6.0 * float(s), v = sw * (s == 0 ? 1.0 : 1.0) / TAU * N, ix = mod(floor(v), N);
            float R = R0 * (1.0 + 0.32 * float(s)), dd = length(vec2(r - R, (fract(v) - 0.5) * TAU / N * r * 0.86));
            float run = powr(0.5 + 0.5 * sin(zl * 1.4 + ix * 2.4 - flow), 4.0);
            vec3 c = mix(P.a, P.b, 0.5 + 0.5 * sin(ix * 0.9 + float(s) * 2.0));
            em += mix(c, P.c, 0.4 * run) * glo(dd, 0.0048, wmin) * (0.018 + 0.075 * run);
            near = min(near, dd);
        }
        em += P.a * exp(-abs(r - R0) * 7.0) * 0.045;
    } else if (id == 20) {                       // nested dodecahedra
        float n = floor(SEC / 3.0 + 0.5), S = SEC / n, k = clamp(floor(zl / S), 0.0, n - 1.0);
        for (int s = 0; s < 3; s++) {
            float fs = float(s), sz = (s == 0 ? 1.42 : s == 1 ? 2.05 : 0.46) + open_;
            vec3 p = vec3(q, zl - (k + 0.5) * S);
            if (s == 2) { p = vec3(fold(rot(spin + k) * q, 5.0) - vec2(1.55 + open_, 0.0), p.z); }   // small ones orbiting
            float a1 = (s == 1 ? -1.0 : 1.0) * spin + k * 0.7 + fs, a2 = 0.45 * sin(br + k + fs * 2.0);
            p.xy = rot(a1) * p.xy; p.yz = rot(a2) * p.yz;
            float dd = dodecaEdges(p / sz) * sz;
            vec3 c = s == 1 ? P.b : P.a;
            em += mix(c, P.c, 0.22) * glo(dd, s == 2 ? 0.0040 : 0.0062, wmin) * (s == 1 ? 0.036 : 0.066) + c * exp(-dd * 14.0) * 0.06;
            near = min(near, dd);
        }
    } else if (id == 21) {                       // golden astrolabe
        float n = floor(SEC / 3.4 + 0.5), S = SEC / n, k = clamp(floor(zl / S), 0.0, n - 1.0);
        for (int s = 0; s < 4; s++) {
            float fs = float(s), R = 0.98 + 0.24 * fs + open_;
            vec3 p = vec3(q, zl - (k + 0.5) * S);
            p.yz = rot(0.62 * sin(br + fs * 1.6 + k)) * p.yz; p.xz = rot(0.62 * cos(br + fs * 1.1 + k * 1.4)) * p.xz;
            float a = atan(p.y, p.x) + (mod(fs, 2.0) * 2.0 - 1.0) * spin * 2.0, rr = length(p.xy);
            float d1 = length(vec2(rr - R, p.z)), d2 = length(vec2(rr - R - 0.075, p.z));
            float tick = abs(fract(a * 72.0 / TAU) - 0.5) * TAU / 72.0 * R, big = abs(fract(a * 12.0 / TAU) - 0.5) * TAU / 12.0 * R;
            float d3 = length(vec3(tick, max(abs(rr - R - 0.037) - 0.030, 0.0), p.z)), d4 = length(vec3(big, max(abs(rr - R - 0.037) - 0.055, 0.0), p.z));
            vec3 c = mix(P.a, P.b, 0.5 * mod(fs, 2.0));
            em += c * (glo(d1, 0.0070, wmin) + glo(d2, 0.0050, wmin)) * 0.105 + P.c * glo(d3, 0.0035, wmin) * 0.050 * smoothstep(10.0, 3.0, d) + P.c * glo(d4, 0.0070, wmin) * 0.090;
            em += c * exp(-d1 * 10.0) * 0.10;
            near = min(near, min(min(d1, d2), d4));
        }
    } else if (id == 25) {                       // toroidal field lines
        float n = floor(SEC / 3.1 + 0.5), S = SEC / n, k = clamp(floor(zl / S), 0.0, n - 1.0), dz = zl - (k + 0.5) * S;
        vec2 m = vec2(r - 1.42 - open_, dz); float rho = length(m), ph = atan(m.y, -m.x);
        for (int s = 0; s < 3; s++) {
            float fs = float(s), a = 0.24 + 0.24 * fs, N = 30.0 - 6.0 * fs;
            float v = (th + (ph * 0.35 + spin) * (mod(fs, 2.0) * 2.0 - 1.0)) / TAU * N;
            // the threads close on themselves: 0.35 turns become whole threads
            v = (th * N + ph * floor(3.0 + fs) + spin * N * 0.0 + flow * 0.0) / TAU + spin / TAU * 6.0;
            float dd = length(vec2(rho - a, (fract(v) - 0.5) * TAU / N * r * 0.8));
            float run = 0.5 + 0.5 * sin(ph * 2.0 - flow + fs);
            vec3 c = mix(P.a, P.b, smoothstep(-0.4, 0.9, cos(ph)));
            em += mix(c, P.c, 0.25 * run) * glo(dd, 0.0045, wmin) * (0.018 + 0.040 * run) + c * exp(-abs(rho - a) * 16.0) * 0.040;
            near = min(near, dd);
        }
    } else if (id == 28) {                       // merkaba star crystals
        float n = floor(SEC / 1.7 + 0.5), S = SEC / n, k = clamp(floor(zl / S), 0.0, n - 1.0);
        float N = 5.0, u = (th + k * 0.63 + spin * 1.0) / TAU * N, ix = mod(floor(u), N), a = (fract(u) - 0.5) * TAU / N;
        float h = hash11(ix * 7.3 + k * 3.1 + 0.5), R = 1.32 + 0.35 * h + open_, sz = 0.17 + 0.10 * h;
        vec3 p = vec3(r * cos(a) - R, r * sin(a), zl - (k + 0.5) * S);
        p.xy = rot(spin * 3.0 + h * 6.3) * p.xy; p.xz = rot(br + h * 9.0) * p.xz; p.yz = rot(0.6 + h) * p.yz;
        float dd = starTetra(p / sz) * sz, body = length(p) / sz;
        vec3 c = mix(P.a, P.b, h);
        em = mix(c, P.c, 0.3) * glo(dd, 0.0050, wmin) * 0.095 + c * exp(-body * body * 1.3) * 0.60 + c * exp(-body * 1.6) * 0.16;
        near = min(dd, abs(TAU / N * 0.5 - abs(a)) * r + 0.05);
    } else if (id == 41) {                       // anemone: swaying arms with glowing tips
        for (int s = 0; s < 2; s++) {
            float n = floor(SEC / 0.46 + 0.5), S = SEC / n, N = 13.0, zz = zl / S + 0.5 * float(s), k = floor(zz);
            float u = th / TAU * N + 0.5 * float(s) + 0.25 * mod(k, 2.0), ix = mod(floor(u), N);
            float h = hash21(vec2(ix, k + 60.0 * float(s))), h2 = fract(h * 91.7);
            float rt = 0.88 + 0.55 * h * h + open_, bow = clamp((2.7 - r) / 1.7, 0.0, 1.2);
            vec2 sway = (0.16 * vec2(sin(br + h * 6.3 + r * 2.0), cos(br * 1.0 + h2 * 6.3 + r * 1.6)) + vec2(0.0, -0.16)) * bow * bow;
            vec2 lat = vec2((fract(u) - 0.5 + (h2 - 0.5) * 0.3) * TAU / N * r, (fract(zz) - 0.5 + (h - 0.5) * 0.3) * S) - sway;
            float dd = length(vec3(lat, max(rt - r, 0.0))) - 0.012 * smoothstep(0.8, 2.6, r), tip = exp(-abs(r - rt) * 7.0);
            dd = max(dd, 0.0);
            vec3 c = mix(P.a, P.b, clamp(1.6 - (r - rt) * 1.6, 0.0, 1.0));
            em += c * glo(dd, 0.0060, wmin) * (0.012 + 0.030 * tip) * step(rt - 0.4, r);
            float db_ = length(vec3(lat, r - rt));
            em += P.c * glo(db_, 0.0120, wmin) * 0.050 * (0.7 + 0.3 * sin(br * 2.0 + h * 30.0));
            near = min(near, min(dd, db_));
        }
    } else {                                     // 52: silk aurora ribbons
        for (int s = 0; s < 3; s++) {
            float fs = float(s), c0 = fs * 2.0944 + zl * (0.17 + 0.05 * fs) + 0.5 * sin(zl * 0.21 + fs);
            float a = mod(th - c0 + 3.14159, TAU) - 3.14159;
            float R = 1.18 + 0.12 * fs + 0.20 * sin(a * 2.2 + zl * 0.55 + br + fs) + 0.07 * sin(a * 6.0 - zl * 1.3 - br * 2.0) + open_;
            float dd = abs(r - R), w = smoothstep(1.35, 0.65, abs(a + 0.25 * sin(zl * 0.7 + fs)));
            vec3 c = s == 0 ? P.a : s == 1 ? P.b : P.c;
            c = mix(c, s == 0 ? P.c : s == 1 ? P.c : P.a, 0.5 + 0.5 * sin(a * 1.6 + zl * 0.35 + fs * 2.0));
            float silk = 0.55 + 0.45 * sin(a * 34.0 + 3.0 * sin(zl * 0.8 + a * 3.0)) * smoothstep(12.0, 3.0, d);
            em += c * glo(dd, 0.012, wmin) * 0.034 * w * silk + c * exp(-dd * 10.0) * w * 0.17;
            float eg = length(vec2(dd, (abs(a + 0.25 * sin(zl * 0.7 + fs)) - 1.0) * r));
            em += mix(c, vec3(1.0), 0.4) * glo(eg, 0.005, wmin) * 0.030;
            near = min(near, mix(9.0, dd, step(0.01, w)));
        }
    }
}
void strands(int id, Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float d = da + 0.04 + ign * 0.03 * (1.0 + da);
    float fog = id == 41 ? 0.11 : id == 52 ? 0.055 : id == 20 || id == 21 ? 0.085 : 0.05;
    for (int i = 0; i < 130; i++) {
        float z = zc + d, zl = z - z0, pr = present(zl), near;
        vec3 em;
        strandField(id, P, pc + rd * d - path(z), zl, d, pr, em, near);
        float cap = id == 41 ? 0.12 + 0.025 * d : id == 28 ? 0.20 + 0.03 * d : 0.30 + 0.05 * d;
        float dt = clamp(near * 0.55 / len, 0.0025 + 0.0035 * d, cap);
        acc += tr * em * pr * dt * exp(-d * fog) * dawn(d) * smoothstep(0.0, 0.7, d);
        d += dt;
        if (d > db) break;
    }
}

// ----------------------------------------------------------------- hanging
// vines (35), jellyfish tendrils (34), trench flora (39), kelp (44) and a
// waterfall of starlight (58): one plant per cell of a grid seen from above
void hanging(int id, Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float d = da + 0.03 + ign * 0.03 * (1.0 + da);
    float sw1 = clk(0.0, 0.42, TAU), sw2 = clk(0.0, 0.27, TAU), tw = clk(0.0, 0.9, TAU), fall = clk(0.0, 1.6, TAU);
    float want = id == 34 ? 0.74 : id == 39 ? 0.46 : id == 44 ? 0.66 : id == 58 ? 0.34 : 0.58;
    float n = floor(SEC / want + 0.5), C = SEC / n;
    float SW = id == 34 ? 2.3 : id == 44 ? 1.9 : id == 39 ? 1.3 : id == 58 ? 0.25 : 1.0;
    for (int i = 0; i < 88; i++) {
        float z = zc + d, zl = z - z0, pr = present(zl);
        vec2 q = pc + rd * d - path(z);
        if (id == 39 || id == 44) q.y = -q.y;                             // grows up from below
        if (id == 58) q.y = abs(q.y);
        vec2 g = vec2(q.x, zl) / C, cid = floor(g), f = (g - cid - 0.5) * C;
        float h = hash21(cid + 3.7), h2 = hash21(cid + 91.3), h3 = fract(h * 37.7), xc = (cid.x + 0.5) * C, ax = abs(xc);
        float end = 0.85 - 2.5 * smoothstep(0.25, 1.35, ax) - 0.75 * (h2 - 0.25);
        if (id == 34) end = 0.90 - 3.0 * smoothstep(0.45, 1.5, ax) - 1.1 * (h2 - 0.3);
        if (id == 39) end = 0.80 - 2.10 * smoothstep(0.35, 2.2, ax) - 0.60 * (h2 - 0.3);
        if (id == 44) end = 1.05 - 4.2 * smoothstep(0.55, 1.45, ax) - 0.9 * (h2 - 0.3);
        if (id == 58) end = ax < 1.12 ? sqrt(1.2544 - ax * ax) - 0.25 * (h2 - 0.2) : -0.5;
        end += (1.0 - pr) * 2.8;
        float up = q.y - end;
        vec2 sway = SW * 0.075 * vec2(sin(sw1 + h * 6.3 + q.y * 0.9), sin(sw2 + h2 * 6.3 + q.y * 0.7)) * smoothstep(3.2, 0.0, q.y);
        if (id == 34) sway += 0.045 * vec2(sin(q.y * 4.2 + sw1 * 2.0 + h * 9.0), cos(q.y * 3.4 - sw1 * 2.0 + h2 * 9.0));
        vec2 o = (vec2(h, h3) - 0.5) * C * 0.42 + sway, e = f - o;
        float border = C * 0.5 - max(abs(f.x), abs(f.y)), near = 9.0, wmin = 0.8 * pix * d, ab = 0.0;
        vec3 em = vec3(0.0);
        if (h3 > (id == 58 ? 0.02 : 0.08) && ax < 5.5) {
            float below = max(-up, 0.0), ds = length(vec3(e, below)), tip = exp(-max(up, 0.0) * (id == 44 ? 0.5 : 1.1));
            vec3 c = mix(P.a, P.b, id == 34 ? h2 : id == 39 ? step(0.55, h2) : tip * 0.9);
            if (id == 58) {                                                // light streaming upwards
                float v = powr(0.5 + 0.5 * sin(up * 7.0 - fall * 1.0 + h * 40.0), 6.0), v2 = powr(0.5 + 0.5 * sin(up * 2.6 - fall + h2 * 40.0), 3.0);
                em += mix(P.a, P.c, v) * glo(ds, 0.0042, wmin) * (0.012 + 0.170 * v * v2 + 0.050 * v2) * exp(-max(up, 0.0) * 0.22);
                em += P.a * exp(-below * 8.0) * exp(-abs(up) * 5.0) * 0.22;
                near = ds;
            } else if (id == 34) {
                float bead = powr(0.5 + 0.5 * sin(up * 11.0 + h * 9.0), 8.0), shine = 0.6 + 0.4 * sin(up * 2.0 + tw);
                em += c * glo(ds, 0.0075, wmin) * 0.022 * shine + P.c * bead * exp(-ds * ds * 900.0) * 0.55 * step(0.0, up);
                em += c * exp(-ds * ds * 60.0) * 0.16 * shine;             // translucent flesh
                // frilled ribbon beside some of the tendrils
                float fr = length(vec3(e - 0.075 * vec2(sin(up * 3.1 + h * 20.0), cos(up * 2.7 + h * 20.0)), below));
                em += mix(c, P.c, 0.3) * glo(fr, 0.0050, wmin) * 0.014;
                near = min(ds, fr);
            } else {
                float ws = max(0.0045, wmin);
                em += c * (0.0045 / (ds * ds + ws * ws)) * (id == 35 ? 0.022 : 0.016);
                float lg = id == 44 ? 0.42 : id == 39 ? 0.085 : 0.165, ly = up / lg + h * 5.0, li = floor(ly);
                float la = li * (id == 39 ? 3.14159 : 2.4) + h2 * 6.3, fy = (ly - li - 0.5) * lg;
                vec2 ld = vec2(cos(la), sin(la));
                float al = dot(e, ld), ac = dot(e, vec2(-ld.y, ld.x));
                float dl;
                if (id == 44) dl = length(vec3((al - 0.060 - 0.10 * fy) * 0.50, (ac + 0.030 * sin(up * 5.0 + sw1 * 2.0 + li)) * 1.5, fy * 0.125)) - 0.0245 * (1.0 - 0.3 * abs(fy) / 0.21);
                else if (id == 39) dl = length(vec3(al - 0.055, ac, fy - al * 0.7) * vec3(0.32, 1.6, 1.3)) - 0.013;
                else dl = length(vec3(al - 0.032, ac, fy + (al - 0.032) * 0.8) * vec3(0.75, 1.7, 1.0)) - 0.027;
                if (up < 0.02) dl = 9.0;
                float wl = max(0.006, wmin), dl0 = max(dl, 0.0), glint = 0.6 + 0.4 * sin(tw + li * 1.3 + h * 20.0);
                em += c * (0.006 / (dl0 * dl0 + wl * wl)) * (id == 44 ? 0.024 : id == 39 ? 0.022 : 0.034) * (0.45 + 1.3 * tip) * glint;
                ab += smoothstep(0.012, 0.0, dl) * (id == 44 ? 5.0 : 9.0);
                float db_ = max(length(vec3(e, up)) - (id == 39 ? 0.026 : 0.018), 0.0), wb = max(0.008, wmin);
                if (id != 44) em += P.c * (0.008 / (db_ * db_ + wb * wb)) * (id == 39 ? 0.075 : 0.11) * (0.7 + 0.3 * sin(tw + h2 * 30.0));
                near = min(min(ds, dl0), db_ + 0.004);
            }
        }
        if (id == 34) {                                                    // the bells they hang from
            float B = SEC / floor(SEC / 2.6 + 0.5); vec2 bg = vec2(q.x + 1.3, zl) / B, bi = floor(bg), bf = (bg - bi - 0.5) * B;
            float bh = hash21(bi + 17.0), rb = 0.42 + 0.22 * bh, puls = 1.0 + 0.07 * sin(tw + bh * 30.0);
            vec3 bp = vec3(bf - (vec2(bh, fract(bh * 71.0)) - 0.5) * 0.9, q.y - 1.55 - 0.5 * bh - (1.0 - pr) * 2.8) / vec3(puls, puls, 0.72 / puls);
            float shell = abs(length(bp) - rb), rim = length(vec2(length(bp.xy) - rb, bp.z));
            float on = smoothstep(-0.06, 0.02, bp.z);
            em += mix(P.a, P.b, bh) * (exp(-shell * 22.0) * 0.55 * on + glo(rim, 0.006, wmin) * 0.03) * (0.7 + 0.3 * cos(atan(bp.y, bp.x) * 14.0));
            near = min(near, max(min(shell, rim), 0.03));
        }
        float dt = clamp(min(near * 0.6, max(border, 0.0) * 0.8 + 0.05) / len, 0.009 + 0.011 * d, 0.30 + 0.03 * d);
        float a = 1.0 - exp(-ab * pr * dt * dawn(d));
        acc += tr * em * pr * dt * exp(-d * (id == 58 ? 0.06 : 0.075)) * dawn(d) * smoothstep(0.0, 0.5, d);
        tr *= 1.0 - a;
        d += dt;
        if (d > db || tr < 0.02) break;
    }
}

// ------------------------------------------------------------------ solids
float archShape(vec2 p) {                       // <0 inside the opening
    return min(box2(p - vec2(0.0, -0.42), vec2(0.98, 0.80)), length(p - vec2(0.0, 0.36)) - 0.98);
}
float gS, gK;                    // spacing of the pieces, number of the nearest
vec3 gP;                         // position in the frame of the nearest piece
float gM;                        // which part of it was nearest (material)
float want(int id) {
    return id == 10 ? 1.7 : id == 26 ? 2.3 : id == 32 ? 0.62 : id == 42 ? 0.95 : id == 46 ? 1.9 : id == 48 ? 1.95 : id == 50 ? 1.5
         : id == 51 ? 1.25 : id == 53 ? 2.6 : id == 54 ? 0.85 : id == 56 ? 3.4 : id == 57 ? 1.35 : 1.0;
}
float solid(int id, vec3 pw, float z0) {
    float zl = pw.z - z0;
    vec2 q = pw.xy - path(pw.z);
    float k = clamp(floor(zl / gS), 0.0, floor(SEC / gS + 0.5) - 1.0), dz = zl - (k + 0.5) * gS;
    float r = length(q) + 1e-4, th = atan(q.y, q.x);
    float spin = clk(0.0, 0.07, TAU), br = clk(0.0, 0.33, TAU);
    gK = k; gM = 0.0;
    if (id == 48 || id == 10 || id == 26 || id == 56 || id == 53) q /= mix(2.4, 1.0, present((k + 0.5) * gS));
    float open_ = (1.0 - present(zl)) * 1.7;
    if (id == 48) {                              // obsidian arches, each turned against the last
        vec3 a = vec3(rot(k * 0.3927 + 0.20 * wave(0.05)) * q, dz);
        gP = a;
        float o = archShape(a.xy), body = max(abs(a.z) - 0.34, max(-o, o - 0.62));
        return min(body, max(abs(a.z) - 0.42, max(0.10 - o, o - 0.30))) - 0.012;
    }
    if (id == 10) {                              // liquid mercury rings
        q = rot(k * 0.9) * q; r = length(q); th = atan(q.y, q.x);
        float tilt = dz + q.x * 0.16 * sin(k * 2.1 + br);
        float R = 1.18 + 0.05 * sin(th * 3.0 + br + k), w = 0.125 + 0.035 * sin(th * 2.0 - br + k * 1.7) + 0.018 * sin(th * 5.0 + br * 2.0);
        gP = vec3(th, r - R, tilt);
        return (length(vec2(r - R, tilt)) - w) * 0.85;
    }
    if (id == 26) {                              // celestial clockwork: meshing ring gears
        float dir = mod(k, 2.0) * 2.0 - 1.0, best = 9.0;
        for (int s = 0; s < 3; s++) {
            float fs = float(s), a = th + dir * (fs == 1.0 ? -1.0 : 1.0) * spin * (1.0) + fs;
            float N = s == 0 ? 36.0 : s == 1 ? 48.0 : 24.0, R0 = s == 0 ? 0.98 : s == 1 ? 1.34 : 1.76, R1 = R0 + (s == 2 ? 0.34 : 0.24);
            float tooth = 0.040 * smoothstep(-0.35, 0.35, sin(a * N)), z = dz - (fs - 1.0) * 0.17;
            float g = max(abs(r - 0.5 * (R0 + R1)) - 0.5 * (R1 - R0) - tooth, abs(z) - 0.055);
            float holes = length(vec2((fract(a * 12.0 / TAU) - 0.5) * TAU / 12.0 * r, r - 0.5 * (R0 + R1))) - 0.055;
            g = max(g, -holes);
            float rim = max(abs(abs(r - 0.5 * (R0 + R1)) - 0.5 * (R1 - R0) + 0.02) - 0.014, abs(z) - 0.080);
            if (g < best) { best = g; gM = mod(fs + k, 2.0); gP = vec3(a, r, z); }
            if (rim < best) { best = rim; gM = 0.0; gP = vec3(a, r, z); }
        }
        return best * 0.75;
    }
    if (id == 56) {                              // ancient stone ring
        vec4 t = tex(vec3(q * 0.28, zl * 0.28), 0.0), t2 = tex(vec3(q * 0.9, zl * 0.9), 0.0);
        float a = th + spin * 0.0 + k * 0.4; gP = vec3(a, r, dz);
        float b = box2(vec2(r - 1.24, dz), vec2(0.27, 0.20)) - 0.03;
        b = max(b, 0.016 - abs(fract(a * 9.0 / TAU) - 0.5) * TAU / 9.0 * r);          // joints between the blocks
        b = max(b, -(box2(vec2(r - 1.24, abs(dz) - 0.235), vec2(0.15, 0.025))));      // recessed band for the runes
        return (b - (t.r - 0.5) * 0.09 - (t2.a - 0.5) * 0.022) * 0.7;
    }
    if (id == 53) {                              // minimalist temple hall
        vec3 p = vec3(abs(q.x), q.y, dz); gP = vec3(q, dz);
        float frame = max(box2(p.xy, vec2(1.62, 1.18)), -box2(p.xy, vec2(1.34, 0.95))); frame = max(frame, abs(dz) - 0.16);
        float floor_ = box2(q - vec2(0.0, -1.06), vec2(1.34, 0.075)), roof = box2(q - vec2(0.0, 1.10), vec2(0.55, 0.05));
        gM = floor_ < min(frame, roof) ? 1.0 : roof < frame ? 2.0 : 0.0;
        return min(frame, min(floor_, roof)) - 0.006;
    }
    if (id == 46) {                              // floating marble colonnade
        vec2 p = vec2(abs(q.x) - 1.30 - open_ * 2.0, q.y); float rc = length(vec2(p.x, dz)), a = atan(dz, p.x);
        gP = vec3(q, dz);
        float flute = 0.012 * abs(sin(a * 8.0)), shaft = max(rc - 0.185 + 0.018 * (p.y + 0.6) + flute, abs(p.y) - 1.0);
        float cap = min(box3(vec3(p.x, abs(p.y) - 1.02, dz), vec3(0.27, 0.05, 0.27)), max(rc - 0.235, abs(abs(p.y) - 0.94) - 0.035));
        float beam = min(box2(p - vec2(0.0, 1.20), vec2(0.25, 0.115)), box2(p - vec2(0.0, 1.36), vec2(0.33, 0.045)));
        float base = min(box2(p - vec2(0.0, -1.13), vec2(0.36, 0.05)), box2(vec2(q.x, q.y + 1.24 + open_), vec2(1.75, 0.055)));
        gM = base < min(min(shaft, cap), beam) ? 1.0 : 0.0;
        return (min(min(shaft, cap), min(beam, base)) - 0.006) * 0.9;
    }
    if (id == 50) {                              // basalt monoliths standing in circles
        float N = 9.0, u = (th + k * 0.35) / TAU * N, ix = mod(floor(u), N), a = (fract(u) - 0.5) * TAU / N, h = hash11(ix * 3.7 + k * 5.1 + 0.3);
        vec3 p = vec3(r * cos(a), r * sin(a), dz - 0.22 * (h - 0.5)); float start = 1.08 + 0.42 * h + open_;
        p.yz = rot(h * 1.0) * p.yz; gP = vec3(p.x - start, p.yz);
        float hx = max(abs(p.z) * 0.866 + abs(p.y) * 0.5, abs(p.y)) - (0.25 + 0.05 * h);
        float steps_ = 0.03 * sin(p.x * 5.0 + h * 9.0) * 0.4;
        return max(hx + steps_ * 0.3, start - p.x + 0.35 * p.y * (h - 0.5)) * 0.72 - 0.01;
    }
    if (id == 32) {                              // amethyst crystals growing from the walls
        float best = 2.15 + open_ - r + 0.10 * sin(th * 5.0 + zl), kk = k;
        for (int s = 0; s < 2; s++) {
            float N = 11.0, zz = zl / gS + 0.5 * float(s); kk = floor(zz);
            float u = th / TAU * N + 0.5 * float(s) + 0.3 * mod(kk, 3.0), ix = mod(floor(u), N), h = hash21(vec2(ix + 20.0 * float(s), kk)), h2 = fract(h * 57.3), h3 = fract(h * 173.1);
            vec3 p = vec3((fract(u) - 0.5) * TAU / N * r, 2.15 + open_ - r, (fract(zz) - 0.5) * gS);
            p.xz -= (vec2(h2, h3) - 0.5) * 0.18 + (vec2(h3, h) - 0.5) * 0.75 * p.y;
            float rad = 0.085 + 0.13 * h2, H = 0.45 + 0.78 * h * h; vec2 c = rot(h * 6.3) * p.xz;
            float hx = max(abs(c.x) * 0.866 + abs(c.y) * 0.5, abs(c.y));
            float cr = max(hx - rad, (p.y - H) * 0.6 + hx * 0.85);
            if (cr < best) { best = cr; gP = vec3(p.y / H, h, hx / rad); gM = 1.0; }
        }
        return best * 0.52;
    }
    if (id == 54) {                              // mirror shards
        float N = 10.0, u = (th + k * 0.31 + spin * (mod(k, 2.0) * 2.0 - 1.0)) / TAU * N, ix = mod(floor(u), N), a = (fract(u) - 0.5) * TAU / N;
        float h = hash21(vec2(ix, k)), h2 = fract(h * 91.7), h3 = fract(h * 311.3);
        vec3 p = vec3(r * cos(a) - 1.36 - 0.34 * h - open_, r * sin(a), dz - 0.3 * (h2 - 0.5));
        p.xz = rot(0.9 * sin(br + h * 6.3)) * p.xz; p.yz = rot(0.9 * sin(br + h2 * 6.3)) * p.yz; p.xy = rot(h3 * 6.3) * p.xy;
        gP = p;
        float s = max(max(dot(p.xy, vec2(0.96, 0.28)), dot(p.xy, vec2(-0.55, 0.83))), max(dot(p.xy, vec2(-0.40, -0.92)), dot(p.xy, vec2(0.62, -0.78)))) - 0.17 - 0.10 * h3;
        gM = -s;
        return max(s, abs(p.z) - 0.010) * 0.6;
    }
    if (id == 42 || id == 51 || id == 57) {      // spheres: moss, lanterns, glass
        float N = id == 42 ? 7.0 : id == 51 ? 5.0 : 5.0, u = (th + k * 2.39996 + 0.10 * sin(br + k)) / TAU * N, ix = mod(floor(u), N), a = (fract(u) - 0.5) * TAU / N;
        float h = hash21(vec2(ix, k + 7.0)), h2 = fract(h * 91.7);
        float R = (id == 51 ? 1.15 + 0.75 * h : 1.42 + 0.35 * h) + open_, rad = id == 42 ? 0.17 + 0.17 * h2 : id == 51 ? 0.085 + 0.060 * h2 : 0.24 + 0.17 * h2;
        vec3 p = vec3(r * cos(a) - R, r * sin(a) + 0.07 * sin(br * 2.0 + h * 6.3), dz - (h2 - 0.5) * 0.35);
        gP = p / rad; gM = h;
        float s = length(p) - rad;
        if (id == 42 && s < 0.2) s -= 0.030 * (tex(p * 0.8 + h, 1.0).r + 0.35 * tex(p * 6.0 + h, 0.0).a - 0.45);
        return s * (id == 42 ? 0.6 : 0.8);
    }
    if (id == 40) {                              // intertwined tree roots
        float best = 9.0; vec4 t = tex(vec3(q * 0.35, zl * 0.13), 0.0);
        for (int s = 0; s < 2; s++) {
            float fs = float(s), N = 5.0 + 2.0 * fs, sg = fs * 2.0 - 1.0;
            float u = (th + sg * 0.30 * zl + 0.38 * sin(zl * 0.62 + fs * 2.0)) / TAU * N, ix = mod(floor(u), N), a = (fract(u) - 0.5) * TAU / N;
            float R = 1.30 + 0.20 * fs + 0.17 * sin(zl * 0.9 + ix * 2.3) + open_, rad = (0.16 - 0.05 * fs) * (1.0 + 0.35 * sin(zl * 1.7 + ix * 1.9));
            float c = length(vec2(r - R, a * r * 0.92)) - rad;
            if (c < best) { gP = vec3(atan(a * r, r - R), zl, ix + 9.0 * fs); gM = c + rad; }
            best = smin(best, c, 0.10);
        }
        return (best - (t.r - 0.5) * 0.10 - 0.020 * sin(gP.x * 7.0 + 4.0 * t.a)) * 0.66;
    }
    // 31 coral and 49 liquid gold: the tunnel wall itself
    if (id == 49) {
        float w = 0.085 * sin(zl * 3.1 + 1.6 * sin(th * 2.0 + br) - br * 3.0) + 0.06 * sin(th * 5.0 + zl * 1.4 + br * 2.0) + 0.05 * sin(th * 3.0 - zl * 2.2 + br);
        gP = vec3(th, w, zl);
        return (1.36 + 0.16 * sin(zl * 0.33) + open_ + w - r) * 0.58;
    }
    vec4 t = tex(vec3(q * 0.20, zl * 0.20), 1.5), t2 = tex(vec3(q * 1.05, zl * 1.05), 1.0);
    float cs = sin(th * 9.0 + 5.0 * t.b), cz = sin(zl * 6.0 + 5.0 * t.a), knob = max(cs * cz, 0.0);
    float bump = 0.70 * smoothstep(0.30, 0.95, t.r) + 0.24 * sqrt(knob + 0.001) + 0.05 * t2.g;
    gP = vec3(t.a, bump, knob);
    return (1.98 + open_ - bump - r) * 0.42;
}
void solids(int id, Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    gS = SEC / floor(SEC / want(id) + 0.5);
    float d = da + 0.02, s = 1.0, halo = 0.0;
    bool found = false;
    int N = id == 32 || id == 31 || id == 40 ? 120 : 90;
    for (int i = 0; i < N; i++) {
        s = solid(id, vec3(pc + rd * d, zc + d), z0);
        if (s < 0.0008 * d + 0.0006) { found = true; break; }
        float dt = max(s * (id == 48 ? 0.62 : 0.72) / len, 0.004);
        if (id == 51 || id == 42) halo += exp(-s * (id == 51 ? 9.0 : 16.0)) * dt * dawn(d) * exp(-d * 0.05) * smoothstep(0.1, 1.5, d);
        // stay close to thin or repeated pieces
        dt = min(dt, id == 54 || id == 50 || id == 57 || id == 42 || id == 51 || id == 32 ? gS * 0.42 : 1.5);
        d += dt;
        if (d > db) break;
    }
    acc += tr * mix(P.a, P.c, 0.2) * halo * (id == 51 ? 0.62 : 0.22);
    if (!found) return;
    vec3 p = vec3(pc + rd * d, zc + d);
    solid(id, p, z0);
    vec3 a = gP; float k = gK, mt = gM, zl = p.z - z0;
    float e0 = (id == 40 || id == 31 || id == 56 || id == 42 ? 0.0040 : 0.0015) * (1.0 + d);
    vec2 e = vec2(e0, 0.0);
    vec3 n = normalize(vec3(solid(id, p + e.xyy, z0) - solid(id, p - e.xyy, z0), solid(id, p + e.yxy, z0) - solid(id, p - e.yxy, z0),
                            solid(id, p + e.yyx, z0) - solid(id, p - e.yyx, z0)) + vec3(0.0, 0.0, 1e-6));
    vec2 q = p.xy - path(p.z);
    float px = pix * d, br = clk(0.0, 0.8, TAU), facing;
    vec4 g = tex(vec3(q * 0.45, zl * 0.45 + 0.31), 0.0);
    if (id == 48) n = normalize(n + (g.rab - 0.5) * 0.16);
    if (id == 10) n = normalize(n + (g.rab - 0.5) * 0.10);
    vec3 v = normalize(vec3(rd, 1.0)), rf = reflect(v, n);
    facing = clamp(dot(-v, n), 0.0, 1.0);
    float fr = powr(1.0 - facing, 4.0), ao = clamp(solid(id, p + n * 0.16, z0) / (id == 31 || id == 32 || id == 40 ? 0.07 : 0.11), 0.12, 1.0);
    float rimOK = smoothstep(0.0, 0.22, facing);
    // the world as mirrored by a surface: nebula, stars, the light ahead, and
    // two soft bands of light that give metal and glass their shape
    vec3 env = nebula(rf.xy / (abs(rf.z) + 0.45) * 1.4, P.sky) * 2.2 + P.c * powr(max(rf.z, 0.0), 6.0) * 0.45;
    vec3 studio = P.c * smoothstep(0.35, 0.95, rf.y) * 0.9 + P.a * smoothstep(0.55, 1.0, -rf.y) * 0.35 + P.b * smoothstep(0.75, 1.0, abs(rf.x)) * 0.5;
    float key = max(dot(n, normalize(vec3(-q * 0.8, 1.6))), 0.0), back = max(dot(n, normalize(vec3(-q, -0.9))), 0.0);
    vec3 col = vec3(0.0);
    float calm = 0.35 + 0.65 * smoothstep(0.3, 1.8, d);
    if (id == 48) {
        col = env * rimOK * (0.05 + 0.60 * fr + 0.06) * ao + P.a * 0.020 * ao + P.c * smoothstep(0.70, 1.0, g.g) * 0.10;
        float o = archShape(a.xy), run = 0.65 + 0.35 * sin(atan(a.y, a.x) * 2.0 - br + k);
        col += neon(abs(o - 0.36), 0.010, d, P.a) * run * 0.9 + mix(P.a, P.b, 0.5) * exp(-abs(a.z) * 9.0) * smoothstep(0.10, 0.02, o) * 0.17 * run;
    } else if (id == 10) {
        col = (env * 1.1 + studio * 0.55 + stars(rf.xy / (abs(rf.z) + 0.4) * 1.3) * 0.35) * mix(vec3(0.85, 0.90, 1.0), vec3(1.0), fr) * rimOK * (0.55 + 0.45 * ao);
    } else if (id == 26) {
        vec3 metal = mt < 0.5 ? vec3(1.0, 0.66, 0.26) : vec3(0.10, 0.09, 0.09);
        col = (env * 0.8 + studio * 0.75 + P.c * key * 0.20) * metal * (0.35 + 0.65 * ao) * (0.3 + 0.7 * rimOK) + metal * P.a * 0.035;
        col += P.a * smoothstep(0.012 + px, 0.004, abs(a.y - (a.y < 1.28 ? 1.10 : a.y < 1.68 ? 1.46 : 1.93)) ) * 1.1 * (0.6 + 0.4 * sin(a.x * 6.0 - br)) * calm;
    } else if (id == 56) {
        float rock = 0.5 + 0.5 * tex(vec3(q * 0.9, zl * 0.9), 0.0).r;
        col = P.b * rock * (0.10 + 0.55 * key + 0.35 * back) * ao * 0.42 + P.a * 0.018 + env * 0.06;
        // runes: strokes on a small grid, different in every cell
        float u = a.x * 27.0 / TAU, c = mod(floor(u), 27.0); vec2 gl = vec2((fract(u) - 0.5) * TAU / 27.0 * a.y, a.y - 1.24) / 0.105;
        float dr = 9.0; float h = hash11(c * 1.37 + k * 5.3 + 0.7);
        for (int i = 0; i < 4; i++) {
            float h1 = fract(h * (17.3 + 31.7 * float(i))), h2 = fract(h * (71.9 + 13.1 * float(i))), h3 = fract(h * (113.3 + 7.7 * float(i)));
            vec2 s1 = vec2(floor(h1 * 3.0) - 1.0, floor(h2 * 3.0) - 1.0) * vec2(0.55, 0.95), s2 = vec2(floor(h3 * 3.0) - 1.0, -s1.y / 0.95 + (h1 > 0.5 ? 0.0 : 1.0)) * vec2(0.55, 0.95);
            dr = min(dr, seg(gl, s1, clamp(s2, vec2(-0.55, -0.95), vec2(0.55, 0.95))));
        }
        float on = step(0.19, abs(a.z)) * smoothstep(0.17, 0.14, abs(a.y - 1.24)), wavel = 0.45 + 0.55 * sin(a.x * 3.0 - br + k);
        col += (P.c * smoothstep(0.13 + px * 12.0, 0.05, dr) * 1.5 + P.a * exp(-dr * 3.2) * 0.45) * on * wavel * calm;
        col += P.a * smoothstep(0.03, 0.0, abs(fract(a.x * 9.0 / TAU) - 0.5) * TAU / 9.0 * a.y) * 0.6 * calm;
    } else if (id == 53) {
        vec3 white = vec3(0.80, 0.84, 0.92);
        col = white * (0.030 + 0.16 * key + 0.06 * back + 0.05 * max(n.y, 0.0)) * ao;
        if (mt > 0.5 && mt < 1.5) {                                        // polished floor mirrors the hall
            vec3 rw = vec3(rf.xy, rf.z); float t = 0.0;
            col = env * 0.35 + stars(rf.xy / (abs(rf.z) + 0.4)) * 0.25;
            float zz = fract((zl + rf.z / max(rf.y, 0.05) * 1.9) / gS + 0.0) - 0.5;
            col += P.a * exp(-abs(zz) * 16.0) * 0.20 * smoothstep(0.0, 0.3, rf.y);
            col += neon(abs(abs(q.x) - 1.20), 0.010, d, P.b) * 0.65;
        }
        float inner = box2(a.xy, vec2(1.34, 0.95));
        if (mt < 0.5) col += (neon(abs(abs(a.z) - 0.05), 0.012, d, P.a) * smoothstep(0.05, 0.0, abs(inner)) * 1.0 + neon(abs(inner - 0.05), 0.009, d, P.a) * 0.75) * calm;
        if (mt > 1.5) col += P.b * (smoothstep(0.30, 0.26, abs(q.x)) * 0.10 + exp(-abs(abs(q.x) - 0.28) * 40.0) * 0.8) * step(n.y, -0.5);
    } else if (id == 46) {
        float vein = smoothstep(0.55, 0.85, tex(vec3(q * 0.36, zl * 0.36), 0.0).g);
        vec3 marble = mix(vec3(0.92, 0.90, 0.88), vec3(0.42, 0.40, 0.44), vein * 0.7);
        col = marble * (vec3(0.010, 0.012, 0.026) + P.a * 0.42 * key + vec3(0.045, 0.060, 0.13) * back + P.a * 0.03) * ao;
        col += P.c * fr * 0.14 * rimOK;
        if (mt > 0.5 && n.y > 0.5) col = col * 0.45 + env * 0.30 + P.a * exp(-abs(q.x) * 1.6) * 0.10 * smoothstep(0.0, 14.0, d);
        col += neon(abs(q.y - 1.085), 0.007, d, P.a) * 0.5 * step(abs(n.y), 0.5) * calm;
    } else if (id == 50) {
        float rough = tex(vec3(q * 0.7, zl * 0.7), 0.0).r;
        col = vec3(0.10, 0.09, 0.13) * (0.10 + 0.9 * key + 0.5 * back) * ao * (0.5 + rough) * 0.8 + env * 0.10 * rimOK;
        col += P.a * exp(-max(a.x, 0.0) * 2.4) * (0.05 + 0.18 * key) + P.c * fr * exp(-max(a.x, 0.0) * 1.2) * 0.35 * rimOK;
        col += mix(P.a, P.c, 0.4) * smoothstep(0.60, 0.90, tex(vec3(q * 0.5, zl * 0.5), 0.0).g) * exp(-max(a.x, 0.0) * 1.4) * 0.9 * calm;
    } else if (id == 32) {
        float in_ = clamp(a.x, 0.0, 1.0);
        vec3 c = mix(P.a * vec3(0.7, 0.6, 1.0), P.b * vec3(0.9, 0.7, 1.0), a.y) * mix(0.08, 0.72, in_ * in_);
        col = c * (0.14 + 0.55 * key + 0.20 * back) * (0.4 + 0.6 * ao) + c * powr(facing, 2.0) * 0.55 * in_ + (env * 0.40 + studio * 0.16) * (0.08 + 0.9 * fr) * rimOK;
        col += P.c * smoothstep(0.90, 0.99, a.z) * in_ * 0.35 * calm + c * tex(vec3(q, zl), 0.0).g * 0.25;
        if (mt < 0.5) col = P.a * 0.03 * ao;
    } else if (id == 54) {
        vec3 tint = mix(P.a, P.b, 0.5 + 0.5 * sin(k * 1.3 + a.x * 3.0));
        col = env * 1.3 + stars(rf.xy / (abs(rf.z) + 0.4) * 1.2) * 0.8 + studio * 0.35 + tint * 0.035;
        col += neon(abs(mt), 0.007, d, tint) * 0.75 * calm;
    } else if (id == 42) {
        float fz = tex(a * 0.30 + mt, 1.0).r * 0.7 + 0.3 * tex(a * 2.2 + mt, 0.5).a;
        vec3 mc = mix(P.a, vec3(0.05, 0.75, 0.70), mt * mt);
        col = mc * (0.02 + 0.16 * key + 0.08 * back) * ao * (0.4 + 0.8 * fz) + mc * (0.10 + 0.26 * powr(1.0 - facing, 2.5)) * (0.4 + 0.9 * fz) + P.c * smoothstep(0.93, 1.0, tex(a * 1.4 + mt, 0.0).r) * 0.9 * calm;
    } else if (id == 51) {
        float ribs = 0.80 + 0.20 * cos(atan(a.z, a.x) * 10.0), flick = 0.92 + 0.08 * sin(br + mt * 40.0);
        col = mix(P.a, P.c, powr(facing, 1.5)) * (0.45 + 1.9 * powr(facing, 1.6)) * ribs * flick * (0.75 + 0.5 * mt) * calm;
        col *= smoothstep(0.98, 0.86, abs(a.y)) * 0.8 + 0.2;
    } else if (id == 57) {                       // glass: bends a small galaxy inside
        vec3 rr = refract(v, n, 0.68); vec2 g2 = -a.xy * 1.05 + rr.xy * 0.5;
        g2 = rot(clk(0.0, 0.06, TAU) + mt * 6.3) * g2; float rg = length(g2 * vec2(1.0, 1.7)), tg = atan(g2.y * 1.7, g2.x);
        float arms = 0.5 + 0.5 * cos(2.0 * tg + 5.0 * log(rg + 0.12)), tx = tex(vec3(g2 * 0.7, mt), 0.0).r;
        vec3 c = mix(P.a, P.b, mt);
        col = c * exp(-rg * 3.2) * (0.25 + 1.5 * arms * tx) * 1.5 + vec3(1.0, 0.92, 0.8) * exp(-rg * 13.0) * 2.2 + stars(g2 * 1.4) * 0.5 + nebula(g2 * 1.6, P.sky) * 0.7;
        col = col * smoothstep(0.05, 0.5, facing) + (env * 0.9 + studio * 0.7) * (0.04 + 0.96 * powr(1.0 - facing, 3.0)) * smoothstep(0.0, 0.12, facing);
        col += vec3(1.0) * powr(max(dot(rf, normalize(vec3(-0.4, 0.7, -0.6))), 0.0), 60.0) * 1.2;
        col *= calm;
    } else if (id == 40) {
        float bark = tex(vec3(a.x * 0.25, zl * 0.22, a.z * 0.37), 0.0).r, sap = tex(vec3(a.x * 0.16, zl * 0.15 - clk(0.0, 0.010, 1.0), a.z * 0.37), 0.0).g;
        col = P.b * (0.05 + 0.55 * key + 0.30 * back) * (0.4 + bark) * ao * 0.55 + P.a * fr * 0.10;
        float s2 = smoothstep(0.52, 0.80, sap);
        col += (P.a * s2 * 1.3 + P.c * s2 * s2 * s2 * 1.6 + P.a * smoothstep(0.30, 0.75, sap) * 0.14) * calm;
    } else if (id == 49) {
        vec3 gold = vec3(1.0, 0.60, 0.20);
        col = (env * 0.55 + studio * 0.42 + vec3(1.0, 0.9, 0.75) * powr(max(rf.z, 0.0), 8.0) * 0.30 + stars(rf.xy / (abs(rf.z) + 0.4)) * 0.45) * gold * (0.45 + 0.55 * ao);
        col += gold * vec3(1.0, 0.7, 0.4) * 0.030;
    } else {                                     // 31 space coral
        vec3 c = mix(mix(vec3(1.0, 0.12, 0.35), vec3(1.0, 0.42, 0.12), smoothstep(0.30, 0.55, a.x)), P.b, smoothstep(0.60, 0.72, a.x));
        float hi = smoothstep(0.30, 0.85, a.y);
        col = c * (0.02 + 0.16 * key + 0.08 * back) * ao * (0.15 + hi) + c * a.z * a.z * (0.20 + hi) * 0.85 * (0.7 + 0.3 * sin(br + a.x * 20.0));
        col += mix(c, vec3(1.0), 0.35) * smoothstep(0.72, 0.98, a.z) * (0.3 + hi) * 0.9 * calm;
    }
    float vis = dawn(d);
    acc += tr * col * exp(-d * (id == 49 || id == 31 ? 0.075 : 0.055)) * vis * smoothstep(0.02, 0.5, present(zl));
    hit = min(hit, d);
    tr *= 1.0 - vis * smoothstep(0.0, 0.25, present(zl));
}

// ------------------------------------------------------------------- walls
float lineAA(float dist, float w, float f, float cell) {    // a line that stays smooth however small it gets
    float ww = max(w, f * 0.9);
    float l = (smoothstep(ww * 1.6 + f * 0.5, ww * 0.4, dist) + 0.40 * exp(-dist / (w * 5.0 + f))) * w / ww;
    return mix(l, w * 5.0 / cell, smoothstep(0.14, 0.34, f / cell));
}
float wallR(int id, float th, float zl) {
    float br = clk(0.0, 0.30, TAU), open_ = (1.0 - present(zl)) * 1.9;
    if (id == 4) return 1.30 + 0.34 * sin(zl * 0.42 + br) + 0.13 * sin(th * 3.0 + zl * 0.55 - br) + 0.10 * sin(th * 2.0 - zl * 0.9 + br * 2.0) + open_;
    if (id == 27) { float a = abs(mod(th + 0.045 * zl, TAU / 3.0) - TAU / 6.0); return 0.74 / cos(a) + open_; }
    if (id == 30) { float a = abs(mod(th + 0.7854, TAU / 4.0) - TAU / 8.0); return 1.06 / cos(a) + open_; }
    if (id == 36) return 1.34 + 0.13 * sin(th + zl * 1.05) + 0.035 * sin(3.0 * (th + zl * 1.05)) + 0.10 * sin(zl * 0.3) + open_;
    if (id == 43) return 1.34 + 0.16 * sin(th * 2.0 + zl * 0.30 + br) + 0.08 * sin(zl * 0.5) + open_;
    return 1.40 + 0.10 * sin(th * 2.0 + zl * 0.4) + open_;
}
void walls(int id, Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float d = da + 0.02, lat = length(rd - (path(zc + 4.0) - pc) / 4.0) + 0.14, prev = d;
    bool found = false;
    for (int i = 0; i < 70; i++) {
        vec2 q = pc + rd * d - path(zc + d);
        float s = wallR(id, atan(q.y, q.x), zc + d - z0) - length(q);
        if (s < 0.0) { found = i > 0; break; }
        prev = d; d += max(s * 0.62 / lat, 0.012 + 0.004 * d);
        if (d > db) break;
    }
    if (!found) return;
    float lo = prev, hi = d;
    for (int i = 0; i < 7; i++) {
        float m = 0.5 * (lo + hi); vec2 q = pc + rd * m - path(zc + m);
        if (wallR(id, atan(q.y, q.x), zc + m - z0) - length(q) < 0.0) hi = m; else lo = m;
    }
    d = hi;
    float zl = zc + d - z0, pr = present(zl);
    vec2 q = pc + rd * d - path(zc + d); float r = length(q), th = atan(q.y, q.x), fa = pix * d, fz = pix * d * max(1.0, d / r);
    float br = clk(0.0, 0.30, TAU), flow = clk(0.0, 1.0, TAU);
    vec3 v = normalize(vec3(rd, 1.0));
    float e = 0.012 * (1.0 + 0.3 * d);
    vec3 n = normalize(vec3(-q / r, 0.0) + vec3(vec2(-q.y, q.x) / r * (wallR(id, th + e, zl) - wallR(id, th - e, zl)) / (2.0 * e * r),
                                                (wallR(id, th, zl + e) - wallR(id, th, zl - e)) / (2.0 * e)));
    vec3 rf = reflect(v, n); float facing = clamp(dot(-v, n), 0.0, 1.0);
    vec3 col = vec3(0.0); float al = 1.0;
    float near = smoothstep(0.35, 1.7, d);                                  // calmer right beside the camera
    if (id == 4) {                               // the grid of warped spacetime
        float N = 28.0, S = SEC / floor(SEC / 0.42 + 0.5), u = (th + 0.30 * sin(zl * 0.35 + br) + 0.10 * zl) / TAU * N;
        float l1 = abs(fract(u) - 0.5) * TAU / N * r, l2 = abs(fract(zl / S) - 0.5) * S;
        vec3 ir = mix(mix(P.a, P.b, 0.5 + 0.5 * sin(th * 2.0 + zl * 0.4)), spectrum(facing * 1.4 + zl * 0.05), 0.35);
        float well = 0.5 + 0.5 * sin(zl * 0.42 + br);
        float g = lineAA(l1, 0.0050, fa, TAU / N * r) + lineAA(l2, 0.0050, fz, S) * mix(0.25, 1.0, near);
        col = ir * g * (0.50 + 0.55 * well) * 1.15 + ir * 0.014;
        float nd = smoothstep(0.03 + fa, 0.0, length(vec2(l1, l2 / max(1.0, fz / fa))));
        col += P.c * nd * 0.45 * near; al = 0.55;
    } else if (id == 7) {                        // crystalline facets with ultraviolet veins
        vec2 u = vec2(th / TAU * 9.0, zl / (SEC / floor(SEC / 0.95 + 0.5))), iu = floor(u), fu = u - iu; float f1 = 9.0, f2 = 9.0; vec2 best = vec2(0.0);
        for (int a = -1; a <= 1; a++) for (int b = -1; b <= 1; b++) {
            vec2 o = vec2(a, b), c = iu + o; c.x = mod(c.x, 9.0); float h = hash21(c + 5.0);
            vec2 dv = o + 0.15 + 0.70 * vec2(h, fract(h * 57.3)) - fu; float dd = dot(dv, dv);
            if (dd < f1) { f2 = f1; f1 = dd; best = c; } else if (dd < f2) f2 = dd;
        }
        float edge = (sqrt(f2) - sqrt(f1)) * 0.5, h = hash21(best + 9.0), h2 = fract(h * 91.7);
        vec3 fn = normalize(n + (vec3(h, h2, fract(h * 211.0)) - 0.5) * 0.85); vec3 r2 = reflect(v, fn);
        vec3 env = nebula(r2.xy / (abs(r2.z) + 0.45) * 1.4, P.sky) * 2.4 + P.c * powr(max(r2.z, 0.0), 8.0) * 0.55 + P.a * smoothstep(0.5, 1.0, r2.y) * 0.4;
        float vein = smoothstep(0.50, 0.85, tex(vec3(q * 0.5, zl * 0.5), 0.5).g), pul = 0.55 + 0.45 * sin(flow + h * 6.3 + zl * 0.8);
        col = env * (0.16 + 0.5 * powr(1.0 - facing, 3.0)) + P.a * 0.07 * (0.2 + h);
        col *= vec3(0.72, 0.55, 1.0);
        col += mix(P.a, P.c, 0.35) * (lineAA(edge, 0.010, fz * 0.6, 0.9) * 1.15 + exp(-edge * 11.0) * 0.16) * (0.45 + 0.55 * pul) * mix(0.35, 1.0, near);
        col += P.b * vein * pul * 0.40 * near; al = 0.92;
    } else if (id == 27) {                       // a prism, splitting starlight
        float a = mod(th + 0.045 * zl, TAU / 3.0) - TAU / 6.0, t = 0.74 * tan(a), S = SEC / floor(SEC / 1.8 + 0.5);
        vec4 tx = tex(vec3(t * 0.16, zl * 0.045 + floor((th + 0.045 * zl) / TAU * 3.0) * 0.37, clk(0.0, 0.005, 1.0)), 2.0);
        float x = t * 0.42 + zl * 0.075 + (tx.r - 0.5) * 0.22 - clk(0.0, 0.012, 1.0);
        float band = powr(max(0.5 + 0.5 * sin(zl * 0.62 + t * 1.6 + (tx.a - 0.5) * 2.6 - flow), 0.0), 2.2);
        vec3 sp = spectrum(x); sp = sp * sp * 1.25;
        col = sp * (0.025 + 0.42 * band) * (0.70 + 0.30 * tx.a) + vec3(0.010, 0.010, 0.020);
        float corner = (TAU / 6.0 - abs(a)) * r, fr = abs(fract(zl / S) - 0.5) * S;
        col += P.a * (lineAA(corner, 0.012, fa, 1.0) * 1.3 + lineAA(fr, 0.0060, fz, S) * 0.55 * near + lineAA(abs(fr - 0.10), 0.0030, fz, S) * 0.25 * near);
        col += nebula(rf.xy / (abs(rf.z) + 0.45), P.sky) * 0.7 * powr(1.0 - facing, 2.0); al = 0.72;
    } else if (id == 30) {                       // black and gold, razor-thin lines
        float a = mod(th + 0.7854, TAU / 4.0) - TAU / 8.0, t = 1.06 * tan(a), S = SEC / floor(SEC / 0.90 + 0.5), zi = floor(zl / S);
        float corner = (TAU / 8.0 - abs(a)) * r * 1.4, u = abs(fract(t / 0.424 + 0.5) - 0.5) * 0.424, fr = abs(fract(zl / S) - 0.5) * S;
        float face = floor((th + 0.7854) / (TAU / 4.0)), dg = abs(fract((t / 1.06 * (mod(face + zi, 2.0) * 2.0 - 1.0)) * 0.5 - zl / S * 1.0 + 0.5) - 0.5) * S * 0.75;
        float run = powr(0.5 + 0.5 * sin(zl * 0.55 - flow + face * 1.57), 3.0), run2 = 0.45 + 0.55 * powr(0.5 + 0.5 * sin(zl * 0.35 - flow), 2.0);
        col = P.a * (lineAA(corner, 0.0085, fa, 1.0) * 1.6 + lineAA(u, 0.0028, fa, 0.42) * 0.75 * (0.35 + 1.2 * run));
        col += mix(P.a, P.b, 0.5) * lineAA(fr, 0.0032, fz, S) * 0.90 * run2 * mix(0.2, 1.0, near);
        col += P.a * lineAA(dg, 0.0020, fz, S) * 0.30 * step(0.55, hash21(vec2(mod(face, 4.0), zi))) * near;
        vec3 env = nebula(rf.xy / (abs(rf.z) + 0.45), vec3(0.20, 0.11, 0.03));
        col += env * (0.05 + 0.35 * powr(1.0 - facing, 3.0)); al = 0.96;
    } else if (id == 36) {                       // mother-of-pearl
        vec4 tx = tex(vec3(q * 0.16, zl * 0.16), 2.0), t2 = tex(vec3(q * 0.75, zl * 0.35), 0.5);
        float ph = facing * 0.95 + tx.b * 0.45 + 0.06 * zl + 0.25 * sin(th + zl * 1.05) + 0.06 * t2.a;
        vec3 film = 0.80 + 0.20 * cos(TAU * (ph + vec3(0.0, 0.28, 0.58)));
        float rib = 0.5 + 0.5 * sin(9.0 * (th + zl * 1.05) + tx.a * 3.0), shade = 0.25 + 0.75 * max(dot(n, normalize(vec3(-0.3, 0.9, 0.7))), 0.0);
        col = mix(P.a, film, 0.62) * film * shade * (0.20 + 0.05 * rib) * 1.10;
        col += P.c * powr(max(rf.z, 0.0), 5.0) * 0.28 + film * powr(max(rf.y, 0.0), 6.0) * 0.40 + film * powr(1.0 - facing, 4.0) * 0.12;
        col += mix(P.b, vec3(1.0), 0.4) * lineAA(abs(fract((th + zl * 1.05) / TAU + 0.25) - 0.5) * TAU * r * 0.55, 0.010, fz * 0.7, 3.0) * 0.40 * near;
    } else {                                     // 43 butterfly-wing scales
        float S = SEC / floor(SEC / 0.47 + 0.5), v1 = zl / S, best = 0.0; vec3 c = vec3(0.0); float shade = 0.0, hh = 0.0;
        for (int o = 0; o <= 1; o++) {                                       // a row, and the tips of the one before on top
            float row = floor(v1) - float(o), fv = v1 - row, u = th / TAU * 18.0 + 0.5 * mod(row, 2.0), fu = fract(u) - 0.5;
            float tip = 1.92 - 0.62 * powr(abs(fu) * 2.0, 2.2) - fv, on = o == 0 ? 1.0 : smoothstep(0.0, 0.04 + fz / S, tip);
            float h = hash21(vec2(mod(floor(u), 18.0), row));
            shade = mix(shade, 0.30 + 0.58 * smoothstep(0.0, 1.7, fv), on);
            if (o == 1) shade += (1.0 - smoothstep(0.0, 0.10 + fz / S, abs(tip - 0.05))) * 0.40 * step(0.0, tip) - 0.16 * smoothstep(-0.30, 0.0, tip) * step(tip, 0.0);
            hh = mix(hh, h, on);
        }
        shade = mix(0.66, shade, 0.25 + 0.75 * near); hh = mix(0.5, hh, 0.35 + 0.65 * near);
        float S2 = SEC / floor(SEC / 2.7 + 0.5); vec2 eu = vec2(fract(th / TAU * 4.0 + 0.5 * mod(floor(zl / S2), 2.0)) - 0.5, fract(zl / S2) - 0.5) * vec2(TAU / 4.0 * r, S2);
        float eye = length(eu * vec2(1.0, 0.85)), ir = facing * 1.1 + hh * 0.22 + 0.10 * sin(th * 3.0 + zl) + 0.06 * sin(flow + hh * 20.0);
        c = mix(P.a, P.b, 0.5 + 0.5 * sin(TAU * ir + zl * 0.35));
        c = mix(c, P.c * vec3(0.7, 1.0, 1.0), smoothstep(0.62, 0.52, eye) * smoothstep(0.34, 0.42, eye) * 0.8);
        c = mix(c, vec3(0.95, 0.42, 0.10), smoothstep(0.36, 0.30, eye) * smoothstep(0.18, 0.24, eye) * 0.85);
        c *= 1.0 - 0.80 * smoothstep(0.22, 0.16, eye) * smoothstep(0.05, 0.09, eye);
        c = mix(c, c * c * 1.6, 0.5);
        col = c * shade * (0.17 + 0.42 * powr(max(rf.z, 0.0), 3.0) + 0.16 * smoothstep(0.3, 1.0, rf.y)) * 1.35;
        col += P.c * smoothstep(0.93, 1.0, hh) * (0.4 + 0.4 * sin(flow + hh * 300.0)) * 0.22 * near;
        float vn = abs(fract(th / TAU * 9.0 + 0.12 * sin(zl * 0.8)) - 0.5) * TAU / 9.0 * r;
        col *= 1.0 - 0.75 * smoothstep(0.030 + fa, 0.010, vn);
    }
    float vis = pr * dawn(d);
    acc += tr * col * vis * exp(-d * (id == 4 || id == 30 ? 0.050 : 0.075));
    if (al > 0.5) hit = min(hit, d);
    tr *= 1.0 - al * vis;
}

// -------------------------------------------------------------------- main
void draw(int id, float z0, inout vec3 acc, inout float tr, inout float hit) {
    float da = max(z0 - OV - zc, 0.0), db = min(z0 + SEC + OV - zc, FAR);
    if (db <= da || tr < 0.02) return;
    Portal P = portal(id);
    if (P.family == GAS) gas(id, P, z0, da, db, acc, tr, hit);
    else if (P.family == GATES) gates(id, P, z0, da, db, acc, tr, hit);
    else if (P.family == DISKS) disks(id, P, z0, da, db, acc, tr, hit);
    else if (P.family == STRANDS) strands(id, P, z0, da, db, acc, tr, hit);
    else if (P.family == HANGING) hanging(id, P, z0, da, db, acc, tr, hit);
    else if (P.family == SOLIDS) solids(id, P, z0, da, db, acc, tr, hit);
    else if (P.family == WALLS) walls(id, P, z0, da, db, acc, tr, hit);
    else points(id, P, z0, da, db, acc, tr, hit);
}
vec3 sky, glow; float sea, core; vec3 coreC;
void backdrop(int id, float z0) {               // the backdrop takes the colors of the portals in view
    float x = zc + 7.0 - z0, w = smoothstep(-6.0, 6.0, x) * (1.0 - smoothstep(-6.0, 6.0, x - SEC));
    Portal P = portal(id);
    sky += P.sky * w; glow += P.a * w;
    if (id == 59) sea += w;
    if (id == 60 || id == 46 || id == 5) {      // a source of light far ahead
        float m = w * smoothstep(0.0, 9.0, zc - z0) * (1.0 - smoothstep(SEC - 14.0, SEC - 2.0, zc - z0)) * (id == 60 ? 1.0 : 0.38);
        core += m; coreC = P.c;
    }
}

void main() {
    vec2 uv = (gl_FragCoord.xy - 0.5 * u_resolution) / u_resolution.y;
    T = u_time * u_speed;
    Tp = (u_loop > 0.0 ? u_loop : 60.0 * PORTALS) * u_speed;
    SEC = Tp * SPEED / PORTALS;
    zc = T * SPEED + 5.0;                            // the video opens just inside the first portal
    cPath = vec4(clk(0.083, 0.0, TAU), clk(0.041, 0.0, TAU), clk(0.067, 0.0, TAU), clk(0.029, 0.0, TAU));

    pc = path(zc) + 0.15 * vec2(wave(0.11), sin(clk(0.0, 0.083, TAU) + 1.57));
    vec2 look = (path(zc + 4.0) - pc) / 4.0;
    vec2 acc_ = path(zc + 4.0) - 2.0 * path(zc) + path(zc - 4.0);
    uv = rot(clamp(-0.22 * acc_.x, -0.2, 0.2) + 0.05 * wave(0.053)) * uv;
    rd = uv * 1.35 + look;
    len = sqrt(1.0 + dot(rd, rd));
    pix = 1.35 / u_resolution.y;
    ign = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))
                + 0.61803 * mod(floor(u_time * 24.0 + 0.5), 128.0));

    vec3 col = vec3(0.0);
    float tr = 1.0, hit = FAR;
    sky = glow = coreC = vec3(0.0); sea = core = 0.0;
#if PREV > 0
    backdrop(PREV, (u_s0 - 1.0) * SEC);
    draw(PREV, (u_s0 - 1.0) * SEC, col, tr, hit);
#endif
    backdrop(CUR, u_s0 * SEC);
    draw(CUR, u_s0 * SEC, col, tr, hit);
#if NEXT > 0
    backdrop(NEXT, (u_s0 + 1.0) * SEC);
    draw(NEXT, (u_s0 + 1.0) * SEC, col, tr, hit);
#endif
    vec2 far = (path(zc + 26.0) - pc) / 26.0;
    if (tr > 0.01) {
        vec2 rs = rd; float dim = 1.0;
#if PREV == 59 || CUR == 59 || NEXT == 59
        float y = rd.y - far.y + 0.012;                                    // a mirror-still black ocean
        if (y < 0.0 && sea > 0.0) {
            float dw = 0.92 / max(-y, 0.004);
            float rp = tex(vec3(rd.x * dw * 0.10, dw * 0.10 + zc * 0.10, clk(0.0, 0.010, 1.0)), clamp(log2(dw * 0.35), 0.0, 5.0)).r - 0.5;
            rs = mix(rd, vec2(rd.x, 2.0 * far.y - rd.y - 0.024 + rp * 0.06 / (1.0 + 0.1 * dw)), smoothstep(0.0, 0.5, sea));
            dim = 1.0 - 0.45 * sea;
        }
        col += tr * glow * exp(-abs(y) * 26.0) * 0.10 * sea;
#endif
        col += tr * dim * (nebula(rs, sky) * 0.42 + stars(rs) * 0.55);
    }
    if (core > 0.001) {                                                    // the light ahead
        float a = length(rd - far);
        col += coreC * core * (0.9 * exp(-a * 7.0) + 0.22 * exp(-a * 2.4) + 2.2 * exp(-a * a * 420.0)) * mix(0.35, 1.0, tr);
    }

    // glowing motes drifting in the tunnel, blurred when close to the lens
    float GAPS = floor(Tp * SPEED / 0.62 + 0.5), GAP = Tp * SPEED / GAPS;
    vec3 cD = vec3(clk(0.0, 0.21, TAU), clk(0.0, 0.17, TAU), clk(0.0, 0.6, TAU));
    float k0 = floor(zc / GAP) + 1.0;
    for (int i = 0; i < 12; i++) {
        float k = k0 + float(i), dz = k * GAP - zc;
        float vis = smoothstep(0.12, 0.7, dz) * (1.0 - smoothstep(5.0, 7.2, dz)) * smoothstep(dz * 0.55, dz * 1.35, hit + 0.4);
        if (vis < 0.01) continue;
        vec2 q = pc + rd * dz - path(k * GAP);
        k = mod(k, GAPS);
        vec2 g = (q + 0.10 * vec2(sin(cD.x + k * 1.7), cos(cD.y + k * 2.3))) * 2.1
               + vec2(hash11(mod(k, 997.0) + 0.5), hash11(mod(k, 991.0) + 3.5)) * 9.0;
        vec2 id = floor(g), f = fract(g) - 0.5;
        float h = hash21(id + mod(k, 512.0) * 3.1);
        vis *= smoothstep(1.3, 1.0, length(q));
        if (h < 0.80 || vis < 0.01) continue;
        float rr = length(f - (vec2(fract(h * 71.3), fract(h * 137.9)) - 0.5) * 0.55) / 2.1;
        float size = 0.0042, R = size + (0.016 * abs(dz / 2.6 - 1.0) + 0.0012 * dz) * 0.55;
        float disc = smoothstep(R, R * 0.6, rr) + 0.35 * exp(-rr * rr / (R * R * 2.5));
        col += mix(glow, vec3(1.0, 0.88, 0.70), 0.5) * disc * vis * size * size / (R * R)
             * (8.0 + 3.0 * sin(cD.z + h * 50.0)) * fract(h * 23.7);
    }
    if (any(isnan(col)) || any(isinf(col))) col = vec3(0.0);
    fragColor = vec4(min(max(col, 0.0) * 1.12, 60.0), 1.0);
}
