// Neither sampler aliases an attachment of the transparent draw.
layout(set=0,binding=32) uniform sampler2D OpaqueScene;
layout(set=0,binding=33) uniform sampler2D OpaqueSurface;
layout(std140,set=0,binding=38) uniform RefractionParameters {
    float Transmission;
    float IOR;
    float Thickness;
    vec3 Absorption;
} optics_;

bool validBackground(vec2 uv,float front) {
    if(!inside(uv)) return false;
    float depth = textureLod(OpaqueSurface,uv,0.0).z;
    // Cleared G-buffer depth is zero. Empty space may contain sky.
    return depth<=0.0 || depth>front+.0001;
}

vec3 refractSurface(vec3 lit,vec3 p,vec3 n,vec3 v,float roughness) {
    float amount = clamp(optics_.Transmission,0,1);
    if(amount<=0.0) return lit;
    float ior = clamp(optics_.IOR,1.0,3.0);
    n = dot(n,v)<0.0 ? -n : n;
    vec3 direction = refract(-v,n,1.0/ior);
    float travel = max(optics_.Thickness,0.0)/max(.1,-dot(direction,n));
    vec2 origin = gl_FragCoord.xy/vec2(textureSize(OpaqueScene,0));
    float front = viewDepth(p);
    float background = textureLod(OpaqueSurface,origin,0.0).z;
    float forwardRate = -(mat3(engine_UBO.View)*direction).z;
    if(background>front && forwardRate>.001) travel=min(travel,(background-front)/forwardRate);
    vec3 projected = projectWorld(p+direction*travel);
    vec2 target = projected.xy;
    if(projected.z<=0 || !validBackground(target,front)) target=origin;
    vec2 edge = min(target,1.0-target);
    target = mix(origin,target,smoothstep(0.0,.025,min(edge.x,edge.y)));

    vec3 transmitted = textureLod(OpaqueScene,target,0.0).rgb;
    float blur = roughness*roughness*min(32.0,travel*float(textureSize(OpaqueScene,0).y)/max(front,.001));
    if(blur>.3) {
        float weight = 1.0;
        for(int i=0;i<8;++i) {
            float angle = float(i)*2.39996323;
            vec2 offset = vec2(cos(angle),sin(angle))*blur*sqrt((float(i)+.5)/8.0);
            vec2 tap = target+offset/vec2(textureSize(OpaqueScene,0));
            if(!validBackground(tap,front)) continue;
            transmitted += textureLod(OpaqueScene,tap,0.0).rgb;
            weight += 1;
        }
        transmitted /= weight;
    }
    transmitted *= exp(-max(optics_.Absorption,vec3(0))*travel);
    float r = (ior-1.0)/(ior+1.0);
    float f = mix(r*r,1.0,pow(1.0-clamp(dot(n,v),0,1),5.0));
    vec3 reflection = environmentEnabled() ? environmentSky(reflect(-v,n)) : lit;
    return mix(lit,mix(transmitted,reflection,f),amount);
}
