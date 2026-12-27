#version 450
#define IKIGAI_SURFACE_PROFILE

layout(std140,set=0,binding=38) uniform TreeProfile {
    float u_Birch;
    float u_NormalBlend;
    float u_Occlusion;
    float u_ConeProfile;
} tree_UBO;
layout(location=11) out vec4 TreeShading;

// Centroids of twelve groups of leaf cards in each full-resolution GLB.
// Use the same field for both mesh LODs and evaluate it before instancing.
const vec3 beechGroups[12] = vec3[](
    vec3( 3.54, 11.27,  1.47), vec3(-1.97, 14.57, -4.71),
    vec3( 1.99, 15.33, -4.35), vec3( 0.80, 15.38,  4.97),
    vec3( 5.24, 15.49, -1.71), vec3( 4.16, 17.12,  2.16),
    vec3(-0.55, 17.35,  5.56), vec3(-3.93, 17.41,  2.11),
    vec3( 0.57, 18.78, -4.31), vec3( 2.16, 20.06,  2.50),
    vec3( 3.38, 20.35, -0.32), vec3(-2.55, 20.67, -1.17)
);
const vec3 birchGroups[12] = vec3[](
    vec3(-1.81,  5.61,  2.21), vec3( 2.71,  5.69, -0.49),
    vec3(-2.84,  7.00, -0.79), vec3(-0.86,  7.31, -3.00),
    vec3(-0.83,  8.45,  2.58), vec3( 1.88,  9.06, -2.31),
    vec3( 1.78, 10.35,  1.83), vec3(-2.01, 10.53,  0.61),
    vec3( 2.24, 12.10, -1.13), vec3(-2.25, 12.60,  1.05),
    vec3(-0.51, 13.73, -1.90), vec3( 0.61, 14.73,  1.08)
);

vec3 coneProfileNormal(vec3 position, vec3 normal, float bend) {
    // Norway spruce: the 90th percentile of needle radii narrows from
    // about 4.2 m at the base to 0.5 m at the 20 m tip in both LODs.
    float height = clamp(position.y / 20.1, 0.0, 1.0);
    float radius = max(0.55, 4.25 - 4.1 * height);
    float outer = smoothstep(0.15, 0.95, length(position.xz) / radius);
    float tip = smoothstep(0.68, 1.0, height);
    float shade = (1.0 - outer) * mix(0.58, 0.16, tip);
    if (bend > 0.0) {
        // The authored needle normals point upwards more strongly near the tip.
        // Compare with the local mean to bring out tiers without adding stripes.
        float tier = clamp(3.0 * (normal.y - mix(0.51, 0.85, height)), -0.7, 0.7);
        // The needle atlas is dark even at full opacity. New growth on the
        // exposed ends of a branch reflects more green and yellow light.
        float growth = outer * (0.6 + 0.4 * tier);
        TreeShading.rgb = vec3(1.7, 1.6, 0.86) + growth * vec3(0.85, 0.8, 0.12);
        normal.y += 0.45 * bend * tier;
        normal = normalize(normal);
        shade += 0.12 * bend * (1.0 - tier) * (1.0 - tip);
    } else {
        shade *= smoothstep(-0.2, 2.0, position.y);
    }
    TreeShading.a = 1.0 - clamp(tree_UBO.u_Occlusion, 0.0, 1.0) * shade;
    return normal;
}

vec3 surfaceProfileNormal(vec3 position, vec3 normal) {
    TreeShading.rgb = vec3(1.0);
    float bend = clamp(tree_UBO.u_NormalBlend, 0.0, 1.0);
    if (tree_UBO.u_ConeProfile > 0.5) {
        return coneProfileNormal(position, normal, bend);
    }
    bool birch = tree_UBO.u_Birch > 0.5;
    vec3 center = birch ? vec3(0.19, 10.35, 0.02) : vec3(0.77, 17.31, -0.13);
    vec3 extent = birch ? vec3(4.1, 6.7, 4.1) : vec3(6.7, 6.6, 7.0);
    vec3 shell = (position - center) / extent;
    float openness = smoothstep(0.3, 1.2, length(shell));
    float upper = smoothstep(-0.45, 0.6, shell.y);
    float shade = 0.46 * (1.0 - openness) + 0.12 * (1.0 - upper);
    if (bend > 0.0) {
        // Blend overlapping fields to avoid a hard seam between neighbouring branches.
        vec3 scale = birch ? vec3(1.0, 0.84, 1.0) / 1.95 : vec3(1.0 / 2.75);
        vec3 radial = vec3(0.0);
        float total = 0.0;
        for (int i = 0; i < 12; ++i) {
            vec3 delta = (position - (birch ? birchGroups[i] : beechGroups[i])) * scale;
            float weight = max(0.0, 1.0 - dot(delta, delta) / 2.25);
            weight *= weight * weight;
            radial += delta * weight;
            total += weight;
        }
        // Fade to the authored normal and broad crown AO beyond the last group.
        float support = smoothstep(0.0, 0.08, total);
        radial /= max(total, 0.0001);
        shade += 0.28 * support * (1.0 - smoothstep(0.2, 0.95, length(radial)));
        // Keep the authored outward hemisphere even inside overlapping groups.
        radial -= normal * min(dot(normal, radial), 0.0);
        normal = normalize(normal + bend * support * radial);
    } else {
        // The trunk below the crown receives more skylight than the forks.
        shade *= smoothstep(-1.6, -0.45, shell.y);
    }
    TreeShading.a = 1.0 - clamp(tree_UBO.u_Occlusion, 0.0, 1.0) * shade;
    return normal;
}

#define main treeVertex
#include "../render/portable/gbufferShared.vert.glsl"
#undef main

void main() {
    treeVertex();
#if IKIGAI_PBR_LAYER_COUNT > 1
    if (tree_UBO.u_Birch > 0.5) {
        // The birch scan has a few prominent knots. Stagger their positions
        // between vertical repeats using the undeformed height, which matches
        // on either side of a UV seam. Keep the same phase across mesh LODs.
        vec2 origin = vec2(PbrObjectTransform[0].w, PbrObjectTransform[2].w);
        UV.x += 0.25 * Position.y + fract(dot(origin, vec2(0.37, 0.61)));
    }
#endif
}
