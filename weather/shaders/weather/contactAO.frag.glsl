#version 450
layout(std140,set=0,binding=0) uniform EngineUBO {
    mat4 View; mat4 Projection; vec3 ViewPos; float Time;
    vec2 ViewportSize; float FPS; int FrameCount;
} engine_UBO;
layout(std140,set=0,binding=3) uniform FrameData {
    mat4 InvViewProjection; mat4 PreviousViewProjection; mat4 PreviousModel;
    vec4 CameraParams; vec4 FrameState;
} engine_Frame;
layout(std140,set=0,binding=4) uniform Parameters {
    float Radius; float Strength;
} data_UBO;
layout(location=0) in vec2 UV;
layout(location=0) out vec4 Color;
layout(set=0,binding=8) uniform sampler2D Depth;
layout(set=0,binding=9) uniform sampler2D Normals;

// More samples near the receiver to catch thin blades and the foot of a trunk.
const vec2 offsets[12] = vec2[](
    vec2(0.18, 0), vec2(0.127, 0.127), vec2(0, 0.18), vec2(-0.127, 0.127),
    vec2(-0.18, 0), vec2(-0.127, -0.127), vec2(0, -0.18), vec2(0.127, -0.127),
    vec2(0.5, 0.21), vec2(-0.21, 0.5), vec2(-0.5, -0.21), vec2(0.21, -0.5)
);

float depthAt(ivec2 pixel, ivec2 size) {
    if (any(lessThan(pixel, ivec2(0))) || any(greaterThanEqual(pixel, size))) return 1.0;
    return texelFetch(Depth, pixel, 0).r;
}

vec4 worldPoint(ivec2 pixel, ivec2 size, float depth) {
    vec2 uv = (vec2(pixel) + 0.5) / vec2(size);
    uv.y = mix(uv.y, 1.0 - uv.y, engine_Frame.CameraParams.w);
    float z = mix(depth * 2.0 - 1.0, depth, engine_Frame.CameraParams.z);
    return engine_Frame.InvViewProjection * vec4(uv * 2.0 - 1.0, z, 1.0);
}

// Prefer the side with the smaller depth jump. A normal map describes the
// lighting detail, whereas the depth samples describe the actual slope.
vec3 tangentAt(ivec2 pixel, ivec2 size, ivec2 axis, float depth, vec3 center) {
    float a = depthAt(pixel - axis, size);
    float b = depthAt(pixel + axis, size);
    if (a >= 0.999999 && b >= 0.999999) return vec3(0);
    bool forward = b < 0.999999 && (a >= 0.999999 || abs(b - depth) < abs(a - depth));
    vec4 h = worldPoint(pixel + (forward ? axis : -axis), size, forward ? b : a);
    vec3 delta = h.xyz / h.w - center;
    return forward ? delta : -delta;
}

void main() {
    Color = vec4(1);
    ivec2 size = textureSize(Depth, 0);
    ivec2 pixel = ivec2(UV * vec2(size));
    float depth = depthAt(pixel, size);
    if (depth >= 0.999999 || data_UBO.Radius <= 0.0) return;

    vec4 h = worldPoint(pixel, size, depth);
    if (h.w <= 0.0) return;
    float radius = data_UBO.Radius;
    float extent = 0.5 * float(size.y) * abs(engine_UBO.Projection[1][1]) * h.w * radius;
    if (extent <= 2.0) return;
    vec3 center = h.xyz / h.w;
    vec3 dx = tangentAt(pixel, size, ivec2(1, 0), depth, center);
    vec3 dy = tangentAt(pixel, size, ivec2(0, 1), depth, center);
    vec3 normal = cross(dx, dy);
    if (dot(normal, normal) < 1e-18) return;
    normal = normalize(normal);
    if (dot(normal, texelFetch(Normals, pixel, 0).xyz) < 0.0) normal = -normal;

    float occlusion = 0.0;
    for (int i = 0; i < 12; ++i) {
        ivec2 tap = pixel + ivec2(round(offsets[i] * min(extent, 32.0)));
        float d = depthAt(tap, size);
        if (d >= 0.999999) continue;
        vec4 samplePoint = worldPoint(tap, size, d);
        vec3 delta = samplePoint.xyz / samplePoint.w - center;
        float distance = length(delta);
        if (distance <= 0.00001 || distance >= radius) continue;
        float elevation = dot(normal, delta) / distance;
        float weight = 1.0 - smoothstep(0.3, 1.0, distance / radius);
        occlusion += weight * smoothstep(0.05, 0.54, elevation);
    }
    float visibility = 1.0 - data_UBO.Strength * occlusion / 12.0 * smoothstep(2.0, 6.0, extent);
    Color = vec4(vec3(clamp(visibility, 0.45, 1.0)), 1.0);
}
