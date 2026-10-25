#version 330 compatibility
/* Aurora Fantasy - gbuffers_block.fsh
Render: Generic blocks

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM
#define GBUFFER_BLOCK

#include "/common/solid_blocks_fragment.glsl"
