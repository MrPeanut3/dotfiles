#version 440
// Shows the pre-rendered canvas (the whole ASCII wallpaper drawn once into one texture): a plain scrolling image.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 screenPx;   // the window, in pixels
    vec2 canvasPx;   // the canvas texture, in pixels
    vec2 offsetPx;   // canvas pixel under the window's middle
    float scale;     // on-screen pixels per canvas pixel
    float mirror;    // 1: mirrored past the edge, 0: the edge pixels repeat
};
layout(binding = 1) uniform sampler2D canvas;

void main() {
    vec2 px = qt_TexCoord0 * screenPx;
    vec2 c = (px - screenPx * 0.5) / scale + offsetPx;
    vec2 uv = c / canvasPx;
    vec2 m = mod(uv, 2.0);
    vec2 mirrored = mix(m, 2.0 - m, step(1.0, m));
    uv = mix(clamp(uv, 0.0, 1.0), mirrored, mirror);
    fragColor = vec4(texture(canvas, uv).rgb, 1.0) * qt_Opacity;
}
