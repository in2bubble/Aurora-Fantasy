#include "/lib/config.glsl"


/* Uniforms */

uniform sampler2D colortex1;

#if AA_TYPE > 0
    uniform sampler2D colortex3;  // TAA past averages
    #if defined BLOOM && defined FANTASY_LIFE_SYSTEM && FANTASY_FIREFLIES > 0
        uniform sampler2D gaux1;  // Bloom RGB + firefly reactive mask in alpha
    #endif
    uniform mat4 gbufferProjectionInverse;
    uniform mat4 gbufferProjection;
    uniform mat4 gbufferModelViewInverse;
    uniform vec3 cameraPosition;
    uniform vec3 previousCameraPosition;
    uniform mat4 gbufferPreviousProjection;
    uniform mat4 gbufferPreviousModelView;
    uniform sampler2D depthtex1;
    #ifdef DISTANT_HORIZONS
        uniform sampler2D dhDepthTex1;
        uniform mat4 dhProjectionInverse;
    #endif
#endif

/* Ins / Outs */

varying vec2 texcoord;

/* Utility functions */

#if AA_TYPE > 0
    #include "/lib/projection_utils.glsl"
#endif

#define FRAGMENT
#include "/lib/downscale.glsl"

#if AA_TYPE > 0
    #include "/lib/luma.glsl"
    #include "/lib/color_conversion.glsl"
    #include "/lib/fast_taa.glsl"
#endif

// MAIN FUNCTION ------------------

void main() {
    if (fragment_cull()) discard;
    vec4 block_color = textureLod(colortex1, texcoord, 0);

    // Precalc past position and velocity
    #if AA_TYPE > 0
        // Retrojection of previous frame
        float z_depth = textureLod(depthtex1, texcoord, 0).r;
        // Terrain of the distant levels is not in the vanilla depth buffer; it
        // is placed with its own depth and projection, so it follows the
        // camera like any other terrain instead of being treated as sky.
        mat4 depth_to_view = gbufferProjectionInverse;
        float place_depth = z_depth;
        #ifdef DISTANT_HORIZONS
            if (z_depth >= 1.0) {
                float lod_depth = textureLod(dhDepthTex1, texcoord, 0).r;
                if (lod_depth < 1.0) {
                    depth_to_view = dhProjectionInverse;
                    place_depth = lod_depth;
                }
            }
        #endif
        vec2 texcoord_past;
        vec3 curr_view_pos;
        vec3 curr_feet_player_pos;
        vec3 prev_feet_player_pos;
        vec3 prev_view_pos;
        vec2 final_pos;

        if(z_depth < 0.56) {
            texcoord_past = texcoord;
        } else {
            curr_view_pos =
                vec3(vec2(depth_to_view[0].x, depth_to_view[1].y) * (texcoord * 2.0 - 1.0) + depth_to_view[3].xy, depth_to_view[3].z);
            curr_view_pos /= (depth_to_view[2].w * (place_depth * 2.0 - 1.0) + depth_to_view[3].w);
            curr_feet_player_pos = mat3(gbufferModelViewInverse) * curr_view_pos + gbufferModelViewInverse[3].xyz;

            prev_feet_player_pos =
                z_depth > 0.56 ? curr_feet_player_pos + cameraPosition - previousCameraPosition : curr_feet_player_pos;
            prev_view_pos = mat3(gbufferPreviousModelView) * prev_feet_player_pos + gbufferPreviousModelView[3].xyz;
            final_pos =
                vec2(gbufferPreviousProjection[0].x, gbufferPreviousProjection[1].y) * prev_view_pos.xy + gbufferPreviousProjection[3].xy;
            texcoord_past = (final_pos / -prev_view_pos.z) * 0.5 + 0.5;
        }

    #endif

    #if AA_TYPE > 0
        float fireflyReactive = 0.0;
        #if defined BLOOM && defined FANTASY_LIFE_SYSTEM && FANTASY_FIREFLIES > 0
            fireflyReactive = smoothstep(
                0.006, 0.16,
                textureLod(gaux1, texcoord, 0.0).a);
        #endif

        #ifdef DOF
            block_color = fast_taa_depth(
                block_color, texcoord_past, fireflyReactive);
        #else
            block_color.rgb = fast_taa(
                block_color.rgb, texcoord_past, fireflyReactive);
        #endif

        block_color = clamp(block_color, vec4(0.0), vec4(vec3(50.0), 1.0));
        /* DRAWBUFFERS:13 */
        gl_FragData[0] = block_color;  // colortex1
        gl_FragData[1] = block_color;  // To TAA averages
    #else
        block_color = clamp(block_color, vec4(0.0), vec4(vec3(50.0), 1.0));
        /* DRAWBUFFERS:1 */
        gl_FragData[0] = block_color;  // colortex1
    #endif
}
