// Living Wormhole: gliding down an endless tunnel of glowing gas that never
// stops changing shape. The walls are a real 3D volume, marched ray by ray:
// clouds that absorb and shade each other, threaded with bright plasma
// filaments, lit by knots of light strung along the tunnel. Where the walls
// thin out, soft out-of-focus stars and nebulas show through.
// u_p1: how much the tunnel winds   u_p2: how far the walls morph from round
// u_p3: how open the walls are      u_p4: start of the color journey (locked)
//
// Outputs linear HDR light (see the lens pass in renderer.py).
// Flash safety: nothing that grows with time is multiplied by a drifting
// parameter; lights pass about every 15 seconds.

uniform sampler3D u_noise3d;     // tileable: R cloud, G filaments, B broad, A cloud 2

uniform float u_loop;            // seconds until the video repeats exactly, 0 = never

const int   STEPS = 62;
const float FAR   = 36.0;
const float GRID  = 31.27;       // 1 / log(1.0325): depth steps per e-fold
const float SPEED = 0.62;        // units per second (the tunnel is ~1 unit in radius)

float T;                         // scene time
float Tp;                        // loop length in scene time (0 = no loop)
float KNOT, GAP, GAPS;           // spacing of the lights and motes; motes per loop

// Everything that moves is a wave or a texture drift with phase z*kz + T*w.
// Over one loop z advances by Tp*SPEED and T by Tp; clk() returns the T part
// with w nudged (by at most half a turn per loop, far too little to see) so
// the whole phase advances by an exact multiple of `unit`. The last frame
// then flows into the first. Computed once per pixel, not per sample.
float clk(float kz, float w, float unit) {
    if (Tp > 0.0) {
        float x = Tp * (SPEED * kz + w);
        w += (floor(x / unit + 0.5) * unit - x) / Tp;
    }
    return mod(T * w, unit);
}
vec4 cPath, cTw;                 // clocks of the waves below
vec3 cR0, cR1, cR2;

vec2 path(float z) {
    vec4 a = sin(z * vec4(0.083, 0.041, 0.067, 0.029) + vec4(0.0, 1.3, 2.1, 0.4) + cPath);
    return u_p1 * vec2(1.7 * a.x + a.y, 1.2 * a.z + 0.8 * a.w);
}

// how far the gas is twisted about the axis at depth z (bounded, so it never
// winds up): spirals one way, then the other
float twist(float z) {
    return 2.6 * sin(z * 0.11 + cTw.x) + 1.5 * sin(z * 0.047 + cTw.y);
}

// tunnel radius in direction q/r: breathing caverns and throats, plus 2-, 3-
// and 5-lobed bulges whose size and direction change along z and over time
float radius(vec2 n, float z) {
    vec2 n2 = vec2(n.x * n.x - n.y * n.y, 2.0 * n.x * n.y);
    vec2 n3 = vec2(n2.x * n.x - n2.y * n.y, n2.x * n.y + n2.y * n.x);
    vec2 n5 = vec2(n2.x * n3.x - n2.y * n3.y, n2.x * n3.y + n2.y * n3.x);
    vec3 a = z * vec3(0.21, -0.16, 0.27) + cR0;                     // lobe directions
    vec3 b = sin(z * vec3(0.13, 0.19, 0.11) + cR1);                 // lobe sizes
    vec2 m = sin(z * vec2(0.23, 0.097) + cR2.xy);                   // caverns, throats
    vec3 c = cos(a), e = sin(a);
    float R = 1.12 + 0.26 * m.x + 0.20 * m.y;
    R += u_p2 * (0.26 * (0.6 + 0.4 * b.x) * dot(n2, vec2(c.x, e.x))
               + 0.20 * (0.5 + 0.5 * b.y) * dot(n3, vec2(c.y, e.y))
               + 0.10 * (0.5 + 0.5 * b.z) * dot(n5, vec2(c.z, e.z)));
    return max(R, 0.62);
}

