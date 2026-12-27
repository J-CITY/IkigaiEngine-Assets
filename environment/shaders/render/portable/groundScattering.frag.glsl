#version 450
layout(std140,set=0,binding=0) uniform EngineUBO {
    mat4 View; mat4 Projection; vec3 ViewPos; float Time;
    vec2 ViewportSize; float FPS; int FrameCount;
} engine_UBO;
layout(std140,set=0,binding=3) uniform FrameData {
    mat4 InvViewProjection; mat4 PreviousViewProjection; mat4 PreviousModel;
    vec4 CameraParams; vec4 FrameState;
} engine_Frame;
layout(std140,set=0,binding=5) uniform ShadowData {
    mat4 Matrices[11]; vec4 CascadeSplits; vec4 LightIndices;
    vec4 PointPositionRange; vec4 Settings;
    vec4 CascadeFilter; vec4 Penumbra; vec4 ShadowPages[16];
} engine_ShadowData;
layout(std140,set=0,binding=4) uniform Parameters {
    float Density;
    float BaseHeight;
    float Falloff;
    float MaxDistance;
    float Anisotropy;
    float ScatteringAlbedo;
    int Samples;
    vec3 Ambient;
} data_UBO;
layout(set=0,binding=8) uniform sampler2D Depth;
layout(set=0,binding=9) uniform sampler2D DirectionalShadow;
layout(location=0) in vec2 UV;
layout(location=0) out vec4 Radiance;
layout(location=1) out vec4 Transmittance;
layout(location=2) out vec4 LowDepth;

#define IKIGAI_SHADOW engine_ShadowData
#include "../lib/cascadedShadow.glsl"
#include "../lib/cloudShadow.glsl"

void main() {
    float depth = texture(Depth, UV).r;
    LowDepth = vec4(depth);
    vec2 uv = UV;
    uv.y = mix(uv.y, 1.0 - uv.y, engine_Frame.CameraParams.w);
    float z = min(depth, 0.999999);
    z = mix(z * 2.0 - 1.0, z, engine_Frame.CameraParams.z);
    vec4 h = engine_Frame.InvViewProjection * vec4(uv * 2.0 - 1.0, z, 1.0);
    vec3 eye = engine_UBO.ViewPos;
    vec3 ray = h.xyz / max(h.w, 1e-6) - eye;
    int count = clamp(data_UBO.Samples, 1, 64);
    float ds = min(length(ray), max(data_UBO.MaxDistance, 0.0)) / float(count);
    ray = normalize(ray);

    vec3 sun = environmentSun();
    float g = clamp(data_UBO.Anisotropy, -0.9, 0.9);
    float phase = (1.0 - g*g) / (12.5663706 * pow(max(1.0 + g*g - 2.0*g*dot(ray, sun), 1e-4), 1.5));
    vec3 direct = environmentSunRadiance() * environmentSolarTransmittance(eye) * phase;
    bool shadows = environmentIsSunLight(int(engine_ShadowData.LightIndices.x));
    float transmission = 1.0;
    vec3 sum = vec3(0.0);
    // Integrate extinction and single scattering over the same segment. Stable
    // midpoints keep the density independent of frame number and TAA history.
    for (int i = 0; i < count; ++i) {
        vec3 p = eye + ray * ((float(i) + 0.5) * ds);
        float height = max(p.y - data_UBO.BaseHeight, 0.0);
        float density = max(data_UBO.Density, 0.0) * exp(-height * max(data_UBO.Falloff, 0.0));
        float t = exp(-density * ds);
        float visibility = shadows ? directionalVisibility(p, vec3(0.0)) : 1.0;
        if (engine_Environment.CloudShadowMap.w > 0.5 && sun.y >= 0.1)
            visibility *= environmentCloudShadow(p, sun);
        sum += transmission * (1.0 - t) * (data_UBO.Ambient + direct * visibility);
        transmission *= t;
    }
    Radiance = vec4(sum * clamp(data_UBO.ScatteringAlbedo, 0.0, 1.0), 1.0);
    Transmittance = vec4(transmission);
}
