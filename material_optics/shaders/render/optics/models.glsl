// Value 1 is the stock G-buffer. The upper bits belong to decal receivers.
const int CLEAR_COAT = 2;
const int TOON = 3;
const int BRUSHED = 4;
const int SUBSURFACE = 5;
const int THIN_FILM = 6;

int surfaceModel(float packedModel) {
    return int(round(packedModel)) & 7;
}

// Project material tangents onto a deterministic basis in the shading plane.
// This leaves a single angle to store in the G-buffer.
vec3 tangentReference(vec3 n) {
    vec3 axis = abs(n.z) < .999 ? vec3(0,0,1) : vec3(0,1,0);
    return normalize(cross(axis,n));
}
