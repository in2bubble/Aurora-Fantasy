/* Aurora Fantasy - volumetric_clouds.glsl
Fast volumetric clouds - MakeUp & Aurora Fantasy implementation
*/

// Constants for the second cloud layer
#ifdef CIRRUS
    #define CLOUD_PLANE_2 (CLOUD_PLANE + 800.0)
    #define CLOUD_PLANE_SUP_2 (CLOUD_PLANE_SUP + 1000.0)
    #define CLOUD_PLANE_CENTER_2 (CLOUD_PLANE_CENTER + 800.0)
    #define CLOUD_X_OFFSET 800.0
#endif

// Marches both cloud layers. Returns the premultiplied cloud colour in .rgb and
// the sky transmittance in .a, so the caller composites with sky * a + rgb.
// block_color is only the underlying-sky reference used to tint the clouds.
vec4 get_cloud_layers(vec3 view_vector, vec3 block_color, float bright, float dither, vec3 base_pos, int samples, float umbral, vec3 cloud_color_orig, vec3 dark_cloud_color_orig, float dynamicValue) {
    // The cloud pass accumulates frames (temporal), so each frame can march
    // with fewer samples; the thin high layer needs the fewest.
    // Extreme marches the full sample count every frame.
    #if defined CLOUD_PASS && PROFILE_QUALITY == 1
        const float cloud_budget_scale = 0.75;
        const float cirrus_budget_scale = 0.5;
    #else
        const float cloud_budget_scale = 1.0;
        const float cirrus_budget_scale = 1.0;
    #endif
    vec3 cloud_acc = vec3(0.0);
    float cloud_transmittance = 1.0;

    // More raymarch samples must improve shape fidelity, not increase apparent
    // density. Balanced gently reconstructs missed medium volumes; Extreme uses
    // the accurately sampled optical depth with a calmer artistic opacity.
    #if PROFILE_QUALITY == 1
        const float mainCloudOpticalPower = 0.82;
        const float mainCloudProfileOpacity = 1.00;
        const float cirrusOpticalPower = 0.82;
        const float cirrusProfileOpacity = 1.00;
    #else
        const float mainCloudOpticalPower = 1.04;
        const float mainCloudProfileOpacity = 0.86;
        const float cirrusOpticalPower = 1.08;
        const float cirrusProfileOpacity = 0.82;
    #endif

    float plane_distance;
    float cloud_value;
    float density = 0.0;
    vec3 intersection_pos;
    vec3 intersection_pos_sup;
    float dif_inf;
    float dif_sup;
    float dist_aux_coeff;
    float current_value;
    float surface_inf;
    float surface_sup;
    bool first_contact = true;
    float opacity_dist;
    vec3 increment;
    float increment_dist;
    float view_y_inv = 1.0 / view_vector.y;
    float distance_aux;
    float dist_aux_coeff_blur;

    // Cirrus clouds variables
    #ifdef CIRRUS
        float cloud_value_2;
        float density_2 = 0.0;
        vec3 intersection_pos_2;
        vec3 intersection_pos_sup_2;
        float dif_inf_2;
        float dif_sup_2;
        float opacity_dist_2;
        vec3 increment_2;
        float increment_dist_2;
        bool first_contact_2 = true;
        float current_value2;
    #endif

    #if defined DISTANT_HORIZONS && defined DEFERRED_SHADER && !defined CLOUD_PASS
        float d_dh = texture2D(dhDepthTex0, vec2(gl_FragCoord.x / viewWidth, gl_FragCoord.y / viewHeight)).r;
        float linear_d_dh = ld_dh(d_dh);
        if (linear_d_dh < 0.9999) {
            return vec4(vec3(0.0), 1.0);
        }
    #endif

    if (view_vector.y > 0.0) {
        // 1st layer
        plane_distance = (CLOUD_PLANE - base_pos.y) * view_y_inv;
        intersection_pos = (view_vector * plane_distance) + base_pos;

        plane_distance = (CLOUD_PLANE_SUP - base_pos.y) * view_y_inv;
        intersection_pos_sup = (view_vector * plane_distance) + base_pos;

        dif_sup = (CLOUD_PLANE_SUP - CLOUD_PLANE_CENTER) / CLOUD_DENSITY;
        dif_inf = (CLOUD_PLANE_CENTER - CLOUD_PLANE) / CLOUD_DENSITY;
        dist_aux_coeff = (CLOUD_PLANE_SUP - CLOUD_PLANE) * 0.075 / CLOUD_DENSITY;
        dist_aux_coeff_blur = dist_aux_coeff * 0.3;

        opacity_dist = dist_aux_coeff * 2.0 * view_y_inv;

        // Looking steeply up crosses the cloud slab over a short path, so it
        // needs fewer samples than a grazing ray near the horizon. Distant
        // clouds near the horizon get extra samples: their long rays are what
        // shows as pixel noise otherwise, and few screen pixels are affected.
        // Callers on a reduced budget (water reflections) keep the base count.
        float elevation_lod_max = (samples >= CLOUD_STEPS_AVG) ? 1.5 : 1.0;
        // Extreme keeps the full count overhead instead of thinning it.
        #if PROFILE_QUALITY == 1
            float elevation_lod = mix(elevation_lod_max, 0.6, smoothstep(0.05, 0.7, view_vector.y));
        #else
            float elevation_lod = mix(elevation_lod_max, 1.0, smoothstep(0.05, 0.7, view_vector.y));
        #endif
            int total_cloud_samples = max(int(float(samples) * elevation_lod * cloud_budget_scale + 0.5), 4);
        increment = (intersection_pos_sup - intersection_pos)
            / float(total_cloud_samples);
        increment_dist = length(increment);

        cloud_value = 0.0;

        intersection_pos += (increment * dither);

        for (int i = 0; i < total_cloud_samples; i++) {
            current_value =
                texture2D(
                    gaux2,
                    (intersection_pos.xz * 0.0002777777777777778) + (frameTimeCounter * (WIND_FORCE * 0.55 + 0.5) * CLOUD_HI_FACTOR)
                ).r;


            #if V_CLOUDS == 2
                current_value +=
                    texture2D(
                        gaux2,
                        (intersection_pos.zx * 0.0002777777777777778) + (frameTimeCounter * (WIND_FORCE * 0.55 + 0.5) * CLOUD_LOW_FACTOR)
                    ).r;

                current_value *= 0.5;
                current_value = smoothstep(0.05, 0.95, current_value);
            #endif
            
            // Ajuste por umbral
                current_value = (current_value - umbral) / (0.1 + dynamicValue - umbral);
                // A negative height has no physical cloud volume. Keeping the
                // raymarch bounds ordered also prevents fragmented silhouettes.
                float plateau = clamp(current_value, 0.0, 1.0);

            surface_inf = CLOUD_PLANE_CENTER - (plateau * dif_inf); 
            surface_sup = CLOUD_PLANE_CENTER + (plateau * dif_sup);

            if (  // Dentro de la nube
                intersection_pos.y > surface_inf &&
                intersection_pos.y < surface_sup
                ) {
                    cloud_value += min(increment_dist, surface_sup - surface_inf);

                    if (first_contact) {
                        first_contact = false;
                        density =
                        (surface_sup - intersection_pos.y) /
                        (CLOUD_PLANE_SUP - CLOUD_PLANE);
                    }
            }
            else if (surface_inf < surface_sup && i > 0) {  // Fuera de la nube
                distance_aux = min(
                    abs(intersection_pos.y - surface_inf),
                    abs(intersection_pos.y - surface_sup)
                );

                if (distance_aux < dist_aux_coeff_blur) {
                    float effective_step = min(increment_dist, dist_aux_coeff_blur);
                    cloud_value += min(
                        (clamp(dist_aux_coeff_blur - distance_aux, 0.0, dist_aux_coeff_blur) / dist_aux_coeff_blur) * effective_step,
                        surface_sup - surface_inf
                    );

                    if (first_contact) {
                        first_contact = false;
                        density =
                        (surface_sup - intersection_pos.y) /
                        (CLOUD_PLANE_SUP - CLOUD_PLANE);
                    }
                }
            }

            intersection_pos += increment;
        }

        // Convert sampled path length to optical coverage. A gentle power curve
        // recovers medium-density formations that five Balanced samples can
        // otherwise under-estimate, without changing the raymarch cost.
        cloud_value = pow(
            clamp(cloud_value / opacity_dist, 0.0, 1.0),
            mainCloudOpticalPower);
        density = clamp(density, 0.0001, 1.0);

        float att_factor = mix(1.0, 0.75, bright * (1.0 - rainStrength));

        vec3 cloud_color_1 = vec3(0.0);
        cloud_color_1 = mix(cloud_color_orig * att_factor, dark_cloud_color_orig * att_factor, pow(density, 0.4));

        vec3 light_color = day_blend(
            LIGHT_SUNSET_COLOR * 1.66,
            LIGHT_DAY_COLOR,
            LIGHT_NIGHT_COLOR * vec3(0.8, 0.6, 1.0)
        );

        // Sun halo.
            cloud_color_1 =
                mix(cloud_color_1, cloud_color_1 + light_color * day_blend_float(3.0, 3.0, 0.0), (1.0 - pow(cloud_value, 0.2)) * bright * bright * bright * bright * (1.0 - rainStrength));

            cloud_color_1 =
                mix(cloud_color_1, cloud_color_1 + light_color * day_blend_float(0.0, 0.0, 0.25), (pow(cloud_value, 1.0)) * bright * bright * bright * (1.0 - rainStrength));

        #ifdef SUN_CLOUD_SCATTER
            // Forward scattering is strongest when the viewing ray is close to
            // the sun.  Unlike the general cloud halo above, this also lights
            // dense cloud volume, producing a soft silver/golden lining when
            // the sun is hidden immediately behind a cloud.
            vec3 cloudSunWorldDir = normalize(
                (gbufferModelViewInverse * vec4(normalize(sunPosition), 0.0)).xyz);
            float sunCloudAlignment = clamp(
                dot(normalize(view_vector), cloudSunWorldDir), 0.0, 1.0);
            // A broad forward-scattering cone carries the sunset/daylight well
            // beyond the immediate solar disc. The power keeps the centre
            // luminous while the outer 60+ degrees fade gradually into sky.
            float sunCloudProximity = pow(smoothstep(
                0.30, 0.998, sunCloudAlignment), 1.35);
            float cloudBoundary = 1.0 - smoothstep(
                0.16, 0.84, clamp(density, 0.0, 1.0));
            float cloudVolume = smoothstep(0.025, 0.72, cloud_value);
            float forwardScatter = sunCloudProximity * cloudVolume
                * (0.42 + cloudBoundary * 0.58)
                * (1.0 - rainStrength * 0.72)
                * SUN_CLOUD_SCATTER_STRENGTH;
            vec3 sunCloudTint = mix(
                vec3(1.30, 0.48, 0.20),
                vec3(1.08, 0.86, 0.57),
                day_blend_float(0.22, 0.82, 0.0));
            sunCloudTint = mix(sunCloudTint, light_color, 0.42);
            cloud_color_1 += sunCloudTint * forwardScatter * 0.92;
        #endif

            float twilight_alpha = day_blend_float(0.88, 1.0, 0.42);
            // Keep the refined daylight treatment, but restore the old sparse
            // night presentation so clouds never compete with the aurora.
            float nightCloudPresence = day_blend_float(1.0, 1.0, 0.0);
            vec3 underlyingSky = max(block_color, vec3(0.0));
            float underlyingSkyLuma = max(luma(underlyingSky), 0.001);
            vec3 perceptualSky = sqrt(underlyingSky);
            float perceptualSkyLuma = max(luma(perceptualSky), 0.001);
            vec3 localSkyHue = clamp(
                perceptualSky / perceptualSkyLuma,
                vec3(0.42),
                vec3(1.72));
            float cloudEdge = 1.0 - smoothstep(
                0.12, 0.78, clamp(density, 0.0, 1.0));

            // Borrow the local sky hue at equal luminance during sunrise and
            // daytime without flattening density detail. Night deliberately
            // keeps the earlier neutral cloud palette.
            float cloudSurfaceLuma = max(luma(cloud_color_1), 0.001);
            vec3 skyTintedCloud = localSkyHue * cloudSurfaceLuma;
            float skyHueCoupling = day_blend_float(0.34, 0.26, 0.0)
                * mix(0.72, 1.0, cloudEdge);
            cloud_color_1 = mix(
                cloud_color_1,
                skyTintedCloud,
                skyHueCoupling);

            // A small sky-irradiance floor prevents detached grey/black slabs.
            // It is deliberately luminance-only before the shared hue is added.
            cloudSurfaceLuma = max(luma(cloud_color_1), 0.001);
            float skyIrradianceFloor = underlyingSkyLuma
                * day_blend_float(0.15, 0.12, 0.0)
                * mix(0.68, 1.0, cloudEdge);
            cloud_color_1 *= max(
                cloudSurfaceLuma,
                skyIrradianceFloor) / cloudSurfaceLuma;

            float mainCloudOpacity =
                cloud_value * twilight_alpha
                * clamp(
                    (view_vector.y - 0.025)
                        * mix(50.0, 6.0, rainStrength),
                    0.0, 1.0)
                * (1.0 - arid * rainStrength)
                * nightCloudPresence
                * mainCloudProfileOpacity;

            #ifdef SUN_CLOUD_SCATTER
                // Preserve a bright, diffused solar disc through the cloud
                // directly in front of it. This is intentionally much tighter
                // than the wide scattering cone: only the solar centre gains
                // transmission, while nearby clouds retain their volume.
                float solarDiscTransmission = smoothstep(
                    0.965, 0.9995, sunCloudAlignment)
                    * smoothstep(0.08, 0.88, cloud_value);
                mainCloudOpacity *= 1.0 - solarDiscTransmission * 0.70;
            #endif

            cloud_acc = mix(cloud_acc, cloud_color_1, mainCloudOpacity);
            cloud_transmittance *= 1.0 - mainCloudOpacity;

    #ifdef CIRRUS
        if (CLOUD_DENSITY >= 1.0) {
            umbral *= 1.0 / pow(CLOUD_DENSITY, 3.5);
        } else {
            umbral /= CLOUD_DENSITY * 3.0;
        }
        
            // 2nd layer CIRRUS clouds
            plane_distance = (CLOUD_PLANE_2 - base_pos.y) * view_y_inv;
            intersection_pos_2 = (view_vector * plane_distance) + base_pos;

            plane_distance = (CLOUD_PLANE_SUP_2 - base_pos.y) * view_y_inv;
            intersection_pos_sup_2 = (view_vector * plane_distance) + base_pos;

            dif_sup_2 = (CLOUD_PLANE_SUP_2 - CLOUD_PLANE_CENTER_2) / CLOUD_DENSITY;
            dif_inf_2 = (CLOUD_PLANE_CENTER_2 - CLOUD_PLANE_2) / CLOUD_DENSITY;
            dist_aux_coeff = (CLOUD_PLANE_SUP_2 - CLOUD_PLANE_2) * 0.075;
            dist_aux_coeff_blur = dist_aux_coeff * 0.3;

            opacity_dist_2 = dist_aux_coeff * 2.0 * view_y_inv;

            // Callers with a reduced sample budget (water reflections) get a
            // proportionally cheaper cirrus layer too.
            float cirrus_budget = clamp(float(samples) / float(CLOUD_STEPS_AVG), 0.25, 1.0);
            int cirrus_samples = max(int(float(CIRRUS_STEPS_AVG) * elevation_lod * cirrus_budget * cirrus_budget_scale + 0.5), 3);
            increment_2 = (intersection_pos_sup_2 - intersection_pos_2)
                / float(cirrus_samples);
            increment_dist_2 = length(increment_2);

            cloud_value_2 = 0.0;
            intersection_pos_2 += (increment_2 * dither);

            for (int i = 0; i < cirrus_samples; i++) {
                    current_value2 =
                        texture2D(
                            gaux2,
                            ((intersection_pos_2.xz + vec2(CLOUD_X_OFFSET, 0.0)) * 0.0002777777777777778) + (frameTimeCounter * (WIND_FORCE * 0.55 + 0.5) * CLOUD_HI_FACTOR)
                        ).r;

                #if V_CLOUDS == 2
                    current_value2 +=
                        texture2D(
                            gaux2,
                            ((intersection_pos_2.zx + vec2(0.0, CLOUD_X_OFFSET)) * 0.0002777777777777778) + (frameTimeCounter * (WIND_FORCE * 0.55 + 0.5) * CLOUD_LOW_FACTOR)
                        ).r;
                    current_value2 *= 0.5;
                    current_value2 = smoothstep(0.05, 0.95, current_value2);
                #endif

                    // Build a thin positive-height cirrus field from the bright
                    // part of the same noise. The old expression was negative
                    // for nearly every clear-weather sample, reversing the
                    // layer bounds and silently removing the upper clouds.
                    float cirrusThreshold = umbral * 0.96;
                    float cirrusPlateau = clamp(
                        (current_value2 - cirrusThreshold)
                            / max(0.78 - cirrusThreshold, 0.12),
                        0.0,
                        1.0);
                    current_value2 = pow(cirrusPlateau, 1.25) * 0.34;

                surface_inf = CLOUD_PLANE_CENTER_2 - (current_value2 * dif_inf_2);
                surface_sup = CLOUD_PLANE_CENTER_2 + (current_value2 * dif_sup_2);

                if (intersection_pos_2.y > surface_inf && intersection_pos_2.y < surface_sup) {
                    cloud_value_2 += min(increment_dist_2, surface_sup - surface_inf);
                    if (first_contact_2) {
                        first_contact_2 = false;
                        density_2 = (surface_sup - intersection_pos_2.y) / (CLOUD_PLANE_SUP_2 - CLOUD_PLANE_2);
                    }
                }
                else if (surface_inf < surface_sup && i > 0) {
                    distance_aux = min(
                        abs(intersection_pos_2.y - surface_inf),
                        abs(intersection_pos_2.y - surface_sup)
                    );
                    if (distance_aux < dist_aux_coeff_blur) {
                        float effective_step_2 = min(increment_dist_2, dist_aux_coeff_blur);
                        cloud_value_2 += min(
                            (clamp(dist_aux_coeff_blur - distance_aux, 0.0, dist_aux_coeff_blur) / dist_aux_coeff_blur) * effective_step_2,
                            surface_sup - surface_inf
                        );
                        if (first_contact_2) {
                            first_contact_2 = false;
                            density_2 = (surface_sup - intersection_pos_2.y) / (CLOUD_PLANE_SUP_2 - CLOUD_PLANE_2);
                        }
                    }
                }
                intersection_pos_2 += increment_2;
            }

            cloud_value_2 = pow(
                clamp(cloud_value_2 / opacity_dist_2, 0.0, 1.0),
                cirrusOpticalPower);
            density_2 = clamp(density_2, 0.0001, 1.0);

            vec3 cloud_color_2 = vec3(0.0);
            cloud_color_2 = mix(cloud_color_orig * att_factor, dark_cloud_color_orig * att_factor, pow(density_2, 0.4));

            cloud_color_2 =
                mix(cloud_color_2, cloud_color_2 + light_color * day_blend_float(2.5, 4.0, 1.0), (1.0 - pow(cloud_value_2, 0.2)) * bright * (1.0 - rainStrength));

            cloud_color_2 =
                mix(cloud_color_2, cloud_color_2 + light_color * day_blend_float(0.0, 0.5, 1.0), (pow(cloud_value_2, 0.1)) * bright * bright * bright * (1.0 - rainStrength));

            float twilight_alpha_2 = day_blend_float(0.78, 0.90, 0.28);
            float nightCirrusPresence = day_blend_float(1.0, 1.0, 0.08);
            float cirrusEdge = 1.0 - smoothstep(
                0.10, 0.74, clamp(density_2, 0.0, 1.0));
            float cirrusSurfaceLuma = max(luma(cloud_color_2), 0.001);
            vec3 skyTintedCirrus = localSkyHue * cirrusSurfaceLuma;
            float cirrusSkyCoupling = day_blend_float(
                0.40, 0.32, 0.0) * mix(0.76, 1.0, cirrusEdge);
            cloud_color_2 = mix(
                cloud_color_2,
                skyTintedCirrus,
                cirrusSkyCoupling);

            // Blend the second layer with the first
            float second_layer_opacity = cloud_value_2
                * clamp((view_vector.y - 0.025) * 2, 0.0, 1.0)
                * (1.0 - cloud_value)
                * twilight_alpha_2
                * nightCirrusPresence
                * cirrusProfileOpacity;
            cloud_acc = mix(cloud_acc, cloud_color_2, second_layer_opacity);
            cloud_transmittance *= 1.0 - second_layer_opacity;
    #endif
    }

    return vec4(cloud_acc, cloud_transmittance);
}

