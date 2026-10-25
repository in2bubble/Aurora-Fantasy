#version 330 compatibility
/* Aurora Fantasy - prepare.vsh
Render: Sky and procedural fog lookup

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Generic shader for custom dimensions: closer to vanilla rendering, avoids issues there.
#define UNKNOWN_DIM

#define PREPARE_SHADER
#define NO_SHADOWS

#include "/common/prepare_vertex.glsl"
