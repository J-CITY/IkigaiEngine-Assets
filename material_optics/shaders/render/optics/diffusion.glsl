layout(std140,set=0,binding=0) uniform EngineUBO {
    mat4 View;
    mat4 Projection;
    vec3 ViewPos;
    float Time;
    vec2 ViewportSize;
    float FPS;
    int FrameCount;
} engine_UBO;
layout(location=0) in vec2 UV;
layout(location=0) out vec4 Color;
layout(set=0,binding=8) uniform sampler2D ScatterInput;
layout(set=0,binding=9) uniform sampler2D Roughness;
layout(set=0,binding=10) uniform sampler2D Normals;
#ifdef VERTICAL
layout(set=0,binding=11) uniform sampler2D Unfiltered;
layout(set=0,binding=12) uniform sampler2D SurfaceLight;
layout(set=0,binding=13) uniform sampler2D MotionParameters;
#endif

// Approximate diffusion with a depth- and normal-aware separable Gaussian.
// Sigma in red, green and blue falls with wavelength. Radius uses world units.
vec3 diffuse(ivec2 pixel,vec4 center) {
    ivec2 size = textureSize(ScatterInput,0);
    float depth = texelFetch(Roughness,pixel,0).z;
    float clipW = max((engine_UBO.Projection*vec4(0,0,-depth,1)).w,.001);
    float radius = min(.5*float(size.y)*abs(engine_UBO.Projection[1][1])*center.a/clipW,32.0);
    if(radius<.5) return center.rgb;
    vec3 normal = texelFetch(Normals,pixel,0).xyz;
    vec3 sum = center.rgb;
    vec3 weights = vec3(1);
    for(int i=-6;i<=6;++i) {
        if(i==0) continue;
        int offset = int(round(radius*float(i)/6.0));
        if(offset==0) continue;
#ifdef VERTICAL
        ivec2 tap = pixel+ivec2(0,offset);
#else
        ivec2 tap = pixel+ivec2(offset,0);
#endif
        if(any(lessThan(tap,ivec2(0))) || any(greaterThanEqual(tap,size))) continue;
        vec4 sampleLight = texelFetch(ScatterInput,tap,0);
        if(sampleLight.a<=0.0) continue;
        float delta = abs(texelFetch(Roughness,tap,0).z-depth);
        float edge = 1.0-smoothstep(.2,1.0,delta/max(center.a,.0001));
        edge *= smoothstep(.25,.95,dot(normal,texelFetch(Normals,tap,0).xyz));
        float x = float(offset)/radius;
        vec3 contribution = edge*exp(-vec3(3.0,9.0,18.0)*x*x);
        sum += sampleLight.rgb*contribution;
        weights += contribution;
    }
    return sum/weights;
}

void main() {
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    vec4 center = texelFetch(ScatterInput,pixel,0);
#ifdef VERTICAL
    Color = texelFetch(SurfaceLight,pixel,0);
    if(center.a>0.0) {
        float weight = texelFetch(MotionParameters,pixel,0).z;
        Color.rgb += mix(texelFetch(Unfiltered,pixel,0).rgb,diffuse(pixel,center),weight);
    }
#else
    Color = center.a>0.0 ? vec4(diffuse(pixel,center),center.a) : vec4(0);
#endif
}