vec3 get_cloud(vec3 view_vector, vec3 block_color, float bright, float dither, vec3 base_pos, int samples, float umbral, vec3 cloud_color_orig, vec3 dark_cloud_color_orig, float dynamicValue) {
    #if VOL_LIGHT == 0
        block_color.rgb *=
            clamp(bright + ((dither - .5) * .1), 0.0, 1.0) * .3 + 1.0;
    #endif

    vec4 cloud = get_cloud_layers(view_vector, block_color, bright, dither, base_pos, samples, umbral, cloud_color_orig, dark_cloud_color_orig, dynamicValue);
    return block_color * cloud.a + cloud.rgb;
}

// Cloud layer as seen in a water reflection. A reflection is rippled and
// blurred by the waves, so instead of marching through the slab it reads the
// cloud noise once on the layer's centre plane and derives the same coverage
// analytically: the march accumulates plateau * slab thickness along the ray,
// divided by 2 * dist_aux_coeff, which for a vertical slab simplifies to the
// closed form below. Sun-facing terms are omitted (the reflection is lit with
// bright = 0) and the thin high layer is left out.
vec3 get_cloud_flat(vec3 view_vector, vec3 block_color, vec3 base_pos, float umbral, vec3 cloud_color_orig, vec3 dark_cloud_color_orig, float dynamicValue) {
    if (view_vector.y <= 0.0) {
        return block_color;
    }

    #if PROFILE_QUALITY == 1
        const float flatCloudOpticalPower = 0.82;
        const float flatCloudProfileOpacity = 1.00;
    #else
        const float flatCloudOpticalPower = 1.04;
        const float flatCloudProfileOpacity = 0.86;
    #endif

    float plane_distance = (CLOUD_PLANE_CENTER - base_pos.y) / view_vector.y;
    vec3 center_pos = view_vector * plane_distance + base_pos;

    float cloud_noise = texture2D(
        gaux2,
        (center_pos.xz * 0.0002777777777777778) + (frameTimeCounter * (WIND_FORCE * 0.55 + 0.5) * CLOUD_HI_FACTOR)
    ).r;

    #if V_CLOUDS == 2
        cloud_noise += texture2D(
            gaux2,
            (center_pos.zx * 0.0002777777777777778) + (frameTimeCounter * (WIND_FORCE * 0.55 + 0.5) * CLOUD_LOW_FACTOR)
        ).r;
        cloud_noise *= 0.5;
        cloud_noise = smoothstep(0.05, 0.95, cloud_noise);
    #endif

        float plateau = clamp((cloud_noise - umbral) / (0.1 + dynamicValue - umbral), 0.0, 1.0);

    // slab thickness at this point / (2 * dist_aux_coeff) reduces to
    // plateau * (CLOUD_PLANE_SUP - CLOUD_PLANE) / CLOUD_DENSITY divided by
    // ((CLOUD_PLANE_SUP - CLOUD_PLANE) * 0.15 / CLOUD_DENSITY) = plateau / 0.15.
        // Clouds are not drawn at night, so skip the reflection's cloud shading too.
        if (day_blend_float(1.0, 1.0, 0.0) < 0.004) {
            return block_color;
        }

    float cloud_value = pow(clamp(plateau / 0.15, 0.0, 1.0), flatCloudOpticalPower);
    float density = clamp(plateau / CLOUD_DENSITY, 0.0001, 1.0);

    vec3 cloud_color_1 = mix(cloud_color_orig, dark_cloud_color_orig, pow(density, 0.4));

        float twilight_alpha = day_blend_float(0.88, 1.0, 0.42);
        float nightCloudPresence = day_blend_float(1.0, 1.0, 0.0);
        vec3 underlyingSky = max(block_color, vec3(0.0));
        float underlyingSkyLuma = max(luma(underlyingSky), 0.001);
        vec3 perceptualSky = sqrt(underlyingSky);
        float perceptualSkyLuma = max(luma(perceptualSky), 0.001);
        vec3 localSkyHue = clamp(perceptualSky / perceptualSkyLuma, vec3(0.42), vec3(1.72));
        float cloudEdge = 1.0 - smoothstep(0.12, 0.78, density);

        float cloudSurfaceLuma = max(luma(cloud_color_1), 0.001);
        float skyHueCoupling = day_blend_float(0.34, 0.26, 0.0) * mix(0.72, 1.0, cloudEdge);
        cloud_color_1 = mix(cloud_color_1, localSkyHue * cloudSurfaceLuma, skyHueCoupling);

        cloudSurfaceLuma = max(luma(cloud_color_1), 0.001);
        float skyIrradianceFloor = underlyingSkyLuma
            * day_blend_float(0.15, 0.12, 0.0)
            * mix(0.68, 1.0, cloudEdge);
        cloud_color_1 *= max(cloudSurfaceLuma, skyIrradianceFloor) / cloudSurfaceLuma;

        float cloud_opacity = cloud_value * twilight_alpha
            * clamp((view_vector.y - 0.025) * mix(50.0, 6.0, rainStrength), 0.0, 1.0)
            * (1.0 - arid * rainStrength)
            * nightCloudPresence
            * flatCloudProfileOpacity;

    return mix(block_color, cloud_color_1, cloud_opacity);
}
