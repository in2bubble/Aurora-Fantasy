float shadow_sample(sampler2DShadow s, vec3 c) {
    return texture(s, c);
}

#if defined COLORED_SHADOW && defined STAINED_GLASS_LIGHT
    uniform mat4 shadowProjection;

    // Shadow-map depth is zNDC * 0.2 * 0.5 + 0.5 (see get_shadow_pos), so one
    // block along the light direction is 0.1 * |shadowProjection[2][2]|.
    float stained_reach_depth() {
        return STAINED_GLASS_REACH * 0.1 * abs(shadowProjection[2][2]);
    }

    // 1 where the occluder above this receiver is within the reach, 0 beyond.
    // The shadow depth texture only answers "is this depth behind the stored
    // one?", so the reach is asked twice (full and 60%) and averaged, which
    // fades the coloured light out instead of cutting it at a hard edge. The
    // stored depth is the nearest layer, i.e. the pane, because translucent
    // geometry is in both depth textures on this Iris version.
    float stained_reach(sampler2DShadow depth_texture, vec3 receiver) {
        float reach_depth = stained_reach_depth();
        return 0.5 * (
            shadow_sample(depth_texture, vec3(receiver.xy, receiver.z - reach_depth))
            + shadow_sample(depth_texture, vec3(receiver.xy, receiver.z - reach_depth * 0.6)));
    }
#endif

// Profile-scaled rotated disk sampling. The per-frame rotation works with TAA
// to smooth the penumbra while SHADOW_SAMPLES controls the actual quality cost.
vec2 aurora_shadow_disk_offset(int sample_index, float dither, float radius) {
    float sample_position = float(sample_index) + 0.5;
    float sample_radius = sqrt(sample_position / float(SHADOW_SAMPLES));
    float sample_angle = sample_position * 2.399963229728653
        + dither * 6.283185307179586;
    // The penumbra is a deliberate soft blur, so its width is kept in world
    // space: maps below 1536 use the same offset as 1536 instead of a wider
    // one, which lets a smaller (cheaper) shadow map look as soft as before.
    return vec2(cos(sample_angle), sin(sample_angle))
        * sample_radius * radius / max(float(shadowMapResolution), 1536.0);
}

vec3 get_shadow(vec3 the_shadow_pos, float dither) {
    #if SHADOW_TYPE == 0
        return vec3(shadow_sample(shadowtex1, the_shadow_pos));
    #else
        float shadow_dist = length(the_shadow_pos.xy - 0.5) * 2.0;
        float adaptive_blur = SHADOW_BLUR * (1.0 + shadow_dist * 1.5);
        float z_bias = (0.5 + dither) * 0.00002;
        float shadow_sum = 0.0;

        for (int i = 0; i < SHADOW_SAMPLES; i++) {
            vec2 offset = aurora_shadow_disk_offset(i, dither, adaptive_blur);
            shadow_sum += shadow_sample(
                shadowtex1,
                vec3(the_shadow_pos.xy + offset, the_shadow_pos.z - z_bias)
            );
        }

        return vec3(shadow_sum / float(SHADOW_SAMPLES));
    #endif
}

