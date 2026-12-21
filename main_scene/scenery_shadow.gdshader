shader_type canvas_item;

uniform float opacity : hint_range(0.0, 1.0) = 0.26;
uniform float softness : hint_range(0.0, 24.0) = 9.0;
uniform vec3 shadow_color : source_color = vec3(0.29, 0.18, 0.32);

void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE * softness;
	float alpha = texture(TEXTURE, UV).a * 0.24;
	alpha += texture(TEXTURE, UV + vec2(step_uv.x, 0)).a * 0.12;
	alpha += texture(TEXTURE, UV - vec2(step_uv.x, 0)).a * 0.12;
	alpha += texture(TEXTURE, UV + vec2(0, step_uv.y)).a * 0.12;
	alpha += texture(TEXTURE, UV - vec2(0, step_uv.y)).a * 0.12;
	alpha += texture(TEXTURE, UV + step_uv).a * 0.07;
	alpha += texture(TEXTURE, UV - step_uv).a * 0.07;
	alpha += texture(TEXTURE, UV + vec2(step_uv.x, -step_uv.y)).a * 0.07;
	alpha += texture(TEXTURE, UV + vec2(-step_uv.x, step_uv.y)).a * 0.07;
	COLOR = vec4(shadow_color, alpha * opacity);
}
