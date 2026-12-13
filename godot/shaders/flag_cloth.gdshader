shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;

// The opaque reverse of a thin cloth should still pick up the same sun.
// Transmission is illustrative: no emission or separate light source.
// Do not receive shadow-map acne from the coincident reverse face. The
// mesh still casts a shadow on the ground and uses the scene's ambient light.
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
}

void light() {
	float cosine = dot(NORMAL, LIGHT);
	float diffuse = max(cosine, 0.0) + 0.58 * max(-cosine, 0.0);
	DIFFUSE_LIGHT += diffuse * ATTENUATION * LIGHT_COLOR / PI;
}
