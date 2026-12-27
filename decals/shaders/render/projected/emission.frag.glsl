#version 450
layout(location=0) in vec2 UV;
layout(location=0) out vec4 Color;
layout(set=0,binding=8) uniform sampler2D Emission;

void main() {
    Color = vec4(texture(Emission, UV).rgb, 0.0);
}
