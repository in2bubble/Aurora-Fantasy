/* Aurora Fantasy 5.6.1 - standard_uniforms.glsl
   Global standard Iris uniforms.
*/

#ifndef AURORA_STANDARD_UNIFORMS_GLSL
#define AURORA_STANDARD_UNIFORMS_GLSL

// View & Frame Dimensions (Centralized to prevent undefined variable errors)
uniform float viewWidth;
uniform float viewHeight;
uniform int frameCounter;
uniform float frameTime;
uniform float frameTimeCounter;

// Minecraft 1.19+ Darkness Effect Uniforms
    uniform float darknessFactor;
    uniform float darknessLightFactor;

// Screen size & render scale macros
#include "/lib/screen_size.glsl"

#endif // AURORA_STANDARD_UNIFORMS_GLSL
