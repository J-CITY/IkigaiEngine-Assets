#version 450
layout(location=0) in vec3 Position;
layout(location=1) in vec2 Texcoord;
layout(location=2) in vec3 Options;
layout(location=3) in vec3 Orientation;
layout(location=6) in vec4 VertexColor;
layout(std140,set=0,binding=5) uniform GuiData { mat4 Projection; } engine_Gui;
layout(location=0) out vec2 UV;
layout(location=1) out vec2 Pixel;
layout(location=2) out vec4 Tint;
layout(location=3) flat out vec3 Flags;
layout(location=4) flat out vec3 Basis;
void main() {
    UV = Texcoord;
    Pixel = Position.xy;
    Tint = VertexColor;
    Flags = Options;
    Basis = Orientation;
    gl_Position = engine_Gui.Projection * vec4(Position, 1.0);
}
