#include "/lib/config.glsl"

#ifdef SHADOW_ENTITIES
    #define AURORA_ENTITY_SHADOWS
#endif


/* Uniforms */

uniform mat4 shadowProjection;
uniform mat4 shadowProjectionInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowModelViewInverse;

/* Ins / Outs */

varying vec2 texcoord;
varying float is_noshadow;
varying vec3 worldPos;
varying float is_water;
varying float is_stained_glass;
varying vec4 shadow_tint;

attribute vec4 mc_Entity;

// MAIN FUNCTION ------------------

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    shadow_tint = gl_Color;
    
    // shadowProjection * shadowModelView * (their inverses) * clip is the
    // identity, so the clip-space position is used directly.
    vec4 shadow_view_position = gl_ModelViewMatrix * gl_Vertex;
    vec4 clip_position = gl_ProjectionMatrix * shadow_view_position;
    gl_Position = clip_position;

    // Distant water surface and small plants cost shadow-map rasterisation
    // but are not visible in the shadow at that range, so they are dropped
    // beyond a fixed distance from the camera.
    float shadow_cull_range = 0.0;
    if (mc_Entity.x == ENTITY_WATER) {
        shadow_cull_range = 56.0;
    } else if (mc_Entity.x == ENTITY_SMALLGRASS || mc_Entity.x == ENTITY_LOWERGRASS
        || mc_Entity.x == ENTITY_UPPERGRASS || mc_Entity.x == ENTITY_SMALLENTS
        || mc_Entity.x == ENTITY_SMALLENTS_NW) {
        shadow_cull_range = 40.0;
    }
    bool shadow_culled = false;
    if (shadow_cull_range > 0.0) {
        vec3 camera_relative = (shadowModelViewInverse * shadow_view_position).xyz;
        shadow_culled = dot(camera_relative, camera_relative) > shadow_cull_range * shadow_cull_range;
    }

    // Only the caustics fragment path reads the world position, and only for
    // water vertices.
    worldPos = vec3(0.0);
    #ifdef CAUSTICS
        if (mc_Entity.x == ENTITY_WATER) {
            worldPos = (shadowModelViewInverse * shadowProjectionInverse * clip_position).xyz;
        }
    #endif

    float dist = length(gl_Position.xy);
    float distortFactor = dist * SHADOW_DIST + (1.0 - SHADOW_DIST);

    gl_Position.xy *= 1.0 / distortFactor;
    gl_Position.z = gl_Position.z * 0.2;

    is_noshadow = 0.0;
    if (mc_Entity.x == ENTITY_NO_SHADOW_FIRE || mc_Entity.x == ENTITY_F_EMMISIVE) {
        is_noshadow = 1.0;
    }

    // Always written: the fragment shader reads it whether or not coloured
    // shadows are enabled.
    is_water = (mc_Entity.x == ENTITY_WATER) ? 1.0 : 0.0;

    #ifdef COLORED_SHADOW
        is_stained_glass = 0.0;

        if(mc_Entity.x == ENTITY_STAINED_LIGHT) {
            is_stained_glass = 1.0;
        }
    #else
        is_stained_glass = 0.0;
    #endif

    // Outside clip space on z, so the triangle is discarded before raster.
    if (shadow_culled) {
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    }
}
