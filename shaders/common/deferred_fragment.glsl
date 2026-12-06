#include "/lib/config.glsl"

/*
const int colortex0Format = RGBA8;
const int colortex2Format = RGBA8;
*/
const bool colortex0Clear = false;
const bool colortex2Clear = false;

/* Color utils */

#ifdef THE_END
    #include "/lib/color_utils_end.glsl"
#elif defined NETHER
    #include "/lib/color_utils_nether.glsl"
#else
    #include "/lib/color_utils.glsl"
#endif

/* Uniforms */

uniform sampler2D colortex1;
uniform ivec2 eyeBrightnessSmooth;
uniform int isEyeInWater;
uniform sampler2D depthtex0;
uniform float far;
uniform float near;
uniform float blindness;
uniform float rainStrength;
uniform float wetness;
uniform sampler2D gaux3;

#if V_CLOUDS > 0
    uniform sampler2D gaux2;
#endif

#if AO == 1
    uniform float inv_aspect_ratio;
    uniform float fov_y_inv;
#endif

#if V_CLOUDS > 0 && !defined UNKNOWN_DIM
    uniform sampler2D noisetex;
    uniform vec3 cameraPosition;
    uniform vec3 sunPosition;
#endif
    
#if defined DISTANT_HORIZONS
    uniform sampler2D dhDepthTex0;
    uniform float dhNearPlane;
    uniform float dhFarPlane;
#endif

uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;

#if AO == 1 || (V_CLOUDS > 0 && !defined UNKNOWN_DIM)
    uniform mat4 gbufferProjection;
#endif
/* Ins / Outs */

varying vec2 texcoord;
varying vec3 up_vec;  // Flat
varying vec3 direct_light_color;
varying vec3 direct_light_strength;

#if (V_CLOUDS > 0 && !defined UNKNOWN_DIM) && !defined NO_CLOUDY_SKY
    varying float umbral;
    varying float dynamicValue;
    varying vec3 cloud_color;
    varying vec3 dark_cloud_color;
#endif

#if AO == 1
    varying float fog_density_coeff;
#endif

/* Utility functions */ 

#include "/lib/depth.glsl"
#include "/lib/luma.glsl"

#ifdef DISTANT_HORIZONS
    #include "/lib/depth_dh.glsl"
#endif

#if AO == 1 || (V_CLOUDS > 0 && !defined UNKNOWN_DIM)
    #include "/lib/dither.glsl"
#endif

#if AO == 1
    #include "/lib/ao.glsl"
#endif

#include "/lib/biome_sky.glsl"

#if (V_CLOUDS > 0 && !defined UNKNOWN_DIM)
    #include "/lib/projection_utils.glsl"

    #if !defined NETHER && !defined THE_END && !defined NO_CLOUDY_SKY
        #include "/lib/sky_astro.glsl"
    #endif

    #ifdef THE_END
        #include "/lib/volumetric_clouds_end.glsl"
    #else
        #include "/lib/volumetric_clouds.glsl"
    #endif
#endif

#define FRAGMENT
#include "/lib/downscale.glsl"

#if defined CLOUD_COMPOSITE || defined CLOUD_PASS
    // Reduced-resolution cloud buffer (CLOUD_PASS output): premultiplied cloud
    // colour in rgb, cloud opacity in a. A negative a marks a texel that was
    // not sky, so it carries no cloud data.
    uniform sampler2D colortex10;

    // Bilinear fetch on texel centres (independent of the buffer's filter
    // mode) that ignores non-sky texels and renormalises over the valid ones.
    // Returns a < 0 when no valid texel is in the footprint.
    vec4 cloud_buffer_fetch(vec2 uv) {
        vec2 buffer_size = max(viewSize * CLOUD_RES, vec2(1.0));
        vec2 texel = uv * buffer_size - 0.5;
        vec2 base = floor(texel);
        vec2 f = texel - base;
        vec2 lo = vec2(0.5) / buffer_size;
        vec2 hi = vec2(1.0) - lo;
        vec2 uv00 = clamp((base + 0.5) / buffer_size, lo, hi);
        vec2 uv11 = clamp((base + 1.5) / buffer_size, lo, hi);
        vec4 c00 = textureLod(colortex10, vec2(uv00.x, uv00.y), 0.0);
        vec4 c10 = textureLod(colortex10, vec2(uv11.x, uv00.y), 0.0);
        vec4 c01 = textureLod(colortex10, vec2(uv00.x, uv11.y), 0.0);
        vec4 c11 = textureLod(colortex10, vec2(uv11.x, uv11.y), 0.0);

        float w00 = (1.0 - f.x) * (1.0 - f.y) * step(-0.5, c00.a);
        float w10 = f.x * (1.0 - f.y) * step(-0.5, c10.a);
        float w01 = (1.0 - f.x) * f.y * step(-0.5, c01.a);
        float w11 = f.x * f.y * step(-0.5, c11.a);
        float w_sum = w00 + w10 + w01 + w11;
        if (w_sum < 0.0001) {
            return vec4(0.0, 0.0, 0.0, -1.0);
        }
        return (c00 * w00 + c10 * w10 + c01 * w01 + c11 * w11) / w_sum;
    }
