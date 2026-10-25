#include "/lib/config.glsl"

/* Color utils */

#ifdef THE_END
    #include "/lib/color_utils_end.glsl"
#elif defined NETHER
    #include "/lib/color_utils_nether.glsl"
#else
    #include "/lib/color_utils.glsl"
#endif

/* Uniforms */

uniform float far;
uniform float near;
uniform float rainStrength;
uniform float wetness;
uniform int worldTime;
uniform int worldDay;
uniform sampler2D depthtex0;
uniform int isEyeInWater;
uniform sampler2DShadow shadowtex0;
uniform sampler2DShadow shadowtex1;
uniform sampler2D shadowcolor0;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;

/* Ins / Outs */

varying vec2 texcoord;
varying vec3 direct_light_color;

/* Utility functions */

#include "/lib/basic_utils.glsl"
#include "/lib/depth.glsl"

#define FRAGMENT
#include "/lib/downscale.glsl"

#include "/lib/dither.glsl"
#include "/lib/volumetric_light.glsl"

// Stained-glass shafts, at reduced resolution (SHAFT_RES).
//
// The march through the shadow map only ever finds something where stained
// glass casts coloured light, and that signal is soft by nature, so a quarter
// of the pixels carry it just as well as all of them. The result (rgb) and the
// pixel's linear depth (a) go to colortex11; composite_fragment.glsl upsamples
// it with a depth-aware filter so shafts do not bleed over silhouettes.

void main() {
    vec4 shaft_out = vec4(0.0);

    float linear_d = ld(textureLod(depthtex0, texcoord, 0.0).r);
    shaft_out.a = linear_d;

    // Same gate as the composite pass (slightly looser: the light colour here
    // comes from the deferred vertex stage); the composite scales by its own.
    float daylight = clamp(dot(direct_light_color,
        vec3(0.2126, 0.7152, 0.0722)) * 1.35, 0.0, 1.0);
    if (isEyeInWater == 0 && daylight > 0.005) {
        float screen_distance = linear_d * far * 0.5;
        float ray_dither = shifted_eclectic_r_dither(gl_FragCoord.xy);
        mat4 view_to_world = gbufferModelViewInverse * gbufferProjectionInverse;
        shaft_out.rgb = get_volumetric_color_light(
            ray_dither, max(screen_distance, 0.25), view_to_world);
    }

    /* RENDERTARGETS: 11 */
    gl_FragData[0] = shaft_out;
}
