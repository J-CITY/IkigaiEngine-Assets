#version 450
#define IKIGAI_SURFACE_PROFILE
#include "../render/portable/gbufferLayeredBody.glsl"

vec3 surfaceProfile(inout PbrSurface surface, inout float transmission) {
    // Close-up ribbons have opaque geometry and store height and leaf tone in
    // their UVs. The masked OBJ cards use the PNG atlas with V pointing up.
    bool card = int(pbr_Layers.Alpha.w) == 1;
    float height = card ? UV.y : 1.0 - UV.y;
    float growth = smoothstep(0.02, 0.68, height);
    if (card) {
        // Preserve the variation in the atlas while lifting the dark edges
        // left by filtering the cutout. Coverage still comes from the atlas.
        surface.color = min(surface.color * vec3(1.66, 1.45, 1.09) + data_UBO.u_Albedo.rgb * 0.46, vec3(1.0));
    } else {
        // U spans 0.08 across the base of a ribbon. Fade the variation as
        // the width approaches a pixel to avoid flicker on the tips.
        float across = UV.x * 12.5;
        float detail = 1.0 - smoothstep(0.16, 0.5, fwidth(across));
        float vein = cos(6.283185 * across);
        float variation = mix(0.75, 1.35, UV.x) * (1.0 + 0.23 * detail * vein);
        float seed = smoothstep(0.72, 0.89, height);
        vec3 leaf = surface.color * variation * mix(vec3(0.91, 1.0, 0.86), vec3(1.38, 1.1, 0.68), growth);
        surface.color = mix(leaf, vec3(0.36, 0.31, 0.12), seed);
    }
    // The base is sheltered by surrounding leaves. Keep both the direct and
    // indirect gradients continuous across the switch to the distant cards.
    surface.color *= mix(0.58, 1.15, growth);
    surface.ao *= mix(0.58, 1.0, growth);
    transmission *= mix(0.55, 1.0, growth);
    // Authored normals describe the tuft on both sides of each blade.
    return pbrSafeNormal(TBN[2], vec3(0.0, 1.0, 0.0));
}
