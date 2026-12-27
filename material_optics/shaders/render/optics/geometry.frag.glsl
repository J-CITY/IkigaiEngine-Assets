#version 450
#extension GL_GOOGLE_include_directive : require
#include "models.glsl"
#define main writeSurface
#include "../portable/gbufferShared.frag.glsl"
#undef main

#include "encode.glsl"