#endif

#ifdef CLOUD_PASS
    uniform mat4 gbufferPreviousModelView;
    uniform mat4 gbufferPreviousProjection;
#endif

#if defined AO_HALF_RES && defined AO_PASS
    // Temporal accumulation of the half-resolution AO (history = last frame's colortex15).
    uniform sampler2D colortex15;
    uniform mat4 gbufferPreviousModelView;
    uniform mat4 gbufferPreviousProjection;
    uniform vec3 previousCameraPosition;
    #if !(V_CLOUDS > 0 && !defined UNKNOWN_DIM)
        uniform vec3 cameraPosition;
    #endif
#endif

#if defined AO_HALF_RES && !defined AO_PASS
    // Half-resolution AO (world0/deferred1): r is the occlusion, g the linear
    // depth it was computed at (negative where it was not computed).
    uniform sampler2D colortex15;

    // The four nearest texels, weighted by position and by depth similarity
    // so that occlusion stays on the surface it belongs to at silhouettes.
    float ao_buffer_fetch(vec2 uv, float center_depth) {
        vec2 buffer_size = max(floor(viewSize * 0.5), vec2(1.0));
        vec2 texel = uv * buffer_size - 0.5;
        vec2 base = floor(texel);
        vec2 f = texel - base;
        float depth_scale = max(center_depth * 0.03, 0.00005);

        float ao = 0.0;
        float w_sum = 0.0;
        for (int i = 0; i < 4; i++) {
            vec2 offset = vec2(float(i & 1), float(i >> 1));
            vec2 s = texelFetch(colortex15, ivec2(clamp(base + offset, vec2(0.0), buffer_size - 1.0)), 0).rg;
            vec2 bilinear = mix(1.0 - f, f, offset);
            float w = bilinear.x * bilinear.y * exp(-abs(s.g - center_depth) / depth_scale) * step(0.0, s.g);
            ao += s.r * w;
            w_sum += w;
        }
        // No texel of this surface nearby (thin features): unoccluded.
        return w_sum > 0.001 ? ao / w_sum : 1.0;
    }
#endif

// MAIN FUNCTION ------------------

