vec2 underwaterUV(vec2 uv, float amount) {
    if (amount <= 0.0) return uv;
    vec2 edge = min(uv, 1.0 - uv);
    vec2 phase = vec2(engine_Environment.WaterWaveA.w, engine_Environment.WaterWaveB.w);
    vec2 ripple = sin(uv.yx * vec2(31, 23) + phase + sin(uv * 17.0 - phase.yx));
    return uv + ripple * min(edge, vec2(amount));
}

// Approximate a refracted sunlight footprint. Two crossing wave patterns
// form narrow bright folds; moving phases come from the water simulation.
vec3 waterCaustics(vec3 color, vec3 world, float depth, float intensity) {
    vec4 bounds = engine_Environment.WaterBounds;
    if (depth <= .02 || depth >= 16.0 || any(greaterThan(abs(world.xz - bounds.xy), bounds.zw))) return color;
    vec3 sun = environmentEnabled() ? environmentSun() : vec3(0, 1, 0);
    float daylight = environmentEnabled() ? clamp(engine_Environment.SunDirection.w, 0.0, 1.0) : 1.0;
    if (sun.y <= 0.0 || daylight <= 0.0) return color;
    vec3 through = refract(-sun, vec3(0, 1, 0), .75);
    vec2 point = world.xz + through.xz * (depth / through.y);
    if (any(greaterThan(abs(point - bounds.xy), bounds.zw))) return color;
    vec2 phase = vec2(engine_Environment.WaterWaveB.w, engine_Environment.WaterWaveC.w);
    vec2 warped = point * 5.0 + .75 * sin(point.yx * 3.1 + phase);
    vec2 lines = sin(warped + phase.yx) + .58 * cos(warped.yx * 1.37 - phase);
    float focus = exp(-14.0 * min(lines.x * lines.x, lines.y * lines.y));
    float visibility = smoothstep(.02, .24, depth) * (1.0 - smoothstep(8.0, 16.0, depth));
    visibility *= 1.0 - smoothstep(16.0, 38.0, distance(world, engine_UBO.ViewPos));
    return color * (1.0 + intensity * focus * visibility * daylight * sun.y * exp(-.18 * depth));
}
