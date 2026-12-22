shader_type canvas_item;

uniform vec4 frame_px;
uniform float bend = 0.0;
uniform float roll = 1.0;
varying vec4 tint;
varying vec2 local_px;

void vertex() {
	tint = COLOR;
	if (abs(bend) > 0.001 || roll != 1.0) {
		// Expand the cropped quad about the dash frame's center, including its margin.
		vec2 center = frame_px.xy + frame_px.zw * 0.5;
		vec2 p = UV / TEXTURE_PIXEL_SIZE - center;
		vec2 padding = vec2(0.5, 1.8) * (abs(bend) > 0.001 ? abs(bend) : 0.0);
		VERTEX += vec2(VERTEX.x, p.y) * padding;
		local_px = p * (1.0 + padding);
		VERTEX.y += local_px.y * (roll - 1.0);
	}
}

void fragment() {
	if (abs(bend) > 0.001) {
		// Invert a circular spine. Each cross-section rotates with the tangent.
		float radius = frame_px.z * 0.5 / abs(bend);
		vec2 radial = vec2(local_px.x, radius - sign(bend) * local_px.y);
		vec2 source = vec2(radius * atan(radial.x, radial.y),
			sign(bend) * (radius - length(radial)));
		vec2 half_size = frame_px.zw * 0.5;
		if (any(greaterThan(abs(source), half_size))) {
			discard;
		}
		COLOR = tint * texture(TEXTURE, (frame_px.xy + half_size + source) * TEXTURE_PIXEL_SIZE);
	}
}
