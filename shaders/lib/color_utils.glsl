/* Aurora Fantasy - color_utils.glsl
Usefull data for color manipulation.

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

uniform float day_moment;
uniform float day_mixer;
uniform float night_mixer;
uniform int moonPhase;
uniform vec3 fogColor;
uniform vec3 skyColor;


#define NIGHT_BRIGHT_PHASE (NIGHT_BRIGHT + (NIGHT_BRIGHT_RANGE / 4.0) * abs(4.0 - moonPhase))

#define MID_SUNSET_COLOR HORIZON_SUNSET_COLOR
#define MID_DAY_COLOR HORIZON_DAY_COLOR
#define MID_NIGHT_COLOR HORIZON_NIGHT_COLOR

    #define OMNI_TINT 0.5
    #define LIGHT_SUNSET_COLOR vec3(0.35, 0.2, 0.15)
    #define LIGHT_DAY_COLOR vec3(0.45, 0.44, 0.5)
    #define LIGHT_NIGHT_COLOR vec3(0.015, 0.02, 0.035) * NIGHT_BRIGHT_PHASE
    
    // === SUNSET COLORS ===
    #define ZENITH_SUNSET_COLOR vec3(0.08, 0.05, 0.25) // Deep Violet Night
    
    // === DAY COLORS ===
    #define ZENITH_DAY_COLOR vec3(0.08, 0.15, 0.32) // Soft Azure Fantasy
    
    // === NIGHT COLORS ===
    #define ZENITH_NIGHT_COLOR vec3(0.001, 0.003, 0.012) * NIGHT_BRIGHT_PHASE // Deep Space Black-Blue
    
    // === SUNSET HORIZON ===
    #define HORIZON_SUNSET_COLOR vec3(1.0, 0.45, 0.15) // Golden Fire Orange
    
    // === DAY HORIZON ===
    #define HORIZON_DAY_COLOR vec3(0.45, 0.55, 0.75) // Dreamy Lavender Mist
    
    // === NIGHT HORIZON ===
    #define HORIZON_NIGHT_COLOR vec3(0.02, 0.025, 0.06) * NIGHT_BRIGHT_PHASE // Night Violet Horizon

    #undef  MID_SUNSET_COLOR // Do not remove undef!
    #undef  MID_DAY_COLOR
    #undef  MID_NIGHT_COLOR

    // === MID LAYER COLORS ===
    #define MID_SUNSET_COLOR vec3(0.9, 0.3, 0.5) // Fiery Magenta Rose
    #define MID_DAY_COLOR vec3(0.18, 0.28, 0.5) // Soft Periwinkle
    #define MID_NIGHT_COLOR vec3(0.008, 0.015, 0.04) * NIGHT_BRIGHT_PHASE // Midnight Blue

    #define WATER_COLOR vec3(0.04, 0.12, 0.22)


#include "/lib/day_blend.glsl"

// Fog parameter per hour
#if (VOL_LIGHT == 2 && defined SHADOW_CASTING) || defined UNKNOWN_DIM
    #define FOG_DENSITY 3.0
#endif
    
#define FOG_DAY 2.75
#define FOG_SUNSET 2.75
#define FOG_NIGHT 2.0


#include "/lib/color_conversion.glsl"
