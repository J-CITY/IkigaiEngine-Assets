#version 450
#extension GL_GOOGLE_include_directive : require
#define IKIGAI_MATERIAL_REFRACTION
vec3 refractSurface(vec3 lit, vec3 p, vec3 n, vec3 v, float roughness);
#include "../lib/rasterLights.glsl"
#include "../portable/forwardTransparentLayeredBody.glsl"
#include "refraction.glsl"
