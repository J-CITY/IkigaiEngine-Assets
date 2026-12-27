#define IKIGAI_LIGHTMAP_UV
layout(location=11) in vec3 LightmapUv;

// Velocity.xy is unchanged. Negative W distinguishes a baked texel from the standard (0, 1).
vec2 encodeLightmapUv(vec4 scaleOffset) {
    if (LightmapUv.z < 0.5 || any(equal(scaleOffset.xy, vec2(0.0)))) return vec2(0, 1);
    vec2 uv = LightmapUv.xy * scaleOffset.xy + scaleOffset.zw;
    if (any(lessThan(uv, vec2(0))) || any(greaterThan(uv, vec2(1)))) return vec2(0, 1);
    return vec2(uv.x, -1.0 - uv.y);
}
