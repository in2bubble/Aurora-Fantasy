/* Aurora Fantasy - water_dh.glsl
Water reflection and refraction related functions (dh).
*/

#if SUN_REFLECTION > 0
    #if !defined NETHER && !defined THE_END
        float sun_reflection(vec3 fragpos, float smoothstep1) {
            vec3 nfragPos = normalize(fragpos);
            vec3 astro_pos = worldTime > 13200 ? moonPosition : sunPosition;
            vec3 nastroPos = normalize(astro_pos);

            float reflection = 0.0;

            vec3 forward = normalize(mat3(gbufferModelViewInverse) * nastroPos);
            vec3 nFragWorld = normalize(mat3(gbufferModelViewInverse) * nfragPos);

            vec3 worldRef = vec3(0.0, 1.0, 0.0);
            if (abs(dot(forward, worldRef)) > 0.99) worldRef = vec3(0.0, 0.0, 1.0);

            vec3 rightBase = normalize(cross(worldRef, forward));
            vec3 upBase = cross(forward, rightBase);

            float rawX = dot(nFragWorld, rightBase);
            float rawY = dot(nFragWorld, upBase);

            // A round glint with a soft rim, like the sun itself. It used to be
            // a rotated square, which showed up as a diamond on glass.
            float disc = length(vec2(rawX, rawY));
            float size = 1.08 - smoothstep1;
            float frontal_mask = step(0.0, dot(nFragWorld, forward));

            reflection = smoothstep(size, size * 0.6, disc) * frontal_mask;

            return clamp(
                (reflection - 0.165) *
                clamp(lmcoord.y, 0.0, 1.0) *
                (1.0 - rainStrength) * day_blend_float(10.0, 10.0, 5.0), 0.0, 100.0);
        }
    #endif
#endif

// Water of the distant levels, in the look of the water in front of them
// (lib/water_aurora.glsl): the same waves, the same palette graded by depth,
// the same light-in-water absorption. The depth behind the surface is read
// from the Distant Horizons depth buffer.
#include "/lib/water_waves.glsl"

float dh_view_depth(float depth) {
    return 2.0 * dhNearPlane * dhFarPlane / (dhFarPlane + dhNearPlane - (2.0 * depth - 1.0) * (dhFarPlane - dhNearPlane));
}

vec3 get_normals(vec3 bump, vec3 fragpos) {
    // Faces the viewer when the eye is above the surface (see
    // common/water_blocks_fragment.glsl for why).
    float side = (isEyeInWater == 0 && dot(water_normal, fragpos) > 0.0) ? -1.0 : 1.0;
    vec3 n = water_normal * side;
    vec3 b = binormal * side;
    float n_dot_e = abs(dot(n, normalize(fragpos)));
    bump.xy *= 0.35 + 0.65 * n_dot_e;

    mat3 tbn_matrix = mat3(
        tangent.x, b.x, n.x,
        tangent.y, b.y, n.y,
        tangent.z, b.z, n.z
    );

    return normalize(bump * tbn_matrix);
}

