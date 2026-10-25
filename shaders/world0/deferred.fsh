#version 330 compatibility
/* Aurora Fantasy - deferred.fsh
Render: Reduced-resolution volumetric clouds (colortex10)

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

#define DEFERRED_SHADER
#define NO_SHADOWS
#define CLOUD_PASS

#include "/common/deferred_fragment.glsl"
