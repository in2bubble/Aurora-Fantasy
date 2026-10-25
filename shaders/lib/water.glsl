/* Aurora Fantasy - water.glsl
Sun glint and glass reflection functions. The water itself is in water_aurora.glsl.
*/

#include "/lib/ssr_march.glsl"

#if SUN_REFLECTION > 0
    #if !defined NETHER && !defined THE_END
        float sun_reflection(vec3 fragpos, float smoothstep1) {
            vec3 nfragPos = normalize(fragpos);
            vec3 astro_pos = worldTime > 13200 ? moonPosition : sunPosition;
            vec3 nastroPos = normalize(astro_pos);

            // The glint only exists within a few degrees of the sun/moon
            // (the square shape needs roughly cos(7.4 deg) = 0.99, the round
            // one 0.999). Everywhere else the final clamp returns 0, so skip
            // the basis construction and trigonometry for those pixels.
            if (dot(nfragPos, nastroPos) < 0.97) {
                return 0.0;
            }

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

#include "/lib/water_waves.glsl"

//  GLASS

vec4 cristal_reflection_calc(vec3 fragpos, vec3 normal, inout float infinite, float dither) {
    float hit_confidence = 1.0;
    vec3 reflected_vector = reflect(normalize(fragpos), normal);
    vec3 pos = fast_raymarch(
        reflected_vector, fragpos, infinite, hit_confidence, dither);

        vec2 normalized_pos = pos.xy / RENDER_SCALE;
        float border_x = max(-fourth_pow(abs(2.0 * normalized_pos.x - 1.0)) + 1.0, 0.0);
        float border_y = max(-fourth_pow(abs(2.0 * normalized_pos.y - 1.0)) + 1.0, 0.0);
        float border = min(border_x, border_y);
    
    // A missed SSR ray contributes no screen image; cristal_shader then uses
    // its physically stable sky reflection instead of a projected fake hit.
    return vec4(texture2D(gaux1, pos.xy).rgb, border * hit_confidence);
}

vec4 cristal_shader(
    vec3 fragpos,
    vec3 normal,
    vec4 color,
    vec3 sky_reflection,
    float fresnel,
    float visible_sky,
    float dither,
    vec3 light_color
) {
    vec4 reflection = vec4(0.0);
    float infinite = 0.0;

    #if REFLECTION == 1
        reflection = cristal_reflection_calc(fragpos, normal, infinite, dither);
    #endif

    sky_reflection = mix(color.rgb, sky_reflection, visible_sky * visible_sky);

    reflection.rgb = mix(
        sky_reflection,
        reflection.rgb,
        reflection.a
    );

    color.rgb = mix(color.rgb, sky_reflection, fresnel);
    color.rgb = mix(color.rgb, reflection.rgb, fresnel);

    color.a = mix(color.a, 1.0, fresnel);

    #if SUN_REFLECTION > 0
        #ifndef NETHER
            #ifndef THE_END
                return color + vec4(
                    mix(
                            vec3(sun_reflection(reflect(normalize(fragpos), normal), 0.99) * 0.1 * light_color * infinite * day_blend(vec3(1.0, 1.0, 0.15), vec3(1.0, 1.0, 0.15), vec3(1.0))),
                        vec3(0.0),
                        reflection.a
                    ),
                    0.0
                );
            #else
            return color;
        #endif
        #else
            return color;
        #endif
    #else
        return color;
    #endif
}
