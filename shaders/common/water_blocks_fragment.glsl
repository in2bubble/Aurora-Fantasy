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

uniform sampler2D gtexture;
uniform float near;
uniform float far;
uniform sampler2D gaux1;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferProjection;
uniform sampler2D noisetex;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform int isEyeInWater;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform float sunAngle;
uniform int worldTime;
uniform int worldDay;
uniform float nightVision;
uniform float rainStrength;
uniform float wetness;
uniform float light_mix;
uniform ivec2 eyeBrightnessSmooth;
uniform sampler2D gaux4;
uniform float alphaTestRef;
uniform vec4 lightningBoltPosition;
uniform mat4 gbufferModelViewInverse;

#if defined DISTANT_HORIZONS
    uniform float dhNearPlane;
    uniform float dhFarPlane;
    uniform sampler2D dhDepthTex1;
#endif

#if V_CLOUDS > 0
    uniform sampler2D gaux2;
#endif

#if defined SHADOW_CASTING && !defined NETHER
    uniform sampler2DShadow shadowtex1;
    #if defined COLORED_SHADOW
        uniform sampler2DShadow shadowtex0;
        uniform sampler2D shadowcolor0;
    #endif
#endif

#ifdef CLOUD_REFLECTION
  // Don't remove
#endif

// Used by the cloud reflection.
uniform vec3 cameraPosition;

uniform float blindness;

/* Ins / Outs */

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 tint_color;
varying float fog_adj;
varying vec3 water_normal;
varying float block_type;
varying vec4 worldposition;
varying vec3 fragposition;
varying vec3 tangent;
varying vec3 binormal;
varying vec3 direct_light_color;
varying vec3 candle_color;
varying float direct_light_strength;
varying vec3 omni_light;
varying float visible_sky;
varying vec3 up_vec;
varying vec3 hi_sky_color;
varying vec3 mid_sky_color;
varying vec3 low_sky_color;
varying vec3 pure_hi_sky_color;
varying vec3 pure_mid_sky_color;
varying vec3 pure_low_sky_color;

vec4 fragpos = gbufferProjectionInverse * (vec4(gl_FragCoord.xy * vec2(pixel_size_x, pixel_size_y), gl_FragCoord.z, 1.0) * 2.0 - 1.0);
vec3 nfragpos = normalize(fragpos.xyz);

#if defined SHADOW_CASTING && !defined NETHER
    varying vec3 shadow_pos;
    varying float shadow_diffuse;
#endif

#if (V_CLOUDS > 0 && !defined UNKNOWN_DIM) && !defined NO_CLOUDY_SKY
    varying float umbral;
    varying vec3 cloud_color;
    varying vec3 dark_cloud_color;
#endif

/* Utility functions */
#include "/lib/luma.glsl"

#include "/lib/projection_utils.glsl"
#include "/lib/basic_utils.glsl"
#include "/lib/dither.glsl"
#include "/lib/water.glsl"
#include "/src/current_sky_color.glsl"

#define PREPARE_SHADER
#include "/lib/biome_sky.glsl"

#if defined SHADOW_CASTING && !defined NETHER
    #include "/lib/shadow_frag.glsl"
#endif

#if !defined NETHER && !defined THE_END
    #include "/lib/aurora.glsl"
#endif

#if defined CLOUD_REFLECTION && (V_CLOUDS > 0 && !defined UNKNOWN_DIM) && !defined NETHER
    #include "/lib/volumetric_clouds.glsl"
#endif

#define FRAGMENT
#include "/lib/downscale.glsl"

// With Distant Horizons installed the surface normal of the water arrives
// pointing down (measured: the dot product with the view ray was positive,
// where it is negative without the mod), which made the Fresnel term come out
// at its maximum and the water a mirror. The normal and its binormal (which
// follows the normal's sign) are turned to face the viewer when the eye is
// above the surface; from below the surface they stay as they are, as before.
vec3 water_normal_o = vec3(0.0, 1.0, 0.0);
vec3 binormal_o = vec3(0.0, 0.0, 1.0);

#include "/lib/water_aurora.glsl"

// MAIN FUNCTION ------------------

