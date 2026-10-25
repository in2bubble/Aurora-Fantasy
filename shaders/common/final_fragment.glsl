#ifndef RGBA8
    #define RGBA8 0
#endif
#ifndef RGBA16
    #define RGBA16 1
#endif
#ifndef RGBA16F
    #define RGBA16F 2
#endif
#ifndef RGB8
    #define RGB8 3
#endif
#ifndef RG8
    #define RG8 4
#endif
#ifndef R8
    #define R8 5
#endif

#include "/lib/config.glsl"
#include "/lib/luma.glsl"


// Do not remove comments. It works!
/*

noisetex - Water normals
colortex0 - Unused
colortex1 - Antialiasing auxiliar
colortex2 - Unused
colortex3 - TAA Averages history
gaux1 - Screen-Space-Reflection / Bloom auxiliar
gaux2 - Clouds texture natural and vanilla
gaux3 - Exposure (r), time since leaving water (g) and splash on diving in (b)
gaux4 - Fog auxiliar

const int noisetexFormat = RG8;
const int colortex0Format = RGBA8;
const int colortex2Format = RGBA8;
*/
/*
const int colortex1Format = RGBA16;
const int colortex3Format = RGBA16;
*/
/*
const int gaux1Format = RGBA8;
const int gaux2Format = R8;
const int gaux3Format = RGBA16F;
const int gaux4Format = R11F_G11F_B10F;

const int colortex10Format = RGBA16F;
const int colortex11Format = RGBA16F;
const int colortex8Format = RGBA8;
const int colortex9Format = RGBA8;
const int colortex15Format = RG16F;

const int shadowcolor0Format = RGBA8;
*/

// Buffers clear
const bool colortex0Clear = false;
    const bool colortex1Clear = false;
const bool colortex2Clear = false;
const bool colortex3Clear = false;
const bool gaux1Clear = false;
const bool gaux2Clear = false;
const bool gaux3Clear = false;
const bool gaux4Clear = false;
const bool colortex8Clear = true;
const bool colortex9Clear = true;
// Cloud buffer keeps last frame's result as the temporal history.
const bool colortex10Clear = false;
// Shaft buffer is rewritten every frame; cleared so unknown dimensions (which
// have no deferred2 pass) read zero.
const bool colortex11Clear = true;
// Water reflection inputs: cleared, so every pixel the water did not cover
// reads fresnel 0 and is skipped. The ray buffer is only read where that
// fresnel is set, and the reduced-resolution results (reflection, AO) are
// rewritten every frame, so those are not cleared.
const bool colortex15Clear = false;

/* Uniforms */

uniform sampler2D gaux3;
uniform sampler2D colortex1;
uniform int isEyeInWater;
uniform float day_moment;
uniform float day_mixer;
uniform float night_mixer;
uniform float near;
uniform float far;
uniform sampler2D depthtex1;
uniform float rainStrength;
uniform ivec2 eyeBrightnessSmooth;
uniform mat4 gbufferModelView;
uniform mat4 gbufferPreviousModelView;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;

/* Ins / Outs */

varying vec2 texcoord;
varying float exposure;

/* Utility functions */

#include "/lib/basic_utils.glsl"
#include "/lib/tone_maps.glsl"
#include "/lib/dither.glsl"


#include "/lib/day_blend.glsl"

// Vignette, Film grain, Sharpening and Fake bloom.
#if AA_TYPE == 3
    #include "/lib/post_processing.glsl"    
#endif


#ifdef FXAA
    #include "/lib/fxaa.glsl"
#endif

#define FRAGMENT
#include "/lib/downscale.glsl"

#if defined RAIN_LENS || defined WATER_LENS
    #include "/lib/rain_lens.glsl"
#endif

