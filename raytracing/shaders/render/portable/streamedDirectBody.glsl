layout(std140,set=0,binding=0) uniform EngineUBO {
mat4 View; mat4 Projection; vec3 ViewPos; float Time;
vec2 ViewportSize; float FPS; int FrameCount;
} engine_UBO;
layout(std140,set=0,binding=3) uniform FrameData {
mat4 InvViewProjection; mat4 PreviousViewProjection; mat4 PreviousModel;
vec4 CameraParams; vec4 FrameState;
} engine_Frame;
struct Light { vec3 pos; float cutoff; vec3 forward; float outerCutoff;
vec3 color; float constant; int type; float linear; float quadratic; float intensity;
float radius; int castsShadow; float padding1; float padding2; };
layout(std430,set=0,binding=1) readonly buffer Lights { Light lights[]; } engine_Lights;
layout(std140,set=0,binding=5) uniform CurrentShadow {
mat4 Matrices[4]; vec4 CascadeSplits; vec4 PositionRange; vec4 Settings; vec4 LightInfo;
vec4 CascadeFilter; vec4 Penumbra; vec4 ShadowPages[16];
} engine_CurrentShadow;
layout(location=0) in vec2 UV;
layout(location=0) out vec4 Color;
layout(set=0,binding=8) uniform sampler2D Depth;
layout(set=0,binding=9) uniform sampler2D Normals;
layout(set=0,binding=10) uniform sampler2D Albedo;
layout(set=0,binding=11) uniform sampler2D Roughness;
layout(set=0,binding=12) uniform sampler2D AO;
layout(set=0,binding=13) uniform sampler2D ScreenShadow;
layout(set=0,binding=14) uniform sampler2D DirectionalShadow;
layout(set=0,binding=15) uniform sampler2D SpotShadow;
layout(set=0,binding=16) uniform samplerCube PointShadow;
layout(std140,set=0,binding=4) uniform Parameters {
    vec3 Ambient; vec3 Background;
#ifdef STREAMED_CONTACT_SHADOWS
    vec4 Contact;
    vec2 RectShadowRadii;
#endif
} data_UBO;
#ifdef STREAMED_CONTACT_SHADOWS
#define CONTACT_STEPS 8
#include "../lib/contactVisibility.glsl"
#endif

bool inside(vec2 uv) { return all(greaterThanEqual(uv,vec2(0))) && all(lessThanEqual(uv,vec2(1))); }
vec3 worldPosition(vec2 uv,float depth) {
uv.y=mix(uv.y,1-uv.y,engine_Frame.CameraParams.w);
vec4 h=engine_Frame.InvViewProjection*vec4(uv*2.0-1.0,mix(depth*2.0-1.0,depth,engine_Frame.CameraParams.z),1);
return h.xyz/max(abs(h.w),1e-6)*sign(h.w);
}
vec3 projectWorld(vec3 p) {
vec4 h=engine_UBO.Projection*engine_UBO.View*vec4(p,1);
vec2 uv=h.xy/max(h.w,1e-6)*0.5+0.5;
uv.y=mix(uv.y,1-uv.y,engine_Frame.CameraParams.w); return vec3(uv,h.w);
}
float viewDepth(vec3 p) { return -(engine_UBO.View*vec4(p,1)).z; }
layout(std140,set=0,binding=7) uniform PointShadowParameters {
float Bias; float NormalBias; float Radius; int Samples;
} point_UBO;

float pointVisibility(vec3 p) {
vec3 delta=p-engine_CurrentShadow.PositionRange.xyz;
float d=length(delta),farPlane=engine_CurrentShadow.PositionRange.w;
if(d<max(engine_CurrentShadow.Settings.y,1e-5) || d>=farPlane || farPlane<=0) return 1;
vec3 ray=delta/d;
vec3 tangent=normalize(cross(ray,abs(ray.y)<.95?vec3(0,1,0):vec3(1,0,0)));
vec3 bitangent=cross(ray,tangent);float visibility=0;
int taps=clamp(point_UBO.Samples,1,32);
for(int i=0;i<taps;++i) {
float r=sqrt((float(i)+.5)/float(taps))*max(point_UBO.Radius,0)/d;
float angle=float(i)*2.39996323;
vec3 sampleRay=ray+r*(cos(angle)*tangent+sin(angle)*bitangent);
float stored=textureLod(PointShadow,sampleRay,0).r*farPlane;
visibility+=step(d-max(point_UBO.Bias,0),stored);
} return visibility/float(taps);
}

