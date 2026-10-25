#version 330 compatibility
/* Aurora Fantasy - deferred.vsh
Render: Ambient occlusion, volumetric clouds

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM
#define DEFERRED_SHADER

#include "/common/deferred_vertex.glsl"
