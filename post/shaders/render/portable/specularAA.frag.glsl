#version 450
layout(location=0) in vec2 UV;
layout(location=0) out vec4 Surface;
layout(set=0,binding=8) uniform sampler2D Normals;
layout(set=0,binding=9) uniform sampler2D Roughness;
layout(std140,set=0,binding=4) uniform Parameters {
    float VarianceScale;
    float MaxVariance;
} data_UBO;

// Filter the variance of the final world normals, including normal maps and decals.
// Only compare adjacent samples on the same surface. Preserve AO, depth and transmission.
void main() {
    ivec2 size = textureSize(Roughness, 0);
    ivec2 p = ivec2(gl_FragCoord.xy);
    Surface = texelFetch(Roughness, p, 0);
    if (Surface.b <= 0.0 || Surface.r >= 0.8 || data_UBO.VarianceScale <= 0.0) return;
    vec3 n = normalize(texelFetch(Normals, p, 0).xyz);
    float tolerance = max(0.002, Surface.b * 2.0 / float(size.y));
    const ivec2 offsets[4] = ivec2[4](ivec2(-1,0), ivec2(1,0), ivec2(0,-1), ivec2(0,1));
    float variance = 0.0;
    for (int i = 0; i < 4; ++i) {
        ivec2 q = clamp(p + offsets[i], ivec2(0), size - 1);
        float z = texelFetch(Roughness, q, 0).b;
        if (z <= 0.0 || abs(z - Surface.b) >= 3.0 * tolerance) continue;
        vec3 other = normalize(texelFetch(Normals, q, 0).xyz);
        float d = clamp(1.0 - dot(n, other), 0.0, 1.0);
        float weight = 1.0 - smoothstep(tolerance, 3.0 * tolerance, abs(z - Surface.b));
        variance += d * weight * (1.0 - smoothstep(0.25, 0.65, d));
    }
    // GGX uses alpha = roughness squared. Add variance in alpha-squared space.
    float a = Surface.r * Surface.r;
    float extra = min(0.25 * variance * data_UBO.VarianceScale, max(data_UBO.MaxVariance, 0.0));
    Surface.r = min(1.0, sqrt(sqrt(a * a + extra)));
}
