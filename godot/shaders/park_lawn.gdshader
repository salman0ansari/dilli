shader_type spatial;

// Reuse the original metre-scale bake. The other, disjoint parks start
// beyond 160 m; their texture samples are unchanged.
uniform vec2 centre;
uniform vec2 gate;
uniform vec2 inward;
uniform sampler2D grass_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_orm : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 color = texture(grass_color, UV).rgb;
	vec3 orm = texture(grass_orm, UV).rgb;
	NORMAL_MAP = texture(grass_normal, UV).rgb;
	if (distance(world, centre) < 121.0) {
		// Change the phase of the repeated dry patches without tilting
		// the ground normal or rescaling the individual blades.
		mat2 turn = mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6));
		vec2 shifted = turn * UV + vec2(0.17, 0.32);
		vec3 second = texture(grass_color, shifted).rgb;
		float wear = texture(grass_color, world * 0.029).r;
		float patch = smoothstep(0.075, 0.245, wear);
		color = mix(color, second, 0.32 + 0.36 * patch);
		color *= mix(vec3(0.26, 0.50, 0.48), vec3(0.66, 0.84, 0.57), patch);

		// Two softly cut beds in the existing grass, never an extra
		// coplanar surface. The weathering follows the baked blade grain.
		vec2 p = world - gate;
		float across = abs(dot(p, vec2(inward.y, -inward.x)));
		float along = dot(p, inward);
		vec2 edge = vec2(across - 1.82, along - clamp(along, 2.56, 12.24));
		float grain = clamp(second.g * 4.1 + orm.r - 0.99, 0.0, 1.0);
		float shape = length(edge) + 0.085 * (grain - 0.5) + 0.022 * sin(along * 7.8);
		float roots = 1.0 - smoothstep(0.49, 0.60, shape);
		vec3 loam = mix(vec3(0.041, 0.023, 0.012), vec3(0.19, 0.10, 0.047), grain);
		color = mix(color, loam * (0.65 + shape * 0.75), roots);
	}
	ALBEDO = color * COLOR.rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
}
