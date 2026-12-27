#version 450

layout(location=0) out vec4 Histogram;
layout(set=0,binding=8) uniform sampler2D Meter;

void main() {
    // Each fragment owns one bin, without atomics or a CPU readback.
    // Store the actual sum of EVs, so the mean is independent of bin width.
    const float binCount = 64.0;
    float bin = floor(gl_FragCoord.x);
    ivec2 size = textureSize(Meter, 0);
    float count = 0.0;
    float sum = 0.0;
    for (int y = 0; y < size.y; ++y) {
        for (int x = 0; x < size.x; ++x) {
            vec4 ev = texelFetch(Meter, ivec2(x, y), 0);
            vec4 indices = min(floor((ev + 24.0) * (binCount / 48.0)), vec4(binCount - 1.0));
            vec4 selected = vec4(equal(indices, vec4(bin)));
            count += dot(selected, vec4(1.0));
            sum += dot(selected, ev);
        }
    }
    float total = 4.0 * float(size.x * size.y);
    Histogram = vec4(count / total, sum / total, 0.0, 1.0);
}
