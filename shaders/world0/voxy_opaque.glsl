// Voxy level-of-detail terrain, opaque part. See lib/voxy_lod.glsl.
#include "/lib/voxy_lod.glsl"

layout(location = 0) out vec4 voxy_scene_color;

void voxy_emitFragment(VoxyFragmentParameters parameters) {
    vec4 albedo = parameters.sampledColour * parameters.tinting;
    vec3 normal = voxy_face_normal(parameters.face);

    vec3 color = voxy_lit(albedo.rgb, parameters.lightMap, normal);
    voxy_scene_color = vec4(clamp(voxy_fog(color), vec3(0.0), vec3(50.0)), 1.0);
}
