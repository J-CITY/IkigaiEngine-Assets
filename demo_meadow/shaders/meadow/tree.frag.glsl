#version 450
#define IKIGAI_SURFACE_PROFILE
#include "../render/portable/gbufferLayeredBody.glsl"

layout(location=11) in vec4 TreeShading;

#if IKIGAI_PBR_LAYER_COUNT > 1
// The meadow's ambient fill is uniform. Approximate the part of the bright
// sky around the sun visible to the wood, leaving the direct shadow test to
// the lighting pass. Keep the broad gradient independent of the camera.
void shadeWood(inout PbrSurface surface, vec3 normal, vec3 mapped, float weight) {
    if (environmentEnabled()) {
        // The smooth normal defines the round trunk. A smaller contribution
        // from the mapped normal lets individual ridges catch skylight.
        float facing = dot(mix(normal, mapped, 0.45), environmentSun());
        float sky = smoothstep(-1.0, 0.80, facing);
        float daylight = weight * smoothstep(0.0, 0.2, environmentSun().y);
        surface.ao *= mix(1.0, mix(0.4, 1.0, sky), daylight);
        // Compensate for the average attenuation of daylight around the trunk.
        surface.color = min(surface.color * (1.0 + 0.28 * daylight), vec3(1.0));
    }

    // Detail layers supply normals to the shared PBR evaluator. Use the
    // matching height scan here to attenuate indirect light inside grooves.
    vec2 uv = UV * pbr_Layers.Layer1UV.xy + pbr_Layers.Layer1UV.zw;
    float height = texture(pbr_Layer1HeightMap, uv).r;
    float cavity = 1.0 - smoothstep(0.46, 0.59, height);
    float grooveVisibility = pbr_Layers.Layer1Factors.z;
    surface.ao *= mix(1.0, grooveVisibility, cavity * weight);
}
#endif

vec3 surfaceProfile(inout PbrSurface surface, inout float transmission) {
    float visibility = TreeShading.a;
    surface.ao *= visibility;
    float outer = smoothstep(0.5, 0.95, visibility);
    transmission *= visibility * (1.0 + 0.2 * outer);
    // The indirect term uses AO. A weaker attenuation also limits direct light
    // reaching the interior when the shadow map cannot resolve individual leaves.
    surface.color *= TreeShading.rgb * (mix(0.58, 1.0, visibility) * (1.0 + 0.4 * transmission * outer));
    vec3 normal = pbrSafeNormal(TBN[2], vec3(0.0, 1.0, 0.0));
    // These GLBs have UVs but no tangents. Recover the tangent frame from the
    // actual mesh, including the orientation of mirrored UV islands.
    vec2 dx = dFdx(UV);
    vec2 dy = dFdy(UV);
    vec3 px = dFdx(World);
    vec3 py = dFdy(World);
    float orientation = sign(dx.x * dy.y - dx.y * dy.x);
    vec3 tangent = (px * dy.y - py * dx.y) * orientation;
    vec3 bitangent = (py * dx.x - px * dy.x) * orientation;
    tangent = pbrSafeNormal(tangent - normal * dot(tangent, normal), pbrFrame()[0]);
    vec3 side = cross(normal, tangent);
    if (dot(side, bitangent) < 0.0) side = -side;
    // Leaf normals describe an outward-facing canopy, independent of card winding.
    vec3 detail = tangent * surface.normal.x + side * surface.normal.y;
    vec3 mapped = pbrSafeNormal(normal * surface.normal.z + detail, normal);
#if IKIGAI_PBR_LAYER_COUNT > 1
    // Only opaque materials with a Detail layer and a height map use this profile.
    const int detailWithHeight = 256 | 8;
    int flags = int(pbr_Layers.Layer1Height.z);
    float weight = pbr_Layers.Layer1Blend.x;
    if (int(pbr_Layers.Alpha.w) == 0 && (flags & detailWithHeight) == detailWithHeight && weight > 0.0) {
        shadeWood(surface, normal, mapped, weight);
    }
#endif
    return mapped;
}
