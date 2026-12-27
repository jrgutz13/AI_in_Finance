// Portals Compilation: one endless tunnel made of very different portals.
// Every portal owns a stretch of the tunnel, one minute long. The next one
// already hangs in the dark centre ahead, grows as you approach, and you fly
// into it while the last one slides past the edges of the frame: no cuts and
// no crossfades, and the last portal leads back into the first.
//
// Portals are variations on families of building blocks:
//   GAS     marched volume of glowing gas (as in the Living Wormhole)
//   GATES   glowing line-art gates hanging across the tunnel
//   STREAMS strands of energy winding along the tunnel
//   VINES   hanging luminous vines
//   ARCHES  solid, polished architecture with glowing inlays
// u_p1: how much the tunnel winds (locked)
//
// Outputs linear HDR light (see the lens pass in renderer.py).
// Everything is a function of the place in the current portal, or a wave that
// completes whole cycles per loop (see clk), so the loop is exact.

uniform sampler3D u_noise3d;     // tileable: R cloud, G filaments, B broad, A cloud 2
uniform float u_loop;            // seconds until the video repeats exactly

const int   PORTALS = 5;
const float FAR   = 38.0;
const float SPEED = 0.62;        // units per second (the tunnel is ~1 unit in radius)
const float GRID  = 31.27;       // 1 / log(1.0325): depth steps per e-fold
const float OV    = 2.2;         // neighbouring portals overlap this far
const int GAS = 0, GATES = 1, STREAMS = 2, VINES = 3, ARCHES = 4;

float T, Tp;                     // scene time, loop length in scene time
float SEC;                       // length of one portal along the tunnel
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
    if (id == 0) return Portal(GAS,     vec3(0.10, 0.10, 0.95), vec3(0.50, 0.06, 0.95), vec3(0.55, 0.45, 1.00), vec3(0.14, 0.10, 0.45));
    if (id == 1) return Portal(GATES,   vec3(1.00, 0.52, 0.12), vec3(1.00, 0.72, 0.32), vec3(1.00, 0.86, 0.60), vec3(0.16, 0.07, 0.22));
    if (id == 2) return Portal(STREAMS, vec3(1.00, 0.50, 0.10), vec3(0.06, 0.24, 1.00), vec3(0.75, 0.85, 1.00), vec3(0.05, 0.09, 0.26));
    if (id == 3) return Portal(VINES,   vec3(0.04, 0.80, 0.34), vec3(0.45, 0.95, 0.22), vec3(1.00, 0.70, 0.25), vec3(0.04, 0.17, 0.20));
    return              Portal(ARCHES,  vec3(0.04, 0.70, 0.75), vec3(0.10, 0.35, 0.95), vec3(0.45, 1.00, 0.95), vec3(0.05, 0.42, 0.50));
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
    vec3 neb = mix(tint, tint.gbr * 0.8 + tint * 0.4, smoothstep(0.35, 0.75, a.a)) * cloud + tint * cloud * cloud * cloud * 1.2;
    return (neb * 0.9 + vec3(0.003, 0.004, 0.010)) * (1.0 - 0.7 * dust);
}
vec3 stars(vec2 d) {
    d = rot(clk(0.0, 0.0045, TAU)) * d;
    vec3 col = vec3(0.0);
    for (int i = 0; i < 3; i++) {
        float s = 9.0 * pow(1.9, float(i));
        vec2 p = d * s + float(i) * 17.3, id = floor(p), f = fract(p) - 0.5;
        float h = hash21(id + float(i) * 7.0), h2 = hash21(id + 31.7);
        if (h < 0.84) continue;
        vec2 o = (vec2(h2, fract(h2 * 57.3)) - 0.5) * 0.5;
        float rad = 0.05 + 0.07 * fract(h * 91.7), r = length(f - o);
        float disc = smoothstep(rad, rad * 0.55, r) * 0.8 + exp(-r * r / (rad * rad * 1.6)) * 0.4;
        vec3 tint = mix(vec3(0.65, 0.78, 1.0), vec3(1.0, 0.80, 0.58), fract(h2 * 7.7));
        col += tint * disc * (pow(fract(h * 13.1), 5.0) * 3.2 + 0.12)
             * (0.85 + 0.15 * sin(clk(0.0, 0.5 + h2, TAU) + h * 40.0));
    }
    return col;
}

