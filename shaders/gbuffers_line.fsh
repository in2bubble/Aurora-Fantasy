#version 330 compatibility
/* Aurora Fantasy - gbuffers_line.vsh
Render: Render lines

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM
#define GBUFFER_LINE
#define NO_SHADOWS

#include "/common/line_blocks_fragment.glsl"