float shadowPCF(int matrixIndex,vec3 p,sampler2D atlas,vec2 tile,vec2 grid) {
vec4 h=engine_CurrentShadow.Matrices[matrixIndex]*vec4(p,1);
if(h.w<=0) return 1;
vec3 ndc=h.xyz/h.w; vec2 localUV=ndc.xy*0.5+0.5;
localUV.y=mix(localUV.y,1-localUV.y,engine_Frame.CameraParams.w);
float depth=mix(ndc.z*0.5+0.5,ndc.z,engine_Frame.CameraParams.z);
if(!inside(localUV)||depth<0||depth>1) return 1;
vec2 texel=1.0/vec2(textureSize(atlas,0)); vec2 uv=(localUV+tile)/grid;
vec2 low=tile/grid+texel*0.5,high=(tile+1)/grid-texel*0.5;
float visibility=0;
for(int y=-1;y<=1;++y) for(int x=-1;x<=1;++x) visibility+=step(depth-engine_CurrentShadow.Settings.x,texture(atlas,clamp(uv+vec2(x,y)*texel,low,high)).r);
return visibility/9;
}

#define IKIGAI_SHADOW engine_CurrentShadow
#include "../lib/cascadedShadow.glsl"
#undef IKIGAI_SHADOW

float shadowFor(int index,vec3 p,vec3 n) {
if(engine_CurrentShadow.LightInfo.z<.5) return 1;
int type=int(engine_CurrentShadow.LightInfo.y);
if(type==1) {
return directionalVisibility(p,n);
}
if(type==2) return shadowPCF(0,p,SpotShadow,vec2(0),vec2(1));
return pointVisibility(p);
}
float shadowSurface(int index,vec3 p,vec3 n) {
return shadowFor(index,p+(int(engine_CurrentShadow.LightInfo.y)==0?n*max(point_UBO.NormalBias,0):vec3(0)),n);
}

#include "../lib/rectLight.glsl"
#ifdef STREAMED_CONTACT_SHADOWS
// The cube stores radial distance, so compare each tap with the receiver
// plane along that direction. A constant depth would darken sloped surfaces.
float rectBlockerGap(vec3 ray, vec3 normal, float plane, float farPlane) {
    float incidence = -dot(normal, ray);
    if (incidence <= 0.0) return 0.0;
    float receiver = min(plane / incidence, farPlane);
    float stored = textureLod(PointShadow, ray, 0.0).r * farPlane;
    return max(receiver - stored - max(point_UBO.Bias, 0.0), 0.0);
}