// The water body: the bed seen through the surface, dimmed per channel along
// the light's path, over the three-stop palette. vertical_gap returns the
// depth of the water straight down (large when unknown).
vec3 dh_water_body(vec3 fragpos, vec3 wave, vec2 swell, vec3 real_light, out float vertical_gap) {
    vec2 screen_uv = gl_FragCoord.xy * vec2(pixel_size_x, pixel_size_y);
    float surface_depth = dh_view_depth(gl_FragCoord.z);

    vertical_gap = 100.0;
    float path = 0.0;
    if (isEyeInWater == 0) {
        vec3 ray = normalize(fragpos);
        float gap = max(dh_view_depth(texture2D(dhDepthTex1, screen_uv).r) - surface_depth, 0.0);
        path = gap / max(-ray.z, 0.05);
        vertical_gap = path * max(-dot(ray, up_vec), 0.0);
    }

    vec2 bed_uv = screen_uv;
    #if REFRACTION == 1
        bed_uv += wave.xy * (0.075 / (1.0 + length(fragpos) * 0.05));
        if (dh_view_depth(texture2D(dhDepthTex1, bed_uv).r) < surface_depth) {
            bed_uv = screen_uv;
        }
    #endif
    vec3 bed = texture2D(gaux1, bed_uv).rgb;

    float depth_mix = clamp(vertical_gap / 7.0, 0.0, 1.0);
    vec3 shallow = mix(vec3(0.06, 0.19, 0.28), vec3(0.07, 0.24, 0.30), clamp(swell.x + 0.5, 0.0, 1.0));
    vec3 palette = mix(
        mix(shallow, vec3(0.07, 0.10, 0.26), smoothstep(0.0, 0.5, depth_mix)),
        vec3(0.05, 0.04, 0.18),
        smoothstep(0.35, 1.0, depth_mix));
    vec3 time_tint = day_blend(
        vec3(0.12, 0.08, 0.18),
        vec3(0.04, 0.15, 0.25),
        vec3(0.02, 0.06, 0.14));
    vec3 body = (palette + time_tint * 0.3) * real_light;

    vec3 transmittance = vec3(1.0);
    if (isEyeInWater == 0) {
        vec3 extinction = vec3(0.19, 0.12, 0.065) * (WATER_ABSORPTION / 0.035);
        transmittance = exp(-extinction * path) * 0.82;
    }

    return bed * transmittance + body * (1.0 - transmittance);
}

vec4 reflection_calc_dh(vec3 fragpos, vec3 normal, vec3 reflected, vec3 infinite_color, float dither) {
    vec3 pos = camera_to_screen(fragpos + reflected * 768.0);
    float pos_y_normalized = pos.y / RENDER_SCALE;

    float border =
        clamp((1.0 - (max(0.0, abs(pos_y_normalized - 0.5)) * 2.0)) * 50.0, 0.0, 1.0);

    border = clamp(border - pow(pos.y, 10.0), 0.0, 1.0);

    pos.x = abs(pos.x);

    if (pos.x > RENDER_SCALE) {
        pos.x = RENDER_SCALE - (pos.x - RENDER_SCALE);
    }

    vec4 final_reflex;
    if (texture2D(depthtex0, pos.xy).r < 0.999) {
        final_reflex = vec4(infinite_color, border);
    } else {
        final_reflex = vec4(texture2D(gaux1, pos.xy).rgb, border);
    }
    return final_reflex;
}

vec3 water_shader_dh(
    vec3 fragpos,
    vec3 normal,
    vec3 color,
    vec3 sky_reflect,
    vec3 reflected,
    float fresnel,
    float visible_sky,
    float dither,
    vec3 light_color
) {
    vec4 reflection = vec4(0.0);
    float infinite = 1.0;

    #ifdef SSR_REFLECTIONS
        reflection =
            reflection_calc_dh(fragpos, normal, reflected, sky_reflect, dither);
    #endif

    reflection.rgb = mix(
        sky_reflect * visible_sky,
        reflection.rgb,
        reflection.a
    );


    #if SUN_REFLECTION > 0
        #ifndef NETHER
            #ifndef THE_END
                return mix(color, reflection.rgb, fresnel * REFLEX_INDEX) +
                    vec3(sun_reflection(reflect(normalize(fragpos), normal), 0.999)) * light_color * infinite * visible_sky * day_blend(vec3(1.0, 1.0, 0.15), vec3(1.0, 1.0, 0.15), vec3(1.0));       
            #else
                return mix(color, reflection.rgb, fresnel * REFLEX_INDEX);
            #endif
        #else
            return mix(color, reflection.rgb, fresnel * REFLEX_INDEX);
        #endif
    #else
        return mix(color, reflection.rgb, fresnel * REFLEX_INDEX);
    #endif
}
