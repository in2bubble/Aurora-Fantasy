#include "/lib/config.glsl"
#include "/lib/luma.glsl"

/* Color utils */

#ifdef THE_END
    #include "/lib/color_utils_end.glsl"
#elif defined NETHER
    #include "/lib/color_utils_nether.glsl"
#else
    #include "/lib/color_utils.glsl"
#endif

/* Uniforms */

uniform sampler2D gaux4;
uniform float rainStrength;
uniform int worldTime;
uniform int worldDay;
uniform mat4 gbufferProjectionInverse;
uniform vec3 sunPosition;
uniform vec4 lightningBoltPosition;
    uniform vec3 cameraPosition;
    uniform mat4 gbufferModelViewInverse;
    uniform float sunAngle;

/* Ins / Outs */


varying vec4 star_data;
varying vec3 up_vec;
varying vec4 position;

/* Utility functions */

// get_sky.glsl always uses either dither13() or shifted_dither13().
// Keep the definitions available when AA_TYPE=0 and stars are reduced/off.
#include "/lib/dither.glsl"

#if (STAR_SLIDER >= 1 || defined THE_END) && !defined NETHER
    #include "/lib/stars.glsl"
#endif

#include "/lib/biome_sky.glsl"
#define FRAGMENT
#include "/lib/downscale.glsl"

#include "/lib/aurora.glsl"

// MAIN FUNCTION ------------------

void main() {
    if(fragment_cull()) discard;
    #if (STAR_SLIDER >= 1 || defined THE_END) && !defined NETHER
        vec4 star_color = vec4(stars(normalize(position.xyz)), 1.0);
    #endif
    
    float vanilla_mul;
    #if defined THE_END
        vec4 background_color = vec4(ZENITH_DAY_COLOR, 1.0) + star_color;
        vec4 block_color = vec4(ZENITH_DAY_COLOR + star_color.rgb, 1.0);
        vanilla_mul = 1.0;
    #elif defined NETHER  // Unused
        vec4 background_color = vec4(mix(fogColor * 0.1, vec3(1.0), 0.04), 1.0);
        vec4 block_color = vec4(mix(fogColor * 0.1, vec3(1.0), 0.04), 1.0);
        vanilla_mul = 1.0;
    #else
            vec3 hi_sky_color;
            vec3 mid_sky_color;
            vec3 low_sky_color;
            vec3 pure_hi_sky_color;
            vec3 pure_mid_sky_color;
            vec3 pure_low_sky_color;

            #include "/src/hi_sky.glsl"
            #include "/src/mid_sky.glsl"
            #include "/src/low_sky.glsl"
            #include "/src/get_sky.glsl"

        #if STAR_SLIDER >= 1
                if (star_data.r > 0.0) discard;
                vec4 block_color = vec4(sky_color + star_color.rgb * STARS_BRIGHTNESS, 1.0);
        #else
            if (star_data.r > 0.0) discard;
            vec4 block_color = vec4(0.0);
        #endif

            vanilla_mul = 1.0;

        block_color = mix(background_color, block_color * vanilla_mul, block_color);

        // --- PROCEDURAL SUN & MOON REMOVED (Drawn later for FOV/cloud handling) ---

        // --- AURORA (Northern Lights) ---
            vec3 aurora = getAurora(normalize(position.xyz), sunPosition);
            block_color.rgb += aurora;

                block_color.a = star_data.a;
            #ifndef IS_IRIS
                // OptiFine alpha-blends gbuffers_skybasic; an alpha of 0 left the
                // dome invisible over the white colortex1 clear (white sky at night).
                block_color.a = 1.0;
            #endif
    #endif
    
    #include "/src/writebuffers.glsl"
}
