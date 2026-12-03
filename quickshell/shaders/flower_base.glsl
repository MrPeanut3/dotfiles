// Shared head of the garden flower shaders: inputs, uniforms (the same block in every flower: GardenFlower.qml sets them),
// small helpers and the petal's parameters. A flower includes this, defines halfWidth() and height() for its petals,
// then includes flower_parts.glsl.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 screenPx;
    float seed;
    vec4 petal;      // the picked colour
    float age;       // seconds since the bloom began (large: long open)
    float time;      // seconds, for the sway and the particles
    float swayAmt;   // 0 still, 1 gentle, 2.5 windy
    float motes;     // 0 no pollen or stars, 1 few, 2.5 many
    float blow;      // the wind, signed (> 0 to the right): 0 still, 5 storm
    float rain;      // 0 dry, 1 light, 2.5 heavy (the drops themselves are drawn by flower_ascii.frag)
    float flies;     // 0 no fireflies, 1 few, 2.5 many
    float scatter;   // 0 whole, 1 blown apart (the end of its time)
};

const float PI = 3.14159265359;
// The wind comes in irregular gusts (about 0.1 lulls .. 1.9), and they travel: a place further downwind gets each one later.
// flower_ascii.frag has the same curve for its air streaks.
float gustOf(float t) { return 1.0 + 0.40 * sin(t * 0.47) + 0.28 * sin(t * 1.13 + 1.7) + 0.16 * sin(t * 2.71 + 0.4) + 0.07 * sin(t * 6.1); }
float gustAt(float x, float late) { return gustOf(time - late - x * sign(blow) * 0.22); }
// how much further than a steady wind the gusts have carried things by now (the curve's integral, less the steady part)
float surge() { return -0.851 * cos(time * 0.47) - 0.248 * cos(time * 1.13 + 1.7) - 0.059 * cos(time * 2.71 + 0.4); }
float hash(float n) { return fract(sin(n * 91.3458 + seed * 7.13) * 47453.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }

mat3 rotX(float a) { return mat3(1.0, 0.0, 0.0,  0.0, cos(a), sin(a),  0.0, -sin(a), cos(a)); }
mat3 rotY(float a) { return mat3(cos(a), 0.0, -sin(a),  0.0, 1.0, 0.0,  sin(a), 0.0, cos(a)); }

// ---- petals ----
struct Tepal { float len; float wid; float lift; float curl; float cup; float back; float phase; float sweep; };
