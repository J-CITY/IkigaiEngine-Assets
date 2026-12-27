#version 450
#define IKIGAI_SURFACE_PROFILE
#include "../render/portable/gbufferLayeredBody.glsl"

float rockHash(vec2 cell) {
    vec3 p = fract(cell.xyx * vec3(.1031, .1030, .0973));
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

float rockNoise(vec2 uv) {
    vec2 c = floor(uv);
    vec2 f = fract(uv);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(rockHash(c), rockHash(c + vec2(1, 0)), f.x),
               mix(rockHash(c + vec2(0, 1)), rockHash(c + vec2(1, 1)), f.x), f.y);
}

vec3 surfaceProfile(inout PbrSurface surface, inout float transmission) {
    vec3 n = pbrSafeNormal(TBN[2], vec3(0, 1, 0));
    if (UV.x > 0.1) {
        surface.color = vec3(.014, .044, .037) * (.35 + UV.x);
        return n;
    }
    // Broken strata follow the rock face. Only ledges hold snow near the
    // snow line, while the colder upper ridges retain it on steeper faces.
    vec2 ledge = World.xz + World.y * vec2(.34, -.44);
    float cuts = rockNoise(ledge * vec2(.62, .215)) - .5;
    float grain = rockNoise(ledge * 1.67) - .5;
    float elevation = World.y + 18.0 * cuts + 6.0 * grain;
    float ice = smoothstep(30.0, 128.0, elevation);
    float seams = rockNoise(ledge * vec2(1.27, .29) + cuts * .3) - .5;
    float slope = n.y + .44 * cuts + .26 * grain + .38 * seams;
    float snow = smoothstep(.785, .95, slope + .55 * ice) * smoothstep(18., 47., elevation);
    vec3 stone = vec3(.062, .086, .102) * (1.0 + .71 * cuts + .46 * grain + .42 * seams);
    vec3 ground = mix(vec3(.046, .083, .046), stone, smoothstep(13., 37., elevation));
    surface.color = mix(ground, vec3(.79, .87, .96), snow);
    surface.roughness = mix(.91, .69, snow);
    return normalize(n + vec3(cuts, grain, seams) * mix(.39, .11, snow));
}
