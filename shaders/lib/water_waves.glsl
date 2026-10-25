/* Aurora Fantasy - water_waves.glsl
Wave slope (surface normal) from the wave noise texture: aw_waves(), three
layers. Shared by the water surface and the caustic shadow pass
(common/shadow_fragment.glsl, through water_caustic_normal), so the light
pattern on the bed follows the waves seen on the water.
*/

#ifndef AURORA_WATER_WAVES_GLSL
#define AURORA_WATER_WAVES_GLSL

// Water waves: three layers. A broad swell; a crossing
// chop carried by the swell (domain warp, so it bends along the big waves
// instead of tiling over them); and fine ripples only near the viewer, where
// they can be seen. Far away those ripples alias into glitter, so they are not
// read there, and far water is calmed so it mirrors the horizon cleanly.
// p is the horizontal world position, dist the view distance (0 = full
// detail). swell returns the broad layer, reused for colour variation.
vec3 aw_waves(vec2 p, float dist, float rain, float sky_visible, out vec2 swell) {
    float t = frameTimeCounter;
    float rain_here = rain * sky_visible;

    vec2 w1 = textureLod(noisetex, p * 0.045 + vec2(t * 0.021, t * 0.014), 0.0).rg - 0.5;
    swell = w1;

    vec2 chop_coord = mat2(0.766, -0.643, 0.643, 0.766) * p * 0.11
        + vec2(-t * 0.034, t * 0.019) + w1 * 0.4;
    vec2 w2 = textureLod(noisetex, chop_coord, 0.0).rg - 0.5;

    vec2 slope = w1 * 0.95 + w2 * 0.75;

    float near_detail = 1.0 - smoothstep(20.0, 52.0, dist);
    if (near_detail > 0.0) {
        vec2 ripple_coord = mat2(0.5, -0.866, 0.866, 0.5) * p * 0.31
            + vec2(t * 0.06, -t * 0.045) + w2 * 0.3;
        vec2 w3 = textureLod(noisetex, ripple_coord, 0.0).rg - 0.5;
        // Rain roughens the small ripples.
        slope += w3 * (0.45 + rain_here * 0.9) * near_detail;
    }

    slope *= mix(1.0, 0.55, smoothstep(48.0, 160.0, dist)) * (1.0 - rain_here * 0.25);

    return normalize(vec3(slope, WATER_TURBULENCE * (1.0 - rain_here * 0.4)));
}

// Wave normal for the caustics. world is the absolute world position of the
// water surface.
vec3 water_caustic_normal(vec3 world, float rain) {
    vec2 swell;
    return aw_waves(world.xz - world.y * 0.2, 0.0, rain, 1.0, swell);
}

#endif // AURORA_WATER_WAVES_GLSL
