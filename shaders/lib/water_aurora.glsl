/* Aurora Fantasy - water_aurora.glsl
Aurora Water: the pack's water, in the pack's palette. It does not march the
volumetric clouds for the sky it reflects, which is what made the pack's
original water heavy.

- Sky mirror. The sky, clouds, aurora, sun and moon a reflection sees have
  already been drawn on screen by the sky and cloud passes. A reflection
  direction lands on the screen where that direction projects, so one read of
  the frame (gaux1) gives the reflected sky exactly, with no parallax, since the
  sky is infinitely far. Only directions that leave the screen, or that
  scenery hides, fall back to the cheap analytic sky, the flat cloud layer and
  the aurora. Glass and ice share the mirror and the fallback, without the
  flat cloud layer.
- Waves: three texture reads near the viewer, two far away, and far water is
  calmed so it mirrors the horizon cleanly (aw_waves in lib/water_waves.glsl).
- Body: the bed seen through the water is dimmed per channel along the light's
  path, red first and blue last, over a depth-graded Aurora palette. The
  refraction keeps things in front of the water from being pulled into it.
- Shoreline: foam at the waterline and thin swash lines that run in along the
  depth contours, glowing faintly in the aurora's teal at night.
- Objects (SSR) are traced only where the reflection is visible at all, and
  the sky is only looked up where they do not cover the reflection.
*/

#ifndef AURORA_WATER_AURORA_GLSL
#define AURORA_WATER_AURORA_GLSL

// View-axis distance of a depth-buffer value, from the projection itself (the
// `far` uniform is only the render distance, not the projection's far plane).
float aw_view_depth(float depth) {
    return gbufferProjection[3][2] / (depth * 2.0 - 1.0 + gbufferProjection[2][2]);
}

// Screen position of a view-space direction: where its point at infinity lands.
vec2 aw_direction_uv(vec3 dir) {
    vec4 clip = gbufferProjection * vec4(dir, 0.0);
    return clip.xy / clip.w * 0.5 + 0.5;
}

// Wave slope onto the surface. At grazing angles the slope is reduced, but a
// third of it is kept so far reflections still ripple.
vec3 aw_surface_normal(vec3 bump, vec3 fragpos) {
    float n_dot_e = abs(dot(water_normal_o, normalize(fragpos)));
    bump.xy *= 0.35 + 0.65 * n_dot_e;

    mat3 tbn_matrix = mat3(
        tangent.x, binormal_o.x, water_normal_o.x,
        tangent.y, binormal_o.y, water_normal_o.y,
        tangent.z, binormal_o.z, water_normal_o.z
    );

    return normalize(bump * tbn_matrix);
}

// The sky a reflection sees in view direction r (flat_r: the same reflection
// off undisturbed water). cloud_layer: 1 to add the flat cloud layer where
// the mirror cannot be used (water), 0 to leave it out (glass, ice).
vec3 aw_reflected_sky(vec3 r, vec3 flat_r, float cloud_layer) {
    vec3 mirrored = vec3(0.0);
    float mirror_weight = 0.0;

    if (r.z < -0.05 && flat_r.z < -0.05) {
        vec2 uv = aw_direction_uv(r);
        vec2 inside = smoothstep(vec2(0.0), vec2(0.08), uv)
            * smoothstep(vec2(0.0), vec2(0.08), 1.0 - uv);
        mirror_weight = inside.x * inside.y;

        if (mirror_weight > 0.0) {
            // Whether that part of the sky is visible is decided with the
            // undisturbed direction, so the edge against scenery stays a
            // clean mirrored line instead of flickering with every ripple;
            // the colour is read with the rippled one.
            // The rippled read must land on sky as well: next to a
            // silhouette it would otherwise pick up the hill or tree there,
            // a reflection of scenery that only SSR may draw.
            vec2 flat_uv = clamp(aw_direction_uv(flat_r), vec2(0.0), vec2(1.0));
            if (scene_depth(flat_uv) < 1.0 || scene_depth(uv) < 1.0) {
                mirror_weight = 0.0;
            } else {
                mirrored = texture2D(gaux1, uv).rgb;
            }
        }
    }

    if (mirror_weight > 0.999) {
        return mirrored;
    }

    // Off screen or hidden: the analytic sky, with
    // the aurora and the flat cloud layer.
    vec3 sky = xyz_to_rgb(mix(current_low_sky_color, hi_sky_color,
        sqrt(clamp(dot(r, up_vec), 0.0001, 1.0))));

    #if !defined NETHER && !defined THE_END
        vec3 r_world = normalize(mat3(gbufferModelViewInverse) * r);
        #ifdef AURORA_REFLECTIONS
            sky += getAurora(r_world, sunPosition);
        #endif
        #if defined CLOUD_REFLECTION && (V_CLOUDS > 0 && !defined UNKNOWN_DIM)
            // A flat pane reflects the sky as sharply as it is seen, so it
            // shows the flat layer's cloud texture without mip levels, which
            // near the horizon (where a pane mostly reflects) breaks up into
            // a streaky pattern. Water's waves hide it, so only water adds it.
            if (cloud_layer > 0.5) {
                sky = get_cloud_flat(r_world, sky, worldposition.xyz, umbral, cloud_color, dark_cloud_color, 1.0);
            }
        #endif
    #endif

    return mix(sky, mirrored, mirror_weight);
}

