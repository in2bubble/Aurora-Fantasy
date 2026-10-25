#version 330 compatibility
/* Aurora Fantasy - gbuffers_skytextured.fsh
Render: sun, moon

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM
#define GBUFFER_SKYTEXTURED
#define NO_SHADOWS

#include "/common/skytextured_fragment.glsl"
