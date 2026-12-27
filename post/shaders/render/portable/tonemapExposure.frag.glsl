#version 450

layout(location=0) in vec2 UV;
layout(location=0) out vec4 Color;
layout(std140,set=0,binding=4) uniform Parameters {
    float BloomStrength;
    float Gamma;
    vec4 Curve; // toe (zero selects legacy fit), shoulder, midtone denominator, hue preservation
} data_UBO;
layout(set=0,binding=8) uniform sampler2D Scene;
layout(set=0,binding=9) uniform sampler2D Bloom;
layout(set=0,binding=10) uniform sampler2D AdaptedExposure;

vec3 filmic(vec3 x) {
    // Positive coefficients and shoulder >= toe give a monotonic response
    // approaching white. Divide once before multiplying to avoid x*x overflow.
    float toe = data_UBO.Curve.x;
    float shoulder = max(data_UBO.Curve.y, toe);
    float mid = max(data_UBO.Curve.z, 0.001);
    return (x + toe) / (x + shoulder + mid / max(x, vec3(1e-6))) * step(vec3(1e-6), x);
}

vec3 compressHighlights(vec3 rgb) {
    float luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
    float gray = filmic(vec3(luma)).r;
    vec3 chroma = (rgb - luma) * (gray / max(luma, 1e-6));
    float peak = max(max(chroma.r, chroma.g), chroma.b);
    // Fit all channels together along the line to neutral at fixed luminance.
    vec3 fitted = gray + chroma * min(1.0, (1.0 - gray) / max(peak, 1e-6));
    return mix(filmic(rgb), fitted, clamp(data_UBO.Curve.w, 0.0, 1.0));
}

void main() {
    float exposure = texelFetch(AdaptedExposure, ivec2(0), 0).r;
    vec3 hdr = texture(Scene, UV).rgb + texture(Bloom, UV).rgb * data_UBO.BloomStrength;
    vec3 c;
    if (data_UBO.Curve.x > 0.0) {
        c = clamp(compressHighlights(max(hdr * exposure, vec3(0.0))), 0.0, 1.0);
    } else {
        c = clamp(hdr * exposure, 0.0, 8.0);
        c = clamp((c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14), 0.0, 1.0);
    }
    Color = vec4(pow(c, vec3(1.0 / max(data_UBO.Gamma, 0.01))), 1.0);
}