void main() {
    if(fragment_cull()) discard;
    vec2 eye_bright_smooth = vec2(eyeBrightnessSmooth);

    // Without Distant Horizons the far side of a glass block is culled, so a
    // pane is drawn once. With the mod installed those back faces are drawn
    // too (measured: about one in seven glass pixels was a back face, none
    // without the mod), and their frames show through the pane as extra lines
    // at places where no edge is. Back faces of glass are dropped to match.
    #ifdef DISTANT_HORIZONS
        if (block_type > 1.5 && block_type < 2.9 && !gl_FrontFacing) {
            discard;
        }
    #endif

    float normal_side = (isEyeInWater == 0 && dot(water_normal, fragposition) > 0.0) ? -1.0 : 1.0;
    water_normal_o = water_normal * normal_side;
    binormal_o = binormal * normal_side;

    #if SHADOW_TYPE == 1 || defined DISTANT_HORIZONS || (defined CLOUD_REFLECTION && (V_CLOUDS > 0 && !defined UNKNOWN_DIM) && !defined NETHER) || REFLECTION == 1
        #if AA_TYPE > 0
            float dither = shifted_r_dither(gl_FragCoord.xy);
        #else
            float dither = r_dither(gl_FragCoord.xy);
        #endif
    #else
        float dither = 1.0;
    #endif

    vec4 block_color;
    vec3 real_light;

    float view_distance = length(fragposition);
    vec2 swell = vec2(0.0);
    vec3 water_normal_base = vec3(0.0, 0.0, 1.0);
    if (block_type > 2.5) {
        water_normal_base = aw_waves(worldposition.xz - worldposition.y * 0.2, view_distance, rainStrength, visible_sky, swell);
    }

    float is_water = step(2.5, block_type);
    vec3 surface_normal = aw_surface_normal(mix(vec3(0.0, 0.0, 1.0), water_normal_base, is_water), fragposition);

    float normal_dot_eye = dot(surface_normal, normalize(fragposition));
    float fresnel = square_pow(1.0 + normal_dot_eye);

    // Water only mirrors what is above it: a slope that tilts the reflection
    // below the horizon is folded back up. Glass and ice are flat mirrors in
    // any orientation, so a pane seen from above reflects the ground below
    // the horizon, not the sky.
    vec3 reflect_water_vec = reflect(fragposition, surface_normal);
    float reflect_below_horizon = dot(reflect_water_vec, up_vec);
    if (is_water > 0.5 && reflect_below_horizon < 0.0) {
        reflect_water_vec -= 2.0 * reflect_below_horizon * up_vec;
    }
    vec3 norm_reflect_water_vec = normalize(reflect_water_vec);

    // The reflected sky. Water looks it up in aw_compose, and only where the
    // traced reflection does not already cover it; glass and ice use it here,
    // without the flat cloud layer (see aw_reflected_sky).
    vec3 flat_reflect_water_vec = normalize(reflect(fragposition, water_normal_o));
    vec3 sky_color_reflect = vec3(0.0);
    if (!(block_type > 2.9 && block_type < 3.1)) {
        sky_color_reflect = aw_sky_reflect(norm_reflect_water_vec, flat_reflect_water_vec, 0.0);
    }

    if(block_type > 2.9 && block_type < 3.1) {  // Water
        real_light = omni_light +
            (direct_light_strength * visible_sky * direct_light_color) * (1.0 - rainStrength * 0.75) +
            candle_color;

        float vertical_gap;
        block_color = vec4(aw_water_body(fragposition, water_normal_base, swell, real_light, vertical_gap), 1.0);

        // Wave edges turned to the viewer glow with light scattered inside.
        float sss_factor = pow(max(1.0 + normal_dot_eye, 0.0), 3.0) * 0.08;
        vec3 sss_color = day_blend(
            vec3(0.3, 0.4, 0.6),   // Sunset: soft blue-violet glow
            vec3(0.2, 0.5, 0.6),   // Day: teal edge glow
            vec3(0.1, 0.2, 0.5)    // Night: subtle blue glow
        );
        block_color.rgb += sss_color * sss_factor * real_light * visible_sky;

        fresnel = mix(fresnel, pow(fresnel, 0.7), 0.4);

        // Crest sparkle. At night it alternates between the aurora's teal and
        // violet with the swell.
        float sparkle = pow(max(water_normal_base.x * water_normal_base.y, 0.0), 8.0);
        vec3 sparkle_color = day_blend(
            vec3(0.7, 0.6, 0.5),   // Sunset: warm gold
            vec3(0.8, 0.9, 1.0),   // Day: white-blue
            mix(vec3(0.2, 0.8, 0.75), vec3(0.65, 0.35, 1.0), clamp(swell.y + 0.5, 0.0, 1.0)));
        block_color.rgb += sparkle * sparkle_color * direct_light_color * visible_sky * (1.0 - rainStrength);

        #ifdef WATER_FOAM
            block_color.rgb = aw_shoreline(block_color.rgb, vertical_gap, real_light);
        #endif

        block_color.rgb = aw_compose(block_color.rgb, fragposition, surface_normal, norm_reflect_water_vec, flat_reflect_water_vec, fresnel, visible_sky, dither, direct_light_color);
    } else {  // Otros translúcidos
        block_color = texture2D(gtexture, texcoord);
        float block_luma = luma(block_color.rgb);
        block_color *= tint_color;

        if(block_type < 0.11 && block_type > 0.09) { // Enhanced Portal
            block_color.rgb *= fourth_pow(block_luma) * 1000;
        } else if(block_type > 2.3 && block_type < 2.5) { // Ice
            block_color = saturate_v4(block_color, 0.5);
            block_color.a *= 0.75;
            block_color.r *= 0.9;
        }

        #if defined SHADOW_CASTING && !defined NETHER
            #if defined COLORED_SHADOW
                vec3 shadow_c = get_colored_shadow(shadow_pos, dither);
                shadow_c = mix(shadow_c, vec3(SHADOW_FAR_LEVEL), shadow_diffuse);
            #else
                vec3 shadow_c = get_shadow(shadow_pos, dither);
                shadow_c = mix(shadow_c, vec3(SHADOW_FAR_LEVEL), shadow_diffuse);
            #endif
        #else
            float shadow_c = abs((light_mix * 2.0) - 1.0);
        #endif

        real_light = omni_light +
            (direct_light_strength * shadow_c * direct_light_color) * (1.0 - rainStrength * 0.75) +
            candle_color;

        block_color.rgb *= mix(real_light, max(real_light, vec3(NV_LIGHT_FLOOR)), nightVision);

        if(block_type > 1.5) {  // Glass
            // Keep the transmission colour before reflections mix sky and
            // scene colour into it. It is used for the sun-behind-window glow.
            vec3 glass_transmission_tint = block_color.rgb / max(
                max(block_color.r, max(block_color.g, block_color.b)), 0.001);
            float sat;
            if(block_type > 2.1 && block_type < 2.3){
                sat = 0.5;
            } else {
                sat = 3.0;
            }
            block_color = cristal_shader(fragposition, water_normal_o, saturate_v4(block_color, sat), sky_color_reflect, fresnel, visible_sky, dither, direct_light_color);

            #if defined STAINED_GLASS_LIGHT && !defined NETHER && !defined THE_END
                // Project the real sun position, rather than comparing view
                // vectors. The latter has opposite handedness in Minecraft
                // 26.2's translucent pass and silently missed the sun.
                vec4 glass_sun_clip = gbufferProjection * vec4(sunPosition, 1.0);
                if (glass_sun_clip.w > 0.0) {
                    vec2 glass_sun_uv = glass_sun_clip.xy / glass_sun_clip.w
                        * 0.5 + 0.5;
                    vec2 glass_to_sun = gl_FragCoord.xy
                        * vec2(pixel_size_x, pixel_size_y) - glass_sun_uv;
                    glass_to_sun.x *= viewWidth / viewHeight;
                    float glass_sun_distance2 = dot(glass_to_sun, glass_to_sun);
                    float glass_solar_halo = exp(-glass_sun_distance2 * 1400.0);
                    float glass_solar_core = exp(-glass_sun_distance2 * 18000.0);
                    float window_glare = glass_solar_halo * 0.95
                        + glass_solar_core * 4.5;
                    block_color.rgb += glass_transmission_tint
                        * direct_light_color * window_glare
                        * STAINED_GLASS_RAY_STRENGTH;
                }
            #endif

            if (block_color.a < alphaTestRef) discard;
        }
    }

    // Avoid render in DH transition
    #ifdef DISTANT_HORIZONS
        float t = far - dhNearPlane;
        float sup = t * TRANSITION_DH_SUP;
        float inf = t * TRANSITION_DH_INF;
        float draw_umbral = (gl_FogFragCoord - (dhNearPlane + inf)) / (far - sup - inf - dhNearPlane);
        if(draw_umbral > dither) {
            discard;
            return;
        }
    #endif

    #include "/src/finalcolor.glsl"

    #include "/src/writebuffers.glsl"
}
