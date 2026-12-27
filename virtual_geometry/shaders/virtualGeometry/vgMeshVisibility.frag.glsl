#version 460
#extension GL_EXT_mesh_shader : require

layout(location=0) perprimitiveEXT flat in ivec2 Id;
layout(location=0) out ivec2 VisibilityId;

void main() {
    VisibilityId = Id;
}
