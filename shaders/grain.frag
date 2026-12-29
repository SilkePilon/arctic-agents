#version 440

// Grain that thins out from the top right corner.
// Build: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -o grain.frag.qsb grain.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float cell;
    float time;
    vec4 ink;
    float corner;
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
    vec2 p = (c + 0.5) * cell / resolution;
    float fold = 0.5 + 0.5 * sin(p.x * 7.0 + p.y * 4.0 + time * 0.5 + 1.4 * sin(p.x * 3.0 - time * 0.3));
    float tone = (0.35 + 0.65 * fold) * smoothstep(0.42, 1.0, p.x) * (1.0 - smoothstep(0.2, 1.0, p.y));
    vec2 px = (c + 0.5) * cell;
    vec2 cut = vec2(px.x - (resolution.x - corner), corner - px.y);
    float inside = min(cut.x, cut.y) > 0.0 ? step(length(cut), corner) : 1.0;
    fragColor = ink * step(bayer4(c), tone) * inside * qt_Opacity;
}
