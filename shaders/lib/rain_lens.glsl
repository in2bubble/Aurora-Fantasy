/* Aurora Fantasy - rain_lens.glsl
Rain on the camera lens (RAIN_LENS): water drops on a window pane or a car's
windscreen. Small drops bead up and fade; bigger ones set off at their own
moment, wander down the glass in an uneven run (each with its own speed, its
own stops and its own meandering path) and leave a thin wet trail along the
path they took. Each drop is a small lens: the image behind it is shown
flipped and bent, with a faint bright rim.

rain_lens(uv) gives the offset to sample the scene at (the bend) and the drop
coverage; the final pass adds the damp film over the whole lens (see
common/final_fragment.glsl). Only used while it rains and the player is out in
the open, so a dry or covered camera pays one comparison.
*/

#ifndef AURORA_RAIN_LENS_GLSL
#define AURORA_RAIN_LENS_GLSL

float rl_hash(float n) {
    return fract(sin(n * 91.3458) * 47453.5453);
}

vec3 rl_hash3(float n) {
    return fract(sin(vec3(n * 12.9898, n * 78.233, n * 39.346)) * 43758.5453);
}

// Sideways position of a drop's path, 0..1 down the run. Every drop meanders
// differently (phase and amount come from its own random numbers).
float rl_path(float p, vec3 n, float seed) {
    return (n.x - 0.5) * 0.36
        + (0.05 + 0.10 * seed) * sin(p * (4.0 + 5.0 * n.y) + n.z * 6.28)
        + 0.025 * sin(p * (13.0 + 9.0 * seed) + n.x * 6.28);
}

