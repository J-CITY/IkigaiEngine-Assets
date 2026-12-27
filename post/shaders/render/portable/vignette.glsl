// Normalized radius. Roundness interpolates from a soft rectangle to an ellipse.
vec3 applyVignette(vec3 color, vec2 uv, vec4 shape, vec3 tint) {
    vec2 edge = abs(2.0 * uv - 1.0);
    float distanceToCenter = mix(max(edge.x, edge.y), length(edge), clamp(shape.w, 0.0, 1.0));
    float mask = smoothstep(shape.y, shape.y + max(shape.z, 0.0001), distanceToCenter);
    return mix(color, tint, mask * clamp(shape.x, 0.0, 1.0));
}
