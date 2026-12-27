#version 450
#define SP_SETTINGS_BINDING 6
#define SP_SDF_BINDING 17
#define SP_SDF_GEOMETRY_ONLY
#define STREAMED_SDF_SHADOWS
#include "../../indirectLighting/screenProbes/screenProbeSettings.glsl"
#include "../../indirectLighting/screenProbes/screenProbeMath.glsl"
#include "../../indirectLighting/screenProbes/spSdfMarch.glsl"
#include "streamedDirectBody.glsl"