float rectVisibility(Light light, vec3 p, vec3 n) {
    vec3 delta = p + n * max(point_UBO.NormalBias, 0.0) - light.pos;
    float d = length(delta);
    float farPlane = engine_CurrentShadow.PositionRange.w;
    float plane = -dot(n, delta);
    if (d <= engine_CurrentShadow.Settings.y || d >= farPlane || plane <= 0.0) return 1.0;
    vec3 ray = delta / d;
    vec3 right = rectRight(light);
    vec3 up = cross(light.forward, right);
    // Project the emitter axes onto the tangent plane of the cube lookup.
    vec2 extents = vec2(light.cutoff, light.outerCutoff);
    float width = max(extents.x, extents.y);
    mat2x3 axes = mat2x3((right - ray * dot(right, ray)) * extents.x,
                         (up - ray * dot(up, ray)) * extents.y) / max(width, 1e-5);
    float texel = 2.0 / float(textureSize(PointShadow, 0).x);
    vec2 limits = max(data_UBO.RectShadowRadii, vec2(1.0)) * texel;
    float search = min(width / d, limits.x);
    float gaps = 0.0;
    float blockers = 0.0;
    for (int i = 0; i < 8; ++i) {
        vec3 sampleRay = normalize(ray + axes * shadowDisk[i] * search);
        float gap = rectBlockerGap(sampleRay, n, plane, farPlane);
        if (gap > 0.0) {
            gaps += gap;
            blockers += 1.0;
        }
    }
    // Similar triangles: angular radius = half width * (1 / blocker - 1 / receiver).
    float separation = gaps / max(blockers, 1.0);
    float radius = width * separation / (d * max(d - separation, engine_CurrentShadow.Settings.y));
    radius = clamp(radius, texel * 0.5, limits.y);
    float visible = 0.0;
    for (int i = 0; i < 16; ++i) {
        vec3 sampleRay = normalize(ray + axes * shadowDisk[i] * radius);
        visible += rectBlockerGap(sampleRay, n, plane, farPlane) > 0.0 ? 0.0 : 1.0;
    }
    return visible / 16.0;
}
#endif
void main() {
float d=texture(Depth,UV).r; if(d>=0.999999) { Color=vec4(0); return; }
vec3 p=worldPosition(UV,d),n=normalize(texture(Normals,UV).xyz);
vec4 a=texture(Albedo,UV); float rough=texture(Roughness,UV).r;
vec3 v=normalize(engine_UBO.ViewPos-p),result=vec3(0);
int i=int(engine_CurrentShadow.LightInfo.x); {
Light light=engine_Lights.lights[i];
if (light.type == RECT_LIGHT) {
    vec3 radiance = rectLighting(light, p, n, v, a, rough);
    if (engine_CurrentShadow.LightInfo.z > 0.5 && any(greaterThan(radiance, vec3(0.0)))) {
#ifdef STREAMED_CONTACT_SHADOWS
        float visibility = rectVisibility(light, p, n);
        vec3 toLight = light.pos - p;
        float range = length(toLight);
        visibility = min(visibility, contactVisibility(p, n, toLight / range, range, data_UBO.Contact));
        radiance *= visibility;
#else
        radiance *= pointVisibility(p + n * max(point_UBO.NormalBias, 0.0));
#endif
    }
    Color = vec4(radiance, 0);
    return;
}
vec3 delta=light.pos-p; float distance=max(length(delta),1e-4);
vec3 l=light.type==1?normalize(-light.forward):delta/distance;
float attenuation=light.type==1?1:1/max(light.constant+light.linear*distance+light.quadratic*distance*distance,1e-4);
if(light.type==2) {float outer=cos(radians(light.outerCutoff)),inner=cos(radians(light.cutoff)); attenuation*=clamp((dot(-l,normalize(light.forward))-outer)/max(inner-outer,1e-4),0,1);}
vec3 h=normalize(l+v),f0=mix(vec3(0.04),a.rgb,a.a);
float nl=max(dot(n,l),0),nv=max(dot(n,v),0),nh=max(dot(n,h),0),hv=max(dot(h,v),0);
float alpha=rough*rough,alpha2=alpha*alpha,denom=nh*nh*(alpha2-1)+1;
float distribution=alpha2/max(3.14159265*denom*denom,1e-5);
float k=(rough+1)*(rough+1)/8;
float geometry=(nv/max(nv*(1-k)+k,1e-5))*(nl/max(nl*(1-k)+k,1e-5));
vec3 fresnel=f0+(1-f0)*pow(1-hv,5);
vec3 spec=distribution*geometry*fresnel/max(4*nv*nl,1e-5);
float shadow=shadowSurface(i,p,n);
#ifdef STREAMED_CONTACT_SHADOWS
// Trace only lights that contribute locally. Fade weak lights continuously.
float contribution = attenuation * light.intensity * nl;
if (shadow > 0.0 && contribution > 0.08 && light.type != 1) {
    float visibility = contactVisibility(p, n, l, distance, data_UBO.Contact);
    shadow = min(shadow, mix(1.0, visibility, smoothstep(0.08, 0.35, contribution)));
}
#endif
#ifdef STREAMED_SDF_SHADOWS
// Extend map visibility beyond the cascade range and cover off-screen blockers.
// Only cast for lights that request shadows and surfaces that can receive light.
if(engine_CurrentShadow.LightInfo.z>0.5 && shadow>0.0 && nl>0.0 && attenuation>0.0 && spChainEnabled(SP_CHAIN_SDF_ACTIVE)) {
    SpSdfHit blocker;
    float range=light.type==1?SP_SDF_MAX_RANGE:distance-0.002;
    if(spTraceSdfHit(p,n,l,range,blocker)) shadow=0.0;
}
#endif

result+=((1-fresnel)*a.rgb*(1-a.a)/3.14159265+spec)*nl*light.color*light.intensity*attenuation*shadow;
} Color=vec4(max(result,vec3(0)),0);
}
