#version 450
layout(location=0) in vec2 UV;
layout(location=0) out vec4 NormalOut;
layout(location=1) out vec4 AlbedoOut;
layout(location=2) out vec4 RoughOut;
layout(location=3) out vec4 EmissionOut;
layout(set=0,binding=8) uniform sampler2D Depth;
layout(set=0,binding=9) uniform sampler2D Normals;
layout(set=0,binding=10) uniform sampler2D Albedo;
layout(set=0,binding=11) uniform sampler2D Roughness;
layout(set=0,binding=12) uniform sampler2D AlbedoAtlas;
layout(set=0,binding=13) uniform sampler2D NormalAtlas;
layout(std140,set=0,binding=3) uniform FrameData {
    mat4 InvViewProjection; mat4 PreviousViewProjection; mat4 PreviousModel;
    vec4 CameraParams; vec4 FrameState;
} engine_Frame;

struct Projector {
    vec4 CenterOpacity;
    vec4 Right; // xyz = inverse scaled axis, w = receiver channel mask
    vec4 Up;
    vec4 Facing;
    vec4 TintCosine;
    vec4 AtlasRect;
    vec4 Surface; // roughness, metallic, normal strength, emission
};
layout(std140,set=0,binding=6) uniform DecalBatch {
    vec4 Counts;
    Projector Decals[32];
} engine_Decals;

vec2 atlasCoord(vec2 uv, vec4 rect, ivec2 size) {
    vec2 inset = min(0.5 / vec2(size), 0.5 * rect.zw);
    return rect.xy + clamp(uv * rect.zw, inset, rect.zw - inset);
}

void main() {
    NormalOut = texture(Normals, UV);
    AlbedoOut = texture(Albedo, UV);
    RoughOut = texture(Roughness, UV);
    EmissionOut = vec4(0);
    float depth = texture(Depth, UV).r;
    if (depth >= 0.999999 || engine_Decals.Counts.x < 0.5) return;
    vec2 uv = UV;
    uv.y = mix(uv.y, 1.0 - uv.y, engine_Frame.CameraParams.w);
    vec4 h = engine_Frame.InvViewProjection * vec4(uv * 2.0 - 1.0, mix(depth * 2.0 - 1.0, depth, engine_Frame.CameraParams.z), 1);
    if (abs(h.w) < 1e-7 || dot(NormalOut.xyz, NormalOut.xyz) < 1e-6) return;
    vec3 world = h.xyz / h.w;
    // Use the original surface for angle rejection, independent of lower-priority decals.
    vec3 receiverNormal = normalize(NormalOut.xyz);
    int channels = max(1, int(round(NormalOut.w)) >> 3);
    for (int i = 0; i < int(engine_Decals.Counts.x); ++i) {
        Projector decal = engine_Decals.Decals[i];
        if ((channels & int(decal.Right.w)) == 0) continue;
        vec3 delta = world - decal.CenterOpacity.xyz;
        vec3 local = vec3(dot(delta, decal.Right.xyz), dot(delta, decal.Up.xyz), dot(delta, decal.Facing.xyz));
        if (any(greaterThan(abs(local), vec3(0.5)))) continue;
        float facing = dot(receiverNormal, normalize(decal.Facing.xyz));
        if (facing <= decal.TintCosine.w) continue;
        vec2 tile = local.xy + 0.5;
        vec4 paint = vec4(1);
        if (engine_Decals.Counts.y > 0.5) {
            vec2 coords = atlasCoord(tile, decal.AtlasRect, textureSize(AlbedoAtlas, 0));
            paint = textureLod(AlbedoAtlas, coords, 0.0);
            paint.rgb = pow(max(paint.rgb, vec3(0)), vec3(2.2));
        }
        vec3 color = decal.TintCosine.rgb * paint.rgb;
        float alpha = clamp(paint.a * decal.CenterOpacity.w, 0.0, 1.0);
        AlbedoOut.rgb = mix(AlbedoOut.rgb, color, alpha);
        if (decal.Surface.x >= 0.0) RoughOut.r = mix(RoughOut.r, max(decal.Surface.x, 0.04), alpha);
        if (decal.Surface.y >= 0.0) AlbedoOut.a = mix(AlbedoOut.a, decal.Surface.y, alpha);
        EmissionOut.rgb = mix(EmissionOut.rgb, color * decal.Surface.w, alpha);
        if (engine_Decals.Counts.z > 0.5 && decal.Surface.z > 0.0) {
            vec2 coords = atlasCoord(tile, decal.AtlasRect, textureSize(NormalAtlas, 0));
            vec3 detail = textureLod(NormalAtlas, coords, 0.0).xyz * 2.0 - 1.0;
            vec3 n = normalize(NormalOut.xyz);
            vec3 tangent = normalize(decal.Right.xyz);
            vec3 bitangent = normalize(decal.Up.xyz);
            vec3 slope = detail.x * tangent + detail.y * bitangent;
            slope -= n * dot(n, slope);
            NormalOut.xyz = normalize(n * max(detail.z, 0.01) + slope * (alpha * decal.Surface.z));
        }
    }
}
