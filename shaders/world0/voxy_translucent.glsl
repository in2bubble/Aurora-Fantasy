// Voxy level-of-detail terrain, translucent part (water, glass, ice). See
// lib/voxy_lod.glsl.
#include "/lib/voxy_lod.glsl"

layout(location = 0) out vec4 voxy_scene_color;

void voxy_emitFragment(VoxyFragmentParameters parameters) {
    vec4 albedo = parameters.sampledColour * parameters.tinting;
    vec3 normal = voxy_face_normal(parameters.face);
    float alpha = albedo.a;

    // Water out here is the water in front of it, seen from afar: the
    // Aurora Water palette, opaque enough to hide what is under it.
    if (parameters.customId == 10008u) {
        albedo.rgb = mix(vec3(0.07, 0.10, 0.26), vec3(0.06, 0.19, 0.28), 0.5);
        alpha = 0.85;
    }

    if (alpha < 0.02) {
        discard;
    }

    vec3 color = voxy_lit(albedo.rgb, parameters.lightMap, normal);
    voxy_scene_color = vec4(clamp(voxy_fog(color), vec3(0.0), vec3(50.0)), alpha);
}
