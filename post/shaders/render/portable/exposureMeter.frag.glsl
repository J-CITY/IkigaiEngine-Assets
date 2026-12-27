#version 450

layout(location=0) in vec2 UV;
layout(location=0) out vec4 Meter;
layout(set=0,binding=8) uniform sampler2D Scene;

// EV100 with reflected-light meter constant K = 12.5. Only the HDR
// scene participates, before bloom, tone mapping, color grading and UI.
float meterEV(vec2 uv) {
    vec3 linearColor = textureLod(Scene, uv, 0.0).rgb;
    float luminance = dot(max(linearColor, vec3(0.0)), vec3(0.2126, 0.7152, 0.0722));
    if (isnan(luminance)) return 0.0;
    return log2(clamp(luminance * 8.0, exp2(-24.0), exp2(24.0)));
}

void main() {
    // Store four independent samples. Averaging before percentile
    // selection lets isolated bright lights affect surrounding pixels.
    const vec2 offset = 0.25 / vec2(32.0, 18.0);
    Meter = vec4(meterEV(UV - offset), meterEV(UV + vec2(offset.x, -offset.y)),
                 meterEV(UV + vec2(-offset.x, offset.y)), meterEV(UV + offset));
}
