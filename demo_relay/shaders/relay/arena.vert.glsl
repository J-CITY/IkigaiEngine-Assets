#version 450
layout(location=0) in vec3 Position;
layout(location=1) in vec2 PanelUV;
layout(location=2) in vec3 Normal;

layout(std140,set=0,binding=0) uniform EngineUBO {
    mat4 View;
    mat4 Projection;
    vec3 ViewPos;
    float Time;
    vec2 ViewportSize;
    float FPS;
    int FrameCount;
} engine_UBO;
layout(push_constant) uniform Model { mat4 model; } engine_Model;

layout(location=0) out vec3 WorldPos;
layout(location=1) out vec3 WorldNormal;
layout(location=2) out vec3 Color;
layout(location=3) out vec3 Ray;
layout(location=4) flat out int Kind;
layout(location=5) out vec2 ShadowUV;

// The imported mesh stores its surface and paint in the two axes of a UV atlas.
// Keep these indices independent of the tangent basis rebuilt by Assimp.
const vec3 palette[9] = vec3[9](
    vec3(0.09, 0.16, 0.27),
    vec3(0.26, 0.39, 0.56),
    vec3(0.14, 0.38, 0.70),
    vec3(0.81, 0.88, 0.93),
    vec3(0.15, 0.93, 1.00),
    vec3(1.00, 0.43, 0.09),
    vec3(0.04, 0.065, 0.10),
    vec3(1.00, 0.74, 0.21),
    vec3(0.62, 0.72, 0.83)
);

void main() {
    WorldPos = (engine_Model.model * vec4(Position, 1.0)).xyz;
    WorldNormal = mat3(engine_Model.model) * Normal;
    vec2 tile = PanelUV * vec2(8.0, 16.0);
    Kind = int(tile.x);
    Color = palette[clamp(int(tile.y), 0, 8)];
    ShadowUV = (fract(tile) - 0.5) * 4.0;
    Ray = WorldPos - engine_UBO.ViewPos;
    vec4 view = engine_UBO.View * vec4(WorldPos, 1.0);
    // Reserve the nearest 10 cm for the first-person weapon, preserving its perspective.
    if (Kind == 4 || Kind == 5) view.xyz *= 0.14;
    gl_Position = engine_UBO.Projection * view;
}
