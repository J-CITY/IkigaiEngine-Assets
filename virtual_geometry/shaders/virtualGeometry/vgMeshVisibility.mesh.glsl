#version 460
#extension GL_EXT_mesh_shader : require

// The file format limits triangles per cluster, but not the number of unique
// vertex indices. Four groups cover a full cluster even for disjoint triangles.
layout(local_size_x=32) in;
layout(triangles, max_vertices=96, max_primitives=32) out;
layout(location=0) perprimitiveEXT flat out ivec2 Id[];
layout(push_constant) uniform Range { uint FirstDraw; } engine_VgMeshRange;
layout(std140,set=0,binding=0) uniform EngineUBO {
    mat4 View; mat4 Projection; vec3 ViewPos; float Time;
    vec2 ViewportSize; float FPS; int FrameCount;
} engine_UBO;

struct VgInstance { mat4 World; mat4 PreviousWorld; mat4 Normal; vec4 Params; };
struct VgCluster {
    uint IndexOffset; uint IndexCount; uint MaterialSlot; uint GroupId;
    uint LodLevel; uint Flags; float Error; float ParentError;
    vec4 Bounds; vec4 LodBounds; vec4 ParentLodBounds; vec4 Cone;
};
layout(std430,set=0,binding=38) readonly buffer VgInstances { VgInstance Items[]; } engine_VgInstances;
layout(std430,set=0,binding=39) readonly buffer VgDraws { uvec4 Items[]; } engine_VgDraws;
layout(std430,set=0,binding=40) readonly buffer VgResolveVertices { uint Words[]; } engine_VgResolveVertices;
layout(std430,set=0,binding=41) readonly buffer VgResolveIndices { uint Items[]; } engine_VgResolveIndices;
layout(std430,set=0,binding=42) readonly buffer VgResolveClusters { VgCluster Items[]; } engine_VgResolveClusters;

void main() {
    uint drawIndex = engine_VgMeshRange.FirstDraw + gl_WorkGroupID.x / 4u;
    uvec4 draw = engine_VgDraws.Items[drawIndex];
    VgCluster cluster = engine_VgResolveClusters.Items[draw.y];
    uint start = (gl_WorkGroupID.x % 4u) * 32u;
    uint triangles = cluster.IndexCount / 3u;
    uint count = min(triangles - min(start, triangles), 32u);
    SetMeshOutputsEXT(count * 3u, count);

    uint lane = gl_LocalInvocationIndex;
    if (lane >= count) return;
    uint triangle = start + lane;
    uint first = draw.w + cluster.IndexOffset + triangle * 3u;
    precise mat4 viewProjection = engine_UBO.Projection * engine_UBO.View;
    for (uint corner = 0u; corner < 3u; ++corner) {
        // Page offsets are measured in uints, and are zero for resident meshes.
        uint word = draw.z + engine_VgResolveIndices.Items[first + corner] * 7u;
        vec3 p = vec3(uintBitsToFloat(engine_VgResolveVertices.Words[word]),
                      uintBitsToFloat(engine_VgResolveVertices.Words[word + 1u]),
                      uintBitsToFloat(engine_VgResolveVertices.Words[word + 2u]));
        precise vec4 world = engine_VgInstances.Items[draw.x].World * vec4(p, 1.0);
        precise vec4 clip = viewProjection * world;
        gl_MeshVerticesEXT[lane * 3u + corner].gl_Position = clip;
    }
    gl_PrimitiveTriangleIndicesEXT[lane] = uvec3(lane * 3u) + uvec3(0u, 1u, 2u);
    // Keep the primitive ID cluster-local across the four workgroups.
    Id[lane] = ivec2(drawIndex, triangle);
}
