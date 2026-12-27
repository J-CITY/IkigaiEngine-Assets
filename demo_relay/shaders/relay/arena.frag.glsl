#version 450
layout(location=0) in vec3 WorldPos;
layout(location=1) in vec3 WorldNormal;
layout(location=2) in vec3 Color;
layout(location=3) in vec3 Ray;
layout(location=4) flat in int Kind;
layout(location=5) in vec2 ShadowUV;
layout(location=0) out vec4 Result;

const vec3 sun = vec3(-0.565, 0.735, 0.374);
const vec3 horizon = vec3(0.82, 0.93, 1.0);

vec3 sky(vec3 direction) {
    float elevation = max(direction.y, 0.0);
    vec3 blue = mix(horizon, vec3(0.13, 0.51, 0.91), smoothstep(0.0, 0.84, elevation));
    float light = max(dot(direction, sun), 0.0);
    blue += vec3(0.42, 0.35, 0.22) * pow(light, 22.0);
    blue += smoothstep(0.998, 0.999, light);
    vec2 p = direction.xz / max(0.05, elevation);
    float cloud = sin(p.x * 1.4 + p.y * 2.7) + 0.6 * sin(p.x * 4.1 - p.y * 1.1);
    return mix(blue, vec3(1.0), 0.38 * smoothstep(0.8, 1.55, cloud) * smoothstep(0.08, 0.32, elevation));
}

void main() {
    vec3 direction = normalize(Ray);
    if (Kind == 3) {
        Result = vec4(sky(direction), 1.0);
        return;
    }
    vec3 base = Color;
    if (Kind == 2 || Kind == 6) {
        vec2 grid = abs(fract(WorldPos.xz / 3.0 + 0.5) - 0.5);
        vec2 width = max(fwidth(WorldPos.xz / 3.0), vec2(0.001));
        vec2 seams = 1.0 - smoothstep(vec2(0.002), width + 0.004, grid);
        base = vec3(0.62, 0.72, 0.83);
        base *= 1.0 - 0.25 * max(seams.x, seams.y);
        if (Kind == 6) {
            vec2 edge = abs(ShadowUV);
            bool contact = WorldPos.y > 0.01;
            float extent = contact ? length(edge) : max(edge.x, edge.y);
            float amount = 1.0 - smoothstep(contact ? 0.18 : 0.80, 1.0, extent);
            base *= 1.0 - amount * (contact ? 0.55 : 0.39);
        }
    }
    vec3 normal = normalize(WorldNormal);
    float diffuse = max(dot(normal, sun), 0.0);
    vec3 shade = vec3(0.43, 0.54, 0.67) + vec3(0.72, 0.61, 0.48) * diffuse;
    float rim = pow(1.0 - clamp(dot(normal, -direction), 0.0, 1.0), 3.0);
    vec3 paint = base * shade + vec3(0.14, 0.21, 0.28) * rim * (0.2 + diffuse * 0.8);
    if (Kind == 0) {
        paint *= mix(0.73, 1.0, smoothstep(0.0, 1.8, WorldPos.y));
    }
    if (Kind == 4 || Kind == 7) {
        vec3 key = Kind == 4 ? normalize(vec3(-0.6, 0.85, -0.32)) : sun;
        float gloss = pow(max(dot(normal, normalize(key - direction)), 0.0), 14.0);
        float bounce = max(dot(normal, vec3(0.74, 0.42, -0.52)), 0.0);
        paint += base * (0.28 * bounce) + vec3(0.35, 0.43, 0.5) * gloss;
        if (Kind == 7) paint += base * 0.27;
    }
    if (Kind == 1 || Kind == 5) paint = base;
    if (Kind != 4 && Kind != 5) {
        float density = Kind == 7 ? 0.00009 : 0.00032;
        float haze = 1.0 - exp(-density * dot(Ray, Ray));
        paint = mix(paint, horizon, haze);
    }
    Result = vec4(paint, 1.0);
}