// a glowing line of half-width w seen at distance dist from its centre, at
// depth d: hot core, tight halo, wide halo (never thinner than a pixel)
vec3 neon(float dist, float w, float d, vec3 col) {
    float px = pix * d, ww = max(w, 0.75 * px);
    float core = smoothstep(ww + px, ww - px, dist) * (w / ww);
    float halo = exp(-dist / (w * 1.6 + px)) * 1.1 + w / (w + dist * 3.0) * exp(-dist * 3.2) * 0.55;
    return mix(col, vec3(1.0, 0.95, 0.88), 0.25) * core * 2.3 + col * halo * 0.9 * min(1.0, w / px + 0.35);
}

// --------------------------------------------------------------------- gas
void gas(Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float lat = length(rd - (path(zc + 4.0) - pc) / 4.0) + 0.16;
    float detail = 128.0 * length(vec2(lat - 0.16, 0.17));
    float n0 = max(0.0, floor(log((da + 0.656) / 0.756) * GRID));
    float d0 = 0.756 * exp(n0 / GRID) - 0.656;
    float cGas = clk(0.0, 0.0075, 2.0), cW = clk(0.0, 0.0031, 1.0), cF = clk(0.0, 0.006, 1.0);
    float t1 = clk(0.0, 0.031, TAU), t2 = clk(0.0, 0.060, TAU), t3 = clk(0.0, 0.047, TAU);
    for (int i = 0; i < 62; i++) {
        float cell = 0.0325 * (d0 + 0.656), d = d0 + ign * cell, z = zc + d, zl = z - z0;
        vec2 q = pc + rd * d - path(z);
        float r = length(q) + 1e-4;
        vec2 n = q / r, n2 = vec2(n.x * n.x - n.y * n.y, 2.0 * n.x * n.y);
        vec2 n3 = vec2(n2.x * n.x - n2.y * n.y, n2.x * n.y + n2.y * n.x);
        float R = 1.12 + 0.20 * sin(zl * 0.23 + t1) + 0.24 * dot(n2, sin(zl * 0.21 + t2 + vec2(1.57, 0.0)))
                + 0.16 * dot(n3, sin(t3 - zl * 0.16 + vec2(1.57, 0.0)));
        float pr = present(zl), s = r - max(R, 0.62) - (1.0 - pr) * 0.9;     // opens up at its ends
        float jump = min(0.55 * (-s - 0.42) / lat, 0.10 * d + 0.5);
        n0 += jump > 2.0 * cell ? floor(log(1.0 + jump / (d0 + 0.656)) * GRID) : 1.0;
        float d1 = 0.756 * exp(n0 / GRID) - 0.656, dt = d1 - d0;

        float KN = SEC / 4.0, k = (floor(zl / KN) + 0.5) * KN, dk = zl - k;
        float edge = smoothstep(0.5 * KN, 0.22 * KN, abs(dk)) * pr;
        vec3 em = P.c * edge / (1.0 + 1.1 * dk * dk + 1.6 * r * r) * 0.035;
        float ab = 0.006;
        if (s > -0.46 && s < 1.7 && pr > 0.01) {
            float lod = clamp(log2(0.6 + d * 0.16), 0.0, 3.0);
            // ribbons: strong steady spiral inwards, so the gas reads as plasma
            // ribbons rather than cloud
            mat2 tw = rot(zl * 0.42 + 1.1 * sin(zl * 0.13));
            vec2 g = tw * q;
            vec3 p = vec3(g * 0.30, zl * 0.085 + cGas);
            vec4 w = textureLod(u_noise3d, p * 0.5 + vec3(0.2, 0.7, -cW), 1.0);
            p += (w.bar - 0.5) * vec3(0.15, 0.15, 0.09);
            vec4 c0 = textureLod(u_noise3d, p, lod);
            float fine = exp(-d * 0.10) * smoothstep(20.0, 14.0, d);
            vec4 f = vec4(0.5);
            if (d < 20.0) f = textureLod(u_noise3d, vec3(p.xy * 3.3, p.z * 1.5 + cF), max(lod, log2(cell * detail) - 1.4));
            float c = c0.r * 0.56 + f.r * 0.44 * fine + 0.22 * (1.0 - fine);
            float open_ = smoothstep(0.60, 0.26, w.a) * 0.7;
            float wall = smoothstep(-0.10, 0.62, s + (c - 0.5) * 1.15 - open_ * 0.55)
                       * (1.0 - smoothstep(0.55, 1.65, s + open_ * 0.5));
            float dens = wall * (0.15 + 3.0 * c * c * c) * pr, lit = 0.0, key = 0.0;
            if (dens > 0.004) {
                vec3 L = normalize(vec3(-q, k - zl) + vec3(0.0, 0.0, 1e-3));
                vec3 Lt = vec3(tw * L.xy * 0.30, L.z * 0.085);
                float ax = dot(L.xy, n);
                float o1 = textureLod(u_noise3d, p + Lt * 0.11, lod).r, o2 = textureLod(u_noise3d, p + Lt * 0.32, lod + 0.7).r;
                float w1 = smoothstep(-0.10, 0.62, s + ax * 0.11 + (o1 - 0.5) * 1.15 - open_ * 0.55);
                float w2 = smoothstep(-0.10, 0.62, s + ax * 0.32 + (o2 - 0.5) * 1.15 - open_ * 0.55);
                lit = exp(-4.4 * (w1 * (0.15 + 3.0 * o1 * o1 * o1) * 0.8 + w2 * (0.15 + 3.0 * o2 * o2 * o2) * 1.3));
                key = 4.4 * edge / (1.0 + 0.42 * dk * dk + 0.5 * r * r) * (0.45 + 0.55 * smoothstep(0.3, 4.0, d));
            }
            float fil = c0.g * 0.62 + f.g * 0.38 * fine + 0.10 * (1.0 - fine);
            float hot = smoothstep(0.38, 0.72, fil) * smoothstep(-0.30, 0.10, s) * exp(-max(s, 0.0) * 1.5) * pr;
            vec3 body = mix(P.a, P.b, smoothstep(0.35, 0.68, c0.a));
            float dust = smoothstep(0.50, 0.80, c0.r * 0.6 + f.a * 0.4);
            em += dens * lit * key * (body * 3.6 + P.c * 0.30) * (1.0 - 0.80 * dust) + dens * body * 0.12 * (1.0 - 0.7 * dust);
            em += (mix(P.c, vec3(1.0), 0.25 * hot) * hot * 3.6 + vec3(1.0) * hot * hot * hot * 3.0) * (0.30 + dens) * (0.35 + 0.30 * key);
            ab += dens * 7.0;
        }
        em *= dawn(d); ab *= dawn(d);
        ab = max(ab, 1e-4);
        float st = dt * len, a = 1.0 - exp(-ab * st);
        acc += tr * em * a / ab * exp(-d * 0.030);
        hit = tr > 0.5 && tr * (1.0 - a) <= 0.5 ? d : hit;
        tr *= 1.0 - a;
        d0 = d1;
        if (tr < 0.02 || d0 > db || s > 1.75 && pr > 0.9) break;
    }
}

