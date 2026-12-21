shader_type canvas_item;

varying vec4 line_tint;

void vertex() {
	line_tint = COLOR;
}

void fragment() {
	// The source wire is vertical. Line2D's U coordinate follows the cable.
	vec2 wire_uv = vec2(mix(12.0 / 36.0, 25.0 / 36.0, UV.y), mix(11.0 / 318.0, 303.0 / 318.0, UV.x));
	COLOR = texture(TEXTURE, wire_uv) * line_tint;
}
