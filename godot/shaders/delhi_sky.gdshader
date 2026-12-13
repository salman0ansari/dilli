shader_type sky;

// An illustrative static afternoon, not observation or live weather.
// Only the radiance bake computes the high cloud sheets. The background
// samples the same map used by polished paint, glass and diffuse bounce.
uniform vec3 toward_sun = vec3(-0.340626, 0.766044, 0.545115);

uniform bool late_afternoon = false;
uniform bool high_clouds = true;

float hash_cloud(vec2 p) {
    vec3 q = fract(p.xyx * vec3(0.1271, 0.11369, 0.13787));
    q += dot(q, q.yzx + 17.19);
    return fract((q.x + q.y) * q.z);
}

float field(vec2 p) {
    vec2 f = fract(p);
    vec2 i = floor(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(hash_cloud(i), hash_cloud(i + vec2(1.0, 0.0)), f.x),
        mix(hash_cloud(i + vec2(0.0, 1.0)), hash_cloud(i + vec2(1.0)), f.x),
        f.y);
}

float vapor(vec2 p) {
    const mat2 tilt = mat2(vec2(0.799, -0.601), vec2(0.601, 0.799));
    float density = 0.0;
    float amplitude = 0.505;
    for (int i = 0; i < 5; i++) {
        density += amplitude * field(p);
        p = 2.04 * (tilt * p) + vec2(-8.11, 14.37);
        amplitude *= 0.51;
    }
    return density;
}

vec3 atmosphere(vec3 d, vec3 sun) {
    float elevation = asin(clamp(d.y, -1.0, 1.0)) * (2.0 / PI);
    float mu = clamp(dot(d, sun), -1.0, 1.0);
    float warmth = smoothstep(-0.27, 0.71, mu);
    vec3 horizon = mix(vec3(0.588, 0.646, 0.700), vec3(0.613, 0.633, 0.631), warmth);
    vec3 west = vec3(0.0);
    if (late_afternoon) {
        // Cool shade faces east; most of the warm veil is near the west.
        horizon = mix(vec3(0.32, 0.39, 0.48), vec3(1.04, 0.51, 0.21), warmth * warmth);
        float separation = 1.0 - mu;
        west = vec3(0.72, 0.32, 0.11) * exp(-4.8 * separation);
        if (!high_clouds) {
            west += vec3(1.2, 0.54, 0.18) * exp(-75.0 * separation);
        }
    }
    if (elevation < 0.0) {
        // Dark lower hemisphere for the street; continuous horizon.
        return mix(vec3(0.0385, 0.0423, 0.0455), horizon + west,
            pow(max(0.0, 1.0 + elevation), 50.0));
    }
    float haze = pow(max(0.0, 1.0 - elevation), 6.84);
    vec3 color = mix(vec3(0.0361, 0.1915, 0.4135), horizon, haze);
    if (late_afternoon) {
        color = mix(vec3(0.028, 0.095, 0.235), horizon, pow(max(0.0, 1.0 - elevation), 4.75)) + west;
        if (!high_clouds) {
            return color;
        }
    }
    // Plane projection flattens the wisps toward the dusty horizon.
    // Offset the denominator to keep a finite footprint at grazing angles.
    vec2 plane = d.xz / (d.y + 0.165);
    vec2 p = mat2(vec2(0.916, 0.401), vec2(-0.401, 0.916)) * plane;
    float depth = field(p * 1.18 + 4.17);
    float bank = vapor(p * vec2(2.54, 3.33) + depth * 0.94 + vec2(8.62, -1.74));
    float filament = vapor(p * vec2(1.35, 5.95) + vec2(14.6, 7.4) + bank * 1.43);
    // Frayed edges remain subdominant, with high frequencies attenuated
    // at low elevation where they would alias against the horizon.
    vec2 curl = p + vec2(0.32 * depth, 0.67 * bank);
    float erosion = field(curl * vec2(9.92, 15.46)) * 0.64
        + field(curl * vec2(15.62, 5.35)) * 0.36;
    float ripples = (erosion - 0.5) * smoothstep(0.17, 0.40, d.y);
    float cover = smoothstep(0.560, 0.728, bank + 0.18 * (filament - 0.5) + 0.4 * ripples);
    float veil = smoothstep(0.545, 0.764, filament - 0.27 * ripples);
    float air = smoothstep(0.081, 0.28, d.y) * (1.0 - 0.68 * smoothstep(0.51, 0.96, d.y));
    float opacity = air * (0.258 * cover + 0.141 * veil);
    vec3 silver = mix(vec3(0.477, 0.533, 0.599), vec3(0.635, 0.64, 0.625), warmth);
    if (late_afternoon) {
        silver = mix(vec3(0.275, 0.32, 0.42), vec3(0.995, 0.56, 0.275), warmth);
    }
    color = mix(color, silver * (0.86 + 0.19 * depth), opacity);
    float angle = 1.0 - mu;
    float glow = 0.29 * exp(-67.5 * angle) + 0.72 * exp(-347.0 * angle);
    return color + vec3(1.0, 0.792, 0.513) * glow;
}

void sky() {
    vec3 sun = normalize(toward_sun);
    if (AT_CUBEMAP_PASS) {
        COLOR = atmosphere(EYEDIR, sun);
    } else {
        // Draw the small solar disc at viewport resolution, not as a hot
        // cubemap texel. The existing directional light provides direct sun.
        vec3 sky_color = textureLod(RADIANCE, EYEDIR, 0.0).rgb;
        float disk = 1.0 - smoothstep(0.0039, 0.0057, length(EYEDIR - sun));
        COLOR = sky_color + vec3(3.7, 3.1, 2.3) * disk;
    }
}
