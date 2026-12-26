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

const int   STEPS = 84;
const float FAR   = 36.0;
const float SPEED = 0.62;        // units per second (the tunnel is ~1 unit in radius)
const float KNOT  = 9.5;         // distance between the lights in the tunnel

float T;                         // scene time

vec2 path(float z) {
    return u_p1 * vec2(1.7 * sin(z * 0.083) + 1.0 * sin(z * 0.041 + 1.3),
                       1.2 * sin(z * 0.067 + 2.1) + 0.8 * sin(z * 0.029 + 0.4));
}

// how far the gas is twisted about the axis at depth z (bounded, so it never
// winds up): spirals one way, then the other
float twist(float z) {
    return 2.6 * sin(z * 0.11 + 0.5 * sin(T * 0.021)) + 1.5 * sin(z * 0.047 - T * 0.017);
}

// tunnel radius in direction q/r: breathing caverns and throats, plus 2-, 3-
// and 5-lobed bulges whose size and direction change along z and over time
float radius(vec2 n, float z) {
    vec2 n2 = vec2(n.x * n.x - n.y * n.y, 2.0 * n.x * n.y);
    vec2 n3 = vec2(n2.x * n.x - n2.y * n.y, n2.x * n.y + n2.y * n.x);
    vec2 n5 = vec2(n2.x * n3.x - n2.y * n3.y, n2.x * n3.y + n2.y * n3.x);
    float a2 = z * 0.21 + T * 0.060, a3 = -z * 0.16 + T * 0.047, a5 = z * 0.27 - T * 0.038;
    float R = 1.12 + 0.26 * sin(z * 0.23 + T * 0.031) + 0.20 * sin(z * 0.097 - T * 0.023);
    R += u_p2 * (0.26 * (0.6 + 0.4 * sin(z * 0.13 + T * 0.05)) * dot(n2, vec2(cos(a2), sin(a2)))
               + 0.20 * (0.5 + 0.5 * sin(z * 0.19 - T * 0.043)) * dot(n3, vec2(cos(a3), sin(a3)))
               + 0.10 * (0.5 + 0.5 * sin(z * 0.11 + T * 0.036 + 2.0)) * dot(n5, vec2(cos(a5), sin(a5))));
    return max(R, 0.62);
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
    d = rot(T * 0.004) * d + vec2(T * 0.0021, 0.35 * sin(T * 0.0037));
    // nebula: broad clouds with darker dust in front
    vec4 a = textureLod(u_noise3d, vec3(d * 0.11, 0.13 + T * 0.00021), 1.5);
    vec4 b = textureLod(u_noise3d, vec3(d.yx * 0.23 + 0.37, 0.61 - T * 0.00017), 1.0);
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
        col += tint * disc * m * (1.0 - 0.6 * dust) * (0.85 + 0.15 * sin(T * (0.5 + h2) + h * 40.0));
    }
    return col;
}

