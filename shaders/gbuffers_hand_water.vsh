#version 330 compatibility
/* Aurora Fantasy - gbuffers_hand_water.vsh
Render: Translucent hand objects

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM
#define GBUFFER_HAND_WATER

#include "/common/solid_blocks_vertex.glsl"
