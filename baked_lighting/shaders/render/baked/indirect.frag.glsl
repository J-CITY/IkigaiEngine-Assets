#version 450
#extension GL_GOOGLE_include_directive : require
#define IKIGAI_BAKED_LIGHTING
layout(set=0,binding=13) uniform sampler2D Velocity;
layout(set=0,binding=14) uniform sampler2D BakedLightmap;
layout(set=0,binding=15) uniform sampler2D ProbeAtlas;

// Each ambient cube face occupies an X by (Y * Z) band. Bilinear filtering handles X/Y.
// Use explicit LOD in divergent branches and half-texel centres to avoid crossing bands.
vec3 probeFace(vec3 grid, vec3 count, float face) {
    float z0 = floor(grid.z);
    float z1 = min(z0 + 1.0, count.z - 1.0);
    vec2 size = vec2(count.x, count.y * count.z * 6.0);
    vec2 base = grid.xy + vec2(0.5, face * count.y * count.z + 0.5);
    vec3 a = textureLod(ProbeAtlas, (base + vec2(0, z0 * count.y)) / size, 0.0).rgb;
    vec3 b = textureLod(ProbeAtlas, (base + vec2(0, z1 * count.y)) / size, 0.0).rgb;
    return mix(a, b, fract(grid.z));
}

vec3 bakedDiffuse(vec3 fallback, vec3 position, vec3 normal, vec2 uv, vec4 lightmap,
                  vec4 origin, vec4 spacing, vec4 dimensions) {
    if (lightmap.x > 0.0) {
        ivec2 pixel = ivec2(uv * vec2(textureSize(Velocity, 0)));
        vec2 encoded = texelFetch(Velocity, pixel, 0).zw;
        if (encoded.y <= -1.0) {
            vec2 atlasUv = vec2(encoded.x, -1.0 - encoded.y);
            return textureLod(BakedLightmap, atlasUv, 0.0).rgb * lightmap.x;
        }
    }

    vec3 count = dimensions.xyz;
    if (dimensions.w <= 0.0 || any(lessThan(count, vec3(1))) ||
        any(lessThanEqual(spacing.xyz, vec3(0)))) return fallback;
    if (any(notEqual(textureSize(ProbeAtlas, 0), ivec2(count.x, 6.0 * count.y * count.z)))) return fallback;
    vec3 local = (position + normal * spacing.w - origin.xyz) / spacing.xyz;
    // A singleton dimension covers one cell centred on its probe.
    vec3 extent = 0.5 * max(count - 1.0, vec3(1));
    vec3 distances = extent - abs(local - 0.5 * (count - 1.0));
    float edge = min(distances.x, min(distances.y, distances.z));
    if (edge < 0.0) return fallback;
    vec3 grid = clamp(local, vec3(0), count - 1.0);
    vec3 weights = normal * normal;
    vec3 light = weights.x * probeFace(grid, count, normal.x >= 0.0 ? 0.0 : 1.0)
               + weights.y * probeFace(grid, count, normal.y >= 0.0 ? 2.0 : 3.0)
               + weights.z * probeFace(grid, count, normal.z >= 0.0 ? 4.0 : 5.0);
    float blend = origin.w > 0.0 ? smoothstep(0.0, origin.w, edge) : 1.0;
    return mix(fallback, light * dimensions.w, blend);
}

#include "../portable/streamedIndirectBody.glsl"