void clocks() {
    Tp = u_loop * u_speed;
    float Lz = Tp * SPEED;
    KNOT = 9.5; GAP = 0.62; GAPS = 0.0;
    if (Tp > 0.0) {
        KNOT = Lz / max(floor(Lz / KNOT + 0.5), 1.0);
        GAPS = floor(Lz / GAP + 0.5);
        GAP = Lz / GAPS;
    }
    cPath = vec4(clk(0.083, 0.0, TAU), clk(0.041, 0.0, TAU), clk(0.067, 0.0, TAU), clk(0.029, 0.0, TAU));
    cTw = vec4(clk(0.11, 0.0, TAU) + 0.5 * sin(clk(0.0, 0.021, TAU)), clk(0.047, -0.017, TAU), 0.0, 0.0);
    cR0 = vec3(clk(0.21, 0.060, TAU), clk(-0.16, 0.047, TAU), clk(0.27, -0.038, TAU));
    cR1 = vec3(clk(0.13, 0.05, TAU), clk(0.19, -0.043, TAU), clk(0.11, 0.036, TAU) + 2.0);
    cR2 = vec3(clk(0.23, 0.031, TAU), clk(0.097, -0.023, TAU), 0.0);
}

// the color journey: a closed loop of hand-picked nebula colors (a plain
// rainbow wheel spends too long on harsh green)
vec3 stop_(int i) {
    i = i % 8;
    return i == 0 ? vec3(0.03, 0.44, 0.55) : i == 1 ? vec3(0.03, 0.17, 0.95) : i == 2 ? vec3(0.27, 0.07, 1.00)
         : i == 3 ? vec3(0.85, 0.07, 0.72) : i == 4 ? vec3(1.00, 0.15, 0.13) : i == 5 ? vec3(1.00, 0.44, 0.09)
         : i == 6 ? vec3(1.00, 0.16, 0.36) : vec3(0.16, 0.09, 0.98);
}
vec3 hue(float h) {
    h = fract(h) * 8.0;
    int i = int(h);
    float f = h - float(i);
    return mix(stop_(i), stop_(i + 1), f * f * (3.0 - 2.0 * f));
}

// deep space outside, slightly out of focus
vec3 space(vec2 d) {
    float a0 = clk(0.0, 0.0045, TAU);               // slow turn and sideways drift
    d = rot(a0) * d + vec2(1.2 * sin(clk(0.0, 0.0018, TAU)), 0.35 * sin(clk(0.0, 0.0037, TAU)));
    // nebula: broad clouds with darker dust in front
    vec4 a = textureLod(u_noise3d, vec3(d * 0.11, 0.13 + clk(0.0, 0.00028, 1.0)), 1.5);
    vec4 b = textureLod(u_noise3d, vec3(d.yx * 0.23 + 0.37, 0.61 - clk(0.0, 0.00028, 1.0)), 1.0);
    float cloud = smoothstep(0.42, 0.95, a.r * 0.65 + b.r * 0.45);
    float dust = smoothstep(0.45, 0.8, b.a);
    vec3 neb = mix(vec3(0.10, 0.16, 0.42), vec3(0.50, 0.12, 0.30), smoothstep(0.3, 0.7, a.a)) * cloud;
    neb += vec3(0.45, 0.30, 0.16) * cloud * cloud * cloud * 0.6;
    vec3 col = (neb * 0.30 + vec3(0.004, 0.006, 0.014)) * (1.0 - 0.75 * dust);
    // stars: soft discs, the way a lens draws points it isn't focused on
    for (int i = 0; i < 3; i++) {
        float s = 9.0 * pow(1.9, float(i));
        vec2 p = d * s + float(i) * 17.3, id = floor(p), f = fract(p) - 0.5;
        float h = hash21(id + float(i) * 7.0), h2 = hash21(id + 31.7);
        if (h < 0.70) continue;
        vec2 o = (vec2(h2, fract(h2 * 57.3)) - 0.5) * 0.5;
        float rad = 0.055 + 0.075 * fract(h * 91.7);
        float r = length(f - o);
        float disc = smoothstep(rad, rad * 0.55, r) * 0.8 + exp(-r * r / (rad * rad * 1.6)) * 0.4;
        float m = pow(fract(h * 13.1), 5.0) * 3.2 + 0.12;
        vec3 tint = mix(vec3(0.65, 0.78, 1.0), vec3(1.0, 0.80, 0.58), fract(h2 * 7.7));
        col += tint * disc * m * (1.0 - 0.6 * dust) * (0.85 + 0.15 * sin(clk(0.0, 0.5 + h2, TAU) + h * 40.0));
    }
    return col;
}

