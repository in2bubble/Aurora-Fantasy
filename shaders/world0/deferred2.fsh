#version 330 compatibility
/* Aurora Fantasy - deferred2.fsh
Render: Ambient occlusion, sky astro, cloud composite

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

#define DEFERRED_SHADER
#define NO_SHADOWS
#define CLOUD_COMPOSITE
#define AO_SPLIT_PROGRAM

#include "/common/deferred_fragment.glsl"
