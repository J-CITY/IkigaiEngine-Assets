#version 450
#include "vignette.glsl"

layout(std140,set=0,binding=4) uniform PassParameters {
    float u_Intensity;
    float u_Radius;
    float u_Softness;
    float u_Roundness;
    vec4 u_Color;
} data_UBO;
layout(location=0) out vec4 FragColor;
layout(location=0) in vec2 TexCoords;

layout(set=0,binding=8) uniform sampler2D u_Scene;

void main() {
    vec4 color = texture(u_Scene, TexCoords);
    vec4 shape = vec4(data_UBO.u_Intensity, data_UBO.u_Radius, data_UBO.u_Softness, data_UBO.u_Roundness);
    FragColor = vec4(applyVignette(color.rgb, TexCoords, shape, data_UBO.u_Color.rgb), color.a);
}