void main() {
    vec2 pixelUV = texcoord;

    #if defined RAIN_LENS || defined WATER_LENS
        // Water on the lens: rain while it rains on a camera that is outside,
        // the sheet that runs off after surfacing, and the bubbles of a dive.
        float lens_body = 0.0;
        float lens_rim = 0.0;
        float lens_sheet = 0.0;
        vec2 lens_dir = vec2(0.0);
        float lens_rain = 0.0;
        #ifdef RAIN_LENS
            lens_rain = rainStrength
                * smoothstep(0.1, 0.6, float(eyeBrightnessSmooth.y) / 240.0)
                * step(float(isEyeInWater), 0.5);
        #endif
        float lens_water = 0.0;
        float lens_splash = 0.0;
        #ifdef WATER_LENS
            vec3 lens_memory = texture2D(gaux3, vec2(0.5)).rgb;
            lens_water = lens_memory.g * step(float(isEyeInWater), 0.5);
            lens_splash = lens_memory.b * step(0.5, float(isEyeInWater));
        #endif
        float lens_wet = max(lens_rain, lens_water);
        vec2 lens_drift = vec2(0.0);
        float lens_flow = 0.0;
        if (lens_wet > 0.01) {
            // How the player moves. Camera axes in world space come from the
            // rows of the view matrices (x right, y up, -z forward).
            float step_time = max(frameTime, 0.008);
            vec3 look_now = -vec3(gbufferModelView[0][2], gbufferModelView[1][2], gbufferModelView[2][2]);
            vec3 look_before = -vec3(gbufferPreviousModelView[0][2], gbufferPreviousModelView[1][2], gbufferPreviousModelView[2][2]);
            vec3 cam_right = vec3(gbufferModelView[0][0], gbufferModelView[1][0], gbufferModelView[2][0]);
            vec3 cam_up = vec3(gbufferModelView[0][1], gbufferModelView[1][1], gbufferModelView[2][1]);
            vec3 turned = look_now - look_before;
            vec2 turn_rate = clamp(vec2(dot(turned, cam_right), dot(turned, cam_up)) / step_time, -5.0, 5.0);
            float travel = clamp(length(cameraPosition - previousCameraPosition) / step_time, 0.0, 30.0);

            // Rain lands on a lens that faces up and runs off one that faces
            // down; running into the wind blows the thin drops off.
            lens_flow = smoothstep(3.5, 9.0, travel);
            float facing = smoothstep(-0.9, 0.9, look_now.y);
            float rain_part = lens_rain * mix(0.45, 1.25, facing) * (1.0 - 0.4 * lens_flow);
            // Water from a dive runs down at once, whichever way you look.
            lens_wet = max(rain_part, lens_water);
            lens_flow = max(lens_flow, 0.7 * lens_water);

            // Drops hang on the glass, so turning the head pulls each one
            // aside by its own amount while it lasts; running pushes them down.
            lens_drift = -turn_rate * 0.006 + vec2(0.0, -0.016 * lens_flow);

            vec3 lens = rain_lens(texcoord, viewWidth / viewHeight, frameTimeCounter, lens_wet, lens_drift, lens_flow);
            float lens_fade = smoothstep(0.02, 0.4, lens_wet);
            pixelUV = clamp(texcoord + lens.xy * RAIN_LENS_STRENGTH * lens_fade, vec2(0.001), vec2(0.999));
            lens_body = lens.z * lens_fade;
            lens_dir = lens.xy * lens_fade;
        }
        #ifdef WATER_LENS
            if (lens_water > 0.01) {
                lens_sheet = rl_sheet(texcoord, lens_water);
                pixelUV = clamp(pixelUV + rl_sheet_bend(texcoord, frameTimeCounter) * lens_sheet * RAIN_LENS_STRENGTH, vec2(0.001), vec2(0.999));
            }
            if (lens_splash > 0.01) {
                vec3 bubbles = rl_bubbles(texcoord, viewWidth / viewHeight, frameTimeCounter, lens_splash);
                pixelUV = clamp(pixelUV + bubbles.xy * RAIN_LENS_STRENGTH, vec2(0.001), vec2(0.999));
                lens_body = clamp(lens_body + bubbles.z, 0.0, 1.0);
                lens_dir += bubbles.xy;
            }
        #endif
        lens_rim = lens_body * (1.0 - lens_body) * 4.0;
    #endif


    #ifdef UNDERWATER_WAVES
        if (isEyeInWater == 1) {
            // Seen from inside the water the picture sways: two slow ripple
            // layers moving through it, and a fine fast one, a little
            // stronger towards the edges of the view.
            float uw_t = frameTimeCounter;
            vec2 uw = vec2(sin(texcoord.y * 38.0 + uw_t * 1.9 + sin(texcoord.x * 7.0 + uw_t * 0.6) * 1.7),
                           cos(texcoord.x * 31.0 - texcoord.y * 11.0 + uw_t * 1.6)) * 0.0028;
            uw += vec2(sin(texcoord.y * 93.0 - uw_t * 3.1), cos(texcoord.x * 87.0 + uw_t * 2.7)) * 0.0009;
            float uw_edge = smoothstep(0.1, 0.9, length((texcoord - 0.5) * vec2(viewWidth / viewHeight, 1.0)));
            pixelUV = clamp(pixelUV + uw * mix(0.8, 1.4, uw_edge) * UNDERWATER_WAVES_STRENGTH, vec2(0.001), vec2(0.999));
        }
    #endif

       vec3 block_color = textureLod(colortex1, pixelUV, 0.0).rgb;

       #ifdef FXAA
           block_color = fxaa311(block_color, 3, pixelUV);
       #endif

       #if AA_TYPE == 3
            block_color = sharpen(colortex1, block_color, pixelUV);
        #endif

    #if defined RAIN_LENS || defined WATER_LENS
        if (lens_wet > 0.01) {
            // A cold rainy grade over the whole lens: a cool, slightly
            // desaturated tone, and the edges a little darker. It covers the
            // centre too, so the drops belong to the same wet glass instead
            // of sitting on a clean one. No blur: the picture stays sharp.
            float film = smoothstep(0.02, 0.5, lens_wet) * RAIN_LENS_STRENGTH;
            float aspect = viewWidth / viewHeight;
            float edge = smoothstep(0.10, 0.90, length((texcoord - 0.5) * vec2(aspect, 1.0)));
            float film_luma = luma(block_color);
            block_color = mix(block_color, vec3(film_luma) * vec3(0.86, 0.96, 1.12), film * 0.26);
            block_color *= 1.0 - film * 0.14 * edge;
        }
        // The sheet of water over the lens: a touch darker and bluer.
        block_color = mix(block_color, block_color * vec3(0.90, 0.97, 1.06), lens_sheet * 0.5);

        // Drops are slightly darker inside and catch light on their rim.
        block_color *= 1.0 - lens_body * 0.10 * RAIN_LENS_STRENGTH;
        // Light from above: the upper-left of a drop catches it, the lower
        // right is a little darker, as on real water on glass.
        float lens_bend = length(lens_dir);
        float lens_shade = dot(lens_dir / max(lens_bend, 1e-5), vec2(0.45, -0.89));
        float lens_edge = smoothstep(0.004, 0.05, lens_bend) * lens_body;
        block_color *= 1.0 - lens_edge * max(-lens_shade, 0.0) * 0.18 * RAIN_LENS_STRENGTH;
        block_color += lens_edge * pow(max(lens_shade, 0.0), 2.0) * (0.02 + 0.16 * luma(block_color)) * RAIN_LENS_STRENGTH;
        block_color += lens_rim * (0.004 + 0.03 * luma(block_color)) * RAIN_LENS_STRENGTH;
    #endif

    // Dark areas dessaturation and blueness.
    if (isEyeInWater == 1) {
        float luma_factor = luma(block_color);
        float shadow_desaturation = smoothstep(0.01, 0.455, luma_factor);
        // Blue-green tint stronger in darker underwater areas, natural in lit areas
        block_color = mix(block_color * vec3(0.7, 0.95, 1.3), block_color, shadow_desaturation);
    } else {
        float luma_factor = luma(block_color);
        float shadow_desaturation = smoothstep(0.01, 0.175, luma_factor);
        block_color = mix(saturate(block_color, clamp(luma_factor + 0.5, 0.7, 1.0)) * vec3(0.9, 0.95, 1.1), block_color, shadow_desaturation);
    } // Water overlay

        float exposure_final = exposure;

    block_color *= vec3(RED, GREEN, BLUE) * vec3(exposure_final * EXPOSURE) * BRIGHTNESS; // Color balance, Exposure, Brightness. 
    block_color = (block_color - 0.5) * CONTRAST + 0.5; // Contrast
    block_color = saturate(block_color.rgb, SATURATION); // Saturation
    block_color = vibrance(block_color.rgb, VIBRANCE); // Vibrance
    block_color = pow(block_color.rgb, vec3(1 / GAMMA)); // Gamma
    
    #if TONEMAPPING == 0
        block_color = custom_sigmoid_alt(block_color);
    #elif TONEMAPPING == 1
        block_color = Lottes(block_color, 1.3);
    #elif TONEMAPPING == 2
        block_color = ACESFilm(block_color, 2.6);
    #endif


    

    // Final display-space quantization dither. A stable, zero-mean signal
    // smaller than one 8-bit code value removes visible gradient bands without
    // blur, extra texture samples, or temporal shimmer.
        vec3 quantizationDither = vec3(
            dither_makeup(gl_FragCoord.xy),
            dither_makeup(gl_FragCoord.xy + vec2(19.0, 7.0)),
            dither_makeup(gl_FragCoord.xy + vec2(43.0, 29.0))
        ) - vec3(0.5);
        block_color += quantizationDither * (1.0 / 255.0);

    gl_FragData[0] = vec4(block_color, 1.0);
}