#ifdef AO_PASS
// Half-resolution ambient occlusion, upsampled by world0/deferred2.
void main() {
    vec2 ao_out = vec2(1.0, -1.0);
    #ifdef AO_HALF_RES
        float linear_d = ld(textureLod(depthtex0, texcoord * RENDER_SCALE, 0.0).r);
        // Same attenuation as deferred2: past it the AO term is under 1%.
        float ao_att =
            pow(clamp(linear_d * 1.6, 0.0, 1.0), mix(fog_density_coeff, 0.2, rainStrength));
        if (ao_att < 0.99) {
            #if AA_TYPE > 0
                float dither = shifted_semiblue(gl_FragCoord.xy);
            #else
                float dither = semiblue(gl_FragCoord.xy);
            #endif
            ao_out = vec2(dbao(dither), linear_d);

            // The AO kernel is dithered per frame; averaging reprojected
            // history removes that grain. Rejected on depth mismatch.
            vec4 ndc = vec4(texcoord, textureLod(depthtex0, texcoord * RENDER_SCALE, 0.0).r, 1.0) * 2.0 - 1.0;
            vec4 view_pos = gbufferProjectionInverse * ndc;
            view_pos /= view_pos.w;
            vec3 world_pos = (gbufferModelViewInverse * view_pos).xyz + (cameraPosition - previousCameraPosition);
            vec4 prev_view = gbufferPreviousModelView * vec4(world_pos, 1.0);
            vec4 prev_clip = gbufferPreviousProjection * prev_view;
            if (prev_clip.w > 0.0001) {
                vec2 prev_uv = prev_clip.xy / prev_clip.w * 0.5 + 0.5;
                if (all(greaterThan(prev_uv, vec2(0.0))) && all(lessThan(prev_uv, vec2(1.0)))) {
                    vec2 buffer_size = max(floor(viewSize * 0.5), vec2(1.0));
                    vec2 history = texelFetch(colortex15, ivec2(clamp(floor(prev_uv * buffer_size), vec2(0.0), buffer_size - 1.0)), 0).rg;
                    float expected_d = ld(prev_clip.z / prev_clip.w * 0.5 + 0.5);
                    if (history.g >= 0.0 && abs(history.g - expected_d) < expected_d * 0.02 + 0.00005) {
                        float h = clamp(history.r, ao_out.x - 0.3, ao_out.x + 0.3);
                        ao_out.x = mix(h, ao_out.x, 0.15);
                    }
                }
            }
        }
    #endif
    /* RENDERTARGETS: 15 */
    gl_FragData[0] = vec4(ao_out, 0.0, 1.0);
}
#elif defined CLOUD_PASS
bool cloud_sky_at(vec2 uv) {
    float sample_depth = textureLod(depthtex0, uv * RENDER_SCALE, 0.0).r;
    bool sky = ld(sample_depth) > 0.9999;
    #if defined DISTANT_RENDER_MOD && defined DISTANT_HORIZONS
        sky = sky && dh_is_sky(textureLod(dhDepthTex0, uv * RENDER_SCALE, 0.0).r);
    #endif
    return sky;
}

