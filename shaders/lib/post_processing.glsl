/* __   ______________
  / /  /  _/_  __/ __/
 / /___/ /  / / / _/
/____/___/ /_/ /___/

Aurora Fantasy 5.6.1 - post_processing.glsl #include "/lib/post_processing.glsl"
Utilities, effects and fake effects. - Utilidades, efeitos e efeitos falsos. */





#if AA_TYPE == 3
    vec3 sharpen_cas(sampler2D image, vec3 block_color, vec2 coords, float radius, float force) {
        vec2 px = vec2(1.0 / viewWidth, 1.0 / viewHeight) * radius * clamp(viewHeight / 1080, 1.0, 2.0);

        vec3 c  = block_color;
        vec3 l  = textureLod(image, coords - vec2(px.x, 0.0), 0.0).rgb;
        vec3 r  = textureLod(image, coords + vec2(px.x, 0.0), 0.0).rgb;
        vec3 t  = textureLod(image, coords - vec2(0.0, px.y), 0.0).rgb;
        vec3 b  = textureLod(image, coords + vec2(0.0, px.y), 0.0).rgb;
        vec3 tl = textureLod(image, coords + vec2(-px.x, -px.y), 0.0).rgb;
        vec3 tr = textureLod(image, coords + vec2(px.x, -px.y), 0.0).rgb;
        vec3 bl = textureLod(image, coords + vec2(-px.x, px.y), 0.0).rgb;
        vec3 br = textureLod(image, coords + vec2(px.x, px.y), 0.0).rgb;

        float lc = luma(c);
        float ll = luma(l); 
        float lr = luma(r);
        float lt = luma(t); 
        float lb = luma(b);

        float gx = abs(ll - lr);
        float gy = abs(lt - lb);
        float edgeWeight = clamp(gx + gy, 0.0, 1.0);

        float contrast = max(
            max(max(length(c - l), length(c - r)), max(length(c - t), length(c - b))),
            max(max(length(c - tl), length(c - tr)), max(length(c - bl), length(c - br)))
        );

        vec3 edge_dir_recon = ((l + r) * gx + (t + b) * gy) / max(0.0001, (gx + gy) * 2.0);
        vec3 blurred = (c + l + r + t + b + tl + tr + bl + br) / 9.0;
        vec3 spatialSharpen = c + (c - blurred) * force * 1.75;

        vec3 result = mix(spatialSharpen, edge_dir_recon, edgeWeight * force);

        float haloFade = clamp(1.0 - contrast, 0.0, 1.0);
        float brightnessFactor = clamp(1.0 - lc * 0.5, 0.0, 1.0);

        return mix(c, result, haloFade * brightnessFactor);
    }

    vec3 sharpen(sampler2D image, vec3 color, vec2 coords) {
        float force = SHARP_FORCE;
        float sample_radius_px = 1.0;

        vec2 offset_x = vec2(sample_radius_px * pixel_size_x, 0.0);
        vec2 offset_y = vec2(0.0, sample_radius_px * pixel_size_y);

        vec3 left_c    = textureLod(image, coords - offset_x, 0.0).rgb;
        vec3 right_c   = textureLod(image, coords + offset_x, 0.0).rgb;
        vec3 top_c     = textureLod(image, coords - offset_y, 0.0).rgb;
        vec3 bottom_c  = textureLod(image, coords + offset_y, 0.0).rgb;

        vec3 blurred_color_sum = color;
        blurred_color_sum += left_c;
        blurred_color_sum += right_c;
        blurred_color_sum += top_c;
        blurred_color_sum += bottom_c;

        vec3 blurred_color = blurred_color_sum / 5.0;

        vec3 high_pass_details = color - blurred_color;
        vec3 sharpened_color = color + high_pass_details * force;

        float brightness = luma(color);

        float contrast = max(
            max(length(color - left_c), length(color - right_c)),
            max(length(color - top_c),  length(color - bottom_c))
        );

        // Adaptative contrast
        float haloFade = clamp(1.0 - contrast, 0.0, 1.0);
        float brightnessFactor = clamp(1.0 - brightness, 0.0, 1.0);
        // Noise-aware: flat or grainy areas (low local contrast) are not sharpened,
        // only real edges are. (The old smoothstep(0.0, 0.0, x) was undefined.)
        float thresholdMix = smoothstep(0.03, 0.10, contrast);

        float finalMix = brightnessFactor * haloFade * thresholdMix;

        return mix(color, sharpened_color, finalMix);
    }
#endif
