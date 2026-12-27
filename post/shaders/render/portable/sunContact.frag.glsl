#version 450
layout(std140,set=0,binding=0) uniform EngineUBO {
    mat4 View; mat4 Projection; vec3 ViewPos; float Time;
    vec2 ViewportSize; float FPS; int FrameCount;
} engine_UBO;
layout(std140,set=0,binding=3) uniform FrameData {
    mat4 InvViewProjection; mat4 PreviousViewProjection; mat4 PreviousModel;
    vec4 CameraParams; vec4 FrameState;
} engine_Frame;
struct Light {
    vec3 pos; float cutoff; vec3 forward; float outerCutoff;
    vec3 color; float constant; int type; float linear; float quadratic; float intensity;
    float radius; int castsShadow; float padding1; float padding2;
};
layout(std430,set=0,binding=1) readonly buffer Lights { Light lights[]; } engine_Lights;
layout(location=0) in vec2 UV;
layout(location=0) out vec4 Color;
layout(set=0,binding=8) uniform sampler2D Depth;
layout(set=0,binding=9) uniform sampler2D Normals;
layout(set=0,binding=10) uniform sampler2D Roughness;
layout(std140,set=0,binding=4) uniform Parameters { vec4 Contact; } data_UBO;

#define CONTACT_STEPS 14
#include "../lib/contactVisibility.glsl"

void main() {
    Color = vec4(1.0);
    float d = texture(Depth, UV).r;
    if (d >= 0.999999 || texture(Roughness, UV).b >= data_UBO.Contact.w) return;
    vec2 uv = UV;
    uv.y = mix(uv.y, 1.0 - uv.y, engine_Frame.CameraParams.w);
    vec4 h = engine_Frame.InvViewProjection * vec4(uv * 2.0 - 1.0,
        mix(d * 2.0 - 1.0, d, engine_Frame.CameraParams.z), 1.0);
    if (h.w <= 0.0) return;
    vec3 n = normalize(texture(Normals, UV).xyz);
    for (int i = 0; i < engine_Lights.lights.length(); ++i) {
        if (engine_Lights.lights[i].type != 1) continue;
        vec3 l = normalize(-engine_Lights.lights[i].forward);
        float visibility = contactVisibility(h.xyz / h.w, n, l, data_UBO.Contact.x, data_UBO.Contact);
        Color = vec4(vec3(visibility), 1.0);
        break;
    }
}
