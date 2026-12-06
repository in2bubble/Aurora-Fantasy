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

uniform sampler2D colortex1;
uniform sampler2D gaux3;
uniform float far;
uniform float near;
uniform float blindness;
uniform float rainStrength;
uniform float wetness;
uniform int worldTime;
uniform int worldDay;
uniform sampler2D depthtex0;
uniform int isEyeInWater;

#if defined DISTANT_RENDER_MOD && defined DISTANT_HORIZONS
    uniform sampler2D dhDepthTex0;
    uniform float dhNearPlane;
    uniform float dhFarPlane;
#endif
uniform ivec2 eyeBrightnessSmooth;

#if !defined NETHER && !defined THE_END
    uniform vec3 sunPosition;
    uniform mat4 gbufferProjection;
    uniform mat4 gbufferModelViewInverse;
    uniform mat4 gbufferProjectionInverse;
    uniform vec3 cameraPosition;
#endif

#if defined RAIN_PUDDLES && !defined NETHER && !defined THE_END
    uniform sampler2D colortex8; // SSR Normals from gbuffers
    uniform sampler2D colortex9; // SSR Reflectivity + Roughness from gbuffers
    uniform sampler2D depthtex2; // Depth without hand & translucents — used to skip hand pixels in SSR
    uniform mat4 gbufferModelView;
#endif

/* Ins / Outs */

varying vec2 texcoord;
varying vec3 direct_light_color;
varying vec3 direct_light_strength;
varying float exposure;

/* Utility functions */

#include "/lib/basic_utils.glsl"
#include "/lib/depth.glsl"

#if defined DISTANT_RENDER_MOD && defined DISTANT_HORIZONS
    #include "/lib/depth_dh.glsl"
#endif

// Also used by the puddle aurora reflection, so not only when bloom is on.
#include "/lib/luma.glsl"

#define FRAGMENT
#include "/lib/downscale.glsl"

#if VOL_LIGHT == 2 && defined SHADOW_CASTING && defined COLORED_SHADOW && defined STAINED_GLASS_LIGHT && !defined NETHER && !defined THE_END
    // Stained-glass shafts rendered at SHAFT_RES by world0/deferred3: rgb is
    // the transmission, a the linear depth of that texel.
    uniform sampler2D colortex11;

    // Bilinear fetch on texel centres, weighted by how close each texel's
    // depth is to this pixel's, so shafts from a distant surface do not smear
    // over a near silhouette (and the reverse).
    vec3 shaft_buffer_fetch(vec2 uv, float center_depth) {
        vec2 buffer_size = max(viewSize * SHAFT_RES, vec2(1.0));
        vec2 texel = uv * buffer_size - 0.5;
        vec2 base = floor(texel);
        vec2 f = texel - base;
        vec2 lo = vec2(0.5) / buffer_size;
        vec2 hi = vec2(1.0) - lo;
        vec2 uv00 = clamp((base + 0.5) / buffer_size, lo, hi);
        vec2 uv11 = clamp((base + 1.5) / buffer_size, lo, hi);
        vec4 c00 = textureLod(colortex11, vec2(uv00.x, uv00.y), 0.0);
        vec4 c10 = textureLod(colortex11, vec2(uv11.x, uv00.y), 0.0);
        vec4 c01 = textureLod(colortex11, vec2(uv00.x, uv11.y), 0.0);
        vec4 c11 = textureLod(colortex11, vec2(uv11.x, uv11.y), 0.0);

        float depth_scale = max(center_depth * 0.05, 0.0005);
        float w00 = (1.0 - f.x) * (1.0 - f.y) * (exp(-abs(c00.a - center_depth) / depth_scale) + 0.001);
        float w10 = f.x * (1.0 - f.y) * (exp(-abs(c10.a - center_depth) / depth_scale) + 0.001);
        float w01 = (1.0 - f.x) * f.y * (exp(-abs(c01.a - center_depth) / depth_scale) + 0.001);
        float w11 = f.x * f.y * (exp(-abs(c11.a - center_depth) / depth_scale) + 0.001);
        return (c00.rgb * w00 + c10.rgb * w10 + c01.rgb * w01 + c11.rgb * w11)
            / max(w00 + w10 + w01 + w11, 0.0001);
    }
#endif

// Aurora fantasy-puddle reflection system
#if defined RAIN_PUDDLES && !defined NETHER && !defined THE_END
    #include "/lib/aurora.glsl"
    #include "/lib/fantasy_reflections.glsl"
#endif

// Aurora fantasy fireflies system
#include "/lib/fireflies.glsl"

#if defined RAIN_PUDDLES && !defined NETHER && !defined THE_END
float sample_fantasy_habitat(vec2 sampleCoord) {
    vec4 habitatData = texture2D(
        colortex9, clamp(sampleCoord, vec2(0.0), vec2(1.0)));
    if (habitatData.z < 0.49) {
        return 0.0;
    }
    return clamp(
        (habitatData.z - 0.5) / 0.49,
        0.0, 1.0);
}
#endif