void main() {
    vec2 uv = (gl_FragCoord.xy - 0.5 * u_resolution) / u_resolution.y;
    T = u_time * u_speed;
    float zc = T * SPEED;
    clocks();
    float cGas = clk(0.115, 0.0075, 10.0), cWarp = clk(0.0, 0.0031, 1.0), cFine = clk(0.0, 0.006, 1.0);
    float cHue = clk(0.17, 0.0, TAU);

    // camera: drifts gently off the centre line, looks along the bends and
    // banks into them
    vec2 pc = path(zc) + 0.16 * vec2(sin(clk(0.0, 0.11, TAU)), cos(clk(0.0, 0.083, TAU)));
    vec2 look = (path(zc + 4.0) - pc) / 4.0;
    vec2 acc = path(zc + 4.0) - 2.0 * path(zc) + path(zc - 4.0);
    uv = rot(clamp(-0.30 * acc.x, -0.3, 0.3) + 0.06 * sin(clk(0.0, 0.053, TAU))) * uv;
    vec2 rd = uv * 1.35 + look;                      // ray: (rd * d, d)
    float len = sqrt(1.0 + dot(rd, rd));
    float detail = 128.0 * length(vec2(length(uv) * 1.35, 0.17));
    float lat = length(uv * 1.35) + 0.16;            // how fast it nears the wall

    float ign = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))
                      + 0.61803 * mod(floor(u_time * 24.0 + 0.5), 128.0));

    // color journey: two related hues that travel around the wheel over about
    // ten minutes and differ along the tunnel, so new colors arrive from ahead
    float hc = u_p4 + clk(0.011, 0.0016, 1.0);

    vec3 acc3 = vec3(0.0);
    float tr = 1.0, n0 = 0.0, d0 = 0.10, wsum = 0.0, dsum = 0.0;
    for (int i = 0; i < STEPS; i++) {
        // every pixel steps on the same grid of depths (steps grow with
        // distance) and samples a dithered spot inside each step. The lens
        // pass averages 3x3 pixels, which adds up to the whole step: no
        // slices, ripples or hatching
        float cell = 0.0325 * (d0 + 0.656);
        float d = d0 + ign * cell;
        float z = zc + d;
        vec2 q = pc + rd * d - path(z);
        float r = length(q) + 1e-4;
        float s = r - radius(q / r, z);              // <0 inside the tunnel
        float jump = min(0.55 * (-s - 0.42) / lat, 0.10 * d + 0.5);
        n0 += jump > 2.0 * cell ? floor(log(1.0 + jump / (d0 + 0.656)) * GRID) : 1.0;
        float d1 = 0.756 * exp(n0 / GRID) - 0.656;
        float dt = d1 - d0;

        // knots of light strung along the axis
        float k = (floor(z / KNOT) + 0.5) * KNOT;
        float dk = z - k;
        float edge = smoothstep(0.5 * KNOT, 0.22 * KNOT, abs(dk));
        float knot = edge / (1.0 + 1.1 * dk * dk + 1.6 * r * r);
        float hz = hc + 0.011 * z + 0.05 * sin(z * 0.17 + cHue);
        vec3 lightC = mix(hue(hz + 0.12) * 1.3, vec3(1.0, 0.88, 0.74), 0.22);

        // thin luminous haze fills the tunnel: depth and glow around the lights
        vec3 em = lightC * (0.0010 + knot * 0.040);
        float ab = 0.010;

        if (s > -0.46 && s < 1.7) {
            float lod = clamp(log2(0.6 + d * 0.16), 0.0, 3.0);
            vec2 g = rot(twist(z)) * q;
            vec3 p = vec3(g * 0.30, z * 0.115 + cGas);
            vec4 w = textureLod(u_noise3d, p * 0.5 + vec3(0.2, 0.7, -cWarp), 1.0);
            p += (w.bar - 0.5) * vec3(0.15, 0.15, 0.09);          // churning
            vec4 n = textureLod(u_noise3d, p, lod);
            // skip samples that cannot hold any gas or filament, whatever the
            // fine detail turns out to be (changes nothing in the picture)
            if (s > -0.30 || s + n.r * 0.644 > -0.031) {
            float fine = exp(-d * 0.10) * smoothstep(20.0, 14.0, d);
            vec4 f = vec4(0.5);
            // fine detail: tight across the view, drawn out along the tunnel, and
            // filtered to the sample spacing so it can't shimmer or ripple
            float lodf = max(lod, log2(cell * detail) - 1.4);
            if (d < 20.0) f = textureLod(u_noise3d, vec3(p.xy * 3.3, p.z * 1.5 + cFine), lodf);
            float c = n.r * 0.56 + f.r * 0.44 * fine + 0.22 * (1.0 - fine);

            // wall density: ragged inner surface, thinning outwards, with
            // openings where the broad noise is low
            float open_ = smoothstep(0.60, 0.26, w.a) * u_p3 * 1.35;
            float wall = smoothstep(-0.10, 0.62, s + (c - 0.5) * 1.15 - open_ * 0.55);
            wall *= 1.0 - smoothstep(0.55, 1.65, s + open_ * 0.5);
            float dens = wall * (0.15 + 3.0 * c * c * c);

            float lit = 0.0, key = 0.0;
            if (dens > 0.004) {              // empty space needs no lighting
            // light from the nearest knot rakes along the walls and is dimmed
            // by the gas in its way: this gives the clouds their relief
            vec3 L = normalize(vec3(-q, k - z) + vec3(0.0, 0.0, 1e-3));
            vec3 Lt = vec3(rot(twist(z)) * L.xy * 0.30, L.z * 0.115);
            float toAxis = dot(L.xy, q / r);
            float o1 = textureLod(u_noise3d, p + Lt * 0.11, lod).r;
            float o2 = textureLod(u_noise3d, p + Lt * 0.32, lod + 0.7).r;
            float w1 = smoothstep(-0.10, 0.62, s + toAxis * 0.11 + (o1 - 0.5) * 1.15 - open_ * 0.55);
            float w2 = smoothstep(-0.10, 0.62, s + toAxis * 0.32 + (o2 - 0.5) * 1.15 - open_ * 0.55);
            float occ = w1 * (0.15 + 3.0 * o1 * o1 * o1) * 0.8 + w2 * (0.15 + 3.0 * o2 * o2 * o2) * 1.3;
            lit = exp(-occ * 4.4);
            key = 4.4 * edge / (1.0 + 0.42 * dk * dk + 0.5 * r * r);
            key *= 0.45 + 0.55 * smoothstep(0.3, 4.0, d);        // no glare as a light passes by
            }

            // filaments of plasma, white-hot at the core
            float fil = n.g * 0.62 + f.g * 0.38 * fine + 0.10 * (1.0 - fine);
            float hot = smoothstep(0.40, 0.74, fil) * smoothstep(-0.30, 0.10, s) * exp(-max(s, 0.0) * 1.5);
            vec3 gas = hue(hz + 0.16 * (n.a - 0.5) + 0.12 * s);
            vec3 gas2 = hue(hz + 0.20 + 0.16 * (w.r - 0.5));
            vec3 body = mix(gas, gas2, smoothstep(0.35, 0.75, n.a));
            // dark dust absorbs most of the light it gets; thin gas glows
            float dust = smoothstep(0.50, 0.80, n.r * 0.6 + f.a * 0.4);
            em += dens * lit * key * (body * 3.4 + lightC * 0.30) * (1.0 - 0.80 * dust);
            em += dens * body * 0.10 * (1.0 - 0.7 * dust);
            // gold and rose against cool gas, icy blue against warm gas
            float warm = smoothstep(-0.25, 0.45, body.r - body.b);
            vec3 arc = mix(mix(vec3(1.0, 0.50, 0.18), vec3(1.0, 0.26, 0.46), smoothstep(0.35, 0.65, w.b)),
                           vec3(0.30, 0.62, 1.0), warm);
            em += (mix(arc, vec3(1.0), 0.30 * hot) * hot * 3.4 + vec3(1.0, 0.95, 0.9) * hot * hot * hot * 4.0)
                  * (0.30 + dens) * (0.35 + 0.30 * key);
            ab += dens * 7.0;
            }
        }

        // aerial perspective: distance melts into the light ahead
        float step_ = dt * len;
        float a = 1.0 - exp(-ab * step_);
        vec3 add = tr * em * (ab > 1e-4 ? a / ab : step_);
        add *= exp(-d * 0.030);
        acc3 += add;
        wsum += tr * a; dsum += tr * a * d;
        tr *= 1.0 - a;
        d0 = d1;
        if (tr < 0.02 || d0 > FAR || s > 1.75) break;
    }
    float depth = wsum > 0.02 ? dsum / wsum : FAR;

    // whatever light is left comes from outside, or from the far end
    float into = smoothstep(16.0, FAR, d0);
    vec3 farC = mix(hue(hc + 0.011 * (zc + FAR) + 0.12) * 1.3, vec3(1.0, 0.88, 0.74), 0.4);
    vec3 col = acc3 + tr * mix(space(rd), farC * 0.8, into);

    // glowing motes drifting in the tunnel: sharp at mid distance, large soft
    // discs when they pass close to the lens
    const int LAYERS = 14;
    vec3 cDrift = vec3(clk(0.0, 0.21, TAU), clk(0.0, 0.17, TAU), clk(0.0, 0.6, TAU));
    float k0 = floor(zc / GAP) + 1.0;
    for (int i = 0; i < LAYERS; i++) {
        float k = k0 + float(i), dz = k * GAP - zc;
        float vis = smoothstep(0.12, 0.7, dz) * (1.0 - smoothstep(6.0, 8.4, dz));
        vis *= smoothstep(dz * 0.55, dz * 1.35, depth + 0.4);
        if (vis < 0.01) continue;
        vec2 q = pc + rd * dz - path(k * GAP);
        if (GAPS > 0.0) k = mod(k, GAPS);               // the same motes return each loop
        vec2 drift = 0.10 * vec2(sin(cDrift.x + k * 1.7), cos(cDrift.y + k * 2.3));
        vec2 g = (q + drift) * 2.1 + vec2(hash11(mod(k, 997.0) + 0.5), hash11(mod(k, 991.0) + 3.5)) * 9.0;
        vec2 id = floor(g), f = fract(g) - 0.5;
        float h = hash21(id + mod(k, 512.0) * 3.1);
        vis *= smoothstep(1.0, 0.8, length(q));         // none inside the walls
        if (h < 0.72 || vis < 0.01) continue;
        vec2 o = (vec2(fract(h * 71.3), fract(h * 137.9)) - 0.5) * 0.55;
        float rr = length(f - o) / 2.1;
        float size = 0.0045, coc = 0.016 * abs(dz / 2.6 - 1.0) + 0.0012 * dz;
        float R = size + coc * 0.55;
        float disc = smoothstep(R, R * 0.6, rr) + 0.35 * exp(-rr * rr / (R * R * 2.5));
        float flux = (size * size) / (R * R);
        vec3 mc = mix(hue(hc + 0.011 * (zc + dz) + 0.10), vec3(1.0, 0.86, 0.62), 0.55);
        col += mc * disc * vis * flux * (9.0 + 3.0 * sin(cDrift.z + h * 50.0)) * fract(h * 23.7);
    }

    fragColor = vec4(max(col, 0.0) * 1.12, 1.0);
}