void main() {
    vec2 uv = (gl_FragCoord.xy - 0.5 * u_resolution) / u_resolution.y;
    T = u_time * u_speed;
    float zc = T * SPEED;

    // camera: drifts gently off the centre line, looks along the bends and
    // banks into them
    vec2 pc = path(zc) + 0.16 * vec2(sin(T * 0.11), cos(T * 0.083));
    vec2 look = (path(zc + 4.0) - pc) / 4.0;
    vec2 acc = path(zc + 4.0) - 2.0 * path(zc) + path(zc - 4.0);
    uv = rot(clamp(-0.30 * acc.x, -0.3, 0.3) + 0.06 * sin(T * 0.053)) * uv;
    vec2 rd = uv * 1.35 + look;                      // ray: (rd * d, d)
    float len = sqrt(1.0 + dot(rd, rd));
    float lat = length(uv * 1.35) + 0.16;            // how fast it nears the wall

    float ign = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))
                      + 0.61803 * mod(floor(u_time * 24.0 + 0.5), 128.0));

    // color journey: two related hues that travel around the wheel over about
    // ten minutes and differ along the tunnel, so new colors arrive from ahead
    float hc = u_p4 + T * 0.0016;

    vec3 acc3 = vec3(0.0);
    float tr = 1.0, d = 0.10 + 0.05 * ign, wsum = 0.0, dsum = 0.0;
    for (int i = 0; i < STEPS; i++) {
        float z = zc + d;
        vec2 q = pc + rd * d - path(z);
        float r = length(q) + 1e-4;
        float s = r - radius(q / r, z);              // <0 inside the tunnel
        float dt = max(0.024 * d + 0.016, 0.55 * (-s - 0.42) / lat);
        // stagger the samples in the distance (hides slicing); clean up close
        dt *= 1.0 + (ign - 0.5) * 0.30 * smoothstep(1.5, 4.5, d);
        dt = min(dt, 0.10 * d + 0.5);

        // knots of light strung along the axis
        float k = (floor(z / KNOT) + 0.5) * KNOT;
        float dk = z - k;
        float edge = smoothstep(0.5 * KNOT, 0.22 * KNOT, abs(dk));
        float knot = edge / (1.0 + 1.1 * dk * dk + 1.6 * r * r);
        float hz = hc + 0.011 * z + 0.05 * sin(z * 0.17);
        vec3 lightC = mix(hue(hz + 0.12) * 1.3, vec3(1.0, 0.88, 0.74), 0.22);

        // thin luminous haze fills the tunnel: depth and glow around the lights
        vec3 em = lightC * (0.0010 + knot * 0.040);
        float ab = 0.010;

        if (s > -0.46 && s < 1.7) {
            float lod = clamp(log2(0.6 + d * 0.16), 0.0, 3.0);
            vec2 g = rot(twist(z)) * q;
            vec3 p = vec3(g * 0.30, z * 0.115 + T * 0.0075);
            vec4 w = textureLod(u_noise3d, p * 0.53 + vec3(0.2, 0.7, -T * 0.0031), 1.0);
            p += (w.bar - 0.5) * vec3(0.15, 0.15, 0.09);          // churning
            vec4 n = textureLod(u_noise3d, p, lod);
            float fine = exp(-d * 0.10) * smoothstep(20.0, 14.0, d);
            vec4 f = vec4(0.5);
            if (d < 20.0) f = textureLod(u_noise3d, p * 3.3 + vec3(0.0, 0.0, T * 0.006), lod + 0.1);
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

        // aerial perspective: distance melts into the light ahead
        float step_ = dt * len;
        float a = 1.0 - exp(-ab * step_);
        vec3 add = tr * em * (ab > 1e-4 ? a / ab : step_);
        add *= exp(-d * 0.030);
        acc3 += add;
        wsum += tr * a; dsum += tr * a * d;
        tr *= 1.0 - a;
        d += dt;
        if (tr < 0.02 || d > FAR || s > 1.75) break;
    }
    float depth = wsum > 0.02 ? dsum / wsum : FAR;

    // whatever light is left comes from outside, or from the far end
    float into = smoothstep(16.0, FAR, d);
    vec3 farC = mix(hue(hc + 0.011 * (zc + FAR) + 0.12) * 1.3, vec3(1.0, 0.88, 0.74), 0.4);
    vec3 col = acc3 + tr * mix(space(rd), farC * 0.8, into);

    // glowing motes drifting in the tunnel: sharp at mid distance, large soft
    // discs when they pass close to the lens
    const int LAYERS = 14;
    const float GAP = 0.62;
    float k0 = floor(zc / GAP) + 1.0;
    for (int i = 0; i < LAYERS; i++) {
        float k = k0 + float(i), dz = k * GAP - zc;
        float vis = smoothstep(0.12, 0.7, dz) * (1.0 - smoothstep(6.0, 8.4, dz));
        vis *= smoothstep(dz * 0.55, dz * 1.35, depth + 0.4);
        if (vis < 0.01) continue;
        vec2 q = pc + rd * dz - path(k * GAP);
        vec2 drift = 0.10 * vec2(sin(T * 0.21 + k * 1.7), cos(T * 0.17 + k * 2.3));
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
        vec3 mc = mix(hue(hc + 0.011 * k * GAP + 0.10), vec3(1.0, 0.86, 0.62), 0.55);
        col += mc * disc * vis * flux * (9.0 + 3.0 * sin(T * 0.6 + h * 50.0)) * fract(h * 23.7);
    }

    fragColor = vec4(max(col, 0.0) * 1.12, 1.0);
}