// --- NOISE FUNCTIONS FOR MOON TEXTURE (VORONOI / CRATERS) ---
vec2 moon_hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
    p3 += dot(p3, p3.yzx+33.33);
    return fract((p3.xx+p3.yz)*p3.zy);
}

// Cellular Noise (Voronoi) - Good for Craters
float moon_voronoi(vec2 x) {
    vec2 n = floor(x);
    vec2 f = fract(x);
    float m = 8.0;
    for(int j=-1; j<=1; j++)
    for(int i=-1; i<=1; i++) {
        vec2 g = vec2(float(i),float(j));
        vec2 o = moon_hash22( n + g );
        // Animate? No, static moon.
        // vec2 r = g - f + (0.5+0.5*sin(frameTimeCounter+6.2831*o));
        vec2 r = g - f + o;
        float d = dot(r,r);
        if( d<m ) m=d;
    }
    return m;
}

// FBM for Maria (Dark patches) - Keep standard noise for this
float moon_hash12_low(vec2 p) {
    vec3 p3  = fract(vec3(p.xyx) * .1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
float moon_noise_low(in vec2 x) {
    vec2 p = floor(x);
    vec2 f = fract(x);
    f = f*f*(3.0-2.0*f);
    float res = mix(mix( moon_hash12_low(p), moon_hash12_low(p + vec2(1.0, 0.0)), f.x),
                    mix( moon_hash12_low(p + vec2(0.0, 1.0)), moon_hash12_low(p + vec2(1.0, 1.0)), f.x), f.y);
    return res;
}
float moon_fbm_low(vec2 p) {
    float f = 0.0; float w = 0.5;
    for (int i = 0; i < 4; i++) { f += w * moon_noise_low(p); p *= 2.0; w *= 0.5; }
    return f;
}
// ----------------------------------------

// MAIN FUNCTION ------------------

void main() {
    vec4 block_color = textureLod(colortex1, texcoord, 0);
    float fireflyReactiveMask = 0.0;
    float d = textureLod(depthtex0, texcoord, 0).r;
    float linear_d = ld(d);

    #if defined DISTANT_RENDER_MOD && defined DISTANT_HORIZONS
        float dh_d = textureLod(dhDepthTex0, texcoord, 0).r;

        bool is_sky = linear_d > 0.9999 && dh_is_sky(dh_d);

        // Land drawn by Distant Horizons is softened with distance, as air
        // takes the fine detail out of far things: a small blur whose radius
        // grows from under a pixel to a couple of pixels. Only neighbours
        // that are also distant land are used, so it does not bleed over the
        // outline of the nearby terrain or into the sky.
        if (d >= 1.0 && dh_d < 1.0) {
            float lod_dist = 2.0 * dhNearPlane * dhFarPlane
                / (dhFarPlane + dhNearPlane - (2.0 * dh_d - 1.0) * (dhFarPlane - dhNearPlane));
            float lod_ratio = clamp(lod_dist / LOD_HAZE_RANGE, 0.0, 1.0);
            float lod_radius = mix(0.7, 2.4, smoothstep(0.08, 0.9, lod_ratio)) * viewHeight / 1080.0;
            vec3 lod_sum = block_color.rgb;
            float lod_weight = 1.0;
            const vec2 lod_taps[8] = vec2[8](
                vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
                vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071), vec2(0.7071, -0.7071), vec2(-0.7071, -0.7071));
            for (int lod_i = 0; lod_i < 8; lod_i++) {
                vec2 lod_uv = texcoord + lod_taps[lod_i] * lod_radius / viewSize;
                if (textureLod(depthtex0, lod_uv, 0).r >= 1.0 && textureLod(dhDepthTex0, lod_uv, 0).r < 1.0) {
                    lod_sum += textureLod(colortex1, lod_uv, 0).rgb;
                    lod_weight += 1.0;
                }
            }
            block_color.rgb = lod_sum / lod_weight;
        }
    #else
        bool is_sky = linear_d > 0.9999;
    #endif

    // Depth to distance. This is also the maximum march distance for the
    // stained-glass volumetric pass below.
    float screen_distance = linear_d * far * 0.5;

    vec2 eye_bright_smooth = vec2(eyeBrightnessSmooth);

    // shadowcolor0 contains filtered transmission colour. March it along the
    // camera ray so stained panes produce visible coloured shafts in fog.
    #if VOL_LIGHT == 2 && defined SHADOW_CASTING && defined COLORED_SHADOW && defined STAINED_GLASS_LIGHT && !defined NETHER && !defined THE_END
    // The march itself (world-space, through the sun shadow map, not SSR) runs
    // in world0/deferred3 at SHAFT_RES; here it is only upsampled. The shaft
    // is scaled by daylight, so skip it at night.
    float daylight = clamp(dot(direct_light_color,
        vec3(0.2126, 0.7152, 0.0722)) * 1.35, 0.0, 1.0);
    if (isEyeInWater == 0 && daylight > 0.01) {
        vec3 volumetricTransmission = shaft_buffer_fetch(texcoord, linear_d);
        // Neutral air is white (zero chroma), whereas a stained pane changes
        // the channel spread.  Measuring max-min preserves yellow and green
        // beams too; subtracting luma made those colours almost invisible.
        float transmissionMax = max(max(volumetricTransmission.r,
            volumetricTransmission.g), volumetricTransmission.b);
        float transmissionMin = min(min(volumetricTransmission.r,
            volumetricTransmission.g), volumetricTransmission.b);
        float transmissionChroma = max(transmissionMax - transmissionMin, 0.0);
        vec3 colouredShaft = volumetricTransmission
            / max(transmissionMax, 0.001);
        colouredShaft *= smoothstep(0.025, 0.16, transmissionChroma)
            * transmissionChroma * 0.85;
        block_color.rgb += colouredShaft * direct_light_color * daylight
            * STAINED_GLASS_LIGHT_STRENGTH;
    }
    #endif

    #if defined THE_END || defined NETHER
        #define NIGHT_CORRECTION 1.0
        #define COLOR_CORRECTION day_blend(vec3(1.0, 0.8, 1.0), vec3(1.0), vec3(1.0, 0.6, 1.0))
    #else
        #define NIGHT_CORRECTION day_blend_float(0.5, 0.75, 5.0)
        #define COLOR_CORRECTION day_blend(vec3(1.0, 0.8, 1.0), vec3(1.0), vec3(1.0, 0.6, 1.0))
    #endif

    // Underwater fog
    // Pre-calculating values.
    float water_absorption_exponent_val = WATER_FOG + (WATER_ABSORPTION * 4.0);
    float eye_brightness_scaled_val = (eye_bright_smooth.y * .8 + 48.0) * 0.004166666666666667;
    vec3 water_light_color_base = NIGHT_CORRECTION * WATER_COLOR * COLOR_CORRECTION * direct_light_strength;

    if(isEyeInWater == 1) {
        float water_absorption = clamp(-pow((-linear_d + 1.0), water_absorption_exponent_val) + 1.0, 0.0, 1.0);

        block_color.rgb =
            mix(block_color.rgb, water_light_color_base * eye_brightness_scaled_val, water_absorption);

    } else if(isEyeInWater == 2) {
        block_color = mix(block_color, vec4(1.0, .1, 0.0, 1.0), clamp(sqrt(linear_d * (far * 0.125)), 0.0, 1.0));
    }

        if((blindness > .01 || darknessFactor > .01) && linear_d > 0.999) {
            block_color.rgb = vec3(0.0);
        }


    
    // Dentro de la nieve
    #ifdef BLOOM
        if(isEyeInWater == 3) {
            block_color.rgb =
                mix(block_color.rgb, vec3(0.7, 0.8, 1.0) / exposure, clamp(screen_distance, 0.0, 1.0));
        }
    #else
        if(isEyeInWater == 3) {
            block_color.rgb =
                mix(block_color.rgb, vec3(0.85, 0.9, 0.6), clamp(screen_distance, 0.0, 1.0));
        }
    #endif

    // --- ANALYTIC SUN & MOON FOR NON-VOLUMETRIC SKY PASSES ---
    // With volumetric clouds enabled, this is drawn in deferred before clouds.
    // Sun/moon use gbufferProjection so they move with the world, not independently.
    // Only the angular RADIUS uses FOV compensation to keep disc size stable.
    #if !defined NETHER && !defined THE_END && (V_CLOUDS <= 0 || defined UNKNOWN_DIM || defined NO_CLOUDY_SKY)

        // sunPosition is view-space — project through the real game projection matrix
        // so the sun sticks to the sky exactly like every other object in the world.
        vec4 sunClipPos  = gbufferProjection * vec4(sunPosition, 1.0);
        vec2 sunScreen   = (sunClipPos.xy / sunClipPos.w) * 0.5 + 0.5;

        vec4 moonClipPos = gbufferProjection * vec4(-sunPosition, 1.0);
        vec2 moonScreen  = (moonClipPos.xy / moonClipPos.w) * 0.5 + 0.5;

        float aspectRatio = viewWidth / viewHeight;

        // FOV-compensated scale: gbufferProjection[1][1] = 1/tan(fov_y/2)
        // This keeps the angular disc size constant when FOV changes (sprint, zoom).
        float fovScale = gbufferProjection[1][1] * 0.5;

        // Angular radii — multiply by fovScale so the disc covers the same angle at any FOV
        float sunRad      = 0.03923 * fovScale;
        float sunGlowRad  = 0.16806 * fovScale;
        float moonRad     = 0.03923 * fovScale;
        float moonGlowRad = 0.21007 * fovScale;

        // Horizon fade: convert sun direction to world space for a stable Y check
        vec3 sunWorldDir = normalize((gbufferModelViewInverse * vec4(normalize(sunPosition), 0.0)).xyz);
        float sunHorizonFade  = smoothstep(-0.05, 0.05, sunWorldDir.y);
        float moonHorizonFade = smoothstep(-0.05, 0.05, -sunWorldDir.y);
        
        // Depth Check (Don't draw over blocks - strict sky-only, DH-aware)
        if (is_sky) {
            // Weather Visibility Factor (Hide during rain)
            float weatherVisibility = 1.0 - rainStrength;
            
            // --- DRAW SUN ---
            if (sunClipPos.w > 0.0 && sunHorizonFade > 0.001) { // In front of camera AND above horizon
                vec2 distVec = (texcoord - sunScreen);
                distVec.x *= aspectRatio;
                float dist = length(distVec);
                
                if (dist < sunRad) {
                    float edge = fwidth(dist) * 2.0;
                    float alpha = smoothstep(sunRad, sunRad - edge, dist);
                    
                    // Texture Mapping for Solar Granulation
                    // Normalize by radius so texture is FOV-independent
                    vec2 sunUV = (distVec / sunRad) * 14.0;
                    
                    // Solar Granulation (Convection cells)
                    float granulation = moon_voronoi(sunUV * 2.0);
                    granulation = smoothstep(0.1, 0.6, granulation);
                    
                    // Add turbulence
                    float turbulence = moon_fbm_low(sunUV * 1.5);
                    
                    // Radial gradient from center
                    float grad = 1.0 - (dist / sunRad);
                    
                    // Color palette
                    vec3 sunCore = vec3(1.0, 1.0, 0.9);      // Bright yellow-white center
                    vec3 sunMid = vec3(1.0, 0.85, 0.4);      // Yellow
                    vec3 sunEdge = vec3(1.0, 0.5, 0.1);      // Orange-red edge
                    
                    // Base color with limb darkening
                    vec3 sunColor = mix(sunEdge, sunCore, pow(grad, 0.4));
                    
                    // Apply granulation (darker spots)
                    sunColor *= 0.7 + 0.3 * granulation;
                    
                    // Apply turbulence (variation)
                    sunColor *= 0.85 + 0.15 * turbulence;
                    
                    // Brightness (much lower to reveal texture)
                    sunColor *= 1.2;
                    
                    // Clamp to prevent color artifacts
                    sunColor = clamp(sunColor, vec3(0.0), vec3(10.0));
                    
                    // Apply Weather Visibility and Horizon Fade
                    alpha *= weatherVisibility * sunHorizonFade;
                    
                    block_color.rgb = mix(block_color.rgb, sunColor, alpha);
                }
                
                // Sun Glow (Halo)
                if (dist < sunGlowRad) {
                    float glow = smoothstep(sunGlowRad, sunRad, dist);
                    // Reduced glow intensity for balance + Weather/Horizon Visibility
                    block_color.rgb += vec3(1.0, 0.8, 0.4) * glow * 0.3 * weatherVisibility * sunHorizonFade; 
                }
            }

            // --- DRAW MOON ---
            if (moonClipPos.w > 0.0 && moonHorizonFade > 0.001) { // In front of camera AND above horizon
                vec2 distVec = (texcoord - moonScreen);
                distVec.x *= aspectRatio;
                float dist = length(distVec);
                
                // Draw Body
                if (dist < moonRad + 0.005 * fovScale / 0.71405) {
                    float edge = fwidth(dist) * 2.0;
                    float alpha = smoothstep(moonRad, moonRad - edge, dist);
                    
                    // Texture Mapping - Normalize by radius for FOV independence
                    vec2 moonUV = (distVec / moonRad) * 11.2;
                    
                    // 1. Craters (Voronoi)
                    // Voronoi returns distance to center. Invert for craters.
                    float v = moon_voronoi(moonUV * 1.5);
                    // Sharp edge craters
                    float craters = smoothstep(0.1, 0.4, v); 
                    
                    // 2. Maria (Dark Patches - FBM)
                    float mareNoise = moon_fbm_low(moonUV * 0.3 + vec2(8.0));
                    float mare = smoothstep(0.4, 0.7, mareNoise);
                    
                    // 3. Composite Colors (Reference Image Match)
                    // The reference is a cold, pale blue-grey with dark grey seas.
                    
                    vec3 colBright = vec3(0.9, 0.95, 1.0); // Pale Blue-White (Highlands)
                    vec3 colDark   = vec3(0.4, 0.45, 0.5); // Dark Grey-Blue (Maria)
                    vec3 colCrater = vec3(0.6, 0.65, 0.7); // Shadow inside craters
                    
                    // Base: Highlands vs Maria
                    vec3 moonColor = mix(colBright, colDark, mare);
                    
                    // Apply Craters (Small distinct dots)
                    // If 'craters' is low, it's a hole.
                    float craterMask = 1.0 - smoothstep(0.0, 0.2, v); // Points are 1.0
                    moonColor = mix(moonColor, colCrater, craterMask * 0.7);
                    
                    // 4. Falloff / Limb Darkening (Sphere shape)
                    float sphereGrad = sqrt(1.0 - clamp(dist/moonRad, 0.0, 1.0)); // Spherical normal Z
                    moonColor *= 0.5 + 0.5 * sphereGrad; // Shadow at edges
                   
                    // Brightness (Controlled - No Burn)
                    // Further reduced to 0.5 to show maximum crater detail
                    moonColor *= 0.5;
                    
                    // Apply Weather Visibility and Horizon Fade
                    alpha *= weatherVisibility * moonHorizonFade;
                    
                    block_color.rgb = mix(block_color.rgb, moonColor, alpha);
                }
                 
                // Moon Glow (Separate)
                if (dist < moonGlowRad) {
                    float glow = smoothstep(moonGlowRad, moonRad, dist);
                    // Subtle Glow (Reduced intensity from 1.5 to 0.4) + Weather/Horizon Visibility
                    block_color.rgb += vec3(0.1, 0.3, 1.0) * glow * 0.4 * weatherVisibility * moonHorizonFade;
                }
            }
        }
    #endif

    // === Clean Aurora Fantasy puddle reflections ===
    #if defined RAIN_PUDDLES && !defined NETHER && !defined THE_END
    // The terrain pass only writes a puddle mask while it is wet or raining
    // (same rainAmount > 0.001 test), so in clear weather this whole block,
    // including its three full-screen texture reads, has nothing to find.
    if (max(wetness, rainStrength) > 0.001)
    {
        // Skip SSR on hand pixels: depthtex0 includes hand, depthtex2 excludes hand & translucents
        float handDepth = textureLod(depthtex0, texcoord, 0).x;
        float noHandDepth = textureLod(depthtex2, texcoord, 0).x;
        bool isHandPixel = abs(handDepth - noHandDepth) > 0.0001;

        vec4 reflectData = texture2D(colortex9, texcoord);
        float puddleMask = reflectData.x;
        float puddleDepth = reflectData.w;

        if (puddleMask > 0.002 && reflectData.z >= 0.49 && !isHandPixel) {
            vec3 worldNormal = normalize(
                texture2D(colortex8, texcoord).xyz * 2.0 - 1.0);
            vec3 viewNormal = normalize(mat3(gbufferModelView) * worldNormal);
            float surfaceDepth = texture2D(depthtex2, texcoord).x;
            vec3 viewPos = fantasyScreenToView(texcoord, surfaceDepth);

            // World-projected SSR prevents reflections from swimming with the
            // camera like a screen-space image flip.
            vec4 reflectionColor = traceFantasyReflection(
                viewPos, viewNormal, colortex1, depthtex2);

            #ifdef AURORA_REFLECTIONS
                vec3 reflectViewDir = reflect(normalize(viewPos), viewNormal);
                vec3 reflectWorldDir = normalize((gbufferModelViewInverse * vec4(reflectViewDir, 0.0)).xyz);
                if (reflectWorldDir.y > 0.0) {
                    vec3 auroraSky = getAurora(reflectWorldDir, sunPosition);
                    if (luma(auroraSky) > 0.001) {
                        reflectionColor.rgb = mix(auroraSky, reflectionColor.rgb, reflectionColor.a);
                        reflectionColor.a = max(reflectionColor.a, 0.85 * smoothstep(0.0, 0.2, reflectWorldDir.y));
                    }
                }
            #endif

            // Night: a reflected dark hit must not make the puddle darker than
            // the wet ground it sits on (zero effect by day).
            reflectionColor.rgb = max(reflectionColor.rgb,
                block_color.rgb * (0.9 * day_blend_float(0.0, 0.0, 1.0)));

            vec3 toCamera = normalize(-viewPos);
            float waterFresnel = 0.04 + 0.96 * pow(
                1.0 - max(dot(viewNormal, toCamera), 0.0), 5.0);
            float depthStrength = mix(0.68, 1.0, puddleDepth);
            float reflectionBlend = reflectionColor.a * puddleMask
                * depthStrength * mix(0.58, 0.92, waterFresnel);
            block_color.rgb = mix(block_color.rgb, reflectionColor.rgb,
                clamp(reflectionBlend, 0.0, 0.92));
        }
    }
    #endif

    // HDR lens response.  Visibility is sampled from the depth buffer around
    // the projected sun, so a roof, tree, or mountain naturally cuts the
    // flare into a bright edge instead of letting it shine through geometry.
    #ifdef CINEMATIC_SUN
    #if !defined NETHER && !defined THE_END
        vec4 flareSunClip = gbufferProjection * vec4(sunPosition, 1.0);
        // The glare is scaled by horizon fade and clear weather; with the sun
        // well below the horizon (or in heavy rain) the depth-sampling kernel
        // below would add nothing, so it is skipped.
        float flareSunHeight = normalize(
            (gbufferModelViewInverse * vec4(normalize(sunPosition), 0.0)).xyz).y;
        if (flareSunClip.w > 0.0 && isEyeInWater == 0
            && smoothstep(-0.035, 0.055, flareSunHeight) * (1.0 - rainStrength) > 0.001) {
            vec2 flareSunUV = (flareSunClip.xy / flareSunClip.w) * 0.5 + 0.5;
            vec3 flareSunWorldDir = normalize(
                (gbufferModelViewInverse * vec4(normalize(sunPosition), 0.0)).xyz);
            float flareHorizon = smoothstep(-0.035, 0.055, flareSunWorldDir.y);
            float sunVisibility = 0.0;
            float visibilityWeight = 0.0;
            vec2 flareTexel = vec2(1.0 / viewWidth, 1.0 / viewHeight);

            for (int fy = -1; fy <= 1; ++fy) {
                for (int fx = -1; fx <= 1; ++fx) {
                    float kernelRadius = length(vec2(float(fx), float(fy))) * 0.70710678;
                    // A wider, weighted PCF kernel turns a hard block edge into
                    // a short optical transition as the sun peeks around it.
                    float kernelWeight = mix(1.0, 0.58, kernelRadius);
                    vec2 sampleUV = clamp(
                        flareSunUV + vec2(float(fx), float(fy)) * flareTexel * 18.0,
                        vec2(0.001), vec2(0.999));
                    float sampleDepth = texture2D(depthtex0, sampleUV).r;
                    #if defined DISTANT_RENDER_MOD && defined DISTANT_HORIZONS
                        // Both depth buffers use 0 for near geometry and 1 for
                        // sky/far geometry.  Sun visibility must use the nearest
                        // surface: a nearby cave roof has to occlude a distant
                        // DH sky pixel rather than letting its depth leak through.
                        sampleDepth = min(sampleDepth, texture2D(dhDepthTex0, sampleUV).r);
                    #endif
                    sunVisibility += smoothstep(0.9985, 0.99995, sampleDepth)
                        * kernelWeight;
                    visibilityWeight += kernelWeight;
                }
            }
            sunVisibility /= visibilityWeight;
            sunVisibility = smoothstep(0.0, 1.0, sunVisibility);

            float directGlare = smoothstep(0.015, 0.78, sunVisibility);
            float edgeGlare = smoothstep(0.03, 0.86,
                4.0 * sunVisibility * (1.0 - sunVisibility));
            float weatherVisibility = 1.0 - rainStrength;
            float glare = (directGlare * 0.68 + edgeGlare * 0.85)
                * flareHorizon * weatherVisibility * SUN_GLARE_STRENGTH;

            if (glare > 0.001) {
                vec2 flareVector = texcoord - flareSunUV;
                flareVector.x *= viewWidth / viewHeight;
                float flareDistance = length(flareVector);
                vec2 flareAxis = vec2(0.5 - flareSunUV.x, 0.5 - flareSunUV.y);
                flareAxis.x *= viewWidth / viewHeight;
                float axisLength = max(length(flareAxis), 0.0001);
                vec2 axisDirection = flareAxis / axisLength;
                float alongAxis = dot(flareVector, axisDirection);
                float acrossAxis = abs(flareVector.x * axisDirection.y
                    - flareVector.y * axisDirection.x);

                float solarVeil = exp(-flareDistance * flareDistance * 95.0);
                float anamorphicStreak = exp(-acrossAxis * acrossAxis * 15000.0)
                    * exp(-abs(alongAxis) * 9.0);
                float ghostA = exp(-length(flareVector - flareAxis * 0.38)
                    * length(flareVector - flareAxis * 0.38) * 540.0);
                float ghostB = exp(-length(flareVector - flareAxis * 0.82)
                    * length(flareVector - flareAxis * 0.82) * 240.0);
                float ghostC = exp(-length(flareVector + flareAxis * 0.28)
                    * length(flareVector + flareAxis * 0.28) * 760.0);

                vec3 flareColor = vec3(1.0, 0.67, 0.30)
                    * (solarVeil * 0.42 + anamorphicStreak * 0.16);
                flareColor += vec3(0.55, 0.82, 1.0) * ghostA * 0.12;
                flareColor += vec3(1.0, 0.38, 0.16) * ghostB * 0.10;
                flareColor += vec3(0.82, 1.0, 0.68) * ghostC * 0.07;
                // Per-pixel occlusion: the sun veil and streak must not paint
                // over the mountain or terrain that hides the sun.
                float flarePixelDepth = texture2D(depthtex0, texcoord).r;
                #if defined DISTANT_RENDER_MOD && defined DISTANT_HORIZONS
                    flarePixelDepth = min(flarePixelDepth, texture2D(dhDepthTex0, texcoord).r);
                #endif
                float flarePixelSky = smoothstep(0.9985, 0.99995, flarePixelDepth);
                block_color.rgb += flareColor * glare * mix(0.06, 1.0, flarePixelSky);
            }
        }
    #endif
    #endif


    #if defined FANTASY_LIFE_SYSTEM && FANTASY_FIREFLIES > 0 && !defined NETHER && !defined THE_END
    // Night fireflies. Nothing is visible by day, indoors-underwater or in heavy
    // rain (the swarm's weather visibility is exactly zero from 0.92), so the
    // whole block is skipped then.
    if (isEyeInWater == 0 && day_blend_float(0.0, 0.0, 1.0) >= 0.01 && rainStrength < 0.92) {
        vec4 sceneViewHomogeneous = gbufferProjectionInverse
            * vec4(texcoord * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
        vec3 sceneViewPosition = sceneViewHomogeneous.xyz
            / max(sceneViewHomogeneous.w, 0.00001);
        vec3 viewRay = normalize(sceneViewPosition);
        vec3 worldRay = normalize(
            (gbufferModelViewInverse * vec4(viewRay, 0.0)).xyz);

        float sceneDistance = is_sky
            ? min(far, 48.0)
            : length(sceneViewPosition);
        vec3 visibleSurfaceWorld = cameraPosition
            + worldRay * sceneDistance;
        float nightAmount = day_blend_float(0.0, 0.0, 1.0);
        float skyLight = clamp(eye_bright_smooth.y / 240.0, 0.0, 1.0);
        float fireflyGroundY = visibleSurfaceWorld.y;
        float fireflyGroundVisibility = 1.0;
        float projectedGroundHabitat = 0.0;

        // Sky pixels have no native surface depth, which previously disabled
        // every volumetric firefly silhouetted against the horizon. Scan down
        // the same screen column for visible terrain, reconstruct its world Y,
        // and use that local surface as the swarm floor. Updating through the
        // scan favors the lower dirt/grass surface beneath foliage silhouettes.
        if (is_sky && nightAmount > 0.01 && worldRay.y < 0.52) {
            #if PROFILE_QUALITY == 1
                const int fireflyGroundSteps = 4;
            #else
                const int fireflyGroundSteps = 7;
            #endif
            for (int groundStep = 1; groundStep <= fireflyGroundSteps; groundStep++) {
                float groundScanAmount = float(groundStep)
                    / float(fireflyGroundSteps);
                vec2 groundSampleCoord = vec2(
                    texcoord.x,
                    mix(texcoord.y, 0.055, groundScanAmount));
                #ifdef RAIN_PUDDLES
                    float groundDepth = textureLod(
                        depthtex2, groundSampleCoord, 0).x;
                #else
                    float groundDepth = textureLod(
                        depthtex0, groundSampleCoord, 0).x;
                #endif

                if (ld(groundDepth) < 0.9999) {
                    vec4 groundViewHomogeneous =
                        gbufferProjectionInverse * vec4(
                            groundSampleCoord * 2.0 - 1.0,
                            groundDepth * 2.0 - 1.0,
                            1.0);
                    vec3 groundViewPosition =
                        groundViewHomogeneous.xyz
                        / max(groundViewHomogeneous.w, 0.00001);
                    vec3 groundRelativeWorld =
                        mat3(gbufferModelViewInverse)
                        * groundViewPosition;
                    fireflyGroundY =
                        cameraPosition.y + groundRelativeWorld.y;
                    fireflyGroundVisibility = 1.0;

                    #ifdef RAIN_PUDDLES
                        projectedGroundHabitat = max(
                            projectedGroundHabitat,
                            sample_fantasy_habitat(
                                groundSampleCoord));
                    #endif
                }
            }
        }

        vec3 habitatColor = max(block_color.rgb, vec3(0.0));
        float greenHabitat = clamp(
            habitatColor.g
                - max(habitatColor.r, habitatColor.b) * 0.62,
            0.0, 1.0);
        float habitatPeak = max(
            max(habitatColor.r, habitatColor.g), habitatColor.b);
        float habitatLow = min(
            min(habitatColor.r, habitatColor.g), habitatColor.b);
        float flowerHabitat = clamp(
            (habitatPeak - habitatLow) * 0.42, 0.0, 0.35);
        float horizonHabitat = 1.0
            - smoothstep(0.16, 0.56, worldRay.y);
        float materialHabitat = 0.0;
        float nearbyMaterialHabitat = 0.0;
        #ifdef RAIN_PUDDLES
            materialHabitat = sample_fantasy_habitat(texcoord);
            if (nightAmount > 0.01) {
                vec2 habitatPixel = vec2(
                    1.0 / viewWidth, 1.0 / viewHeight);
                vec2 habitatOffsetX = vec2(
                    habitatPixel.x * 13.0, 0.0);
                vec2 habitatOffsetY = vec2(
                    0.0, habitatPixel.y * 13.0);
                #if PROFILE_QUALITY == 1
                    // Two diagonal probes retain a wide vegetation catchment
                    // with half the material-buffer reads.
                    nearbyMaterialHabitat = max(
                        sample_fantasy_habitat(
                            texcoord + habitatOffsetX + habitatOffsetY),
                        sample_fantasy_habitat(
                            texcoord - habitatOffsetX - habitatOffsetY));
                #else
                    nearbyMaterialHabitat = max(
                        max(
                            sample_fantasy_habitat(
                                texcoord + habitatOffsetX),
                            sample_fantasy_habitat(
                                texcoord - habitatOffsetX)),
                        max(
                            sample_fantasy_habitat(
                                texcoord + habitatOffsetY),
                            sample_fantasy_habitat(
                                texcoord - habitatOffsetY)));
                #endif
            }
        #endif
        float orbitHabitat = max(
            materialHabitat, nearbyMaterialHabitat * 0.94);
        float releaseHabitat = max(
            materialHabitat, nearbyMaterialHabitat);
        float releaseAmount = smoothstep(
            0.82, 0.98, releaseHabitat);
        float habitatAmount = is_sky
            ? clamp(
                0.25 * horizonHabitat
                    + nearbyMaterialHabitat * 0.72
                    + projectedGroundHabitat * 0.68,
                0.0, 1.0)
            : clamp(
                0.35
                + greenHabitat * 0.40
                + flowerHabitat * 0.30
                + orbitHabitat * 0.85,
                0.0, 1.0);

        vec3 fireflyLighting = render_fantasy_fireflies(
            cameraPosition,
            worldRay,
            sceneDistance,
            nightAmount,
            skyLight,
            rainStrength,
            habitatAmount,
            releaseAmount,
            fireflyGroundY,
            fireflyGroundVisibility,
            frameTimeCounter,
            fireflyReactiveMask
        );
        // Fireflies are tiny, sub-pixel lights: at a distance they flicker and
        // shimmer when the camera moves, like any detail too small for the
        // pixels. They fade out between 48 and 110 blocks, and are not drawn at
        // all over land that Distant Horizons draws, where their depth is not
        // even known to this pass.
        bool firefly_over_lod = d >= 1.0 && !is_sky;
        float firefly_fade = firefly_over_lod ? 0.0 : 1.0 - smoothstep(48.0, 110.0, sceneDistance);
        block_color.rgb += fireflyLighting * firefly_fade;
    }
    #endif

    // The lens remembers the water: g is 1 while the eye is under water and
    // drains to 0 over seven seconds after surfacing; b is a splash that is
    // set on diving in and dies in a second and a half. Read back by the final
    // pass from the same texel as the exposure (WATER_LENS).
    vec2 water_lens_state = vec2(0.0);
    #ifdef WATER_LENS
        vec3 water_lens_before = texture2D(gaux3, vec2(0.5)).rgb;
        if (isEyeInWater == 1) {
            water_lens_state.x = 1.0;
            water_lens_state.y = water_lens_before.g < 0.99 ? 1.0 : max(water_lens_before.b - frameTime / 1.5, 0.0);
        } else {
            water_lens_state.x = max(water_lens_before.g - frameTime / 7.0, 0.0);
        }
    #endif

    #ifdef BLOOM
        // Bloom source
        float bloom_luma;
        if(fragment_cull()){
            bloom_luma = 0.0;
        } else {
            bloom_luma = smoothstep(0.85, 1.0, luma(block_color.rgb * exposure)) * 0.5;
        }
        block_color = clamp(block_color, vec4(0.0), vec4(vec3(50.0), 1.0));     
        /* DRAWBUFFERS:146 */
        gl_FragData[0] = block_color;
        // RGB remains the bloom source. Alpha carries a full-resolution
        // firefly reactive mask; bloom only samples RGB.
        gl_FragData[1] = vec4(
            block_color.rgb * bloom_luma,
            fireflyReactiveMask);
        gl_FragData[2] = vec4(exposure, water_lens_state, 0.0);
    #else
        block_color = clamp(block_color, vec4(0.0), vec4(vec3(50.0), 1.0));
        /* DRAWBUFFERS:16 */
        gl_FragData[0] = block_color;
        gl_FragData[1] = vec4(exposure, water_lens_state, 0.0);
    #endif
}
