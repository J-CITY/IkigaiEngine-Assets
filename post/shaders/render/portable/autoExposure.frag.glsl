#version 450

layout(location=0) out vec4 ExposureHistory;
layout(std140,set=0,binding=3) uniform FrameData {
    mat4 InvViewProjection;
    mat4 PreviousViewProjection;
    mat4 PreviousModel;
    vec4 CameraParams;
    vec4 FrameState;
} engine_Frame;
layout(std140,set=0,binding=4) uniform Parameters {
    int Mode;
    float Exposure;
    float Compensation;
    float MinEV100;
    float MaxEV100;
    float SpeedUp;
    float SpeedDown;
    float LowPercent;
    float HighPercent;
} data_UBO;
layout(set=0,binding=8) uniform sampler2D Histogram;
layout(set=0,binding=9) uniform sampler2D PreviousExposure;

float meteredEV() {
    // Mode 1 keeps the whole distribution (geometric average luminance).
    // Mode 2 discards the tails, including fractions of boundary bins.
    float low = data_UBO.Mode == 2 ? clamp(data_UBO.LowPercent, 0.0, 0.999) : 0.0;
    float high = data_UBO.Mode == 2 ? clamp(data_UBO.HighPercent, low + 0.001, 1.0) : 1.0;
    float cumulative = 0.0;
    float sum = 0.0;
    float weight = 0.0;
    int bins = textureSize(Histogram, 0).x;
    for (int i = 0; i < bins; ++i) {
        vec2 bin = texelFetch(Histogram, ivec2(i, 0), 0).rg;
        float end = cumulative + bin.x;
        float mass = max(0.0, min(end, high) - max(cumulative, low));
        sum += mass * bin.y / max(bin.x, 1e-6);
        weight += mass;
        cumulative = end;
    }
    return sum / max(weight, 1e-6);
}

void main() {
    float compensation = exp2(clamp(data_UBO.Compensation, -24.0, 24.0));
    if (data_UBO.Mode == 0) {
        ExposureHistory = vec4(clamp(data_UBO.Exposure * compensation, 0.0, 65504.0), 0.0, 0.0, 0.0);
        return;
    }

    float minimum = clamp(data_UBO.MinEV100, -24.0, 24.0);
    float maximum = clamp(data_UBO.MaxEV100, minimum, 24.0);
    float target = clamp(meteredEV(), minimum, maximum);
    float ev = target;
    if (engine_Frame.FrameState.x > 0.5) {
        vec4 previous = texelFetch(PreviousExposure, ivec2(0), 0);
        if (previous.a > 0.5) {
            float start = clamp(previous.g, minimum, maximum);
            float speed = target > start ? data_UBO.SpeedUp : data_UBO.SpeedDown;
            float dt = max(engine_Frame.FrameState.y, 0.0);
            ev = mix(start, target, 1.0 - exp(-max(speed, 0.0) * dt));
        }
    }
    float multiplier = min(compensation / (1.2 * exp2(ev)), 65504.0);
    ExposureHistory = vec4(multiplier, ev, target, 1.0);
}
