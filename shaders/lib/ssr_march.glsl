/* Aurora Fantasy - ssr_march.glsl
Screen-space reflection ray march against depthtex1, used by the water and glass
shaders.
Needs depthtex1, gbufferProjection and lib/projection_utils.glsl.
*/

// Depth of the opaque scene at uv, as the water and glass read it. With
// Distant Horizons the distant terrain can end up in this buffer too, with
// depths from its own projection that mean nothing to the vanilla one used
// here (reflections then miss everything and the water turns into a bright
// sky mirror). A pixel where the distant terrain is drawn and the vanilla
// depth is its value, or lies past the vanilla render distance, counts as far
// away, exactly as it does without the mod.
float scene_depth(vec2 uv) {
    float depth = texture2D(depthtex1, uv).r;
    #ifdef DISTANT_HORIZONS
        float lod_depth = texture2D(dhDepthTex1, uv).r;
        if (lod_depth < 1.0 && depth < 1.0) {
            float vanilla_dist = abs(gbufferProjection[3][2] / (depth * 2.0 - 1.0 + gbufferProjection[2][2]));
            if (abs(depth - lod_depth) < 0.000001 || vanilla_dist > far * 0.95) {
                depth = 1.0;
            }
        }
    #endif
    return depth;
}

vec3 fast_raymarch(
    vec3 direction,
    vec3 hit_coord,
    inout float infinite,
    out float hit_confidence,
    float dither
) {
    vec3 dir_increment;
    vec3 current_march = hit_coord;
    vec3 old_current_march;
    float screen_depth = 1.0;
    float depth_diff = 1.0;
    vec3 march_pos = camera_to_screen(hit_coord);
    float prev_screen_depth = march_pos.z;
    float hit_z = march_pos.z;
    bool search_flag = false;
    bool hidden_flag = false;
    bool out_flag = false;
    bool to_far = false;
    bool valid_hit = false;
    vec3 last_march_pos;

    int no_hidden_steps = 0;
    bool hiddens = false;

    hit_confidence = 0.0;

    // A fixed iteration budget is selected by the shader profile. Changing
    // the stride with instantaneous FPS made reflections pop between several
    // different ray paths and did not preserve their energy.
    // The coarse march gets WATER_REFLECTION_STEPS samples; a hit then gets
    // its own refinement budget. Before, a hit found near the end of the
    // coarse march had almost no halving steps left, so reflections of
    // nearby scenery landed on the wrong pixels.
    for (int i = 0; i < WATER_REFLECTION_STEPS + SSR_REFINE_STEPS; i++) {
        if (!search_flag && i >= WATER_REFLECTION_STEPS) break;
        if (search_flag) {
            dir_increment *= 0.5;
            current_march += dir_increment * sign(depth_diff);
        } else {
            old_current_march = current_march;
            // Spread every quality tier over the same useful world-space
            // range. More samples now add precision instead of extending the
            // march into depths that cannot produce a visible reflection.
            float march_exponent =
                (float(i) + dither)
                * (10.0 / float(WATER_REFLECTION_STEPS - 1));
            current_march =
                hit_coord + direction * (exp2(march_exponent) - 1.0);
            dir_increment = current_march - old_current_march;
        }

        last_march_pos = march_pos;
        march_pos = camera_to_screen(current_march);

        if ( // Is outside screen space
            march_pos.x < 0.0 ||
            march_pos.x > RENDER_SCALE ||
            march_pos.y < 0.0 ||
            march_pos.y > RENDER_SCALE ||
            march_pos.z < 0.0
        ) {
            out_flag = true;
            break;
        }

        if (march_pos.z > 0.9999) {
            to_far = true;
        }

        screen_depth = scene_depth(march_pos.xy);
        depth_diff = screen_depth - march_pos.z;

        if (depth_diff < 0.0 && abs(screen_depth - prev_screen_depth) > abs(march_pos.z - last_march_pos.z)) {
            hidden_flag = true;
            hiddens = true;
        } else if (depth_diff > 0.0) {
            hidden_flag = false;
            if (!hiddens) {
                no_hidden_steps++;
            }
        }

        if (search_flag == false && depth_diff < 0.0 && hidden_flag == false) {
            search_flag = true;
            valid_hit = true;
        }

        prev_screen_depth = screen_depth;
    }

    infinite = float(!valid_hit || screen_depth > 0.9999 || out_flag || to_far);

    if (out_flag) {
        return clamp(march_pos, vec3(0.0), vec3(RENDER_SCALE, RENDER_SCALE, 1.0));
    } else if (to_far) {
        valid_hit = valid_hit && screen_depth < 0.9999
            && (no_hidden_steps < 3 || screen_depth > hit_z);
    }

    march_pos.xy = clamp(march_pos.xy, vec2(0.0), vec2(RENDER_SCALE));
    hit_confidence = float(valid_hit);
    infinite = 1.0 - hit_confidence;
    return march_pos;
}

// Water reflection lookup at the march result: the screen image there,
// faded towards the top and bottom screen edges (a = fade * hit).
vec4 water_reflection_sample(vec3 pos, float hit_confidence, sampler2D scene) {
    float pos_y_normalized = pos.y / RENDER_SCALE;

    float border =
        clamp((1.0 - (max(0.0, abs(pos_y_normalized - 0.5)) * 2.0)) * 50.0, 0.0, 1.0);

    border = clamp(border - pow(pos_y_normalized, 10.0), 0.0, 1.0);

    pos.x = abs(pos.x);

    if (pos.x > RENDER_SCALE) {
        pos.x = RENDER_SCALE - (pos.x - RENDER_SCALE);
    }

    return vec4(texture2D(scene, pos.xy).rgb, border * hit_confidence);
}