#if defined COLORED_SHADOW
    // Point-sampled shadow colour. Bilinear filtering blended the edge texels
    // of every cutout caster (cactus, leaves, grass...) with empty texels, which
    // gave them a fractional alpha plus a green chroma and made them read as
    // stained glass (green rim on their shadows).
    vec4 shadow_color_fetch(vec2 uv) {
        ivec2 size = textureSize(shadowcolor0, 0);
        return texelFetch(shadowcolor0, clamp(ivec2(uv * vec2(size)), ivec2(0), size - 1), 0);
    }

    vec3 get_colored_shadow(vec3 the_shadow_pos, float dither) {
        #if SHADOW_TYPE == 0
            float shadow_detector = shadow_sample(shadowtex0, the_shadow_pos);
            float shadow_black = shadow_sample(shadowtex1, the_shadow_pos);

            vec3 final_color = vec3(1.0);
            vec4 colored_tex = shadow_color_fetch(the_shadow_pos.xy);
            float colored_chroma = max(max(colored_tex.r, colored_tex.g), colored_tex.b)
                - min(min(colored_tex.r, colored_tex.g), colored_tex.b);

            // Iris 1.11 stores a translucent pane in both depth textures on
            // Minecraft 26.2, so the old depth-difference test never ran.
            // Its alpha and chroma remain reliable: use them as transmitted
            // sunlight before falling back to an ordinary opaque shadow.
            #ifdef STAINED_GLASS_LIGHT
            if (shadow_detector < 1.0 && colored_tex.a < 0.98
                && colored_chroma > 0.08) {
                vec3 glass_tint = colored_tex.rgb / max(
                    max(colored_tex.r, max(colored_tex.g, colored_tex.b)),
                    0.001);
                float transmission = mix(0.52, 0.86,
                    clamp(1.0 - colored_tex.a, 0.0, 1.0));
                vec3 glass_light = clamp(mix(vec3(0.08), glass_tint, 0.92)
                    * transmission * STAINED_GLASS_LIGHT_STRENGTH,
                    vec3(0.0), vec3(1.0));
                // Beyond the reach the pane no longer tints this surface.
                return mix(vec3(1.0), glass_light,
                    stained_reach(shadowtex0, the_shadow_pos));
            }
            #endif

            if (shadow_detector < 1.0
                && abs(shadow_black - shadow_detector) > 0.000001) {
                float alpha_complement = 1.0 - colored_tex.a;
                final_color = mix(
                    colored_tex.rgb,
                    vec3(1.0),
                    alpha_complement
                ) * alpha_complement;
            }

            final_color = mix(final_color, vec3(0.0), 1.0 - shadow_black);
            #ifdef STAINED_GLASS_LIGHT
            // Preserve the chroma of stained glass instead of washing it into
            // white. The lift keeps dark colours visible on a floor while
            // opaque blocks still produce a true shadow.
            final_color = mix(final_color, vec3(1.0), 0.06);
            final_color *= STAINED_GLASS_LIGHT_STRENGTH;
            #endif
            final_color = saturate(final_color, 1.5);
            return clamp(
                final_color * (1.0 - shadow_detector) + shadow_detector,
                vec3(0.0),
                vec3(1.0)
            );
        #else
            float shadow_dist = length(the_shadow_pos.xy - 0.5) * 2.0;
            float adaptive_blur = SHADOW_BLUR * (1.0 + shadow_dist * 1.5);
            float z_bias = (0.5 + dither) * 0.00002;
            vec3 final_color = vec3(0.0);

            for (int i = 0; i < SHADOW_SAMPLES; i++) {
                vec2 offset = aurora_shadow_disk_offset(
                    i,
                    dither,
                    adaptive_blur
                );
                vec3 sample_pos = vec3(
                    the_shadow_pos.xy + offset,
                    the_shadow_pos.z - z_bias
                );
                float detector = shadow_sample(shadowtex0, sample_pos);
                // A fully lit sample contributes exactly 1.0 whatever the
                // other two buffers hold, so skip their reads.
                if (detector >= 1.0) {
                    final_color += vec3(1.0);
                    continue;
                }
                float black = shadow_sample(shadowtex1, sample_pos);
                vec4 color_sample = shadow_color_fetch(the_shadow_pos.xy + offset);

                vec3 processed = vec3(1.0);
                float sample_chroma = max(max(color_sample.r, color_sample.g), color_sample.b)
                    - min(min(color_sample.r, color_sample.g), color_sample.b);

                #ifdef STAINED_GLASS_LIGHT
                if (detector < 1.0 && color_sample.a < 0.98
                    && sample_chroma > 0.08) {
                    vec3 glass_tint = color_sample.rgb / max(
                        max(color_sample.r, max(color_sample.g, color_sample.b)),
                        0.001);
                    float transmission = mix(0.52, 0.86,
                        clamp(1.0 - color_sample.a, 0.0, 1.0));
                    processed = mix(vec3(0.08), glass_tint, 0.92)
                        * transmission * STAINED_GLASS_LIGHT_STRENGTH;
                    // Beyond the reach the pane no longer tints this surface.
                    processed = mix(vec3(1.0), processed,
                        stained_reach(shadowtex0, sample_pos));
                    // Do not let the opaque-depth comparison darken the
                    // transmitted-light result a second time.
                    black = 1.0;
                    detector = 0.0;
                } else
                #endif
                if (detector < 1.0
                    && abs(black - detector) > 0.000001) {
                    float alpha_complement = 1.0 - color_sample.a;
                    processed = mix(
                        color_sample.rgb,
                        vec3(1.0),
                        alpha_complement
                    ) * alpha_complement;
                }

                processed = mix(processed, vec3(0.0), 1.0 - black);
                processed = clamp(
                    mix(processed, vec3(1.0), detector),
                    vec3(0.0),
                    vec3(1.0)
                );
                final_color += processed;
            }

            final_color /= float(SHADOW_SAMPLES);
            #ifdef STAINED_GLASS_LIGHT
            final_color = mix(final_color, vec3(1.0), 0.06);
            final_color *= STAINED_GLASS_LIGHT_STRENGTH;
            #endif
            return saturate(final_color, 1.5);
        #endif
    }
#endif