// Reduced-resolution volumetric cloud march. Only sky pixels do any work.
void main() {
    // Negative alpha = not sky; the history and the composite skip such texels.
    vec4 cloud_out = vec4(0.0, 0.0, 0.0, -1.0);

    #if (V_CLOUDS > 0 && !defined UNKNOWN_DIM) && !defined NO_CLOUDY_SKY && !defined THE_END
        // A texel also counts as sky when a direct neighbour is, so the cloud
        // data extends one texel under the terrain silhouette. Without this the
        // full-resolution sky pixels along the edge find no cloud texels and
        // show up as a thin cloud-free outline.
        vec2 texel_step = vec2(1.0) / max(viewSize * CLOUD_RES, vec2(1.0));
        vec2 sky_uv = texcoord;

        // Clouds are not drawn at night, so skip the depth reads and the march
        // altogether and leave every texel marked "no cloud data".
        bool clouds_visible = day_blend_float(1.0, 1.0, 0.0) >= 0.004;
        bool is_sky = clouds_visible && cloud_sky_at(texcoord);
        if (clouds_visible && !is_sky) {
            vec2 neighbour_uv = texcoord + vec2(texel_step.x, 0.0);
            if (cloud_sky_at(neighbour_uv)) { is_sky = true; sky_uv = neighbour_uv; }
            if (!is_sky) {
                neighbour_uv = texcoord - vec2(texel_step.x, 0.0);
                if (cloud_sky_at(neighbour_uv)) { is_sky = true; sky_uv = neighbour_uv; }
            }
            if (!is_sky) {
                neighbour_uv = texcoord + vec2(0.0, texel_step.y);
                if (cloud_sky_at(neighbour_uv)) { is_sky = true; sky_uv = neighbour_uv; }
            }
            if (!is_sky) {
                neighbour_uv = texcoord - vec2(0.0, texel_step.y);
                if (cloud_sky_at(neighbour_uv)) { is_sky = true; sky_uv = neighbour_uv; }
            }
        }

        if (is_sky) {
            #if AA_TYPE > 0
                float dither = shifted_semiblue(gl_FragCoord.xy);
            #else
                float dither = semiblue(gl_FragCoord.xy);
            #endif

            vec4 world_pos = gbufferModelViewInverse * gbufferProjectionInverse * (vec4(texcoord, 1.0, 1.0) * 2.0 - 1.0);
            vec3 view_vector = normalize(world_pos.xyz);

            // The target is smaller than the screen, so derive the view ray
            // from the pass UV instead of gl_FragCoord.
            vec4 fragpos = gbufferProjectionInverse * (vec4(texcoord, gl_FragCoord.z, 1.0) * 2.0 - 1.0);
            vec3 nfragpos = normalize(fragpos.xyz);
            float sun_influence = dot(nfragpos, normalize(sunPosition));
            float normalized_sun_influence = smoothstep(-1.0, 1.0, sun_influence);
            float bright = pow(normalized_sun_influence, day_blend_float(1.0, 0.0, 1.5));
            bright *= day_blend_float(1.0, 1.0, 0.0);

            // Tint reference comes from an actual sky pixel, never terrain.
            vec3 sky_reference = textureLod(colortex1, sky_uv * RENDER_SCALE, 0).rgb;
            vec4 cloud = get_cloud_layers(view_vector, sky_reference, bright, dither, cameraPosition, CLOUD_STEPS_AVG, umbral, cloud_color, dark_cloud_color, dynamicValue);
            cloud_out = clamp(vec4(cloud.rgb, 1.0 - cloud.a), vec4(0.0), vec4(vec3(50.0), 1.0));

            // Temporal accumulation. The march is dithered per frame, so
            // blending in the previous result (reprojected by view direction;
            // clouds are effectively at infinity) averages the noise out and
            // lets the march run with fewer samples.
            vec3 previous_view_dir = mat3(gbufferPreviousModelView) * view_vector;
            vec4 previous_clip = gbufferPreviousProjection * vec4(previous_view_dir, 0.0);
            if (previous_clip.w > 0.0001) {
                vec2 previous_uv = previous_clip.xy / previous_clip.w * 0.5 + 0.5;
                if (all(greaterThan(previous_uv, vec2(0.0))) && all(lessThan(previous_uv, vec2(1.0)))) {
                    vec4 history = cloud_buffer_fetch(previous_uv);
                    if (history.a >= 0.0) {
                        // History may only stay within the range the current
                        // sample plausibly allows, so a sudden weather or
                        // time-of-day change cannot leave a long trail.
                        vec4 history_range = vec4(vec3(0.25) + cloud_out.rgb * 0.5, 0.35);
                        history = clamp(history, cloud_out - history_range, cloud_out + history_range);
                        cloud_out = mix(history, cloud_out, 0.12);
                    }
                }
            }
        }
    #endif

    /* RENDERTARGETS: 10 */
    gl_FragData[0] = cloud_out;
}
#else
void main() {
    if(fragment_cull()) discard;
    vec4 block_color = textureLod(colortex1, texcoord * RENDER_SCALE, 0);
    float d = textureLod(depthtex0, texcoord * RENDER_SCALE, 0).r;
    float linear_d = ld(d);

    #if defined DISTANT_RENDER_MOD && defined DISTANT_HORIZONS
        float dh_d = textureLod(dhDepthTex0, texcoord * RENDER_SCALE, 0).r;

        bool is_sky = linear_d > 0.9999 && dh_is_sky(dh_d);
    #else
        bool is_sky = linear_d > 0.9999;
    #endif

    vec2 eye_bright_smooth = vec2(eyeBrightnessSmooth);

    vec3 view_vector = vec3(1.0);

    #if AO == 1 || (V_CLOUDS > 0 && !defined UNKNOWN_DIM)
        #if AA_TYPE > 0
                float dither = shifted_semiblue(gl_FragCoord.xy);
        #else
            float dither = semiblue(gl_FragCoord.xy);
        #endif
    #endif

    #if (V_CLOUDS > 0 && !defined UNKNOWN_DIM) && !defined NO_CLOUDY_SKY
        if(is_sky) {  // Only sky (DH-aware)
            vec4 world_pos = gbufferModelViewInverse * gbufferProjectionInverse * (vec4(texcoord, 1.0, 1.0) * 2.0 - 1.0);
            view_vector = normalize(world_pos.xyz);

            vec4 fragpos = gbufferProjectionInverse * (vec4(gl_FragCoord.xy * vec2(pixel_size_x, pixel_size_y), gl_FragCoord.z, 1.0) * 2.0 - 1.0);
            vec3 nfragpos = normalize(fragpos.xyz);
            // Sky influence uses a direction rather than a position.
            float sun_influence = dot(nfragpos, normalize(sunPosition));
            float normalized_sun_influence = smoothstep(-1.0, 1.0, sun_influence);
            float final_sun_factor = pow(normalized_sun_influence, day_blend_float(1.0, 0.0, 1.5));

            #ifdef THE_END
                float bright = dot(view_vector, vec3(0.0));
                bright = clamp((bright * 2.0) - 1.0, 0.0, 1.0);
                bright *= bright * bright * bright;
            #else
                float bright = final_sun_factor;
                bright *= day_blend_float(1.0, 1.0, 0.0);
            #endif

            #if !defined NETHER && !defined THE_END
                block_color.rgb = draw_sky_astro(block_color.rgb, texcoord, true);
            #endif

            #ifdef THE_END
                #ifdef END_CLOUDS
                    block_color.rgb = get_end_cloud(view_vector, block_color.rgb, bright, dither, cameraPosition, CLOUD_STEPS_AVG);
                #endif
            #elif defined CLOUD_COMPOSITE
                #if VOL_LIGHT == 0
                    block_color.rgb *= clamp(bright + ((dither - .5) * .1), 0.0, 1.0) * .3 + 1.0;
                #endif
                vec4 cloud = cloud_buffer_fetch(texcoord);
                // No valid cloud texel nearby: leave the sky untouched.
                if (cloud.a >= 0.0) {
                    block_color.rgb = block_color.rgb * (1.0 - cloud.a) + cloud.rgb;
                }
            #else
                block_color.rgb = get_cloud(view_vector, block_color.rgb, bright, dither, cameraPosition, CLOUD_STEPS_AVG, umbral, cloud_color, dark_cloud_color, dynamicValue);
            #endif
        }

    #else
        #if defined NETHER
            #if !defined DISTANT_HORIZONS
                if(is_sky) {  // Only sky (DH-aware)
                    // Brighter Nether sky for better visibility
                    block_color = vec4(mix(fogColor * 0.5, vec3(0.6, 0.45, 0.3), 0.08), 1.0);
                }
            #endif
        #elif !defined NETHER && !defined THE_END
            if(is_sky && isEyeInWater == 1) {  // Only sky and water (DH-aware)
                vec4 screen_pos = vec4(gl_FragCoord.xy * vec2(pixel_size_x, pixel_size_y), gl_FragCoord.z, 1.0);
                vec4 fragposition = gbufferProjectionInverse * (screen_pos * 2.0 - 1.0);

                vec4 world_pos = gbufferModelViewInverse * vec4(fragposition.xyz, 0.0);
                view_vector = normalize(world_pos.xyz);
            }
        #endif
    #endif

    #if AO == 1
        // AO distance attenuation
        #if defined NETHER
            linear_d = sqrt(linear_d);
        #endif
        float ao_att =
            pow(clamp(linear_d * 1.6, 0.0, 1.0), mix(fog_density_coeff, 0.2, rainStrength));

        // Beyond this attenuation the AO term is under 1% of the result (and
        // exactly zero for sky), so the depth-sampling kernel is skipped.
        float ao_value = 1.0;
        if (ao_att < 0.99) {
            #ifdef AO_HALF_RES
                ao_value = ao_buffer_fetch(texcoord, ld(d));
            #else
                ao_value = dbao(dither);
            #endif
        }
        float final_ao = mix(ao_value, 1.0, ao_att);
        block_color.rgb *= final_ao;
    #endif

    #if defined THE_END || defined NETHER
        #define NIGHT_CORRECTION 1.0
        #define COLOR_CORRECTION day_blend(vec3(1.0, 0.8, 1.0), vec3(1.0), vec3(1.0, 0.6, 1.0))
    #else
        #define NIGHT_CORRECTION day_blend_float(0.5, 0.75, 5.0)
        #define COLOR_CORRECTION day_blend(vec3(1.0, 0.8, 1.0), vec3(1.0), vec3(1.0, 0.6, 1.0))
    #endif

    float eye_brightness_scaled_val = (eye_bright_smooth.y * .8 + 48.0) * 0.004166666666666667;
    vec3 water_light_color_base = NIGHT_CORRECTION * WATER_COLOR * COLOR_CORRECTION * direct_light_strength;

    // Underwater sky
    if(isEyeInWater == 1) {
        if(is_sky) {
            block_color.rgb = mix(water_light_color_base * eye_brightness_scaled_val, block_color.rgb, max(clamp(view_vector.y - 0.1, 0.0, 1.0), rainStrength));
        }
    }

    block_color = clamp(block_color, vec4(0.0), vec4(vec3(50.0), 1.0));
    /* DRAWBUFFERS:14 */
    gl_FragData[0] = vec4(block_color.rgb, d);
    gl_FragData[1] = block_color;
}
#endif
