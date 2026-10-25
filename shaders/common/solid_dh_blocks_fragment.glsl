#include "/lib/config.glsl"

/* Uniforms */

uniform float light_mix;
uniform float nightVision;
uniform float day_moment;
uniform float day_mixer;
uniform float night_mixer;
uniform float rainStrength;
uniform float wetness;
uniform vec3 fogColor;
uniform sampler2D gaux4;
uniform float dhNearPlane;
uniform float dhFarPlane;
uniform float far;
uniform vec3 cameraPosition;
uniform int dhRenderDistance;
uniform int isEyeInWater;
uniform float blindness;

/* Ins / Outs */

varying vec2 texcoord;
varying vec4 tint_color;
varying vec3 direct_light_color;
varying vec3 candle_color;
varying float direct_light_strength;
varying vec3 omni_light;
varying vec4 position;
varying float fog_adj;

/* Utility functions */

#include "/lib/day_blend.glsl"
#include "/lib/luma.glsl"
#include "/lib/dither.glsl"

#define FRAGMENT
#include "/lib/downscale.glsl"

vec3 computeRealLightDH(vec3 omni, vec3 directColor, float directStrength, float shadow, vec3 candle, float rain) {
    return omni + vec3(shadow) * directColor * directStrength * (1.0 - (rain * 0.75)) + candle;
}

// MAIN FUNCTION ------------------

void main() {
    if(fragment_cull()) discard;
    #if AA_TYPE > 0 
        float dither = shifted_dither13(gl_FragCoord.xy);
    #else
        float dither = r_dither(gl_FragCoord.xy);
    #endif

    // Avoid render unnecessary DH
    float t = far - dhNearPlane;
    float inf = t * TRANSITION_DH_INF;
    float view_dist = length(position.xyz);
    if(view_dist < dhNearPlane + inf) {
        discard;
        return;
    }

    vec4 block_color = tint_color;
    
    // Surface variation: broad, soft patches of a few blocks. The block
    // textures Distant Horizons offers (DISTANT_HORIZONS_TEXTURES) are not
    // used: they are sampled without mip levels, so at this distance, where a
    // block covers a pixel or two, they only add shimmering mosaics.
    // Far land is also calmer: less variation and paler colour with
    // distance, as atmosphere takes the contrast and saturation out of it.
    float lod_far = smoothstep(0.08, 0.85, view_dist / LOD_HAZE_RANGE);
    vec3 synth_pos = floor((position.xyz + cameraPosition) * 0.25);
    float synth_noise = (hash13(synth_pos) - 0.5) * 0.07 * (1.0 - lod_far);
    block_color.rgb += vec3(synth_noise);
    block_color.rgb = mix(block_color.rgb, vec3(luma(block_color.rgb)) * 1.08, lod_far * 0.4);
    block_color.rgb = clamp(block_color.rgb, vec3(0.0), vec3(1.0));

    float block_luma = luma(tint_color.rgb);

    vec3 final_candle_color = candle_color;

    float shadow_c = abs((light_mix * 2.0) - 1.0) * SHADOW_FAR_LEVEL;

    vec3 real_light = computeRealLightDH(omni_light * 1.12, direct_light_color, direct_light_strength, shadow_c, final_candle_color, rainStrength);

    block_color.rgb *= mix(real_light, max(real_light, vec3(NV_LIGHT_FLOOR)), nightVision);
    block_color.rgb = mix(block_color.rgb, vec3(luma(block_color.rgb)), nightVision * NV_DESATURATE);

    block_color = clamp(block_color, vec4(0.0), vec4(vec3(50.0), 1.0));

    #include "/src/finalcolor_dh.glsl"
    #include "/src/writebuffers.glsl"
}
