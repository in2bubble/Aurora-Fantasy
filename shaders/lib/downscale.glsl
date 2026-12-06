/* __   ______________
  / /  /  _/_  __/ __/
 / /___/ /  / / / _/
/____/___/ /_/ /___/

Aurora Fantasy 5.6.1 - downscale.glsl #include "/lib/downscale.glsl"
Downscale functions. - Funções de downscale.*/ 

#define viewSize vec2(viewWidth, viewHeight)

    void resize_vertex(inout vec4 glPosition) {
    }

#if defined FRAGMENT
    bool fragment_cull() {
        return false;
    }
#elif defined FRAGMENT
    bool fragment_cull() {
        vec2 max_limit = ceil(viewSize * RENDER_SCALE);
        return any(greaterThan(gl_FragCoord.xy, max_limit));
    }
#endif
