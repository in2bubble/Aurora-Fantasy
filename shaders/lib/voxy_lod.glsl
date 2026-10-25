/* Aurora Fantasy - voxy_lod.glsl
Shared by world0/voxy_opaque.glsl and world0/voxy_translucent.glsl: lighting
and fog of the Voxy level-of-detail terrain, in the pack's colours.

It runs inside Voxy's own fragment shader, so it cannot use the pack's
varyings or includes of the pack's other stages: the sun comes from the Iris
uniforms listed in world0/voxy.json, and the fog colour from the same fog
buffer (gaux4) that the nearer terrain uses.
*/

vec3 voxy_face_normal(uint face) {
    return vec3(uint((face >> 1) == 2u), uint((face >> 1) == 0u), uint((face >> 1) == 1u))
        * (float(int(face) & 1) * 2.0 - 1.0);
}

// Lit colour of a surface. sampled: texture colour times tint; lightmap: x
// block light, y sky light (0..1); normal: world-space face normal.
vec3 voxy_lit(vec3 sampled, vec2 lightmap, vec3 normal) {
    vec3 sun_dir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float daylight = smoothstep(-0.12, 0.25, sun_dir.y);
    float sunset = (1.0 - smoothstep(0.0, 0.35, abs(sun_dir.y))) * daylight;

    float sky = clamp((lightmap.y - 0.065) * 1.0695, 0.0, 1.0);
    float sky_2 = sky * sky;

    // Direct light from the sun by day and the moon by night, only where the
    // sky is open above (no shadow map out here).
    float facing = mix(-dot(normal, sun_dir), dot(normal, sun_dir), step(0.0, sun_dir.y));
    float direct = clamp(facing, 0.0, 1.0) * sky_2 * sky_2 * (1.0 - rainStrength * 0.75);
    vec3 sun_color = mix(vec3(0.62, 0.60, 0.68), vec3(0.78, 0.50, 0.36), sunset) * daylight
        + vec3(0.015, 0.02, 0.035) * (1.0 - daylight);

    // Ambient light, bluer and dimmer at night and under cover.
    vec3 ambient_day = vec3(0.34, 0.40, 0.52);
    vec3 ambient_night = vec3(0.045, 0.060, 0.110);
    vec3 ambient = mix(ambient_night, ambient_day, daylight) * (0.30 + 0.70 * sky_2);
    ambient *= 0.92 + 0.08 * normal.y;

    // Block light, warm.
    float torch = lightmap.x * lightmap.x * 1.3;
    vec3 torch_light = vec3(0.2745, 0.16, 0.14) * (torch + pow(lightmap.x, 15.0));

    return sampled * (ambient + sun_color * direct + torch_light);
}

// Fades a colour into the fog the nearer terrain fades into.
vec3 voxy_fog(vec3 color) {
    vec2 screen_uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    vec4 view_h = vxProjInv * vec4(vec3(screen_uv, gl_FragCoord.z) * 2.0 - 1.0, 1.0);
    float view_dist = length(view_h.xyz / view_h.w);

    vec3 fog_color = textureLod(gaux4, screen_uv, 0.0).rgb;
    fog_color /= 1.0 + fog_color * 0.45;
    float fog = pow(clamp(view_dist / (float(vxRenderDistance) * 16.0), 0.0, 1.0), mix(1.7, 1.0, rainStrength));
    return mix(color, fog_color, min(fog, 0.75));
}
