/* __   ______________
  / /  /  _/_  __/ __/
 / /___/ /  / / / _/  
/____/___/ /_/ /___/  
                      
Aurora Fantasy 5.6.1 - current_sky_color.glsl #include "/src/current_sky_color.glsl"
Sky color calculation. - Cálculo da cor do céu. */

bool check = (lightningBoltPosition.w > 0.001);
float lightning = float(check);

// Keep sky lighting independent from renderer-specific sunPosition magnitude.
float sun_influence = dot(nfragpos, normalize(sunPosition));
float final_sun_factor = pow(smoothstep(-1.0, 1.0, sun_influence), day_blend_float_lgcy(1.0, 1.0, 2.0));
float final_sun_factor2 = pow(smoothstep(-1.0, 1.0, sun_influence), day_blend_float(1.5, 0.0, 10.0));

    vec3 current_low_sky_color = mix(
        (pure_mid_sky_color * day_blend_float_lgcy(4.5, 1.0, 2.0)) * 0.66 + low_sky_color * day_blend_float(0.05, 0.5, 0.05), 
        low_sky_color * day_blend_float_lgcy(2.0, 1.5, 1.25), 
        final_sun_factor
    );

    vec3 current_mid_sky_color = mix(
        (pure_hi_sky_color * 1.0 + pure_mid_sky_color) * day_blend_float_lgcy(0.4, 0.7, 0.35) + (mid_sky_color * lightning), 
        mid_sky_color + (mid_sky_color * 2 * lightning), 
        final_sun_factor2
    );

    vec3 current_hi_sky_color = mix(
        hi_sky_color * day_blend_float(0.8, 1.0, 1.0) + (hi_sky_color * lightning), 
        hi_sky_color + (hi_sky_color * lightning), 
        final_sun_factor
    );
