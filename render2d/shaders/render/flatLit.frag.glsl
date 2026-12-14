#version 450
layout(location=0) in vec2 UV;
layout(location=1) in vec2 Pixel;
layout(location=2) in vec4 Tint;
layout(location=3) flat in vec3 Flags;
layout(location=4) flat in vec3 Basis;
layout(location=0) out vec4 Color;
layout(set=0,binding=8) uniform sampler2D Image;
layout(set=0,binding=9) uniform sampler2D NormalMap;
layout(set=0,binding=10) uniform sampler2D EmissionMap;
layout(std140,set=0,binding=6) uniform LightData2D {
    vec4 ambient;
    vec4 counts;
    vec4 positions[8];
    vec4 colors[8];
    vec4 cones[8];
    vec4 edges[64];
} engine_Lighting2D;

float cross2(vec2 a, vec2 b) { return a.x*b.y - a.y*b.x; }
bool blocked(vec2 ray) {
    for (int i=0; i<int(engine_Lighting2D.counts.y); ++i) {
        vec4 edge = engine_Lighting2D.edges[i];
        vec2 segment = edge.zw-edge.xy;
        float det = cross2(ray,segment);
        if (abs(det)<0.00001) continue;
        vec2 origin = edge.xy-Pixel;
        float t = cross2(origin,segment)/det;
        float u = cross2(origin,ray)/det;
        if (t>0.0001 && t<1.0 && u>=0.0 && u<=1.0) return true;
    }
    return false;
}
void main() {
    Color = texture(Image,UV)*Tint;
    if (Flags.x>0.5) {
        vec3 n = vec3(0.0,0.0,1.0);
        if (Flags.y>0.5) {
            n = texture(NormalMap,UV).xyz*2.0-1.0;
            n.y *= -Basis.z;
            float c = cos(Basis.x), s = sin(Basis.x);
            n.xy = mat2(c,s,-s,c)*n.xy;
            n /= max(length(n),0.0001);
        }
        vec3 total = engine_Lighting2D.ambient.xyz;
        for (int i=0; i<int(engine_Lighting2D.counts.x); ++i) {
            vec4 pos = engine_Lighting2D.positions[i];
            vec2 delta = pos.xy-Pixel;
            float distanceToLight = length(delta);
            if (distanceToLight>=pos.z) continue;
            vec4 cone = engine_Lighting2D.cones[i];
            if (cone.z>-0.99999 && dot(-delta,cone.xy)<distanceToLight*cone.z) continue;
            if (cone.w>0.5 && blocked(delta)) continue;
            vec4 light = engine_Lighting2D.colors[i];
            float falloff = 1.0-distanceToLight/pos.z;
            total += light.rgb*light.w*falloff*falloff*max(0.0,dot(n,normalize(vec3(delta,pos.w))));
        }
        Color.rgb *= total;
        if (Flags.z>0.5) Color.rgb += texture(EmissionMap,UV).rgb;
    }
    if (Basis.y>0.5) Color.rgb *= Color.a;
}