// The sky reflected in view direction r (flat_r: off undisturbed water), seen
// from above the surface, or the dim surface light seen from below it.
// cloud_layer: see aw_reflected_sky.
vec3 aw_sky_reflect(vec3 r, vec3 flat_r, float cloud_layer) {
    if (isEyeInWater == 0 || isEyeInWater == 2) {
        return aw_reflected_sky(r, flat_r, cloud_layer);
    }
    return xyz_to_rgb(hi_sky_color * .5 * ((float(eyeBrightnessSmooth.y) * .8 + 48.0) * 0.004166666666666667));
}

// The water body: the bed seen through the water (refracted), dimmed per
// channel along the light's path in the water, over the Aurora palette graded
// by how deep the water is. vertical_gap returns the depth of the water
// straight down at this point (for the shoreline; large when unknown).
vec3 aw_water_body(vec3 fragpos, vec3 wave, vec2 swell, vec3 real_light, out float vertical_gap) {
    vec2 screen_uv = gl_FragCoord.xy * vec2(pixel_size_x, pixel_size_y);
    float surface_depth = aw_view_depth(gl_FragCoord.z);

    vertical_gap = 100.0;
    float path = 0.0;
    if (isEyeInWater == 0) {
        vec3 ray = normalize(fragpos);
        float gap = max(aw_view_depth(scene_depth(screen_uv)) - surface_depth, 0.0);
        path = gap / max(-ray.z, 0.05);
        vertical_gap = path * max(-dot(ray, up_vec), 0.0);
    }

    vec2 bed_uv = screen_uv;
    #if REFRACTION == 1
        bed_uv += wave.xy * (0.075 / (1.0 + length(fragpos) * 0.4));
        // Something in front of the water (the shore, a mob) must not be
        // pulled into it.
        if (aw_view_depth(scene_depth(bed_uv)) < surface_depth) {
            bed_uv = screen_uv;
        }
    #endif
    vec3 bed = texture2D(gaux1, bed_uv).rgb;

    // Turquoise shallows, blue-violet mid depth, deep indigo. The shallows
    // drift between turquoise and a cooler aqua with the swell, so the water
    // is never one flat colour.
    float depth_mix = clamp(vertical_gap / 7.0, 0.0, 1.0);
    vec3 shallow = mix(vec3(0.06, 0.19, 0.28), vec3(0.07, 0.24, 0.30), clamp(swell.x + 0.5, 0.0, 1.0));
    vec3 palette = mix(
        mix(shallow, vec3(0.07, 0.10, 0.26), smoothstep(0.0, 0.5, depth_mix)),
        vec3(0.05, 0.04, 0.18),
        smoothstep(0.35, 1.0, depth_mix));
    vec3 time_tint = day_blend(
        vec3(0.12, 0.08, 0.18),   // Sunset: warm violet-amber
        vec3(0.04, 0.15, 0.25),   // Day: crystal clear blue
        vec3(0.02, 0.06, 0.14));  // Night: deep midnight aurora
    vec3 body = (palette + time_tint * 0.3) * real_light;

    // Seen from below the surface the water is not in the way.
    vec3 transmittance = vec3(1.0);
    if (isEyeInWater == 0) {
        vec3 extinction = vec3(0.19, 0.12, 0.065) * (WATER_ABSORPTION / 0.035);
        transmittance = exp(-extinction * path) * 0.82;
    }

    return bed * transmittance + body * (1.0 - transmittance);
}

