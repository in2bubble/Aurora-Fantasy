#version 330 compatibility
/* Aurora Fantasy - gbuffers_water.fsh
Render: Water and translucent blocks

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM
#define GBUFFER_WATER
#define WATER_F

#include "/common/water_blocks_fragment.glsl"