// ------------------------------------------------------------------- gates
float seg(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
// Metatron's Cube: 13 circles, every centre joined to every other. The
// figure is folded into one 30-degree wedge. Returns (circles, lines).
vec2 metatron(vec2 p) {
    const vec2 h = vec2(0.5, 0.8660254);
    float a = atan(p.y, p.x);                               // fold to 0..30 degrees
    a = abs(mod(a + TAU / 12.0, TAU / 6.0) - TAU / 12.0);
    p = length(p) * vec2(cos(a), sin(a));
    vec2 A1 = vec2(1.0, 0.0), A2 = vec2(2.0, 0.0), B1 = h, B2 = h * 2.0, G1 = vec2(0.5, -h.y), G2 = vec2(1.0, -2.0 * h.y);
    float c = min(abs(length(p) - 0.5), min(abs(length(p - A1) - 0.5), abs(length(p - A2) - 0.5)));
    c = min(c, abs(length(p - B1) - 0.5));
    float l = min(seg(p, vec2(0.0), A2), min(seg(p, A1, B1), seg(p, A2, B2)));
    l = min(l, min(seg(p, B1, G1), seg(p, B2, G2)));
    l = min(l, min(seg(p, A1, vec2(-0.5, h.y)), seg(p, A2, vec2(-1.0, 2.0 * h.y))));
    l = min(l, min(seg(p, B2, G1), seg(p, G2, B1)));
    return vec2(c, l);
}
void gates(Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float n = floor(SEC / 2.7 + 0.5), S = SEC / n;
    float k0 = ceil((zc + da - z0) / S - 0.5);
    for (int i = 0; i < 22; i++) {
        float k = k0 + float(i), zl = (k + 0.5) * S, d = z0 + zl - zc;
        if (d > db) break;
        float pr = present(zl);
        if (d < 0.04 || pr < 0.01) continue;
        vec2 q = pc + rd * d - path(z0 + zl);
        float dir = mod(k, 2.0) * 2.0 - 1.0;
        q = rot(dir * (clk(0.0, 0.055, TAU / 6.0) + k * 0.12)) * q;
        // gates open up from a point as a portal begins and widen away at its end
        float sc = 0.74 * mix(1.0, 1.7, 1.0 - pr) * (1.0 + 0.05 * wave(0.21));
        vec2 m = metatron(q / sc) * sc;
        float r = length(q);
        // light runs along the lines
        float run = 0.62 + 0.38 * sin(r * 5.0 - clk(0.0, 1.1, TAU) + k * 1.9);
        float w = 0.0062 * min(1.0, d / 1.1);                // stays a thin line up close
        // flash safety: a gate's lines sweep over the screen ever faster as it
        // passes, so they calm down on the way: first the fine spokes, then
        // the circles, which stay as a soft outline until they leave the frame
        float calmL = smoothstep(0.9, 2.6, d), calmC = 0.10 + 0.90 * smoothstep(0.5, 2.3, d);
        float fade = pr * exp(-d * 0.13) * smoothstep(0.04, 0.35, d) * 1.25 * dawn(d);
        vec3 line = neon(m.y, w * 0.75, d, P.a) * 0.42 * run * calmL + neon(m.x, w * 1.25, d, mix(P.a, P.b, 0.35)) * 0.70 * (0.6 + 0.4 * run) * calmC;
        // a breath of lit dust in the plane of each gate
        vec4 du = textureLod(u_noise3d, vec3(q * 0.35, k * 0.137 + clk(0.0, 0.004, 1.0)), 0.5);
        line += P.a * smoothstep(0.45, 0.9, du.r) * exp(-r * r * 0.45) * 0.16 * calmL;
        acc += tr * line * fade;
        tr *= 1.0 - 0.05 * pr * exp(-r * r * 0.4);
    }
}

// ----------------------------------------------------------------- streams
// two streams of braided filaments winding round each other: a double helix
void streams(Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float d = da + 0.04 + ign * 0.03 * (1.0 + da);
    float spin = clk(0.0, 0.10, TAU), flow = clk(0.0, 1.7, TAU), br = clk(0.0, 0.35, TAU);
    for (int i = 0; i < 130; i++) {
        float z = zc + d, zl = z - z0, pr = present(zl);
        vec2 q = pc + rd * d - path(z);
        float r = length(q) + 1e-4, th = atan(q.y, q.x), near = 9.0;
        vec3 em = vec3(0.0);
        float wmin = 0.8 * pix * d;
        const float W = 0.85;
        float R = (0.98 + 0.13 * sin(zl * 0.31)) * mix(2.6, 1.0, pr), slope = 1.0 / sqrt(1.0 + R * R * W * W);
        for (int s = 0; s < 2; s++) {
            float da_ = mod(th - W * zl - spin - float(s) * 3.14159 + 3.14159, TAU) - 3.14159;
            vec2 u = vec2(r - R, da_ * min(r, R * 1.3) * slope);
            float side = s == 0 ? 1.0 : -1.0;
            // braid: filaments circling the middle of the stream
            vec2 v = rot(side * (zl * 1.9 + br)) * u;
            float a7 = mod(atan(v.y, v.x) + TAU / 14.0, TAU / 7.0) - TAU / 14.0, rv = length(v);
            float ring = 0.17 + 0.05 * sin(zl * 0.9 + float(s) * 2.0);
            float d1 = length(rv * vec2(cos(a7), sin(a7)) - vec2(ring, 0.0));
            float a4 = mod(atan(u.y, u.x) - side * (zl * 3.1) + TAU / 6.0, TAU / 3.0) - TAU / 6.0;
            float d2 = length(length(u) * vec2(cos(a4), sin(a4)) - vec2(0.055, 0.0));
            vec3 c = s == 0 ? P.a : P.b;
            float w1 = max(0.0045, wmin), w2 = max(0.007, wmin);
            float pulse = 0.55 + 0.45 * sin(zl * 2.3 - flow + float(s) * 1.7);
            em += c * (0.0045 / (d1 * d1 + w1 * w1)) * 0.032 * (0.7 + 0.6 * pulse);
            em += mix(c, vec3(1.0, 0.96, 0.9), 0.45) * (0.007 / (d2 * d2 + w2 * w2)) * 0.040 * (0.4 + 1.1 * pulse);
            em += c * exp(-dot(u, u) * 11.0) * 0.26;                      // glowing sheath
            near = min(near, min(d1, d2));
        }
        // a cage of fine counter-winding threads further out
        float a18 = mod(th + 0.30 * zl + spin, TAU / 12.0) - TAU / 24.0;
        float Ro = 1.62 + 0.22 * sin(zl * 0.27 + 1.0) + (1.0 - pr) * 2.0, d3 = length(vec2(r - Ro, a18 * r * 0.83));
        float w3 = max(0.007, wmin);
        em += mix(P.b, P.c, 0.35) * (0.004 / (d3 * d3 + w3 * w3)) * 0.040 * (0.5 + 0.5 * sin(zl * 1.1 + flow));
        near = min(near, d3);
        float dt = clamp(near * 0.55 / len, 0.0025 + 0.0035 * d, 0.30 + 0.05 * d);
        acc += tr * em * pr * dt * exp(-d * 0.045) * dawn(d);
        d += dt;
        if (d > db) break;
    }
}

// ------------------------------------------------------------------- vines
void vines(Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    float d = da + 0.03 + ign * 0.03 * (1.0 + da);
    float sw1 = clk(0.0, 0.42, TAU), sw2 = clk(0.0, 0.27, TAU), tw = clk(0.0, 0.9, TAU);
    float n = floor(SEC / 0.58 + 0.5), C = SEC / n;
    for (int i = 0; i < 88; i++) {
        float z = zc + d, zl = z - z0, pr = present(zl);
        vec2 q = pc + rd * d - path(z);
        // one vine per cell of a grid seen from above; the camera's corridor
        // is an arch they hang around
        vec2 g = vec2(q.x, zl) / C, id = floor(g), f = (g - id - 0.5) * C;
        float h = hash21(id + 3.7), h2 = hash21(id + 91.3), h3 = fract(h * 37.7);
        float xc = (id.x + 0.5) * C;
        float end = 0.85 - 2.5 * smoothstep(0.25, 1.35, abs(xc)) - 0.75 * (h2 - 0.25) + (1.0 - pr) * 2.8;
        float up = q.y - end;                                             // height above the tip
        vec2 sway = 0.075 * vec2(sin(sw1 + h * 6.3 + q.y * 0.9), sin(sw2 + h2 * 6.3 + q.y * 0.7)) * smoothstep(3.2, 0.0, q.y);
        vec2 o = (vec2(h, h3) - 0.5) * C * 0.42 + sway, e = f - o;
        float border = C * 0.5 - max(abs(f.x), abs(f.y));
        float near = 9.0, wmin = 0.8 * pix * d;
        vec3 em = vec3(0.0);
        float ab = 0.0;
        if (h3 > 0.08 && abs(xc) < 5.5) {
            float below = max(-up, 0.0), ds = length(vec3(e, below));      // the stem
            float ws = max(0.0045, wmin);
            float tip = exp(-max(up, 0.0) * 1.1);
            vec3 c = mix(P.a, P.b, tip * 0.9);
            em += c * (0.0045 / (ds * ds + ws * ws)) * 0.022;
            // slender leaves, alternating round the stem, glowing brighter to the tip
            float lg = 0.165, ly = up / lg + h * 5.0, li = floor(ly), la = li * 2.4 + h2 * 6.3;
            float fy = (ly - li - 0.5) * lg;
            vec2 ld = vec2(cos(la), sin(la));
            float along = dot(e, ld);
            vec3 lp = vec3(along - 0.032, dot(e, vec2(-ld.y, ld.x)), fy + (along - 0.032) * 0.8);
            float dl = up > 0.02 ? length(lp * vec3(0.75, 1.7, 1.0)) - 0.027 : 9.0;
            float wl = max(0.006, wmin), dl0 = max(dl, 0.0);
            float glint = 0.6 + 0.4 * sin(tw + li * 1.3 + h * 20.0);
            em += c * (0.006 / (dl0 * dl0 + wl * wl)) * 0.034 * (0.45 + 1.3 * tip) * glint;
            ab += smoothstep(0.012, 0.0, dl) * 9.0;
            // a drop of golden light at the tip
            float db_ = max(length(vec3(e, up)) - 0.018, 0.0), wb = max(0.008, wmin);
            em += P.c * (0.008 / (db_ * db_ + wb * wb)) * 0.11 * (0.7 + 0.3 * sin(tw + h2 * 30.0));
            near = min(min(ds, max(dl, 0.0)), db_ + 0.004);
        }
        float dt = clamp(min(near * 0.6, max(border, 0.0) * 0.8 + 0.05) / len, 0.009 + 0.011 * d, 0.30 + 0.03 * d);
        float a = 1.0 - exp(-ab * pr * dt * dawn(d));
        acc += tr * em * pr * dt * exp(-d * 0.075) * dawn(d);
        tr *= 1.0 - a;
        d += dt;
        if (d > db || tr < 0.02) break;
    }
}

// ------------------------------------------------------------------ arches
// polished obsidian frames, each turned a little against the last
float archShape(vec2 p) {                       // <0 inside the opening
    vec2 b = abs(p - vec2(0.0, -0.42)) - vec2(0.98, 0.80);
    float box = length(max(b, 0.0)) + min(max(b.x, b.y), 0.0);
    return min(box, length(p - vec2(0.0, 0.36)) - 0.98);
}
float aS, aN;                                   // spacing, count
vec3 archSpace(vec3 p, float z0, out float k) { // to the frame of the nearest arch
    float zl = p.z - z0;
    k = clamp(floor(zl / aS), 0.0, aN - 1.0);
    vec2 q = p.xy - path(p.z);
    float turn = k * 0.3927 + 0.20 * wave(0.05);
    float grow = mix(2.4, 1.0, present((k + 0.5) * aS));
    return vec3(rot(turn) * q / grow, zl - (k + 0.5) * aS);
}
float arch(vec3 p, float z0) {
    float k;
    vec3 a = archSpace(p, z0, k);
    float o = archShape(a.xy);
    float body = max(abs(a.z) - 0.34, max(-o, o - 0.62));
    float lip = max(abs(a.z) - 0.42, max(0.10 - o, o - 0.30));            // raised moulding
    return min(body, lip) - 0.012;
}
void arches(Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    aN = floor(SEC / 1.95 + 0.5); aS = SEC / aN;
    float d = da + 0.02, s = 1.0;
    bool found = false;
    for (int i = 0; i < 80; i++) {
        s = arch(vec3(pc + rd * d, zc + d), z0);
        if (s < 0.0008 * d + 0.0006) { found = true; break; }
        d += max(s * 0.62 / len * 1.0, 0.004);
        if (d > db) break;
    }
    // glowing inlay lines: seen on the arches in front of the hit point
    float k;
    if (found) {
        vec3 p = vec3(pc + rd * d, zc + d);
        vec2 e = vec2(0.0015 * (1.0 + d), 0.0);
        vec3 n = normalize(vec3(arch(p + e.xyy, z0) - arch(p - e.xyy, z0), arch(p + e.yxy, z0) - arch(p - e.yxy, z0),
                                arch(p + e.yyx, z0) - arch(p - e.yyx, z0)));
        vec3 a = archSpace(p, z0, k);
        vec4 g = textureLod(u_noise3d, vec3(a.xy * 0.45, a.z * 0.45 + k * 0.31), 0.0);
        n = normalize(n + (g.rab - 0.5) * 0.16);
        vec3 v = normalize(vec3(rd, 1.0)), r = reflect(v, n);
        float fr = 0.05 + 0.60 * pow(1.0 - max(dot(-v, n), 0.0), 4.0);
        // what the polished stone mirrors: the nebula, and the light ahead
        vec3 env = nebula(r.xy / (abs(r.z) + 0.45) * 1.4, P.sky) * 2.2 + P.a * pow(max(r.z, 0.0), 6.0) * 0.45
                 + P.b * pow(max(-r.y, 0.0), 3.0) * 0.20;
        float o = archShape(a.xy), ao = clamp(arch(p + n * 0.16, z0) / 0.16, 0.15, 1.0);
        env *= smoothstep(0.0, 0.22, dot(-v, n));               // no sparkling rims
        vec3 col = env * (fr + 0.06) * ao;
        col += P.a * 0.020 * ao;                                           // faint body color
        col += P.c * smoothstep(0.70, 1.0, g.g) * 0.10;                   // luminous veins in the stone
        // inlaid light along the opening and inside the reveal
        float px = pix * d;
        float l1 = abs(o - 0.36);
        float run = 0.65 + 0.35 * sin(atan(a.y, a.x) * 2.0 - clk(0.0, 0.8, TAU) + k);
        col += neon(l1, 0.010, d, P.a) * run * 0.9;
        col += mix(P.a, P.b, 0.5) * exp(-abs(a.z) * 9.0) * smoothstep(0.10, 0.02, o) * 0.17 * run;
        float vis = dawn(d);
        acc += tr * col * exp(-d * 0.055) * vis * smoothstep(0.02, 0.5, present(p.z - z0));
        hit = min(hit, d);
        tr *= 1.0 - vis;
    }
}

void draw(int fam, Portal P, float z0, float da, float db, inout vec3 acc, inout float tr, inout float hit) {
    if (fam == GAS) gas(P, z0, da, db, acc, tr, hit);
    else if (fam == GATES) gates(P, z0, da, db, acc, tr, hit);
    else if (fam == STREAMS) streams(P, z0, da, db, acc, tr, hit);
    else if (fam == VINES) vines(P, z0, da, db, acc, tr, hit);
    else arches(P, z0, da, db, acc, tr, hit);
}

void main() {
    vec2 uv = (gl_FragCoord.xy - 0.5 * u_resolution) / u_resolution.y;
    T = u_time * u_speed;
    Tp = max(u_loop, 60.0 * float(PORTALS)) * u_speed;
    SEC = Tp * SPEED / float(PORTALS);
    float zt = T * SPEED;
    zc = zt + 5.0;                                   // the video opens just inside the first portal
    cPath = vec4(clk(0.083, 0.0, TAU), clk(0.041, 0.0, TAU), clk(0.067, 0.0, TAU), clk(0.029, 0.0, TAU));

    pc = path(zc) + 0.15 * vec2(wave(0.11), sin(clk(0.0, 0.083, TAU) + 1.57));
    vec2 look = (path(zc + 4.0) - pc) / 4.0;
    vec2 acc_ = path(zc + 4.0) - 2.0 * path(zc) + path(zc - 4.0);
    uv = rot(clamp(-0.22 * acc_.x, -0.2, 0.2) + 0.05 * wave(0.053)) * uv;
    ign = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))
                + 0.61803 * mod(floor(u_time * 24.0 + 0.5), 128.0));

    pix = 1.35 / u_resolution.y;
    rd = uv * 1.35 + look;
    len = sqrt(1.0 + dot(rd, rd));

    vec3 col = vec3(0.0);
    float tr = 1.0, hit = FAR;
    float s0 = floor(zc / SEC);
    vec3 sky = vec3(0.0), glow = vec3(0.0);
    for (int i = -1; i <= 1; i++) {
        float si = s0 + float(i), z0 = si * SEC;
        float da = max(z0 - OV - zc, 0.0), db = min(z0 + SEC + OV - zc, FAR);
        Portal P = portal(int(mod(si, float(PORTALS))));
        // the backdrop takes the colors of the portals in view
        float wsky = smoothstep(-6.0, 6.0, zc + 7.0 - z0) * (1.0 - smoothstep(-6.0, 6.0, zc + 7.0 - z0 - SEC));
        sky += P.sky * wsky;
        glow += P.a * wsky;
        if (db <= da || tr < 0.02) continue;
        draw(P.family, P, z0, da, db, col, tr, hit);
    }
    if (tr > 0.01) col += tr * (nebula(rd, sky) * 0.55 + stars(rd) * 0.6);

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
        if (h < 0.76 || vis < 0.01) continue;
        float rr = length(f - (vec2(fract(h * 71.3), fract(h * 137.9)) - 0.5) * 0.55) / 2.1;
        float size = 0.0042, R = size + (0.016 * abs(dz / 2.6 - 1.0) + 0.0012 * dz) * 0.55;
        float disc = smoothstep(R, R * 0.6, rr) + 0.35 * exp(-rr * rr / (R * R * 2.5));
        col += mix(glow, vec3(1.0, 0.88, 0.70), 0.5) * disc * vis * size * size / (R * R)
             * (8.0 + 3.0 * sin(cD.z + h * 50.0)) * fract(h * 23.7);
    }
    fragColor = vec4(max(col, 0.0) * 1.12, 1.0);
}