// Shoreline: foam at the waterline, broken up by the noise, and thin swash
// lines that run in towards it. The lines are drawn in water depth, so they
// follow the shape of the shore. At night they glow faintly in aurora teal.
vec3 aw_shoreline(vec3 color, float vertical_gap, vec3 real_light) {
    // Only where the bed is within a few tenths of a block of the surface, the
    // actual waterline. A shallow pool a block deep is not a shore all over.
    float foam_reach = max(FOAM_WIDTH * 0.3, 0.25);
    float shore = 1.0 - smoothstep(0.0, foam_reach, vertical_gap);
    if (shore <= 0.0) {
        return color;
    }

    float t = frameTimeCounter;
    float n = textureLod(noisetex, worldposition.xz * 0.37 + vec2(t * 0.021, -t * 0.017), 0.0).r;

    float edge_foam = smoothstep(0.62, 0.92, shore + (n - 0.5) * 0.7);
    float swash_phase = vertical_gap / foam_reach * 1.5 + t * 0.35 + n * 1.2;
    float swash = smoothstep(0.86, 1.0, 0.5 + 0.5 * sin(swash_phase * 6.2831853))
        * shore * (1.0 - shore) * 4.0;
    float foam = clamp(edge_foam + swash * 0.55, 0.0, 1.0);

    vec3 foam_color = vec3(0.9, 0.95, 1.0) * FOAM_BRIGHTNESS * real_light
        + vec3(0.2, 0.85, 0.8) * (day_blend_float(0.0, 0.0, 1.0) * 0.06 * swash);

    return mix(color, foam_color, foam * 0.7);
}

// Reflection over the body: objects traced where the reflection shows at all,
// the sky mirror wherever they do not cover it completely, and the sun (or
// moon) glint. flat_reflected is the reflection off undisturbed water.
vec3 aw_compose(
    vec3 color,
    vec3 fragpos,
    vec3 normal,
    vec3 reflected,
    vec3 flat_reflected,
    float fresnel,
    float sky_visible,
    float dither,
    vec3 light_color
) {
    float reflection_blend = fresnel * REFLEX_INDEX;
    float infinite = 1.0;
    vec4 hit = vec4(0.0);

    #if REFLECTION == 1
        if (reflection_blend > 0.02) {
            float hit_confidence;
            vec3 pos = fast_raymarch(reflected, fragpos, infinite, hit_confidence, dither);
            hit = water_reflection_sample(pos, hit_confidence, gaux1);
        }
    #endif

    // Where the traced hit covers the reflection completely (water mirroring
    // the shore, hills, trees), the sky behind it is not looked up at all.
    vec3 reflection = hit.rgb;
    if (hit.a < 1.0) {
        reflection = mix(aw_sky_reflect(reflected, flat_reflected, 1.0) * sky_visible, hit.rgb, hit.a);
    }

    vec3 sun_glint = vec3(0.0);
    #if SUN_REFLECTION > 0 && !defined NETHER && !defined THE_END
        sun_glint = vec3(sun_reflection(reflect(normalize(fragpos), normal), 0.999))
            * light_color * sky_visible
            * day_blend(vec3(1.0, 1.0, 0.35), vec3(1.0, 1.0, 0.35), vec3(1.0));
    #endif

    return mix(color, reflection, reflection_blend) + sun_glint * infinite;
}

#endif // AURORA_WATER_AURORA_GLSL
