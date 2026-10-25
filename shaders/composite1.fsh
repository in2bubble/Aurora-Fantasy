#version 330 compatibility
/* Aurora Fantasy - composite1.fsh
Render: Bloom, DoF and Motion blur

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM
#define COMPOSITE1_SHADER

#include "/common/composite1_fragment.glsl"