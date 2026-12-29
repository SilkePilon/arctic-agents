#version 440

// A bar filled up to `value`, crumbling at its end.
// Build: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -o meter.frag.qsb meter.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float cell;
    float value;
    vec4 ink;
    vec4 track;
};

float bayer2(vec2 a) {
    a = floor(a);
    return fract(a.x / 2.0 + a.y * a.y * 0.75);
}

float bayer4(vec2 p) {
    return bayer2(0.5 * p) * 0.25 + bayer2(p) + 0.5 / 16.0;
}

void main() {
    vec2 c = floor(qt_TexCoord0 * resolution / cell);
    float x = (c.x + 0.5) * cell;
    float reach = value * resolution.x;
    float soft = min(16.0, reach);
    float tone = clamp((reach - x) / max(soft, 0.001), 0.0, 1.0) * step(0.001, value);
    fragColor = mix(track, ink, step(bayer4(c), tone)) * qt_Opacity;
}
