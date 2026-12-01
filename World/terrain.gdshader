shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform sampler2D slot_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D slot_field : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D slot_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D slot_snow : source_color, filter_linear_mipmap, repeat_enable;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;
instance uniform vec4 chunk_tint : source_color = vec4(1.0);

varying vec4 weights;

void vertex() {
	weights = CUSTOM0;
}

void fragment() {
	vec3 sand = texture(slot_sand, UV).rgb;
	vec3 field = texture(slot_field, UV).rgb;
	vec3 rock = texture(slot_rock, UV).rgb;
	vec3 snow = texture(slot_snow, UV).rgb;
	vec3 mixed = sand * weights.r + field * weights.g + rock * weights.b + snow * weights.a;
	ALBEDO = mixed * COLOR.rgb * chunk_tint.rgb;
	ROUGHNESS = roughness_value;
}
