shader_type canvas_item;

uniform vec4 frame_px;
uniform float bend = 0.0;
uniform float roll = 1.0;
uniform vec4 upright_px;
// Start Y, signed radius, signed end angle, arc length.
uniform vec4 walk_arc = vec4(0.0);
uniform vec2 squash_center = vec2(0.0);
uniform float squash_gradient = 0.0;
uniform float squash_free_radius = 0.0;
uniform sampler2D clean_frame : source_color;
uniform float clean_mix = 0.0;
uniform float break_flash = 0.0;
uniform vec4 mayo_splashes[12];
uniform int mayo_count = 0;
uniform vec4 mayo_frame;
uniform bool mayo_horizontal = false;
uniform float mayo_strength = 0.0;
uniform vec4 mayo_tint : source_color = vec4(1.0,0.96,0.80,1.0);
varying vec4 tint;
varying vec2 local_px;

void vertex() {
	tint = COLOR;
	if (walk_arc.y != 0.0 || squash_gradient != 0.0) {
		vec2 half_frame = upright_px.zw * 0.5;
		vec2 reach = half_frame + abs(squash_center);
		float outside = max(0.0, reach.y - squash_free_radius);
		vec2 padding = vec2(reach.x, outside) * abs(squash_gradient) * outside;
		float turn = abs(walk_arc.z);
		padding.x += (half_frame.y + walk_arc.x) * min(turn, 1.0);
		padding.y += half_frame.x * min(turn, 1.0);
		vec2 expansion = 1.0 + padding / half_frame;
		VERTEX *= expansion;
		local_px = (UV / TEXTURE_PIXEL_SIZE - upright_px.xy - half_frame) * expansion;
	} else if (abs(bend) > 0.001 || roll != 1.0) {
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
	vec2 sample_uv = UV;
	if (walk_arc.y != 0.0 || squash_gradient != 0.0) {
		vec2 source = local_px;
		if (walk_arc.y != 0.0 && source.y < walk_arc.x) {
			float side = sign(walk_arc.y);
			float radius = abs(walk_arc.y);
			vec2 q = vec2(source.x * side - radius, source.y - walk_arc.x);
			float angle = atan(-q.y, -q.x);
			float end_angle = abs(walk_arc.z);
			if (angle <= end_angle) {
				source = vec2(side * (radius - length(q)), walk_arc.x - radius * angle);
			} else {
				// Continue along the final tangent so the head rotates as one piece.
				float c = cos(end_angle);
				float s = sin(end_angle);
				source.x = side * (radius + c * q.x + s * q.y);
				source.y = walk_arc.x - walk_arc.w - s * q.x + c * q.y;
			}
		}
		vec2 d = source - squash_center;
		float outside = max(0.0, abs(d.y) - squash_free_radius);
		float dy = 2.0 * outside / (1.0 + sqrt(max(0.0, 1.0 - 4.0 * squash_gradient * outside)));
		float y = source.y + sign(d.y) * (dy - outside);
		float x = squash_center.x + d.x / (1.0 + squash_gradient * dy);
		vec2 pixel = vec2(x, y) + upright_px.zw * 0.5;
		if (any(lessThan(pixel, vec2(0.0))) || any(greaterThanEqual(pixel, upright_px.zw))) {
			discard;
		}
		sample_uv = (upright_px.xy + pixel) * TEXTURE_PIXEL_SIZE;
	} else if (abs(bend) > 0.001) {
		// Invert a circular spine. Each cross-section rotates with the tangent.
		float radius = frame_px.z * 0.5 / abs(bend);
		vec2 radial = vec2(local_px.x, radius - sign(bend) * local_px.y);
		vec2 source = vec2(radius * atan(radial.x, radial.y),
			sign(bend) * (radius - length(radial)));
		vec2 half_size = frame_px.zw * 0.5;
		if (any(greaterThan(abs(source), half_size))) {
			discard;
		}
		sample_uv = (frame_px.xy + half_size + source) * TEXTURE_PIXEL_SIZE;
	}
	vec4 texel = texture(TEXTURE, sample_uv);
	if (clean_mix > 0.0) {
		vec2 clean_uv = sample_uv / TEXTURE_PIXEL_SIZE / vec2(textureSize(clean_frame, 0));
		vec4 clean = texture(clean_frame, clean_uv);
		float alpha = mix(texel.a, clean.a, clean_mix);
		texel.rgb = mix(texel.rgb * texel.a, clean.rgb * clean.a, clean_mix) / max(alpha, 0.0001);
		texel.a = alpha;
	}
	texel.rgb = mix(texel.rgb, vec3(1.0, 0.91, 0.68), break_flash);
	if (mayo_count > 0) {
		float field = -10.0;
		vec2 p = sample_uv / TEXTURE_PIXEL_SIZE - mayo_frame.xy;
		for (int i = 0; i < mayo_count; i++) {
			vec4 s = mayo_splashes[i];
			vec2 anchor = mayo_horizontal ? vec2(1.0-s.y,s.x) : s.xy;
			vec2 q = (p-anchor*mayo_frame.zw)/max(s.z,0.001);
			float a = atan(q.y,q.x+0.00001);
			float d = 0.72+0.15*sin(a*3.0+s.w)+0.10*cos(a*5.0-s.w)+0.045*sin(a*8.0+s.w)-length(q);
			for(int j=0;j<4;j++) {
				float angle = s.w+float(j)*1.61;
				vec2 c=vec2(cos(angle),sin(angle))*(0.88+0.19*sin(angle*2.3));
				d=max(d,0.11+0.06*cos(angle*3.1)-length(q-c));
			}
			field=max(field,d);
		}
		float mask=smoothstep(-0.022,0.018,field)*mayo_strength;
		vec3 cream=mix(mayo_tint.rgb*vec3(0.84,0.79,0.65),mayo_tint.rgb,smoothstep(0.015,0.10,field));
		texel.rgb=mix(texel.rgb,cream,mask);
	}
	COLOR = tint * texel;
}
