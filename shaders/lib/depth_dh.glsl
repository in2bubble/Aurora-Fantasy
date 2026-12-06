/* Aurora Fantasy - depth_dh.glsl
Depth utilities (dh).

in2bubble - Based on MakeUp by KDXavier - GNU Lesser General Public License v3.0
*/

// Sky test for a raw Distant Horizons depth. A linearised test (far + near -
// depth * (far - near)) cancels two huge floats, so with a large DH far plane
// the value for sky (depth 1.0) can land well below 1.0 in fp32 and the sky was
// never recognised, which hid the clouds.
bool dh_is_sky(float depth) {
    return depth >= 0.999999;
}
