#version 450
#include "vignette.glsl"

layout(location=0) in vec2 UV;
layout(location=0) out vec4 Color;
layout(set=0,binding=8) uniform sampler2D u_Scene;
layout(set=0,binding=9) uniform sampler2D LutA;
layout(set=0,binding=10) uniform sampler2D LutB;
layout(std140,set=0,binding=4) uniform ProfileParameters {
    vec4 Grade;
    vec4 Shape;
    vec4 Tint;
} data_UBO;

// A horizontal strip of blue slices provides trilinear .cube lookup on 2D-only bindings.
vec3 lookupLut(sampler2D table, vec3 rgb) {
    vec2 size = vec2(textureSize(table, 0));
    vec3 p = clamp(rgb, 0.0, 1.0) * (size.y - 1.0);
    vec2 uv = (p.rg + 0.5 + vec2(floor(p.b) * size.y, 0.0)) / size;
    vec2 nextUV = vec2(min(uv.x + size.y / size.x, 1.0 - 0.5 / size.x), uv.y);
    return mix(texture(table, uv).rgb, texture(table, nextUV).rgb, fract(p.b));
}

void main() {
    vec4 scene = texture(u_Scene, UV);
    float gray = dot(scene.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 base = clamp(mix(vec3(gray), scene.rgb, data_UBO.Grade.x), 0.0, 1.0);
    vec3 graded = base;
    if (data_UBO.Grade.y > 0.0) graded += (lookupLut(LutA, base) - base) * data_UBO.Grade.y;
    if (data_UBO.Grade.z > 0.0) graded += (lookupLut(LutB, base) - base) * data_UBO.Grade.z;
    Color = vec4(applyVignette(graded, UV, data_UBO.Shape, data_UBO.Tint.rgb), scene.a);
}
