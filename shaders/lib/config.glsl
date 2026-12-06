/* Aurora Fantasy - config.glsl
Config variables (DO NOT DELETE ANY #define)

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Main texture atlas sampler
#define tex gtexture

// Useful material properties.

// Plants, Leaves
#define ENTITY_SMALLGRASS   10031.0  // Normal grass like entities
#define ENTITY_LOWERGRASS   10175.0  // Lower half only
#define ENTITY_UPPERGRASS   10176.0  // Upper half only
#define ENTITY_SMALLENTS    10059.0  // Crops like entities
#define ENTITY_SMALLENTS_NW 10032.0  // No waveable small ents
#define ENTITY_LEAVES       10018.0  // Leaves
#define ENTITY_WHITE_LEAVES 10019.0  // White Leaves
#define ENTITY_POPLAR_LEAVES 10033.0 // Minecraft 26.3 autumn poplar leaves
#define ENTITY_NEW_TREE_SAPLINGS 10034.0 // Minecraft 26.3 tree saplings
#define ENTITY_VINES        10106.0  // Vines
#define ENTITY_FANTASY_FLOWERS 10510.0
#define ENTITY_FLOWERING_LEAVES 10511.0

// Emmisives
#define ENTITY_EMMISIVE     10089.0  // Emissors
#define ENTITY_S_EMMISIVE   10090.0  // Emissors
#define ENTITY_F_EMMISIVE    10213.0  // Fake emissors
#define ENTITY_NO_SHADOW_FIRE 10214.0  // Fire (no shadow)
#define ENTITY_PLAYER       10072.0  // Player (no shadow)
#define ENTITY_PORTAL       10091.0  // Portal

// Reflection
#define ENTITY_WATER        10008.0  // Water
#define ENTITY_STAINED      10079.0  // Glass
#define ENTITY_GLASS_WHITE  10080.0  // White glass
#define ENTITY_STAINED_LIGHT 10081.0 // Vanilla stained glass for coloured shadows
#define ENTITY_ICE          10078.0  // Ice

// Glossy
#define ENTITY_METAL        10400.0  // Metal-like glossy blocks
#define ENTITY_SAND         10410.0  // Sand-like glossy blocks
#define ENTITY_STONE        10411.0  // Stone-like glossy blocks
#define ENTITY_FABRIC       10440.0  // Fabric-like glossy blocks
#define ENTITY_POLISHED     10420.0  // Polished-like glossy blocks
#define ENTITY_ROUGH        10430.0  // Rough-like glossy blocks
#define ENTITY_CONCRETE     10450.0  // Concrete glossy blocks

// White glossy (to avoid peaks of brightness)
#define ENTITY_WHITE_POLISHED 10421.0  // White polished-like glossy blocks
#define ENTITY_WHITE          10415.0  // White blocks (to avoid peaks of brightness)

// Emissive ores
#define ENTITY_GOLD_ORE 9000.0
#define ENTITY_DIAMOND_ORE 9001.0
#define ENTITY_IRON_ORE 9002.0
#define ENTITY_EMERALD_ORE 9003.0
#define ENTITY_REDSTONE_ORE 9004.0
#define ENTITY_QUARTZ_ORE 9005.0
#define ENTITY_LAPIS_ORE 9006.0
#define ENTITY_COPPER_ORE 9007.0

// Emissive materials
#define ENTITY_EMMISIVE_REDSTONE 9008.0
#define ENTITY_SOLAR_PANEL 9009.0
#define ENTITY_CRYING_OBSIDIAN 9010.0
#define ENTITY_HIGHLIGHTS 9011.0
#define ENTITY_FIRE 9012.0
#define ENTITY_SCULK 9013.0
#define ENTITY_RAIL 9014.0
#define ENTITY_END_FRAME 9015.0

// Other constants
#define ZENITH_SKY_RAIN_COLOR vec3(0.7, 0.85, 1.0)
#define HORIZON_SKY_RAIN_COLOR vec3(0.35 , 0.425, 0.5)

// Options
#define TEXTURE_QUALITY 1 // [1 2] Resolution tier for Aurora's cloud and water detail textures.
#define AUX_BUFFER_QUALITY 1 // [1 2] Resolution tier for smooth auxiliary atmosphere buffers.
#define PROFILE_QUALITY 1 // [1 2] Internal profile tier: 1 keeps every effect with temporally stable balanced sampling; 2 preserves the original Extreme path.

// Per-profile tuning. These used to be hidden options that each profile set;
// they are plain constants now, chosen by PROFILE_QUALITY (1 Balanced, 2 Extreme).
#if PROFILE_QUALITY == 1
  #define AOSTEPS 4.0                // Ambient occlusion samples
  #define BLOOM_SAMPLES 4.0          // Bloom sample pairs
  #define MOTION_BLUR_SAMPLES 4.0
  #define FANTASY_LIFE_QUALITY 3     // Detail of the enchanted life system (1-4)
  #define SSR_MAX_STEPS 16           // Rain puddle reflection ray march
  #define SSR_STEP_SIZE 1.2
  #define SSR_BINARY_STEPS 4
  #define FOAM_BRIGHTNESS 1.0
#else
  #define AOSTEPS 5.0
  #define BLOOM_SAMPLES 8.0
  #define MOTION_BLUR_SAMPLES 8.0
  #define FANTASY_LIFE_QUALITY 4
  #define SSR_MAX_STEPS 32
  #define SSR_STEP_SIZE 0.8
  #define SSR_BINARY_STEPS 8
  #define FOAM_BRIGHTNESS 1.1
#endif
#define SSR_REFLECTIONS // Water and glass also reflect the objects on screen. Off: they reflect the sky, clouds and sun only.

#ifdef SSR_REFLECTIONS
  #define REFLECTION 1
  #define REFLEX_INDEX 0.7
#else
  #define REFLECTION 0
  #define REFLEX_INDEX 0.6
#endif

// Water SSR distributes its samples over the same useful exponential range,
// so higher values improve hit precision instead of marching farther beyond
// the scene. Puddle SSR has a separate budget below.
#define WATER_REFLECTION_STEPS 12 // [8 10 12 16 24 32] Water reflection ray samples.
#define SSR_REFINE_STEPS 6


#define FOG_ACTIVE // Toggle fog
#define WAVING 1 // [0 1] Master switch for foliage and plant waving animation
#define WAVING_GRASS 1 // [0 1] Enable waving for ground grass, plants, and flowers
#define WAVING_LEAVES 1 // [0 1] Enable waving for tree leaves and foliage
#define AO 1  // [0 1] Turn on for enhanced ambient occlusion (Medium performance cost).
// Overworld AO can run at half resolution in a pass of its own
// (world0/deferred1) and be upsampled with depth-aware weights in
// world0/deferred2; AO_SPLIT_PROGRAM marks those two programs.
#define AO_RES_MODE 0 // [0 1] Ambient occlusion resolution: half or full (Half is faster).
#if AO == 1 && AO_RES_MODE == 0 && defined AO_SPLIT_PROGRAM
  #define AO_HALF_RES
#endif
#define VANILLA_AO 1 // [0 1] Turn on for vanilla ambient occlusion (Faster than main AO).
#define REFRACTION 1  // [0 1] Activate refractions.
#define AO_STRENGTH 1.15 // [0.20 0.25 0.30 0.35 0.40 0.45 0.50 0.55 0.60 0.66 0.70 0.75 0.80 0.85 0.90 0.95 1.0 1.05 1.10 1.15 1.20 1.25 1.30 1.35 1.40 1.45 1.50 1.55 1.60 1.65 1.70 1.75 1.80 1.85 1.90 1.95 2.0] Ambient occlusion strength (strength NOT affect performance).
#define AA_TYPE 3 // [0 1 2 3]  No: Disable antialiasing (not recommended). Denoise only: Supersampling is only used to eliminate noise. TAA: Enable antialiasing (Recommended). Sharp TAA: A subtle sharpening effect is used on the TAA. (Low-Medium perfomance cost)
//#define FXAA // Enables FXAA, very helpful especially on low resolutions.
//#define MOTION_BLUR // Turn on motion blur (Low perfomance cost)
#define MOTION_BLUR_STRENGTH 0.75 // [0.5 0.75 1.0 1.5 2.0 2.5 3.0 3.5 4.0] Set Motion blur strength. Lower framerate -> Lower strength and vice versa is recommended.
#define SUN_REFLECTION 1 // [0 1] Sun (or moon) glint on water and glass.

// Feature switches used by the render graph and profiles. Keep every public
// option defined in this single configuration source so Iris can discover it.
#define SHADOW_ENTITIES // Allow entities to participate in the shadow pass.
#define CLOUD_REFLECTION // Reflect the volumetric cloud layer on water.
#define AURORA_REFLECTIONS // Reflect the sky aurora / northern lights on water and puddles.
#define END_CLOUDS // Render Aurora's cloud layer in the End.
#define BLOOM // Glow around bright scene energy.
#define BLOOM_STRENGTH 1.2 // [0.5 0.7 0.9 1.0 1.2 1.3 1.5 2.0] Bloom intensity.
//#define DOF // Enable depth of field; DOF_STRENGTH controls its radius.
#define DOF_STRENGTH 10 // [5 10 15 20 25 30] Depth-of-field radius.
#define VOL_LIGHT 2 // [0 2] Off, or shadow-aware volumetric light (the stained-glass light shafts).
#define STAINED_GLASS_LIGHT // [ ] Project coloured light through stained glass.
#define STAINED_GLASS_LIGHT_STRENGTH 1.35 // [0.25 0.50 0.75 1.0 1.35 1.75 2.25] Brightness of stained-glass light on surfaces and in light rays.
#define STAINED_GLASS_REACH 8.0 // [3.0 4.0 6.0 8.0 12.0 16.0 24.0] How far behind a stained-glass pane its coloured light reaches, in blocks along the light direction. Past it the ground is lit normally.
#define STAINED_GLASS_RAY_STRENGTH 0.75 // [0.25 0.50 0.75 1.0 1.15 1.35 1.75] Visibility of coloured volumetric shafts.
#define EMMISIVE_ORE // Let mapped ores emit light-colored material response.
#define EMMISIVE_MATERIAL // Let mapped luminous materials emit light.

#define SHADOW_TYPE 1 // [0 1] Sets the shadow type
#define SHADOW_BLUR 1.6 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0 2.1 2.2 2.3 2.4 2.5 2.6 2.7 2.8 2.9 3.0 3.1 3.2 3.3 3.4 3.5 3.6 3.7 3.8 3.9 4.0 4.5 5.0]  Shadow blur intensity
#define SHADOW_SAMPLES 12 // [4 8 12 16] Rotated disk samples for soft and colored shadows.
#define COLORED_SHADOW // Attempts to tint the shadow of translucent objects.
#define WATER_ABSORPTION 0.035 // [0.00 0.01 0.02 0.03 0.035 0.04 0.05 0.06 0.07 0.08 0.09 0.10 0.11 0.12 0.13 0.14 0.15 0.16 0.17 0.18 0.19 0.20 0.21 0.22 0.23 0.24 0.25 0.26 0.27 0.28 0.29 0.30 0.31 0.32 0.33 0.34 0.35 0.36 0.37 0.38 0.39 0.40 0.41 0.42 0.43 0.44 0.45 0.46 0.47 0.48 0.49 0.50] Sets how much light the water absorbs. Low levels make the water more transparent. High levels make it more opaque.
#define WATER_FOG 3.0 // [0.0 0.5 1.0 1.5 2.0 2.5 3.0 3.5 4.0 4.5 5.0 5.5 6.0 6.5 7.0 7.5 8.0 8.5 9.0 9.5 10.0 10.5 11.0 11.5 12.0 12.5 13.0 13.5 14.0 14.5 15.0 15.5 16.0 16.5 17.0 17.5 18.0 18.5 19.0 19.5 20.0 20.5 21.0 21.5 22.0 22.5 23.0 23.5 24.0 24.5 25.0 25.5 26.0 26.5 27.0 27.5 28.0 28.5 29.0 29.5 30.0 30.5 31.0 31.5 32.0 32.5 33.0 33.5 34.0 34.5 35.0 35.5 36.0 36.5 37.0 37.5 38.0 38.5 39.0 39.5 40.0]
#define CAUSTICS // Optional water caustics in the shadow map.
#define CAUSTICS_INTENSITY 1.0 // [0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0]

#define AVOID_DARK_LEVEL 4.5 // [0.0 0.5 1.0 1.5 2.0 2.5 3.0 3.5 4.0 4.5 5.0 5.5 6.0 6.5 7.0 7.5 8.0 8.5 9.0 9.5 10.0 10.5 11.0 11.5 12.0 12.5 50.0]  Minimal light intensity (Percentage).
#define NIGHT_BRIGHT 0.72 // [0.15 0.20 0.25 0.30 0.35 0.40 0.45 0.50 0.55 0.60 0.65 0.70 0.72 0.75 0.80 0.82 0.85] Adjusts the brightness of the night light in exteriors.
#define NIGHT_BRIGHT_RANGE 0.60 // [0.10 0.20 0.30 0.40 0.50 0.60 0.70 0.80 0.90 1.00 1.10 1.20] Difference between min and max values.
#define NIGHT_NEUTRAL_FILL 0.016 // [0.0 0.004 0.008 0.012 0.016 0.020 0.024] Neutral outdoor night fill that raises visibility without tinting block colours.
#define V_CLOUDS 2 // [-1 1 2] Off, or volumetric clouds: static keeps their shape while they move, dynamic changes shape over time (medium performance cost).
#define CIRRUS // Adds a 2nd layer of cirrus clouds in the sky.
#define CLOUD_DENSITY 1.0 // [0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8]

#define USE_WATER_TURBULENCE 2 // [0 1 2 3] Flat, gentle, natural, or strong waves.

#if USE_WATER_TURBULENCE == 0
  #define WATER_TURBULENCE 32.0
#elif USE_WATER_TURBULENCE == 1
  #define WATER_TURBULENCE 1.75
#elif USE_WATER_TURBULENCE == 2
  #define WATER_TURBULENCE 0.9
#elif USE_WATER_TURBULENCE == 3
  #define WATER_TURBULENCE 0.5
#endif

#define FOG_ADJUST 4.0 // [10.0 8.0 4.0 2.0 1.5 1.0]  Gentle atmospheric fog; higher values delay the full haze.

#define BLOCKLIGHT_TEMP 1 // [-1 1 2 3 4 5] Set blocklight temperature

// Aurora Fantasy Options
#define FANTASY_LIFE_SYSTEM // Master switch for fireflies, illuminated flora, canopy lights, and player interaction.
#define FANTASY_FIREFLIES 2 // [0 1 2 3 4] Volumetric firefly detail (0: Off, 1: Low, 2: Medium, 3: High, 4: Extreme).
#define FANTASY_NIGHT_FLORA // Subtle world-space flower and foliage bioluminescence at night.
#define MATERIAL_GLOSS // A effect that adds some ability to reflect direct light on some blocks. It is most noticeable on metals and luminous objects. (Low-Medium perfomance cost)
#define DYN_HAND_LIGHT // Toggle the fake dynamic light

// Rain Puddles & Wet Surfaces
#define RAIN_PUDDLES // One UI master switch: rain puddles, wet-ground film, waves, rain rings, environment reflection and puddle SSR. Off removes the entire rainy-ground system.

// Weather (Rain particles)
#define WEATHER_OPACITY 0.35 // [0.0 0.05 0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.45 0.5 0.55 0.6 0.65 0.7 0.75 0.8 0.85 0.9 0.95 1.0] Rain drop opacity.
#define RAIN_LENS // Rain drops on the camera lens: they bead up and slide down like on a window. Only while it rains and you are outside.
#define WATER_LENS // Water on the camera lens after diving: bubbles as you dive in, and a sheet of water with drops running down as you surface.
#define UNDERWATER_WAVES // The view sways in slow ripples while your eyes are under water.
#define UNDERWATER_WAVES_STRENGTH 1.0 // [0.5 0.75 1.0 1.25 1.5 2.0] How strongly the underwater view ripples.
#define RAIN_LENS_STRENGTH 1.0 // [0.5 0.75 1.0 1.25 1.5] How strongly the drops bend and darken the view.
#define RAIN_DENSITY 1.0 // [0.5 0.75 1.0 1.25 1.5 1.75 2.0 2.5 3.0] Procedural rain streak density.

// Water Edge Foam
#define WATER_FOAM // Enable white foam at water edges where water meets solid blocks.
#define FOAM_WIDTH 2.0 // [0.5 1.0 1.5 2.0 2.2 2.5 3.0 4.0 5.0] Width of foam shoreline band.

// Biome Colors & Sandstorms
#define BIOME_SKY // Dynamically blend sky colors based on biome temperature and rainfall.
#define BIOME_FOG // Adapt fog density and color according to current biome.
#define SANDSTORM // Procedural dust & sand particles in desert biomes.

// Stars
#define STAR_SLIDER 1 // [0 1] 0: Off, 1: Aurora stars
#define STARS_BRIGHTNESS 1.2 // [0.2 0.4 0.6 0.8 1.0 1.2 1.3 1.5 2.0] Star brightness
#define END_STARS // Draw custom stars in the End dimension

// Night Vision & Darkness Effect

// Performance & Quality
#define WAVING_SPEED 1.0 // [0.5 0.75 1.0 1.25 1.5 2.0] Speed of waving foliage
#define WIND_FORCE 1.0 // [0.0 0.5 0.75 1.0 1.2 1.25 1.5 2.0] Wind force strength
#define SHARP_FORCE 0.5 // [0.0 0.5 0.75 0.8 0.95 1.0 1.2 1.5] Sharpening strength

// Camera & Tonemapping Defaults
#define TONEMAPPING 1 // [0 1 2]
#define SATURATION 1.0 // [0.5 0.75 1.0 1.25 1.5]
#define CONTRAST 1.0 // [0.5 0.75 1.0 1.25 1.5]
#define BRIGHTNESS 1.0 // [0.5 0.75 1.0 1.25 1.5]
#define GAMMA 1.0 // [0.5 0.75 1.0 1.25 1.5]
#define VIBRANCE 1.0 // [0.0 0.5 0.75 1.0 1.25 1.5]
#define EXPOSURE 1.0 // [0.5 0.75 1.0 1.25 1.5 2.0]

#define RED 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define GREEN 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define BLUE 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]

// Night Vision: lighting only, weighted by time of day, never touches colour
#define NV_LIGHT_FLOOR day_blend_float(0.11, 0.06, 0.17) // sunset, day, night
// Light floor lifts shadowed albedo evenly, which reads as extra saturation; pull it back a little
#define NV_DESATURATE day_blend_float(0.08, 0.0, 0.22)

// Underwater

// World Time & Sun position

// Iris discovers boolean pack options from direct preprocessor guards. These
// guards are option bindings (not runtime compatibility branches); the actual
// feature code remains in the render stage that owns each effect.
#ifdef SHADOW_ENTITIES
#endif
#ifdef CLOUD_REFLECTION
#endif
#ifdef END_CLOUDS
#endif
#ifdef BLOOM
#endif
#ifdef DOF
#endif
#ifdef EMMISIVE_ORE
#endif
#ifdef EMMISIVE_MATERIAL
#endif
#ifdef FANTASY_LIFE_SYSTEM
#endif
#ifdef FANTASY_NIGHT_FLORA
#endif
#ifdef BIOME_FOG
#endif
#ifdef END_STARS
#endif

// Iris defines DISTANT_HORIZONS by itself when the Distant Horizons mod is
// installed, so there is nothing to switch on.
// Distance over which the distant levels fade into the horizon. The range
// the mod reports can be several thousand blocks, over which a fade would
// not be visible at all, so it is capped.
#define LOD_HAZE_RANGE 768.0

#ifdef DISTANT_HORIZONS
  #define DISTANT_RENDER_MOD
  // The distant levels have no shadows, and the terrain past the shadow map
  // would otherwise jump from the shadowed look to fully lit at the edge of
  // the map. Both sides use the same average instead (most surfaces are lit,
  // some are in shadow), so the brightness carries over without a line.
  #define SHADOW_FAR_LEVEL 0.85
#else
  #define SHADOW_FAR_LEVEL 1.0
#endif

// Shader internal definitions
#ifdef GBUFFER_TERRAIN
  #define TERRAIN_PASS
#endif

#ifdef GBUFFER_WATER
  #define WATER_PASS
#endif

#ifdef GBUFFER_ENTITIES
  #define ENTITY_PASS
#endif

#ifdef GBUFFER_BLOCK
  #define BLOCK_PASS
#endif

#ifdef DEFERRED_SHADER
  #define DEFERRED_PASS
#endif

#ifdef COMPOSITE_SHADER
  #define COMPOSITE_PASS
#endif

#ifdef FINAL_SHADER
  #define FINAL_PASS
#endif

// Performance optimization flags

#ifndef RENDER_SCALE
  #define RENDER_SCALE 1.0
#endif

// Standard Iris Uniforms & Screen Size
#include "/lib/standard_uniforms.glsl"

// Compatibility defines
#ifdef RAIN_PUDDLES
  #define PUDDLES_ACTIVE
#endif

// Nether visibility distance used by the fog and deferred AO passes.
#define NETHER_SIGHT far

// Cloud parameters
  #ifdef THE_END
    #define CLOUD_PLANE_SUP 450.0
    #define CLOUD_PLANE_CENTER 305.0
    #define CLOUD_PLANE 219.0
  #else
    #define CLOUD_PLANE_SUP 590.0
    #define CLOUD_PLANE_CENTER 375.0
    #define CLOUD_PLANE 319.0
  #endif

#define CLOUD_STEPS_AVG 12 // [3 4 5 6 8 10 12 16] Samples per pixel (High perfomance cost).
#define CIRRUS_STEPS_AVG 8 // [3 4 5 6 8 10 12] Samples per pixel for cirrus. (Medium perfomance cost).
#define CLOUD_RES_MODE 0 // [0 1 2] Cloud render resolution: half, three quarters or full (Lower is faster).
#if CLOUD_RES_MODE == 0
  #define CLOUD_RES 0.5
#elif CLOUD_RES_MODE == 1
  #define CLOUD_RES 0.75
#else
  #define CLOUD_RES 1.0
#endif

// Resolution of the stained-glass shaft buffer (colortex11), as a fraction of
// the screen. Keep in sync with size.buffer.colortex11 in shaders.properties.
// Balanced renders it at half resolution; Extreme at full resolution.
#if PROFILE_QUALITY == 2
  #define SHAFT_RES 1.0
#else
  #define SHAFT_RES 0.5
#endif

  #define CLOUD_HI_FACTOR 0.0016666666666666666
  #define CLOUD_LOW_FACTOR 0.0002777777777777778

// Godrays
#define GODRAY_STEPS 10 // [2 3 4 5 6 7 8 10 12 14 16]
#define CHEAP_GODRAY_SAMPLES clamp((GODRAY_STEPS / 1.5), 2.0, 7.0)

// Color blindness

// Sun rotation angle
const float sunPathRotation = -40.0; // [-80.0 -75.0 -70.0 -65.0 -60.0 -55.0 -50.0 -45.0 -40.0 -35.0 -30.0 -25.0 -22.5 -20.0 -15.0 -10.0 -5.0 0.0 5.0 10.0 15.0 20.0 22.5 25.0 30.0 35.0 40.0 45.0 50.0 55.0 60.0 65.0 70.0 75.0 80.0]

// Drawing the shadow map is the costliest part of the shadows (measured
// 2026-10-24 on a GTX 1050 at render distance 8: about 2.5 ms of a 23 ms
// frame at 8 chunks). 6 chunks draws a bit over half of that geometry and
// gives sharper shadows near the player from the same map.
#define SHADOW_DISTANCE_SLIDER 4 // [1 2 3 4 5 6 7 8]
#define SHADOW_QTY_SLIDER 3 // [1 2 3 4 5 6 7 8]

#define SHADOW_CASTING // Enable or disable shadows. Configure quality in advanced options. (Very low - Very High perfomance cost)
#define OMNI_MUL 0.35 // [0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.42 0.45 0.5 0.55 0.6 0.65 0.7 0.75 0.8 0.85 0.9 0.95]

// HDR solar disc, atmosphere halo, and depth-aware cinematic lens flare.
#define CINEMATIC_SUN
#define SUN_GLARE_STRENGTH 0.9 // [0.5 0.7 0.9 1.0 1.2 1.4 1.6 1.8 2.0]
#define SUN_GAZE_ADAPTATION // Focused disc at screen centre; diffuse peripheral solar glare.
#define SUN_EYE_ADAPTATION 0.7 // [0.5 0.6 0.7 0.8 0.9] Exposure retained while looking directly at the sun.
#define SUN_CLOUD_SCATTER // Warm forward-scattering and silver linings near the sun.
#define SUN_CLOUD_SCATTER_STRENGTH 1.0 // [0.5 0.7 0.9 1.0 1.2 1.4 1.6]

#ifdef SHADOW_CASTING
  const float shadowIntervalSize = 3.0;

  const bool shadowtex0Mipmap = false;
  const bool shadowtex1Mipmap = false;
  const bool shadowColor0Mipmap = false;
  const bool shadowColor1Mipmap = false;

  const bool shadowtex0Clear = false;
  const bool shadowtex1Clear = false;
  const bool shadowcolor0Clear = false;
  const bool shadowcolor1Clear = false;

  #ifndef NO_SHADOWS
  #if SHADOW_DISTANCE_SLIDER == 1
      const float shadowDistance = 64.0;
      #define SHADOW_LIMIT 64.0
  #elif SHADOW_DISTANCE_SLIDER == 2
      const float shadowDistance = 80.0;
      #define SHADOW_LIMIT 80.0
  #elif SHADOW_DISTANCE_SLIDER == 3
      const float shadowDistance = 96.0;
      #define SHADOW_LIMIT 96.0
  #elif SHADOW_DISTANCE_SLIDER == 4
      const float shadowDistance = 128.0;
      #define SHADOW_LIMIT 128.0
  #elif SHADOW_DISTANCE_SLIDER == 5
      const float shadowDistance = 160.0;
      #define SHADOW_LIMIT 160.0
  #elif SHADOW_DISTANCE_SLIDER == 6
      const float shadowDistance = 192.0;
      #define SHADOW_LIMIT 192.0
  #elif SHADOW_DISTANCE_SLIDER == 7
      const float shadowDistance = 224.0;
      #define SHADOW_LIMIT 224.0
  #elif SHADOW_DISTANCE_SLIDER == 8
      const float shadowDistance = 256.0;
      #define SHADOW_LIMIT 256.0
  #else
      const float shadowDistance = 128.0;
      #define SHADOW_LIMIT 128.0
  #endif

  #if SHADOW_QTY_SLIDER == 1
    const int shadowMapResolution = 512;
    #define SHADOW_FIX_FACTOR 0.3
    #define SHADOW_DIST 0.75
  #elif SHADOW_QTY_SLIDER == 2
    const int shadowMapResolution = 1024;
    #define SHADOW_FIX_FACTOR 0.25
    #define SHADOW_DIST 0.8
  #elif SHADOW_QTY_SLIDER == 3
    const int shadowMapResolution = 1536;
    #define SHADOW_FIX_FACTOR 0.2
    #define SHADOW_DIST 0.85
  #elif SHADOW_QTY_SLIDER == 4
    const int shadowMapResolution = 2048;
    #define SHADOW_FIX_FACTOR 0.15
    #define SHADOW_DIST 0.865
  #elif SHADOW_QTY_SLIDER == 5
    const int shadowMapResolution = 3072;
    #define SHADOW_FIX_FACTOR 0.10
    #define SHADOW_DIST 0.88
  #elif SHADOW_QTY_SLIDER == 6
    const int shadowMapResolution = 4096;
    #define SHADOW_FIX_FACTOR 0.05
    #define SHADOW_DIST 0.9
  #elif SHADOW_QTY_SLIDER == 7
    const int shadowMapResolution = 6144;
    #define SHADOW_FIX_FACTOR 0.03
    #define SHADOW_DIST 0.92
  #elif SHADOW_QTY_SLIDER == 8
    const int shadowMapResolution = 8192;
    #define SHADOW_FIX_FACTOR 0.02
    #define SHADOW_DIST 0.94
  #else
    const int shadowMapResolution = 2048;
    #define SHADOW_FIX_FACTOR 0.15
    #define SHADOW_DIST 0.865
  #endif
  
  const float shadowDistanceRenderMul = 1.0;
  const bool shadowHardwareFiltering = true;
  const bool shadowtex1Nearest = false;
  #endif
#else
  #define SHADOW_DIST 0.0
  #define SHADOW_RES 0
  const int shadowMapResolution = 10;
  const float shadowDistance = 6.0;
#endif

// Vanilla (smooth lighting) ambient occlusion: Iris reads this constant.
#if VANILLA_AO == 1
  const float ambientOcclusionLevel = 1.0;
#else
  const float ambientOcclusionLevel = 0.0;
#endif

const float eyeBrightnessHalflife = 6.0;
const float wetnessHalflife = 00.0;
const float centerDepthHalflife = 0.66;

#if BLOCKLIGHT_TEMP == -1
    #define CANDLE_BASELIGHT vec3(0.4, 0.15, 0.08)
#elif BLOCKLIGHT_TEMP == 1
    #define CANDLE_BASELIGHT vec3(0.2745, 0.16, 0.14)
#elif BLOCKLIGHT_TEMP == 2
    #define CANDLE_BASELIGHT vec3(0.24975, 0.19392353, 0.0999)
#elif BLOCKLIGHT_TEMP == 3
    #define CANDLE_BASELIGHT vec3(0.22, 0.19, 0.14)
#elif BLOCKLIGHT_TEMP == 4
    #define CANDLE_BASELIGHT vec3(0.19, 0.19, 0.19)
#elif BLOCKLIGHT_TEMP == 5
    #define CANDLE_BASELIGHT vec3(0.19, 0.19, 0.29)
#endif

#define TRANSITION_DH_SUP 0.05
#define TRANSITION_DH_INF 0.75
