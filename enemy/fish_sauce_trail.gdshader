shader_type canvas_item;
render_mode unshaded;
uniform vec4 sauce_color : source_color = vec4(0.42, 0.13, 0.055, 1.0);
uniform vec4 rim_color : source_color = vec4(0.57, 0.20, 0.092, 1.0);
uniform vec4 glint_color : source_color = vec4(0.94, 0.68, 0.58, 1.0);
uniform float gloss : hint_range(0.0, 1.0) = 0.85;
uniform float trail_opacity : hint_range(0.0, 1.0) = 0.65;
uniform float groove_strength : hint_range(0.0, 1.0) = 0.9;
uniform vec2 tile_origin;
uniform float tile_size = 384.0;
uniform int sample_count = 0;
uniform vec4 samples[128];
uniform vec4 pool_waves[128];
uniform vec4 grooves[128];
// xy points to the preceding center, zw holds the two endpoint opacities.
uniform vec4 links[128];

// Continuous ripples without lattice boundaries or precision-sensitive hashes.
float noise2(vec2 p) {
	vec2 q = p + 0.36 * sin(p.yx * vec2(1.33, 1.71));
	return 0.5 + 0.20 * sin(dot(q, vec2(1.81, 0.74)))
		+ 0.16 * sin(dot(q, vec2(-0.87, 2.19)) + 1.7)
		+ 0.10 * sin(dot(q, vec2(3.17, -1.92)) + 0.4)
		+ 0.04 * sin(dot(q, vec2(2.23, 4.81)));
}
varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 world = world_pos;
	vec2 p = world - tile_origin;
	float warp = (noise2(world / 24.0) - 0.5) * 0.13;
	// Keep the irregular drag marks anchored to the floor as samples expire.
	float drift = (noise2(world / 54.0) - 0.5) * 1.05
		+ (noise2(world / 19.0) - 0.5) * 0.22;
	float width_scale = 0.68 + 0.64 * smoothstep(0.19, 0.81, noise2(world / 39.0 + vec2(7.2, 3.6)));
	vec2 pixel_span = fwidth(world);
	float field = -10.0;
	float alpha = 0.0;
	float groove = 0.0;
	vec2 groove_gradient = vec2(0.0);
	vec2 field_gradient = vec2(0.0);
	for (int i = 0; i < sample_count; i++) {
		vec4 shape = samples[i];
		vec2 offset = p - shape.xy;
		// Sweep the ellipse along the path in normalized ellipse space.
		vec4 link = links[i];
		vec2 span = link.xy / shape.zw;
		float u = clamp(dot(offset / shape.zw, span) / max(dot(span, span), 0.000001), 0.0, 1.0);
		float fade = mix(link.z, link.w, u);
		vec2 track_offset = offset - link.xy * clamp(dot(offset, link.xy) / max(dot(link.xy, link.xy), 0.000001), 0.0, 1.0);
		offset -= link.xy * u;
		vec2 ellipse = offset / shape.zw;
		float radius = length(ellipse);
		float d = 0.87 - radius + warp;
		vec2 gradient = -ellipse / (max(radius, 0.001) * shape.zw);
		vec4 track = grooves[i];
		bool pool = dot(track.xy, track.xy) < 0.5;
		if (pool && radius > 0.0001) {
			// Each slap pushes different sections of the rim in world pixels.
			float a = atan(offset.y, offset.x) + track.z;
			vec4 freq = vec4(3.0, 5.0, 8.0, 13.0);
			vec4 angles = a * freq + vec4(0.0, 1.3, -0.8, 2.1);
			vec4 amp = pool_waves[i];
			float dist = length(offset);
			vec2 radial = offset / dist;
			vec2 side = vec2(-radial.y, radial.x);
			float base = 0.87 * dist / radius;
			float edge = base + dot(amp, sin(angles));
			float tangent = dot(amp * freq, cos(angles))
				- base * dot(ellipse, side / shape.zw) * dist / (radius * radius);
			float depth = min(150.0, min(shape.z, shape.w));
			d = (edge - dist) / depth;
			gradient = (side * tangent / dist - radial) / depth;
		}
		// A shared endpoint must not raise the surface twice.
		if (d >= field) {
			field_gradient = gradient;
			field = d;
			alpha = fade;
		}
		// Stationary splashes fill the whole ellipse without a drag groove.
		if (pool) { continue; }
		vec2 normal = vec2(-track.y, track.x);
		track.w *= width_scale;
		vec2 coord = vec2(dot(track_offset, track.xy), dot(track_offset, normal) - drift * grooves[i].w) / track.zw;
		float track_radius = length(coord);
		float cut = 1.0 - smoothstep(0.32, 1.1, track_radius);
		float worn = cut * fade;
		if (worn > groove) {
			float t = clamp((track_radius - 0.32) / 0.78, 0.0, 1.0);
			vec2 local_gradient = -6.0 * t * (1.0 - t) / 0.78
				* (coord.x * track.xy / track.z + coord.y * normal / track.w)
				/ max(track_radius, 0.001) * fade;
			groove_gradient = local_gradient;
			groove = worn;
		}
	}
	// One smooth height field gives the fused puddle a rounded, raised surface.
	float dome = sqrt(clamp(field / 0.46, 0.0, 1.0));
	float broad = noise2(world / vec2(112.0, 62.0));
	float folds = sin(world.x * 0.024 + world.y * 0.049 + broad * 5.0);
	float ridges = smoothstep(-0.8, 0.9, folds);
	float raised = 24.0 + 6.0 * broad + 3.5 * ridges;
	// Evaluate the surface normal in world space instead of quad-edge derivatives.
	vec2 slope = field_gradient * raised * (1.0 - smoothstep(0.35, 0.46, field)) / max(0.24, 0.92 * dome);
	// A real depression adds raised, glossy banks to the exposed track.
	slope -= groove_gradient * 12.0 * groove_strength * dome;
	slope += vec2(0.024, 0.049) * cos(world.x * 0.024 + world.y * 0.049 + broad * 5.0) * dome * 1.8;
	vec3 normal = normalize(vec3(-slope, 1.0));
	vec3 light = normalize(vec3(-0.40, -0.75, 0.78));
	vec3 halfway = normalize(light + vec3(0.0, 0.0, 1.0));
	float diffuse = max(dot(normal, light), 0.0);
	float reflection = max(dot(normal, halfway), 0.0);
	float thickness = smoothstep(0.0, 0.36, field);
	vec3 body = mix(sauce_color.rgb, rim_color.rgb, 0.22 + 0.68 * broad);
	vec3 color = mix(sauce_color.rgb * 0.49, body * (0.80 + 0.55 * diffuse), thickness);
	// A warm rounded lip follows the illuminated side of the contour.
	float lip = smoothstep(0.005, 0.065, field) * (1.0 - smoothstep(0.09, 0.20, field));
	color = mix(color, rim_color.rgb * (0.75 + 0.85 * diffuse), lip * 0.95);
	// Broad cream-colored reflection with smaller, brighter streaks.
	float soft_specular = pow(reflection, 15.0) * dome;
	float sharp_specular = pow(reflection, 65.0) * dome;
	vec2 sheen_uv = (world + vec2(0.0, 13.0 * sin(world.x * 0.028))) / vec2(96.0, 25.0);
	float reflection_break = smoothstep(0.30, 0.65, noise2(sheen_uv));
	float edge_streak = smoothstep(0.09, 0.15, field) * (1.0 - smoothstep(0.17, 0.27, field));
	edge_streak *= smoothstep(0.72, 0.95, diffuse) * reflection_break;
	float shine = gloss * clamp(soft_specular * reflection_break * 0.48 + sharp_specular * 0.78 + edge_streak * 0.83, 0.0, 1.0);
	color = mix(color, glint_color.rgb, shine);
	float aa = max(0.0001, 0.5 * dot(abs(field_gradient), pixel_span));
	alpha *= smoothstep(-aa, aa, field);
	if (alpha < 0.001) { discard; }
	// The tail and belly drag sauce aside; intermittent thin glaze remains in the track.
	float exposed = groove * groove_strength * (0.35 + 0.65 * smoothstep(0.28, 0.68, noise2(world / 90.0)));
	color = mix(color, sauce_color.rgb * 0.62, groove * 0.36);
	COLOR = vec4(color, alpha * (1.0 - exposed) * trail_opacity);
}
