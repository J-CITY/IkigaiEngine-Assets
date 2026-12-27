#version 450
#extension GL_GOOGLE_include_directive : require
#include "../lib/rasterLights.glsl"
#include "models.glsl"

layout(location=1) out vec4 Scattered;
layout(set=0,binding=17) uniform sampler2D MotionParameters;
layout(set=0,binding=18) uniform sampler2D ToonRamp;
layout(std140,set=0,binding=38) uniform ToonStyle {
    vec3 ShadowTint;
    float UseRamp;
    vec3 RimTint;
    float RimPower;
} style_;

const float pi = 3.14159265;

float fresnelSchlick(float cosine,float f0) {
    return mix(f0,1.0,pow(1.0-clamp(cosine,0,1),5.0));
}

// D * G / (4 N.V N.L) for anisotropic GGX with correlated Smith masking.
float ggx(vec3 n,vec3 v,vec3 l,vec3 h,vec3 t,vec2 alpha) {
    vec3 b = cross(n,t);
    float nv = clamp(dot(n,v),.0001,1.0);
    float nl = max(dot(n,l),0.0);
    vec3 localH = vec3(vec2(dot(t,h),dot(b,h))/alpha,max(dot(n,h),0.0));
    float q = dot(localH,localH);
    float distribution = 1.0/(pi*alpha.x*alpha.y*max(q*q,1e-8));
    float sv = length(vec3(vec2(dot(t,v),dot(b,v))*alpha,nv));
    float sl = length(vec3(vec2(dot(t,l),dot(b,l))*alpha,nl));
    return .5*distribution/max(nl*sv+nv*sl,1e-6);
}

vec3 coatSky(vec3 n,vec3 v,vec2 coat,vec3 sky) {
    return sky*coat.x*fresnelSchlick(dot(n,v),.04)*(1.0-coat.y);
}

// Three wavelengths, unpolarized interface approximation. Reconstruct a real
// substrate IOR from its F0. Conductors thus use an effective dielectric IOR.
vec3 filmFresnel(vec3 baseF0,float cosAir,float thicknessNm,float filmIOR) {
    float cosFilm = sqrt(max(1.0-(1.0-cosAir*cosAir)/(filmIOR*filmIOR),0.0));
    vec3 root = sqrt(clamp(baseF0,vec3(0),vec3(.999)));
    vec3 substrate = (1.0+root)/(1.0-root);
    vec3 cosBase = sqrt(max(vec3(0),1.0-(1.0-cosAir*cosAir)/(substrate*substrate)));
    vec3 phase = 4.0*pi*filmIOR*thicknessNm*cosFilm/vec3(650,530,460);
    vec3 result = vec3(0);
    // The signed amplitude ratios include the phase reversal at an interface.
    for(int polarization=0;polarization<2;++polarization) {
        float u = polarization==0 ? cosAir : filmIOR*cosAir;
        float w = polarization==0 ? filmIOR*cosFilm : cosFilm;
        float r01 = (u-w)/max(u+w,1e-5);
        vec3 a = polarization==0 ? vec3(filmIOR*cosFilm) : substrate*cosFilm;
        vec3 b = polarization==0 ? substrate*cosBase : filmIOR*cosBase;
        vec3 r12 = (a-b)/max(a+b,vec3(1e-5));
        vec3 crossTerm = 2.0*r01*r12*cos(phase);
        result += (r01*r01+r12*r12+crossTerm)/max(1.0+r01*r01*r12*r12+crossTerm,vec3(1e-5));
    }
    return clamp(.5*result,0.0,1.0);
}

vec3 toonRim(vec3 base,vec3 n,vec3 v,vec3 properties) {
    float rim = pow(1.0-clamp(dot(n,v),0,1),max(.1,style_.RimPower));
    return mix(base,vec3(1),.5)*style_.RimTint*properties.y*rim;
}

vec3 surfaceLighting(int model,vec3 properties,vec4 base,float rough,vec3 n,vec3 v,vec3 l,
    vec3 fresnel,vec3 specular,vec3 transmitted,vec3 incident,inout vec3 scatter) {
    float nl = max(dot(n,l),0.0);
    vec3 hv = v+l;
    vec3 h = hv*inversesqrt(max(dot(hv,hv),1e-7));
    float vh = clamp(dot(v,h),0,1);
    if (model==TOON) {
        float band = min(floor(nl*properties.x)/(properties.x-1.0),1.0);
        vec3 ramp = mix(style_.ShadowTint*(properties.z-1.0),vec3(1),band);
        if (style_.UseRamp>.5)
            ramp = textureLod(ToonRamp,vec2(clamp(nl,.001,.999),.5),0.0).rgb;
        float shine = smoothstep(.995,.999,max(dot(n,h),0.0)+.15*rough*rough);
        return incident*(base.rgb*ramp/pi+fresnel*shine*step(.001,nl));
    }
    if (nl<=0.0) return transmitted*incident;

    vec3 tangent = tangentReference(n);
    if (model==BRUSHED) {
        tangent = cos(properties.y)*tangent+sin(properties.y)*cross(n,tangent);
        float aspect = sqrt(1.0-.9*abs(properties.x));
        vec2 alpha = clamp(rough*rough*vec2(1.0/aspect,aspect),.002,1.0);
        if(properties.x<0.0) alpha=alpha.yx;
        specular = fresnel*ggx(n,v,l,h,tangent,alpha);
    } else if (model==THIN_FILM) {
        vec3 f0 = mix(vec3(.04),base.rgb,base.a);
        fresnel = mix(fresnel,filmFresnel(f0,vh,properties.y,properties.z),properties.x);
        specular = fresnel*ggx(n,v,l,h,tangent,vec2(max(.002,rough*rough)));
    }
    vec3 diffuse = (1.0-fresnel)*base.rgb*(1.0-base.a)/pi;
    if (model==SUBSURFACE) {
        scatter += diffuse*nl*incident;
        return specular*nl*incident;
    }
    vec3 reflected = diffuse+specular;
    if (model==CLEAR_COAT) {
        float coat = properties.x*fresnelSchlick(vh,.04);
        float outgoing = properties.x*fresnelSchlick(dot(n,v),.04);
        float incoming = properties.x*fresnelSchlick(nl,.04);
        reflected *= (1.0-outgoing)*(1.0-incoming);
        reflected += vec3(coat*ggx(n,v,l,h,tangent,vec2(properties.y*properties.y)));
    }
    return (reflected*nl+transmitted)*incident;
}

#define IKIGAI_MATERIAL_OPTICS
#include "../portable/lightingBody.glsl"
