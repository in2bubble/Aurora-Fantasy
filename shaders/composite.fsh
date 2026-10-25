#version 330 compatibility
/* Aurora Fantasy - composite.fsh
Render: Bloom and volumetric light

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM
#define COMPOSITE_SHADER

#include "/common/composite_fragment.glsl"