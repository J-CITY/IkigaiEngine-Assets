#version 450
layout(location=0) in vec2 UV;
layout(location=1) in vec4 Tint;
layout(location=2) in vec3 WorldPosition;
layout(location=3) in vec2 ParticleCorner;
layout(location=0) out vec4 Color;
layout(set=0,binding=8) uniform sampler2D Image;
layout(set=0,binding=9) uniform sampler2D SceneDepth;
layout(set=0,binding=10) uniform sampler2D SceneColor;
layout(std140,set=0,binding=0) uniform EngineUBO {
    mat4 View; mat4 Projection; vec3 ViewPos; float Time;
    vec2 ViewportSize; float FPS; int FrameCount;
} engine_UBO;
layout(std140,set=0,binding=3) uniform FrameData {
    mat4 InvViewProjection; mat4 PreviousViewProjection; mat4 PreviousModel;
    vec4 CameraParams; vec4 FrameState;
} engine_Frame;
layout(std140,set=0,binding=6) uniform ParticleSurface {
    vec4 Settings; // soft distance, distortion in viewport heights, premultiplied alpha, reserved
} engine_ParticleSurface;
#include "../render/lib/particleDepth.glsl"
void main() {
    vec4 parameters = engine_ParticleSurface.Settings;
    vec2 screenUV = gl_FragCoord.xy/engine_UBO.ViewportSize;
    vec4 image = texture(Image,UV);
    float fade = 1.0;
    if (parameters.x > 0.0) {
        fade = particleDepthFade(screenUV,texture(SceneDepth,screenUV).r,WorldPosition,parameters.x);
    }
    vec3 rgb = image.rgb;
    if (parameters.y != 0.0) {
        // A radial displacement in screen pixels. Alpha masks the lens even with a sprite atlas.
        vec2 radial = ParticleCorner*2.0-1.0;
        float mask = 1.0-smoothstep(.45,1.0,length(radial));
        vec2 offset = radial * (mask * parameters.y * engine_UBO.ViewportSize.y) / engine_UBO.ViewportSize;
        rgb = texture(SceneColor,clamp(screenUV+offset,vec2(0),vec2(1))).rgb;
        fade *= mask;
        if (parameters.z > .5) rgb *= image.a;
    }
    Color = vec4(rgb*Tint.rgb*mix(1.0,fade,parameters.z),image.a*Tint.a*fade);
}
