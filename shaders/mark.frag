#version 440

// The tile behind a coding agent's sign (Mark.qml):
// two arms circle it while it works, rings roll out of it while it asks
// something, grain lies at its foot once it is done. The middle stays clear.
// Build: qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -o mark.frag.qsb mark.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    float cell;
    float time;
    float radius;
    float busy;      // 0 to 1
    float asks;      // 0 to 1
    vec4 plate;      // these come premultiplied
    vec4 ink;
    vec4 light;
};

float bayer2(vec2 a) {
    a = floor(a);
    return fract(a.x / 2.0 + a.y * a.y * 0.75);
}

float bayer4(vec2 p) {
    return bayer2(0.5 * p) * 0.25 + bayer2(p) + 0.5 / 16.0;
}

float inside(vec2 p) {
    vec2 q = abs(p - resolution * 0.5) - (resolution * 0.5 - radius);
    return clamp(0.5 - (length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius), 0.0, 1.0);
}

vec4 over(vec4 top, vec4 under) {
    return top + under * (1.0 - top.a);
}

void main() {
    vec2 at = qt_TexCoord0 * resolution;
    vec2 c = floor(at / cell);
    vec2 px = (c + 0.5) * cell;
    float grain = bayer4(c);
    vec4 result = plate;

    vec2 d = px - resolution * 0.5;
    float r = length(d) / (resolution.x * 0.5);
    float turn = atan(d.y, d.x) / 6.2831853;
    // Two arms, bright at the head and thinning behind it.
    float arm = fract(turn * 2.0 - time * 0.9 + r * 0.35);
    float work = (0.12 + 0.88 * pow(arm, 1.7)) * smoothstep(0.5, 0.95, r) * busy;
    // Rings rolling outward.
    float ring = pow(0.5 + 0.5 * cos((r * 1.6 - time * 0.7) * 6.2831853), 2.0) * smoothstep(0.35, 0.75, r) * asks;
    float rest = 0.42 * smoothstep(0.55, 1.0, px.y / resolution.y) * (1.0 - max(busy, asks));
    float tone = max(max(work, ring), rest);
    vec4 lit = tone > 0.78 ? light : ink;
    result = over(lit * step(grain, tone), result);
    fragColor = result * inside(at) * qt_Opacity;
}
