layout(std140,set=0,binding=38) uniform OpticalProperties {
    float ClearCoat;
    float CoatRoughness;
    float ToonBands;
    float Rim;
    float ShadowLevel;
    float Anisotropy;
    float Rotation;
    float ScatterStrength;
    float ScatterRadius;
    float FilmStrength;
    float FilmThickness;
    float FilmIOR;
    float UseThicknessMap;
} optics_;
layout(set=0,binding=11) uniform sampler2D FilmThicknessMap;

void main() {
    writeSurface();
    int model;
    vec2 parameters;
    if (optics_.ClearCoat > 0.0) {
        model = CLEAR_COAT;
        parameters = clamp(vec2(optics_.ClearCoat,optics_.CoatRoughness),vec2(0,.05),vec2(1));
    } else if (optics_.ToonBands >= 2.0) {
        model = TOON;
        parameters = vec2(clamp(round(optics_.ToonBands),2,16),clamp(optics_.Rim,0,2));
        RoughOut.w = 1.0 + clamp(optics_.ShadowLevel,0,1);
    } else if (abs(optics_.Anisotropy) > .001) {
        model = BRUSHED;
        vec3 n = normalize(NormalOut.xyz);
        vec3 reference = tangentReference(n);
        vec2 t = vec2(dot(reference,TBN[0]),dot(cross(n,reference),TBN[0]));
        float angle = dot(t,t) > 1e-6 ? atan(t.y,t.x) : 0.0;
        parameters = vec2(clamp(optics_.Anisotropy,-.99,.99),angle+radians(optics_.Rotation));
    } else if (optics_.ScatterStrength > 0.0 && optics_.ScatterRadius > 0.0) {
        model = SUBSURFACE;
        parameters = vec2(clamp(optics_.ScatterStrength,0,1),optics_.ScatterRadius);
    } else if (optics_.FilmStrength > 0.0 && optics_.FilmThickness > 0.0) {
        model = THIN_FILM;
        float thickness = optics_.FilmThickness;
        if (optics_.UseThicknessMap > .5) {
            vec2 uv = UV*data_UBO.u_TextureTiling+data_UBO.u_TextureOffset;
            thickness *= texture(FilmThicknessMap,uv).r;
        }
        parameters = vec2(clamp(optics_.FilmStrength,0,1),clamp(thickness,0,2000));
        RoughOut.w = clamp(optics_.FilmIOR,1,2.5);
    } else {
        return;
    }
    NormalOut.w = floor(NormalOut.w/8.0)*8.0 + float(model);
    VelocityOut.zw = parameters;
}
