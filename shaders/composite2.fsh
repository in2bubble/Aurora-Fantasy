#version 330 compatibility
/* Aurora Fantasy - composite2.fsh
Render: Antialiasing

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM
#define COMPOSITE2_SHADER
#define NO_SHADOWS

#include "/common/composite2_fragment.glsl"