// One layer. uv has its x scaled by the aspect ratio, so cells are square in
// width and cell_ratio times taller than wide. Returns the bend in xy and the
// drop coverage in z.
vec3 rl_drops(vec2 uv, float t, float cells, float cell_ratio, float density, float flow, vec2 drift) {
    vec2 st = vec2(uv.x * cells, uv.y * cells / cell_ratio);
    // Every column starts at its own height, so the drops are not in rows.
    st.y += rl_hash(floor(st.x) * 1.7 + 3.1) * 7.0;
    vec2 id = floor(st);
    vec2 gv = fract(st) - 0.5;

    vec3 n = rl_hash3(id.x * 7.0 + id.y * 131.0 + 1.0);
    float seed = rl_hash(id.x * 5.3 + id.y * 17.0 + 2.0);
    float present = smoothstep(density, density - 0.12, n.y);
    if (present <= 0.0) {
        return vec3(0.0);
    }

    // Each drop has its own tempo, and a different run every cycle: some wait,
    // some hurry. The easing differs too (a drop can start slowly and rush,
    // or rush and then crawl), with small stops on the way.
    float tempo = 0.035 + 0.13 * seed * seed;
    float cycle = t * tempo + n.x * 9.0;
    float u = fract(cycle);
    float run = floor(cycle);
    float luck = rl_hash(run * 3.7 + id.x * 11.0 + id.y * 29.0);
    u = pow(u, 0.55 + 0.9 * luck);
    float p = clamp(u + 0.03 * sin(u * 25.1 + n.z * 6.28) * (0.5 + 0.5 * luck), 0.0, 1.0);

    // A drop that is too small to run just sits and beads.
    float runs = smoothstep(0.35, 0.65, seed + 0.2 * luck);
    p = mix(0.12, p, runs);

    float path_seed = rl_hash(run * 1.3 + seed * 7.0);
    vec3 nn = n + vec3(luck * 0.3);
    // The camera's motion moves each drop on its own, not the layer as a
    // whole: a drop hangs on the glass with its own weight and stickiness, so
    // some are pulled aside a lot, some barely, some not at all, and none
    // quite the same way, which also bends the path each one runs along.
    float stick = smoothstep(0.12, 0.40, rl_hash(seed * 13.0 + id.x * 3.0 + id.y));
    vec2 push = vec2(drift.x * cells, drift.y * cells / cell_ratio) * (0.3 + 0.9 * n.z) * stick;
    push += vec2(-push.y, push.x) * (n.x - 0.5) * 0.6;
    push = clamp(push, vec2(-0.28), vec2(0.28));

    float y = 0.40 - p * 0.80 + push.y;
    float x = rl_path(p, nn, path_seed) * runs + push.x;

    // The drop forms, runs, then dries out before the cycle restarts.
    float life = smoothstep(0.0, 0.10, p) * smoothstep(1.0, 0.88, p);
    life = mix(0.55 * smoothstep(0.0, 0.3, fract(cycle)) * smoothstep(1.0, 0.7, fract(cycle)), life, runs);

    // The drop: a rounded blob, a little taller than wide, with an uneven
    // edge (water never makes a perfect ellipse) and a flatter top while it
    // runs. Most are small; big ones are rare.
    vec2 dp = (gv - vec2(x, y)) * vec2(1.0, cell_ratio);
    float radius = 0.045 + 0.12 * seed * seed * seed;
    float wobble = 1.0 + 0.10 * sin(atan(dp.y, dp.x) * 3.0 + n.z * 6.28)
        + 0.06 * sin(atan(dp.y, dp.x) * 5.0 + n.x * 6.28);
    float stretch = 1.0 + 0.30 * runs * smoothstep(0.0, 0.3, p) + 0.9 * flow * runs;
    vec2 q = vec2(dp.x, dp.y / stretch) / wobble;
    float body = smoothstep(radius, radius * 0.60, length(q)) * life * present;

    // What the drop leaves behind on its path: a faint, uneven wet smear and
    // a scatter of tiny residue beads that dry out one by one. No drawn line.
    float trail_len = 0.55 * p * runs * (1.0 + 0.6 * flow);
    float above = gv.y - y;
    float p_there = clamp((0.40 - gv.y) / 0.80, 0.0, 1.0);
    float x_there = rl_path(p_there, nn, path_seed);
    float in_trail = step(0.0, above) * step(above, trail_len) * life * runs;
    float fresh = 1.0 - clamp(above / max(trail_len, 0.001), 0.0, 1.0);

    x_there += push.x * fresh;
    float smear_w = (0.004 + 0.012 * rl_hash(floor(above * 40.0) + id.x * 3.0)) * (0.4 + 0.6 * fresh);
    float smear = smoothstep(smear_w, 0.0, abs(gv.x - x_there)) * in_trail * fresh * 0.16;

    float bands = 26.0;
    float band = floor(gv.y * bands);
    float bh = rl_hash(band * 1.9 + id.x * 13.0 + id.y * 7.0 + run);
    vec2 bead_c = vec2(rl_path(clamp((0.40 - (band + 0.5) / bands) / 0.80, 0.0, 1.0), nn, path_seed)
        + (rl_hash(band + 5.0 + id.x) - 0.5) * 0.05, (band + 0.5) / bands);
    bead_c.x += push.x * fresh;
    float bead_r = 0.010 + 0.026 * bh * bh;
    float bead_d = length((gv - bead_c) * vec2(1.0, cell_ratio));
    float bead_there = step(0.4, bh) * in_trail * smoothstep(0.0, 0.3, fresh + 0.2);
    float bead = smoothstep(bead_r, bead_r * 0.5, bead_d) * bead_there;

    // Bend: a drop flips the image; beads and smear only nudge it.
    vec2 bend = -q / radius * body * 0.9;
    bend += -(gv - bead_c) * vec2(1.0, cell_ratio) / bead_r * bead * present * 0.7;
    float trail = max(smear, bead) * present;

    return vec3(bend, max(body, trail));
}

// Tiny beads that appear, hold and fade, never sliding.
vec3 rl_beads(vec2 uv, float t, float cells, float density) {
    vec2 st = uv * cells;
    vec2 id = floor(st);
    vec2 gv = fract(st) - 0.5;
    vec3 n = rl_hash3(id.x * 3.0 + id.y * 97.0 + 5.0);
    float present = smoothstep(density, density - 0.12, n.y);
    if (present <= 0.0) {
        return vec3(0.0);
    }
    float life = fract(t * (0.02 + 0.04 * n.z) + n.x * 13.0);
    float fade = smoothstep(0.0, 0.12, life) * smoothstep(1.0, 0.55, life);
    vec2 dp = gv - (n.xy - 0.5) * 0.55;
    float radius = 0.04 + 0.11 * n.z * n.z * n.z;
    float body = smoothstep(radius, radius * 0.45, length(dp)) * fade * present;
    return vec3(-dp / radius * body * 0.8, body);
}

