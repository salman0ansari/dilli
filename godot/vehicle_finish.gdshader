shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Linear paint pigment, shared by the site's three different mesh levels.
instance uniform vec3 paint = vec3(0.26, 0.35, 0.42);
varying vec3 local;
varying vec3 ray;
varying flat int finish;

void vertex() {
    local = VERTEX;
    vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    ray = transpose(mat3(MODEL_MATRIX)) * (world - CAMERA_POSITION_WORLD);
    finish = int(round(UV.x));
}

float band(float value, float lo, float hi, float feather) {
    return smoothstep(lo - feather, lo + feather, value)
        * (1.0 - smoothstep(hi - feather, hi + feather, value));
}

float hash21(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float cloud(vec2 p) {
    vec2 f = fract(p);
    f *= f * (3.0 - 2.0 * f);
    vec2 i = floor(p);
    return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
        mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

// A generic reflected streetscape and leaf shadows below the procedural
// sky. No image input or additional render pass. Never reflects a real shop.
vec3 street(vec3 r) {
    vec2 p = r.xz * 2.9;
    float bay = sin((r.x + r.z * 0.7) * 44.0);
    float course = cos(r.y * 33.0 + 0.8);
    float wall = band(r.y, -0.11, 0.23 + 0.035 * sin(6.0 * r.x), 0.018);
    float arcade = smoothstep(0.65, 0.94, bay) * band(r.y, -0.09, 0.094, 0.017);
    float panes = smoothstep(-0.24, 0.40, course) * smoothstep(-0.19, 0.46, bay);
    vec3 building = vec3(0.42, 0.403, 0.36) * (0.16 + 0.52 * arcade + 0.43 * panes);
    vec3 sky = mix(vec3(0.55, 0.60, 0.65), vec3(0.08, 0.174, 0.30), clamp(r.y, 0.0, 1.0));
    vec3 lane = vec3(0.074, 0.062, 0.051) * (0.8 + 0.36 * course);
    float above = smoothstep(0.187, 0.266, r.y);
    vec3 reflection = mix(mix(lane, building, wall), sky, above);
    float bough = cloud(p * 1.4 + r.y * 0.7) + 0.25 * cloud(p * 9.0 + r.y * 13.0);
    float tree = smoothstep(0.645, 0.73, bough) * band(r.y, -0.045, 0.45, 0.088);
    return mix(reflection, vec3(0.022, 0.045, 0.021) * (1.0 + bough), tree);
}

float cushion(vec3 p, vec3 d, vec3 center, vec3 radius) {
    vec3 origin = (p - center) / radius;
    vec3 direction = d / radius;
    float t = clamp(-dot(origin, direction) / dot(direction, direction), 0.0, 3.2);
    vec3 hit = origin + direction * t;
    vec3 squared = hit * hit;
    return 1.0 - smoothstep(0.73, 1.29, dot(squared, squared));
}

// Opaque window shader with a shallow parallax cabin: seat bolsters,
// headrests, dashboard and light from the opposite window. No occupants.
vec3 cabin(vec3 p, vec3 d) {
    vec3 safe = mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), d)) * max(abs(d), vec3(0.0001));
    float exit_x = ((d.x > 0.0 ? 0.71 : -0.71) - p.x) / safe.x;
    float exit_z = ((d.z > 0.0 ? 0.60 : -1.50) - p.z) / safe.z;
    vec3 exit_p = p + d * clamp(min(exit_x, exit_z), 0.0, 3.3);
    float through = band(exit_p.y, 0.933, 1.415, 0.03);
    if (exit_x < exit_z) {
        through *= 1.0 - band(exit_p.z, -0.275, -0.146, 0.026);
    }
    vec3 scene = mix(vec3(0.010, 0.012, 0.013), vec3(0.086, 0.098, 0.099), through);
    float seat = 0.0;
    float head = 0.0;
    for (int i = 0; i < 2; i++) {
        float x = i == 0 ? -0.369 : 0.369;
        seat += cushion(p, d, vec3(x, 0.690, -0.141), vec3(0.254, 0.315, 0.116));
        head += cushion(p, d, vec3(x, 1.106, -0.191), vec3(0.141, 0.079, 0.065));
        head += cushion(p, d, vec3(x, 1.055, -1.151), vec3(0.136, 0.067, 0.066));
    }
    scene = mix(scene, vec3(0.026, 0.023, 0.021), clamp(seat, 0.0, 1.0));
    scene = mix(scene, vec3(0.026, 0.025, 0.022), clamp(head, 0.0, 1.0));
    // Brief silhouette of a steering rim behind the right side of the dash.
    float t = (0.475 - p.z) / safe.z;
    vec2 rim = (p + d * t).xy - vec2(-0.363, 0.857);
    float ring = band(length(rim * vec2(1.0, 1.15)), 0.151, 0.178, 0.010);
    return mix(scene, vec3(0.008), ring * step(0.0, t) * step(t, 1.75));
}

float projector(vec2 p) {
    float r = length(p);
    float bevel = band(r, 0.233, 0.291, 0.024);
    float lens = 1.0 - smoothstep(0.14, 0.221, r);
    float ribs = 0.48 + 0.32 * cos(46.0 * p.y) * sin(38.0 * p.x);
    float gleam = 1.0 - smoothstep(0.015, 0.093, length(p - vec2(-0.073, 0.094)));
    return 0.42 * bevel + 0.26 * lens * ribs + 0.54 * gleam;
}

