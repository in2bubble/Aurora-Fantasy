#include "/lib/config.glsl"

/* Color utils */

#ifdef THE_END
    #include "/lib/color_utils_end.glsl"
#else
    #include "/lib/color_utils.glsl"
#endif

/* Uniforms */

uniform float rainStrength;
uniform float wetness;
uniform ivec2 eyeBrightnessSmooth;
uniform sampler2D colortex1;
uniform sampler2D gaux3;

#if !defined NETHER && !defined THE_END && defined SUN_GAZE_ADAPTATION
    uniform vec3 sunPosition;
    uniform mat4 gbufferModelViewInverse;
#endif

/* Ins / Outs */

varying vec2 texcoord;
varying vec3 direct_light_color;
varying vec3 direct_light_strength;
varying float exposure;


/* Utility functions */

#include "/lib/luma.glsl"
#include "/lib/fullscreen_vertex.glsl"

// MAIN FUNCTION ------------------

void main() {
    texcoord = gl_MultiTexCoord0.xy;
    gl_Position = fullscreen_position(texcoord);

    vec2 eye_bright_smooth = vec2(eyeBrightnessSmooth);

    direct_light_color = day_blend_lgcy(LIGHT_SUNSET_COLOR, LIGHT_DAY_COLOR, LIGHT_NIGHT_COLOR);
    direct_light_color = mix(direct_light_color, ZENITH_SKY_RAIN_COLOR * luma(direct_light_color), rainStrength);
    direct_light_strength = v3_luma(direct_light_color * 2);

    // Exposure
    {
        // Scene brightness from a 6 x 5 grid of point reads. This used to be
        // five reads of a 3 x 2 mip level, which made Iris build the whole
        // mip chain of the full-resolution scene every frame just for this.
        // The exposure is filtered over time below, so the grid gives the
        // same result. The weights match the old reads: the middle third of
        // the screen counts a third more than each side, and they add up to
        // 5, the old sum of five reads.
        vec3 exposure_col = vec3(0.0);
        for (int row = 0; row < 5; row++) {
            for (int column = 0; column < 6; column++) {
                vec2 grid_uv = (vec2(float(column), float(row)) + 0.5) / vec2(6.0, 5.0);
                float weight = (column == 2 || column == 3) ? 0.2 : 0.15;
                exposure_col += textureLod(colortex1, grid_uv * RENDER_SCALE, 0.0).rgb * weight;
            }
        }

        exposure = clamp(luma(exposure_col), 0.0005, 100.0);

        float prev_exposure = texture2D(gaux3, vec2(0.5)).r;

        exposure = (exp(-exposure) * 3.25) + 0.6;

        #if !defined NETHER && !defined THE_END && defined SUN_GAZE_ADAPTATION
            // Eye adaptation is part of the same temporally filtered exposure
            // path, so the world dims and recovers smoothly rather than
            // flickering as the crosshair passes over the solar disc.
            // Use the real render-camera orientation rather than a projected
            // centre ray, so third-person/FOV changes never desync the gaze.
            vec3 gazeWorldRay = normalize(-gbufferModelViewInverse[2].xyz);
            vec3 sunWorldDir = normalize(
                (gbufferModelViewInverse * vec4(normalize(sunPosition), 0.0)).xyz);
            float directSunGaze = smoothstep(
                0.82, 0.975, dot(gazeWorldRay, sunWorldDir));
            exposure *= mix(1.0, SUN_EYE_ADAPTATION, directSunGaze);
        #endif
        exposure = mix(exposure, prev_exposure, exp(-frameTime * 1.5));
    }

}