// The lens at screen position uv. wet is how hard it rains on the lens (0..1,
// more while looking up, less while looking down or running); drift is how far
// each drop is currently pulled aside (by its own factor) by the camera's
// turning and by the airflow of running, in uv units; flow (0..1) is how much the airflow
// draws them out. Returns the bend in uv units in xy and the drop coverage in z.
vec3 rain_lens(vec2 uv, float aspect, float t, float wet, vec2 drift, float flow) {
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec2 drift_p = vec2(drift.x * aspect, drift.y);

    // The view straight ahead is sparser than the edges but not bare: the
    // damp film (final pass) covers it all, and a few drops cross it.
    float edge = smoothstep(0.10, 0.85, length((uv - 0.5) * vec2(aspect, 1.0)));
    float calm = mix(0.28, 1.0, edge);

    vec3 big = rl_drops(p + vec2(0.13, 0.0), t, 6.0, 1.9, (0.16 + 0.28 * wet) * calm, flow, drift_p);
    vec3 mid = rl_drops(p + vec2(0.41, 0.27), t * 1.15, 11.0, 2.1, (0.22 + 0.32 * wet) * calm, flow, drift_p);
    vec3 beads = rl_beads(p + vec2(0.7, 0.3), t, 22.0, (0.20 + 0.40 * wet) * calm);

    vec3 lens = vec3(0.0);
    lens += big * vec3(0.10, 0.10, 1.0);
    lens += mid * vec3(0.055, 0.055, 1.0);
    lens += beads * vec3(0.028, 0.028, 1.0);

    lens.xy *= mix(0.5, 1.0, edge);
    lens.x /= aspect;
    lens.z = clamp(lens.z, 0.0, 1.0);
    return lens;
}

// Water coming out of the sea (WATER_LENS): a sheet of water covers the lens
// and drains from the top down, its lower edge uneven. wet is 1 just after
// surfacing and falls to 0. Returns the coverage (1 = under the sheet).
float rl_sheet(vec2 uv, float wet) {
    float top = wet * 1.18 - 0.06 + 0.025 * sin(uv.x * 17.0 + 1.3) + 0.012 * sin(uv.x * 47.0 + 4.0);
    return 1.0 - smoothstep(top - 0.02, top + 0.012, uv.y);
}

// Water on the glass bends the picture in slow ripples that run down it.
vec2 rl_sheet_bend(vec2 uv, float t) {
    return vec2(sin(uv.y * 48.0 + t * 2.5 + sin(uv.x * 9.0) * 2.0),
                cos(uv.x * 37.0 - uv.y * 14.0 + t * 2.0)) * 0.0035;
}

// Air bubbles rising across the lens just after diving in (WATER_LENS):
// small clear rings that wobble upwards. amount is 1 at the splash and
// fades to 0 as the bubbles thin out. Returns the bend in uv units in xy and
// the bubble coverage in z.
vec3 rl_bubbles(vec2 uv, float aspect, float t, float amount) {
    vec2 p = vec2(uv.x * aspect, uv.y);
    float cols = 9.0;
    float cx = floor(p.x * cols);
    vec3 lens = vec3(0.0);
    for (int k = 0; k < 2; k++) {
        vec3 n = rl_hash3(cx * 7.0 + float(k) * 31.0 + 3.0);
        if (n.y > amount * 1.3) {
            continue;
        }
        float rise = fract(t * (0.18 + 0.25 * n.z) + n.x * 9.0);
        vec2 c = vec2((cx + 0.35 + 0.30 * n.x) / cols + 0.015 * sin(t * 2.4 + n.z * 6.28 + rise * 9.0),
                      rise * 1.3 - 0.15);
        float r = 0.010 + 0.034 * n.z * n.z;
        vec2 dp = p - c;
        float body = smoothstep(r, r * 0.75, length(dp));
        lens += vec3(-dp / r * body * 0.05, body);
    }
    lens.x /= aspect;
    lens.z = clamp(lens.z, 0.0, 1.0);
    return lens;
}

#endif // AURORA_RAIN_LENS_GLSL
