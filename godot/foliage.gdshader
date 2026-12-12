shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Alpha-tested foliage: no transparency sorting or screen-texture pass.
uniform sampler2D foliage : source_color, filter_linear_mipmap, repeat_disable;
uniform float breeze : hint_range(0.0, 1.0) = 0.45;
varying vec3 radial_normal;
varying vec3 leaf_tint;

void vertex() {
    radial_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    // Stable variation per site without an extra material per tree.
    float age = fract(dot(MODEL_MATRIX[3].xz, vec2(0.071129, 0.05347)));
    leaf_tint = COLOR.rgb * mix(vec3(0.74, 0.83, 0.95), vec3(1.1, 1.06, 0.84), age);
    vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float drift = sin(TIME * 0.79 + dot(world.xz, vec2(0.53, 0.37)) + world.y * 0.72);
    VERTEX.xz += vec2(0.049, 0.022) * drift * breeze * COLOR.a;
}

void fragment() {
    vec4 blade = texture(foliage, UV);
    if (blade.a < 0.33) {
        discard;
    }
    ALBEDO = blade.rgb * leaf_tint;
    // The tuft's volume, rather than the flat carrier, receives the light.
    NORMAL = normalize((VIEW_MATRIX * vec4(radial_normal, 0.0)).xyz);
    BACKLIGHT = ALBEDO * 0.43;
    ROUGHNESS = 0.82;
    SPECULAR = 0.22;
}
