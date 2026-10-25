#version 330 compatibility
/* Aurora Fantasy - deferred1.fsh
Render: Half-resolution ambient occlusion (colortex15)

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

#define DEFERRED_SHADER
#define NO_SHADOWS
#define AO_PASS
#define AO_SPLIT_PROGRAM

#include "/common/deferred_fragment.glsl"
