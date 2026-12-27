#version 450

layout(location=0) in vec2 UV;
layout(location=0) out vec4 Color;
layout(std140,set=0,binding=3) uniform FrameData {
    mat4 InvViewProjection;
    mat4 PreviousViewProjection;
    mat4 PreviousModel;
    vec4 CameraParams;
    vec4 FrameState;
} engine_Frame;
layout(std140,set=0,binding=4) uniform Studio {
    vec4 Light;
    vec4 Camera;
    vec4 Glow;
} preview_State;
layout(set=0,binding=5) uniform sampler2D preview_Normal;
layout(set=0,binding=6) uniform sampler2D preview_Albedo;
layout(set=0,binding=7) uniform sampler2D preview_Surface;
layout(set=0,binding=8) uniform sampler2D preview_Emission;

const float pi = 3.14159265;

// GGX distribution, Schlick Fresnel and Smith visibility in world space.
vec3 illuminate(vec3 n, vec3 v, vec3 l, vec3 base, float metal, float rough) {
    vec3 h = normalize(v + l);
    float nv = max(dot(n, v), 0.001);
    float nl = max(dot(n, l), 0.0);
    float nh = max(dot(n, h), 0.0);
    float a2 = pow(rough, 4.0);
    float d = nh * nh * (a2 - 1.0) + 1.0;
    float distribution = a2 / max(pi * d * d, 1e-8);
    float k = (rough + 1.0) * (rough + 1.0) / 8.0;
    float visibility = 0.25 / (mix(nv, 1.0, k) * mix(nl, 1.0, k));
    vec3 f0 = mix(vec3(0.04), base, metal);
    vec3 fresnel = mix(f0, vec3(1.0), pow(1.0 - clamp(dot(v, h), 0.0, 1.0), 5.0));
    vec3 diffuse = (1.0 - fresnel) * base * (1.0 - metal) / pi;
    return nl * (diffuse + fresnel * distribution * visibility);
}

void main() {
    vec3 normal = texture(preview_Normal, UV).xyz;
    if (dot(normal, normal) < 0.001) {
        Color = vec4(0.115, 0.134, 0.165, 1.0);
        return;
    }
    vec3 n = normalize(normal);
    vec4 albedo = texture(preview_Albedo, UV);
    vec2 surface = texture(preview_Surface, UV).rg;
    vec2 clip = 2.0 * UV - 1.0;
    clip.y *= 1.0 - 2.0 * engine_Frame.CameraParams.w;
    vec4 farPoint = engine_Frame.InvViewProjection * vec4(clip, 1.0, 1.0);
    vec3 v = normalize(preview_State.Camera.xyz - farPoint.xyz / farPoint.w);
    vec3 key = normalize(preview_State.Light.xyz);
    vec3 rim = normalize(vec3(-key.x, 0.45, -key.z));
    float rough = clamp(surface.r, 0.045, 1.0);
    vec3 base = max(albedo.rgb, vec3(0.0));
    float metal = clamp(albedo.a, 0.0, 1.0);
    vec3 lit = vec3(3.8, 3.6, 3.35) * illuminate(n, v, key, base, metal, rough);
    lit += vec3(1.4, 1.7, 2.2) * illuminate(n, v, rim, base, metal, rough);
    float sky = 0.5 + 0.5 * reflect(-v, n).y;
    lit += surface.g * base * mix(0.16 + 0.08 * n.y, 0.07 + 0.55 * sky, metal);
    lit += mix(preview_State.Glow.rgb, texture(preview_Emission, UV).rgb, preview_State.Glow.w);
    vec3 hdr = lit * preview_State.Light.w;
    Color = vec4(pow(hdr / (1.0 + hdr), vec3(1.0 / 2.2)), 1.0);
}