vec3 lamps(vec2 uv, bool rear) {
    float edge = min(min(uv.x, 1.0 - uv.x) * 2.7, min(uv.y, 1.0 - uv.y));
    vec3 color = vec3(0.018, 0.017, 0.016);
    float reeding = cos(53.0 * uv.y + uv.x * 8.0) * 0.5 + 0.5;
    float amber = band(uv.x, 0.790, 0.956, 0.025) * band(uv.y, 0.25, 0.83, 0.037);
    if (rear) {
        color = vec3(0.325, 0.008, 0.012) * (0.67 + 0.35 * reeding);
        float reverse = band(uv.y, 0.36, 0.578, 0.024) * band(uv.x, 0.044, 0.512, 0.03);
        color = mix(color, vec3(0.40, 0.38, 0.34) * (0.6 + 0.33 * reeding), reverse);
        color += vec3(0.386, 0.021, 0.014) * band(edge, 0.13, 0.24, 0.04);
    } else {
        float optic = projector((uv - vec2(0.394, 0.512)) * vec2(2.51, 1.0));
        optic += 0.74 * projector((uv - vec2(0.652, 0.465)) * vec2(3.32, 1.48));
        color += vec3(0.79, 0.847, 0.91) * optic + vec3(0.064 * reeding);
        color += vec3(0.53, 0.54, 0.52) * band(uv.y, 0.149, 0.236, 0.027);
    }
    color = mix(color, vec3(0.52, 0.126, 0.013) * (0.71 + 0.28 * reeding), amber);
    return mix(vec3(0.008), color, smoothstep(0.039, 0.103, edge));
}

void fragment() {
    vec3 base = COLOR.rgb;
    float rough = 0.66;
    float metal = 0.0;
    float sheen = 0.0;
    vec3 shine = vec3(0.0);
    float incidence = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
    vec3 r = normalize(mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL));
    vec2 uv = UV2;
    if (finish == 1) {
        float lower = 1.0 - smoothstep(0.14, 0.62, local.y);
        float dust = lower * (0.21 + 0.11 * cloud(local.xz * 28.0));
        base *= mix(paint, vec3(0.148, 0.119, 0.087), dust);
        rough = 0.23 + dust * 0.55;
        metal = 0.37;
        sheen = 0.83 - dust;
        vec3 reflection = street(r);
        base *= 0.81 + 0.52 * reflection;
        // Gentle crease below the shoulder and a dark road-facing sill.
        float lower_edge = smoothstep(0.12, 0.35, local.y);
        base *= mix(0.54, 1.0, lower_edge);
        shine = reflection * (0.037 + 0.142 * incidence * incidence);
    } else if (finish == 2) {
        vec2 edge = min(uv, 1.0 - uv);
        float glass = smoothstep(0.017, 0.046, min(edge.x * 2.5, edge.y));
        base = vec3(0.006, 0.009, 0.010);
        rough = 0.165;
        metal = 0.18;
        sheen = 0.56 * glass;
        shine = cabin(local, normalize(ray)) * vec3(0.43, 0.49, 0.50);
        shine += street(r) * (0.149 + 0.43 * incidence * incidence);
        shine *= glass;
    } else if (finish == 3) {
        rough = 0.31;
        metal = 0.76;
    } else if (finish == 4) {
        rough = 0.19;
        metal = 0.18;
        sheen = 0.88;
    } else if (finish == 5) {
        base *= paint;
        rough = 0.55;
    } else if (finish == 6) {
        rough = 0.86;
    } else if (finish == 7) {
        rough = 0.12;
        metal = 0.92;
        shine = 0.31 * street(r);
    } else if (finish == 8 || finish == 9) {
        base = lamps(uv, finish == 9);
        metal = 0.22;
        rough = 0.155;
        sheen = 0.72;
        shine = 0.069 * street(r);
    } else if (finish == 10) {
        vec2 vent = vec2(uv.x * 19.0, uv.y * 3.5);
        float hole = length(fract(vent) - 0.5);
        base *= 0.22 + smoothstep(0.29, 0.42, hole) * 0.77;
        rough = 0.68;
    } else if (finish == 11) {
        vec2 p = vec2(abs(uv.x - 0.5), uv.y);
        float bolts = 1.0 - smoothstep(0.025, 0.054, length((p - vec2(0.453, 0.58)) * vec2(4.5, 1.0)));
        base *= (1.0 - bolts) * (0.87 + 0.056 * cloud(uv * vec2(47.0, 11.0)));
        rough = 0.42;
    } else if (finish == 12) {
        float radius = length(vec2(local.y - 0.311, abs(local.z) - 1.204));
        float mould = band(radius, 0.225, 0.230, 0.003) + band(radius, 0.278, 0.281, 0.002);
        float tread = sin(295.0 * local.x + 2.0 * sin(local.z * 94.0));
        base *= 0.54 + 0.55 * mould + 0.17 * tread * smoothstep(0.291, 0.302, radius);
        rough = 0.81;
    }
    ALBEDO = base;
    ROUGHNESS = rough;
    METALLIC = metal;
    CLEARCOAT = sheen;
    CLEARCOAT_ROUGHNESS = 0.21;
    EMISSION = shine;
}
